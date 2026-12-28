using System.Text.Json;
using System.Text.Json.Nodes;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Unlocks;
using MegaCrit.Sts2.addons.mega_text;

namespace SpireFrontier;

// A replica owns a real NRun and NCombatRoom but no gameplay authority. Local
// interactions become orders. Only the first arrival advances the combat RNG,
// resolves card effects, makes decisions for enemies and issues the receipt.
internal sealed partial class EngineSession
{
    internal bool IsReplica { get; private set; }
    internal bool ReplicaReady { get; private set; }
    private bool _entered, _replicaClosing, _activeReplica, _terminalApplied;
    private ulong _closeDeadline;
    private readonly List<Task> _deathAnimations=[];
    private ulong _deathDeadline;
#if FRONTIER_TEST
    internal bool ReplicaDeathCompleted {get;private set;}
#endif
    private string _incomingFrame="";
    private readonly Dictionary<int,Creature> _actors=[];
    private readonly Dictionary<int,CardModel> _references=[];
    private readonly Dictionary<int,string> _moveKeys=[];
    private Dictionary<string,CardModel>? _catalog;
    private Dictionary<string,PowerModel>? _effects;
    private int _lastAppliedAck;
    private int _lastImpact;
    private readonly Dictionary<Creature,(ulong time,int lane)> _floating=new();
    private void ShowImpacts(JsonElement frame,NCombatRoom room)
    {
        // Consume these before deleting defeated nodes. Use only visual effects,
        // never CreatureCmd.Damage or hooks in the receiving room.
        foreach(var hit in frame.GetProperty("impacts").EnumerateArray())
        {
            int seq=hit.GetProperty("seq").GetInt32();
            if(seq<=_lastImpact)continue;
            _lastImpact=seq;
            if(!_actors.TryGetValue(hit.GetProperty("target").GetInt32(),out var unit) ||
               room.GetCreatureNode(unit)==null || unit.GetVfxContainer() is not {} layer)continue;
            int amount=hit.GetProperty("damage").GetInt32();
            bool blocked=hit.GetProperty("blocked").GetBoolean();
            if(blocked)
            {
                if(NBlockSparkVfx.Create(unit) is {} spark)layer.AddChild(spark);
                if(NDamageBlockedVfx.Create(unit) is {} guard)layer.AddChild(guard);
            }
            else
            {
                if(NDamageNumVfx.Create(unit,amount,requireInteractable:false) is {} damage)
                {
                    layer.AddChild(damage);
                    // Distinct hits can arrive together in a single packet.
                    ulong now=Time.GetTicksMsec();
                    int lane=_floating.TryGetValue(unit,out var previous) && now-previous.time<1100 ? (previous.lane+1)%3 : 0;
                    _floating[unit]=(now,lane);
                    if(lane!=0)damage.Position+=new Vector2(lane==1 ? -84f : 84f,0);
                }
                if(amount>0 && NHitSparkVfx.Create(unit) is {} flash)layer.AddChild(flash);
            }
#if FRONTIER_TEST
            GD.Print($"SF_TEST IMPACT {seq} target={unit.Name} damage={amount} blocked={blocked}");
#endif
        }
    }
    private string _buttonText="";
    internal int ArrivalRound {get; private set;}
    private readonly Dictionary<CardModel,bool> _available=new(ReferenceEqualityComparer.Instance);
    internal bool CanUseReplicaCard(CardModel card,out bool allowed) => _available.TryGetValue(card,out allowed);

    private static void ShowPartner(NCombatRoom room, Creature player)
    {
        if(room.GetCreatureNode(player) is not {} node)return;
        // A normal multiplayer run places remote health elsewhere in its HUD.
        AccessTools.Field(typeof(NCreature),"_isRemotePlayerOrPet")?.SetValue(node,false);
        node.AnimateInStateDisplayForCombatStart();
    }
    private static readonly System.Reflection.MethodInfo SetTurnState=AccessTools.Method(typeof(NEndTurnButton),"SetState");
    private static readonly object EnabledTurn=Enum.Parse(SetTurnState.GetParameters()[0].ParameterType,"Enabled");
    private static readonly object DisabledTurn=Enum.Parse(SetTurnState.GetParameters()[0].ParameterType,"Disabled");
    private static readonly System.Reflection.PropertyInfo Disabled = AccessTools.Property(typeof(CombatManager),"PlayerActionsDisabled");

    // CombatEnded can arrive between two snapshot polls. At that point the
    // native hand and combat RNG may already have been cleared. Preserve the
    // per-seat view and send the remaining visual events before the receipt.
    private void SendTerminalFrames(bool victory)
    {
        foreach(var (slot,seat) in _seats)
        {
            if(seat.Offline || seat.Support==null || seat.LastFrame.Length==0)continue;
            try
            {
                var frame=JsonNode.Parse(seat.LastFrame)!.AsObject();
                frame["terminal"]=true;
                frame["victory"]=victory;
                frame["active"]=false;
                frame["done"]=true;
                frame["pick"]=new JsonArray();
                frame["fx"]=JsonSerializer.SerializeToNode(_cues);
                frame["impacts"]=JsonSerializer.SerializeToNode(_impacts);
                foreach(var row in frame["team"]!.AsArray())
                {
                    int index=row!["seat"]!.GetValue<int>();
                    if(index<0 || _roster.FirstOrDefault(pair=>pair.Value==index).Key is not {} member)continue;
                    row["hp"]=member.Creature.CurrentHp;
                    row["max"]=member.Creature.MaxHp;
                    row["block"]=member.Creature.Block;
                }
                _overlay.Get("net").AsGodotObject()?.Call("send_snapshot",_key,slot,frame.ToJsonString());
            }
            catch(Exception ex)
            {
                // Visuals must never prevent settlement or change its contents.
                GD.PrintErr($"[SpireFrontier] Final reinforcement frame: {ex.Message}");
            }
        }
    }

    private void ShowReplicaDeath(NCombatRoom room,NCreature node,bool remove)
    {
        // NCombatRoom tracks a removing node until the native task has
        // finished. Keep the task even after it leaves the targeting list.
        float duration=node.StartDeathAnim(remove);
        // A native Spine death may have a long animation followed by the
        // 0.5s wait and up to 2.5s of native fade. Bound only a stalled task.
        _deathDeadline=Math.Max(_deathDeadline,Time.GetTicksMsec()+
            (ulong)Math.Clamp((float.IsFinite(duration)?duration:0)*1000+4100,4100,9000));
        if(remove)room.RemoveCreatureNode(node);
        _deathAnimations.RemoveAll(t=>t.IsCompleted);
        if(node.DeathAnimationTask is {IsCompleted:false} dying)_deathAnimations.Add(dying);
#if FRONTIER_TEST
        GD.Print($"SF_TEST REPLICA DEATH {node.Entity.CombatId} remove={remove}");
#endif
    }

    private async Task FinishReplicaDeaths(NGame game)
    {
        // A cancelled or stalled third-party animation must not trap the
        // player. The normal transition delay has already elapsed.
        while(Current==this && _deathAnimations.Any(t=>!t.IsCompleted) && Time.GetTicksMsec()<_deathDeadline)
            await game.ToSignal(game.GetTree(),SceneTree.SignalName.ProcessFrame);
        if(_deathAnimations.Any(t=>!t.IsCompleted))
            GD.Print("[SpireFrontier] Death animation timeout during reinforcement exit");
#if FRONTIER_TEST
        ReplicaDeathCompleted=_deathDeadline>0 && _deathAnimations.All(t=>t.IsCompletedSuccessfully);
        GD.Print($"SF_TEST DEATH EXIT remaining={_deathAnimations.Count(t=>!t.IsCompleted)}");
#endif
    }

    internal bool SyncReplica(string snapshot)
    {
        if(!IsReplica || _leaving)return false;
        if(snapshot=="leave")
        {
            _replicaClosing=true;
            _activeReplica=false;
        }
        else if(snapshot.Length>0 && !_terminalApplied)_incomingFrame=snapshot;
        if(!_entered)return false;
        if(_replicaClosing && _closeDeadline==0)_closeDeadline=Time.GetTicksMsec()+2000;
        if(_replicaClosing && (_incomingFrame.Length==0 || Time.GetTicksMsec()>=_closeDeadline))
        {
            QueueReturn(new JsonObject());
            return false;
        }
        if(_incomingFrame.Length==0)return ReplicaReady;
        var manager=CombatManager.Instance;
        if(manager.DebugOnlyGetState() is not {} combat || !ReferenceEquals(combat.RunState,State) ||
            RunManager.Instance.ActionQueueSynchronizer.CombatState.ToString()!="PlayPhase" ||
            Player?.PlayerCombatState==null || NCombatRoom.Instance==null || NPlayerHand.Instance==null)return false;
        try
        {
            using var doc=JsonDocument.Parse(_incomingFrame);
            var frame=doc.RootElement;
            if(frame.GetProperty("key").GetString()!=_key || frame.GetProperty("scene").GetString()!=_encounterName)
                throw new InvalidOperationException("mismatched combat");
            _incomingFrame="";
            ApplySnapshot(combat,frame);
            if(!ReplicaReady)GD.Print($"[SpireFrontier] Native reinforcement synchronized round={combat.RoundNumber}");
            ReplicaReady=true;
            if(_replicaClosing)
            {
                QueueReturn(new JsonObject());
                return false;
            }
            return true;
        }
        catch(Exception e)
        {
            GD.PrintErr($"[SpireFrontier] Replica fallback: {e}");
            QueueReturn(new JsonObject());
            return false;
        }
    }

    private void ApplySnapshot(CombatState combat, JsonElement f)
    {
        var cm=CombatManager.Instance;
        var room=NCombatRoom.Instance!;
        var pc=Player!.PlayerCombatState!;
        var team=f.GetProperty("team");
        var foes=f.GetProperty("foes");
        bool terminal=f.TryGetProperty("terminal",out var finished) && finished.GetBoolean();
        bool victory=terminal && f.GetProperty("victory").GetBoolean();
        _catalog??=Loadout.Models();
        _effects??=ModelDb.AllPowers.GroupBy(p=>p.Id.Entry).ToDictionary(g=>g.Key,g=>g.First());
        combat.RoundNumber=f.GetProperty("round").GetInt32();
        if(team.GetArrayLength() is <2 or >MaxReinforcements+1)throw new InvalidDataException("party size");
        bool added=false;
        // Every recipient sees its own hand in row 1, with stable combat IDs
        // for everyone else, including later arrivals and story characters.
        for(int i=0;i<team.GetArrayLength();i++)
        {
            var row=team[i];
            int id=row.GetProperty("id").GetInt32();
            if(_actors.ContainsKey(id))continue;
            if(i==1){_actors.Add(id,Player.Creature);_roster[Player]=row.GetProperty("seat").GetInt32();continue;}
            if(State!.Players.Count>=1+MaxReinforcements)throw new InvalidDataException("too many allies");
            var story=row.TryGetProperty("story",out var label)?label.GetString()??"":"";
            var other=Traveler((ulong)(id+100),story);
            other.Deck.Clear(silent:true);
            foreach(var relic in other.Relics.ToArray())other.RemoveRelicInternal(relic,silent:true);
            if(row.GetProperty("escort").GetBoolean())
            {
                Escort??=other;
                _stories[other]=story;
                _companions[other]=new StoryActor(_=>{});
            }
            else _roster[other]=row.GetProperty("seat").GetInt32();
            State.AddPlayerDebug(other,-1);
            other.ResetCombatState();
            combat.AddPlayer(other);
            cm.AddCreature(other.Creature);
            room.AddCreature(other.Creature);
            ShowPartner(room,other.Creature);
            _actors.Add(id,other.Creature);
            added=true;
        }
        if(added)Arrange(room);
        var remaining=combat.Enemies.ToList();
        foreach(var row in foes.EnumerateArray())
        {
            int id=row.GetProperty("id").GetInt32();
            var name=row.GetProperty("model").GetString();
            string? slot=row.GetProperty("slot").GetString();
            if(!_actors.TryGetValue(id,out var target))
            {
                target=remaining.FirstOrDefault(c=>!_actors.ContainsValue(c) && c.Monster!.Id.Entry==name && c.SlotName==slot);
                if(target==null)
                {
                    var model=combat.Encounter!.AllPossibleMonsters.First(m=>m.Id.Entry==name);
                    if(slot!=null && (slot.Length>64 || slot.Any(c=>!char.IsLetterOrDigit(c) && c!='_')))throw new InvalidDataException("slot");
                    target=combat.CreateCreature(model.ToMutable(),CombatSide.Enemy,slot);
                    combat.AddCreature(target);
                    cm.AddCreature(target);
                    room.AddCreature(target);
                    target.Monster!.RollMove(combat.PlayerCreatures);
                }
                _actors.Add(id,target);
            }
            if(!victory)remaining.Remove(target);
            else if(!remaining.Contains(target))remaining.Add(target);
        }
        if(!ReplicaReady)
        {
            _seenVisual=f.GetProperty("firstFx").GetInt32();
            _lastImpact=f.GetProperty("firstHit").GetInt32();
        }
        // Power flashes and transformation pulses may arrive with the first
        // snapshot that includes their associated power. Keep defeated actors
        // available until their last impacts have been displayed.
        List<NCreature>? fallen=null;
        foreach(var row in team.EnumerateArray())
        {
            var hero=_actors[row.GetProperty("id").GetInt32()];
            bool alive=hero.IsAlive;
            ApplyCreature(row,room);
            if(alive!=hero.IsAlive && room.GetCreatureNode(hero) is {} node)
            {
                if(alive)(fallen??=[]).Add(node);
                else node.StartReviveAnim();
            }
        }
        foreach(var row in foes.EnumerateArray())ApplyCreature(row,room);
        PlayCues(f,combat,room);
        ShowImpacts(f,room);
        if(fallen!=null)foreach(var node in fallen)ShowReplicaDeath(room,node,false);
        foreach(var old in remaining)
        {
            // A transitioning boss can be absent while the author is crossing
            // out the win. Keep its HUD and native creature until the room ends.
            if(old.Monster is FinaleBoss && !victory)continue;
            if(room.GetCreatureNode(old) is {} node)
            {
                if(!_actors.ContainsValue(old))
                {
                    // Already dead before this seat joined.
                    room.RemoveCreatureNode(node);
                    node.QueueFree();
                }
                else
                {
                    old.SetCurrentHpInternal(0);
                    ShowReplicaDeath(room,node,true);
                }
            }
            cm.RemoveCreature(old);
            combat.RemoveCreature(old);
            foreach(var k in _actors.Where(p=>p.Value==old).Select(p=>p.Key).ToArray())_actors.Remove(k);
        }
        if(terminal)
        {
            _terminalApplied=true;
            _activeReplica=false;
            Disabled.SetValue(cm,true);
            SetTurnState.Invoke(room.Ui.EndTurnButton,[DisabledTurn]);
            // The cached hand predates the last action. Dismiss queued plays
            // without rebuilding stale piles while the final hit is playing.
            room.Ui.PlayQueue.AnimOut();
#if FRONTIER_TEST
            GD.Print($"SF_TEST REPLICA FINAL win={victory} fx={_seenVisual} hit={_lastImpact}");
#endif
            return;
        }
        var turn=f.GetProperty("turn").GetInt32();
        if(turn>pc.TurnNumber+100)throw new InvalidDataException("turn");
        bool newTurn=ReplicaReady && pc.TurnNumber<turn;
        while(pc.TurnNumber<turn)pc.IncrementTurnNumber();
        if(newTurn && NPlayerTurnBanner.Create(combat.RoundNumber) is {} banner)room.AddChild(banner);
        pc.Energy=f.GetProperty("energy").GetInt32();
        _mirrorSpent.Clear();
        foreach(var slot in f.GetProperty("spentRelics").EnumerateArray())
            _mirrorSpent.Add(slot.GetInt32());
        var used=f.GetProperty("relicUses");
        foreach(var (slot,item) in _gear[Player!])
            if(item.Rechargeable)item.Used=used[slot].GetInt32();
        var ack=f.GetProperty("ack").GetInt32();
        if(ack!=_lastAppliedAck && _plannedCards.Count==0)NPlayerHand.Instance!.CancelAllCardPlay();
        _lastAppliedAck=ack;
        SyncCardQueue(f,room);
        _available.Clear();
        ApplyPiles(combat,f.GetProperty("piles"),pc);
        foreach(var item in f.GetProperty("hand").EnumerateArray())
            if(_references.TryGetValue(item.GetProperty("id").GetInt32(),out var card))
                _available[card]=item.GetProperty("playable").GetBoolean();
        var potions=f.GetProperty("potions").EnumerateArray().Select(p=>p.GetProperty("id").GetInt32()).ToHashSet();
        foreach(var (p,index) in _bottles)
            if(!potions.Contains(index) && Player.Potions.Contains(p))Player.RemoveUsedPotionInternal(p);
        _activeReplica=f.GetProperty("active").GetBoolean() && f.GetProperty("pick").GetArrayLength()==0;
        combat.CurrentSide=f.GetProperty("enemy").GetBoolean() ? CombatSide.Enemy : CombatSide.Player;
        DispatchNextCard();
        FlushEndTurn();
        bool canInput=_activeReplica && _endAfterCards==null;
        Disabled.SetValue(cm,!canInput);
        SetTurnState.Invoke(room.Ui.EndTurnButton,[canInput ? EnabledTurn : DisabledTurn]);
        string caption=f.GetProperty("enemy").GetBoolean() ? "敌方行动" :
            f.GetProperty("done").GetBoolean() ? "等待同伴" : $"结束第{combat.RoundNumber}回合";
        if(caption!=_buttonText)
        {
            _buttonText=caption;
            room.Ui.EndTurnButton.GetNode<MegaLabel>("Visuals/Label").SetTextAutoSize(caption);
        }
    }

    private void ApplyCreature(JsonElement row,NCombatRoom room)
    {
        int id=row.GetProperty("id").GetInt32();
        var unit=_actors[id];
        var node=room.GetCreatureNode(unit);
        if(unit.Player?.PlayerCombatState is {} combat && row.TryGetProperty("stars",out var stars))
            combat.Stars=stars.GetInt32();
        int hp=row.GetProperty("hp").GetInt32(),max=row.GetProperty("max").GetInt32();
        int block=row.GetProperty("block").GetInt32();
        if(unit.MaxHp!=max)unit.SetMaxHpInternal(max);
        if(unit.CurrentHp!=hp)unit.SetCurrentHpInternal(hp);
        if(block>unit.Block)unit.GainBlockInternal(block-unit.Block);
        if(block<unit.Block)unit.LoseBlockInternal(unit.Block-block);
        var unused=unit.Powers.ToList();
        foreach(var effect in row.GetProperty("effects").EnumerateArray())
        {
            string key=effect.GetProperty("id").GetString()!;
            int n=effect.GetProperty("amount").GetInt32();
            var power=unused.FirstOrDefault(v=>v.Id.Entry==key);
            if(power!=null)
            {
                unused.Remove(power);
                if(power.Amount!=n)power.SetAmount(n);
            }
            else if(_effects!.TryGetValue(key,out var canonical))
            {
                power=canonical.ToMutable();
                if(effect.GetProperty("source") is {ValueKind:JsonValueKind.Number} from)
                    power.Applier=_actors.GetValueOrDefault(from.GetInt32());
                power.ApplyInternal(unit,n);
            }
            if(effect.TryGetProperty("detail",out var detail) && detail.ValueKind==JsonValueKind.Number)
            {
                if(power is MegaCrit.Sts2.Core.Models.Powers.ColossusPower)
                    power.DynamicVars["DamageDecrease"].BaseValue=Math.Clamp(detail.GetDecimal(),0,1);
                if(power is MegaCrit.Sts2.Core.Models.Powers.CrimsonMantlePower)
                    power.DynamicVars["SelfDamage"].BaseValue=Math.Clamp(detail.GetDecimal(),0,9999);
            }
        }
        foreach(var obsolete in unused)obsolete.RemoveInternal();
        if(unit.Monster is {} monster && row.GetProperty("move").GetString() is {} keyName &&
           _moveKeys.GetValueOrDefault(id)!=keyName && monster.MoveStateMachine?.States.GetValueOrDefault(keyName) is MoveState move)
        {
            _moveKeys[id]=keyName;
            monster.SetMoveImmediate(move,true);
        }
        if(unit.Monster is FinaleBoss boss)boss.Replica(row);
        if(unit.Monster is FoundryMonster machine)machine.Display(row);
        if(unit.Monster is MegaCrit.Sts2.Core.Models.Monsters.ToughEgg {IsHatched:false} egg &&
            row.TryGetProperty("hatched",out var hatched) && hatched.GetBoolean())
        {
            egg.IsHatched=true;
            node?.SetAnimationTrigger("Hatch");
        }
        if(unit.Monster is SfBuildingGolem && !unit.HasPower<SfAssembly>())
            unit.GetCreatureNode()?.Visuals.Body.Call("complete_golem");
        if(unit.Monster is SfGlassMoth glass && glass.Announced?.Name=="茧击")
            unit.GetCreatureNode()?.Visuals.Body.Call("change_shell");
        SyncForm(id,unit);
    }

    // The same presentation data is used for local piles and the public queue.
    // A teammate preview is a detached model, outside both the piles and combat.
    private void RestoreFace(JsonElement record,CardModel card,bool fresh)
    {
        if(fresh)
        {
            string model=card.GetType().Name;
            int tier=record.GetProperty("tier").GetInt32();
            int level=record.GetProperty("level").GetInt32();
            for(int j=0;j<Math.Min(8,level);j++)
            {
                card.UpgradeInternal(silent:true);
                card.FinalizeUpgradeInternal();
            }
            // The authoritative engine has already evaluated the normal variables.
            // Keep only the overrides needed by the recipient's card descriptions.
            var extra=record.GetProperty("extra");
            if(TierEffects.UsesExtra(model) && extra.ValueKind==JsonValueKind.Array &&
               extra.GetArrayLength()==2 && extra[0].GetArrayLength()==15 && extra[1].GetArrayLength()==15)
                Cards[card]=new CardSpec(model,tier,extra[0].Deserialize<int[]>()!,extra[1].Deserialize<int[]>()!);
            else Cards[card]=new CardSpec(model,tier,[],[]);
        }
        if(record.TryGetProperty("seal",out var seal) && seal.ValueKind==JsonValueKind.Object)
            CampSeal.Mirror(card,seal);
        foreach(var (name,variable) in card.DynamicVars)
            if(record.GetProperty("vars").TryGetProperty(name,out var number) && variable.BaseValue!=number.GetDecimal())
                variable.BaseValue=number.GetDecimal();
        var words=record.GetProperty("keywords").EnumerateArray().Select(w=>(CardKeyword)w.GetInt32()).ToHashSet();
        foreach(var word in card.Keywords.Except(words).ToArray())card.RemoveKeyword(word);
        foreach(var word in words.Except(card.Keywords).ToArray())card.AddKeyword(word);
        if(record.TryGetProperty("starCost",out var stars))MentorStats.SetStars(card,stars.GetInt32());
        int cost=record.GetProperty("cost").GetInt32();
        if(!card.EnergyCost.CostsX && card.EnergyCost.GetWithModifiers(CostModifiers.All)!=cost)
            card.EnergyCost.SetCustomBaseCost(cost);
    }

    private void ApplyPiles(CombatState combat,JsonElement piles,PlayerCombatState pc)
    {
        var hand=NPlayerHand.Instance!;
        var desired=new Dictionary<CardPile,List<CardModel>>();
        var live=new HashSet<int>();
        foreach(var stack in piles.EnumerateArray())
        {
            var pile=pc.AllPiles.Single(p=>p.Type.ToString()==stack.GetProperty("name").GetString());
            var cards=new List<CardModel>();
            desired.Add(pile,cards);
            foreach(var record in stack.GetProperty("cards").EnumerateArray())
            {
                int id=record.GetProperty("id").GetInt32();
                if(!live.Add(id))throw new InvalidDataException("duplicate card");
                var model=record.GetProperty("model").GetString()!;
                bool fresh=!_references.TryGetValue(id,out var card) || card.GetType().Name!=model;
                if(fresh)
                {
                    card=combat.CreateCard(_catalog![model],Player!);
                    _references[id]=card;
                }
                RestoreFace(record,card!,fresh);
                cards.Add(card!);
            }
        }
        if(desired.Count!=pc.AllPiles.Count)throw new InvalidDataException("pile count");
        var changed=desired.Where(pair=>!pair.Key.Cards.SequenceEqual(pair.Value)).ToList();
        foreach(var (pile,cards) in changed)
        {
            if(pile==pc.Hand)
                foreach(var c in pile.Cards.Except(cards).ToList())
                    if(hand.GetCardHolder(c)!=null)hand.Remove(c);
            pile.Clear();
        }
        foreach(var (pile,cards) in changed)
        {
            for(int i=0;i<cards.Count;i++)
            {
                var c=cards[i];
                pile.AddInternal(c);
                if(pile==pc.Hand && hand.GetCardHolder(c)==null && !IsPlanned(c))
                {
                    var visual=NCard.Create(c)!;
                    var holder=hand.Add(visual,i);
                    visual.UpdateVisuals(PileType.Hand,CardPreviewMode.Normal);
                    holder.UpdateCard();
                }
            }
            // Native counters advance by one on CardAddFinished. After a bulk
            // replacement a remove completion clamps the counter to the pile.
            pile.InvokeCardRemoveFinished();
        }
        foreach(var id in _references.Keys.Except(live).ToList())
        {
            var removed=_references[id];
            Cards.Remove(removed);
            if(combat.ContainsCard(removed))combat.RemoveCard(removed);
            _references.Remove(id);
        }
        foreach(var c in pc.Hand.Cards)hand.GetCard(c)?.UpdateVisuals(PileType.Hand,CardPreviewMode.Normal);
    }

    internal void ReplicaOrder(GameAction action)
    {
        if(!_activeReplica || !ReplicaReady || _leaving || Player==null)return;
        int Remote(uint? target)=>target.HasValue?_actors.FirstOrDefault(p=>p.Value.CombatId==target).Key:-1;
        string op;
        int id=-1,target=-1;
        switch(action)
        {
            case PlayCardAction play:
                var model=play.NetCombatCard.ToCardModelOrNull();
                if(model==null || !_references.ContainsValue(model))return;
                id=_references.First(p=>p.Value==model).Key;
                target=Remote(play.TargetId);
                PlanCard(play,model,id,target);
                return;
            case UsePotionAction potion:
                if(Player.GetPotionAtSlotIndex((int)potion.PotionIndex) is not {} bottle || !_bottles.TryGetValue(bottle,out id))return;
                op="potion";
                target=Remote(potion.TargetId);
                break;
            case EndPlayerTurnAction:
                if(_plannedCards.Count>0 || OrderInFlight)
                {
                    _endAfterCards=Player.PlayerCombatState?.TurnNumber;
                    return;
                }
                op="end";
                break;
            default:return;
        }
        if(!_overlay.Call("replica_order",op,id,target).AsBool())
        {
            if(action is EndPlayerTurnAction && NCombatRoom.Instance is {} room)SetTurnState.Invoke(room.Ui.EndTurnButton,[EnabledTurn]);
        }
    }
}

[HarmonyPatch(typeof(ActionQueueSynchronizer),nameof(ActionQueueSynchronizer.RequestEnqueue))]
internal static class ForwardReplicaOrders
{
    private static bool Prefix(GameAction action)
    {
        if(EngineSession.Current is not {IsReplica:true} replica)return true;
        if(action is PlayCardAction or EndPlayerTurnAction or UsePotionAction)replica.ReplicaOrder(action);
        return false;
    }
}

[HarmonyPatch(typeof(NPlayerTurnBanner),nameof(NPlayerTurnBanner.Create))]
internal static class ArrivalBanner
{
    private static void Prefix(ref int roundNumber)
    {
        if(EngineSession.Current is {IsReplica:true,ReplicaReady:false} replica)
            roundNumber=replica.ArrivalRound;
    }
}

// The owner has combat history for cards whose usability depends on prior actions.
[HarmonyPatch]
internal static class ReplicaCardAccess
{
    private static System.Reflection.MethodBase TargetMethod() => AccessTools.GetDeclaredMethods(typeof(CardModel))
        .Single(m=>m.Name==nameof(CardModel.CanPlay) && m.GetParameters().Length==2);
    private static void Postfix(CardModel __instance,ref bool __result)
    {
        if(EngineSession.Current is {IsReplica:true} replica && replica.CanUseReplicaCard(__instance,out var ok))
            __result=ok;
        else if(__result && EngineSession.Current is {IsReplica:false} session &&
                session.Cards.ContainsKey(__instance) && __instance.TargetType is TargetType.AnyAlly or TargetType.AllAllies)
            __result=session.State?.Players.Any(p=>p!=__instance.Owner && p.Creature.IsAlive)==true;
    }
}
