using System.Collections;
using System.Reflection;
using System.Text.Json;
using System.Text.Json.Nodes;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.CardRewardAlternatives;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.TestSupport;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Unlocks;

namespace SpireFrontier;

internal sealed partial class EngineSession
{
    internal readonly Dictionary<Player,(int Seq,string Motion)> HeroMotions = new();
    private readonly List<(CardPile pile, Action changed)> _piles = new();
    private readonly record struct Impact(int seq,uint target,int damage,bool blocked);
    private readonly Queue<Impact> _impacts=new();
    private int _impactSerial;
    internal void RecordImpact(DamageResult result)
    {
        if(IsReplica || Support==null || _leaving || result.Receiver.CombatId is not uint id)return;
        int amount=result.UnblockedDamage+result.OverkillDamage;
        _impacts.Enqueue(new Impact(++_impactSerial,id,amount,result.WasFullyBlocked));
        if(_impacts.Count>48)_impacts.Dequeue();
    }
    private static string Powers(Creature c) =>
        string.Join("  ",c.Powers.Select(p=>p.Title.GetFormattedText()+p.DisplayAmount));
    private static object[] Effects(Creature c) => c.Powers.Select(p=>(object)new {
        id=p.Id.Entry,amount=p.Amount,source=p.Applier?.CombatId,
        detail=p switch {
            MegaCrit.Sts2.Core.Models.Powers.ColossusPower=>p.DynamicVars["DamageDecrease"].BaseValue,
            MegaCrit.Sts2.Core.Models.Powers.CrimsonMantlePower=>p.DynamicVars["SelfDamage"].BaseValue,
            _=>(decimal?)null
        }
    }).ToArray();

    // A card is addressed by combat ID, never by its name or hand position.
    // Generated cards can have no expedition spec. Their actual rarity must
    // survive the trip to the reinforcement room, including single-tier cards.
    private static int NativeTier(CardModel c)=>c.Rarity switch {
        CardRarity.Ancient=>3, CardRarity.Rare=>2, CardRarity.Uncommon=>1, _=>0
    };
    private object SnapshotCard(CardModel c) => new {
        id=NetCombatCardDb.Instance.GetCardId(c),model=c.GetType().Name,key=CardName(c),
        seal=c.Enchantment is CampSeal mark ? new { code=mark.Code,spent=mark.Spent } : null,
        tier=Cards.TryGetValue(c,out var spec)?spec.Tier:NativeTier(c),level=c.CurrentUpgradeLevel,
        extra=spec!=null && TierEffects.UsesExtra(spec.Id)?new[]{spec.Base,spec.Up}:null,
        starCost=c.BaseStarCost,cost=c.EnergyCost.GetWithModifiers(CostModifiers.All), keywords=c.Keywords.Select(k=>(int)k),
        vars=c.DynamicVars.ToDictionary(v=>v.Key,v=>v.Value.BaseValue)
    };
    private object Piles(PlayerCombatState pc) => pc.AllPiles.Select(p=>new {
        name=p.Type.ToString(),cards=p.Cards.Select(SnapshotCard)
    });
    private static string Intent(Creature c, CombatState combat)
    {
        if (c.Monster==null || c.Monster.IsPerformingMove) return "";
        var targets=combat.Players.Select(p=>p.Creature).Where(p=>p.IsAlive).ToArray();
        string label = ForestDamage.IntentElement(c) switch
        {
            "ice"=>"冰攻 ", "volt"=>"雷攻 ", "volt+ice" or "ice+volt"=>"冰·雷 ", "poison+fire" or "fire+poison"=>"火·毒 ",
            "doom+wind"=>"灾厄·风 ", "earth"=>"土攻 ", "fire"=>"火攻 ", "fire+earth"=>"火·土 ", "earth+dark"=>"土·暗 ",
            "poison+water"=>"毒·水 ", "poison+wind"=>"毒·风 ", "poison+earth"=>"毒·土 ",
            "water+wind"=>"水·风 ", "water+earth"=>"水·土 ", "light+dust"=>"光·星尘 ", "light"=>"光攻 ", "dust"=>"星尘 ", "doom"=>"灾厄 ", "dark+doom"=>"暗·厄 ", "wind+doom"=>"风·厄 ", "wind+doom+dark"=>"风·厄·暗 ",
            "water" => "水攻 ", "dark" => "暗攻 ", "wind" => "风攻 ", "poison" => "毒攻 ", _ => "攻击 "
        };
        return string.Join(" · ",c.Monster!.NextMove.Intents.Select(i=>i is Disruption.IDetail tip ? tip.Label : i is AttackIntent a ?
            label+a.GetTotalDamage(targets,c) : i.IntentType.ToString() switch {
                "Debuff" or "StrongDebuff" => "减益", "Buff"=>"强化", "Defend"=>"格挡",
                "Summon"=>"召唤","Sleep"=>"睡眠","Stun"=>"眩晕","Escape"=>"逃跑","Heal"=>"治疗",
                "Status" or "StatusCard"=>"状态牌","DeathBlow"=>"致命","Hidden"=>"？",_=>"特殊"
            }));
    }

    private string CardName(CardModel c)
    {
        var id = Cards.TryGetValue(c,out var spec) ? $"{spec.Id}:{spec.Tier}" : c.GetType().Name+":"+NativeTier(c);
        if (c.Keywords.Contains(ExpeditionKeywords.Hearthward)) id+="!hearth";
        if (c.Enchantment is CampSeal mark) id+="!seal_"+mark.Code;
        return id + (c.IsUpgraded ? "+" : "");
    }


    private readonly Dictionary<Player,int> _roster=[];
    internal const int MaxReinforcements=6;
    private readonly Dictionary<int,Seat> _seats=[];
    internal Player? Support=>_seats.Values.Select(s=>s.Support).FirstOrDefault(p=>p!=null);
    internal string Exchange(int slot,string join,string order)
    {
        if(IsReplica || _leaving || slot is <0 or >3)return "";
        if(!_seats.TryGetValue(slot,out var seat))
        {
            if(join is "" or "leave" || _seats.Count>=3)return "";
            _seats[slot]=seat=new Seat(this,slot);
        }
        return seat.Exchange(join,order);
    }
    internal void Admit(CombatManager manager)
    {
        // A batch shares its admission boundary: even the last queued player
        // should see the first player's arrival effects from this turn.
        int firstFx=_visualSeq,firstHit=_impactSerial;
#if FRONTIER_TEST
        GD.Print($"SF_TEST ADMISSION seats={_seats.Count} round={manager.DebugOnlyGetState()?.RoundNumber} extra={manager.PlayersTakingExtraTurn.Count} active={manager.IsInProgress}");
#endif
        foreach(var seat in _seats.Values.ToArray())
            if(State?.Players.Count<=MaxReinforcements)seat.Admit(manager,firstFx,firstHit);
        RecordSightings(manager);
        AdmitStoryActors(manager);
    }
    private void RemoveSupportHooks()
    {
        foreach(var seat in _seats.Values.Reverse())seat.Detach();
        foreach(var (pile,changed) in _piles)pile.ContentsChanged-=changed;
        _piles.Clear();
    }

    private static void Arrange(NCombatRoom room)
    {
        var units=room.CreatureNodes.Where(n=>n.Entity.IsPlayer).ToList();
        NCombatRoom.PositionPlayersAndPets(units,1f,false);
        if(units.Count<=3)return;
        // Native four-player spacing overlaps the second row of status bars
        // with the extra story actors. Leave the enemy half free for targets.
        var party=Current!;
        var ordered=units.OrderBy(n=>n.Entity.Player==party.Player?-1:party._roster.GetValueOrDefault(n.Entity.Player!,10)).ToList();
        float size=units.Count>6?.62f:units.Count>4?.69f:.76f;
        int columns=(units.Count+1)/2;
        for(int i=0;i<ordered.Count;i++)
        {
            var n=ordered[i];
            int row=i/columns, col=i%columns;
            // NCombatRoom uses a centre-origin playfield, not viewport coordinates.
            n.Position=new Vector2(-167-col*(columns==4?207:columns==3?258:320)-row*85,182-row*270);
            n.Scale=Vector2.One*size;
            n.Visuals.Modulate=row==0?Colors.White:new Color(.90f,.93f,.98f);
            if(party._roster.TryGetValue(n.Entity.Player!,out int number) && !n.HasNode("ExpeditionSeat"))
            {
                var label=new Label {Name="ExpeditionSeat", Text=party.DisplayName(n.Entity.Player!),ClipText=true,TextOverrunBehavior=TextServer.OverrunBehavior.TrimEllipsis, MouseFilter=Control.MouseFilterEnum.Ignore,
                    Position=new Vector2(-118,61),Size=new Vector2(236,36),HorizontalAlignment=HorizontalAlignment.Center};
                label.AddThemeFontSizeOverride("font_size",22);
                label.AddThemeConstantOverride("outline_size",6);
                label.AddThemeColorOverride("font_color",n.Entity.Player==party.Player?new Color("ffd578"):new Color("9eeaff"));
                n.AddChild(label);
            }
        }
    }

    private void AttachActor(Player p,CombatManager manager,CombatState combat)
    {
        var run=RunManager.Instance;
            // Append one queue and observe only the new piles. Re-initializing either
            // registry would invalidate the first player's actions and combat card IDs.
            var queues = AccessTools.Field(typeof(ActionQueueSet),"_actionQueues");
            var newQueues = new ActionQueueSet([p]);
            newQueues.SetUpForCombat();
            newQueues.CombatStarted();
            newQueues.PauseAllPlayerQueues();
            var onChanged = AccessTools.Method(typeof(NetCombatCardDb),"OnPileContentsChanged")
                .CreateDelegate<Action<CardPile>>(NetCombatCardDb.Instance);
            var room = NCombatRoom.Instance!;
            ((IList)queues.GetValue(run.ActionQueueSet)!).Add(((IList)queues.GetValue(newQueues)!)[0]);
            State!.AddPlayerDebug(p,-1);
            p.ResetCombatState();
            combat.AddPlayer(p);
            p.PopulateCombatState(State.Rng.Shuffle,combat);
            foreach (var pile in p.PlayerCombatState!.AllPiles)
            {
                void Changed() => onChanged(pile);
                Changed();
                pile.ContentsChanged += Changed;
                _piles.Add((pile,Changed));
            }
            room.AddCreature(p.Creature);
            ShowPartner(room,p.Creature);
            NCombatRoom.PositionPlayersAndPets(room.CreatureNodes.Where(n=>n.Entity.IsPlayer).ToList(),1f,false);
            manager.AddCreature(p.Creature);
    }

    // One independent command stream and selector for each remote human.
    private sealed class Seat(EngineSession battle,int slot):ICardSelector
    {
        private bool _leaving=>battle._leaving;
        private string _key=>battle._key;
        private string _encounterName=>battle._encounterName;
        private RunState? State=>battle.State;
        internal bool Offline=>_offline;
        internal int Hunt {set=>_allyHunt=value;}
        private JsonElement? _pending;
        internal Player? Support { get; private set; }
        private readonly Dictionary<PotionModel,int> _allyBottles = new(ReferenceEqualityComparer.Instance);
        private int _allyMax, _allyHunt, _ack, _startFx, _startHit;
        private string _lastFrame = "";
        private bool _offline, _starting;

        private IDisposable? _selector;
        private TaskCompletionSource<IEnumerable<CardModel>>? _selection;
        private CardModel[] _options=[];
        private readonly List<int> _chosen=[];
        private int _min, _limit, _choiceId;

        Task<IEnumerable<CardModel>> ICardSelector.GetSelectedCards(IEnumerable<CardModel> options,int minSelect,int maxSelect)
        {
            var cards=options.ToArray();
            if (_offline || _leaving || cards.Length<=minSelect || _selection!=null)
                return Task.FromResult(cards.Take(minSelect));
            _choiceId++;
            _options=cards;
            _min=Math.Max(0,minSelect);
            _limit=Math.Min(cards.Length,maxSelect);
            _chosen.Clear();
            _selection=new(TaskCreationOptions.RunContinuationsAsynchronously);
            return _selection.Task;
        }
        CardRewardSelection ICardSelector.GetSelectedCardReward(IReadOnlyList<CardCreationResult> cards,
            IReadOnlyList<CardRewardAlternative> alternatives) => default;

        private void Choose(int id)
        {
            if (_selection==null) return;
            if (id>=0 && id<_options.Length)
            {
                if (!_chosen.Remove(id) && _chosen.Count<_limit) _chosen.Add(id);
                if (_chosen.Count!=_limit) return;
            }
            else if (id!=-1 || _chosen.Count<_min) return;
            FinishSelection(_chosen.Select(i=>_options[i]).ToArray());
        }

        private void FinishSelection(IEnumerable<CardModel> cards)
        {
            var promise=_selection;
            _selection=null;
            _options=[];
            _chosen.Clear();
            promise?.TrySetResult(cards);
        }
        internal string Exchange(string join, string order)
        {
            if (_leaving) return "";
            var cm = CombatManager.Instance;
            try
            {
                if (join == "leave" && !_offline)
                {
                    _pending = null;
                    _offline = true;
                    FinishSelection(_options.Take(_min));
                }
                else if (join.Length > 0 && Support == null && !_offline && _pending == null)
                {
                    var data = JsonSerializer.Deserialize<JsonElement>(join);
                    if (data.GetProperty("key").GetString() == _key) _pending = data;
#if FRONTIER_TEST
                    GD.Print($"SF_TEST PENDING slot={slot} accepted={_pending!=null}");
#endif
                }
                if (Support?.PlayerCombatState is not {} pc || _starting || !cm.IsInProgress ||
                    cm.DebugOnlyGetState() is not {} combat || !ReferenceEquals(combat.RunState,State)) return "";
                var queue = RunManager.Instance.ActionQueueSynchronizer;
                bool active = queue.CombatState.ToString()=="PlayPhase" && combat.CurrentSide == CombatSide.Player &&
                    !cm.IsPaused && Support.Creature.IsAlive && !cm.IsPlayerReadyToEndTurn(Support);
                if (_offline)
                {
                    if (active) cm.SetReadyToEndTurn(Support, false);
                    return "";
                }
                if (order.Length > 0)
                {
                    using var packet = JsonDocument.Parse(order);
                    var d = packet.RootElement;
                    int seq = d.GetProperty("seq").GetInt32();
                    if (seq == _ack + 1)
                    {
                        _ack = seq;
                        if (_selection!=null && d.GetProperty("op").GetString()=="choose" && d.GetProperty("turn").GetInt32()==pc.TurnNumber && d.GetProperty("choice").GetInt32()==_choiceId) Choose(d.GetProperty("id").GetInt32());
                        else if (active && _selection==null && d.GetProperty("turn").GetInt32() == pc.TurnNumber)
                        {
                            var op = d.GetProperty("op").GetString();
                            var id = d.GetProperty("id").GetInt32();
                            var target = combat.HittableEnemies.FirstOrDefault(c=>c.CombatId==d.GetProperty("target").GetInt32());
                            if (op == "relic") battle.QueueRelic(Support,id);
                            if (op == "end") queue.RequestEnqueue(new EndPlayerTurnAction(Support,pc.TurnNumber));
                            if (op == "play" && NetCombatCardDb.Instance.TryGetCard((uint)id,out var card) && card!=null &&
                                card.Owner==Support && pc.Hand.Cards.Contains(card))
                            {
                                var victim = card.TargetType switch {
                                    TargetType.AnyEnemy=>target,
                                    TargetType.AnyAlly or TargetType.AnyPlayer=>combat.Players.Select(p=>p.Creature).FirstOrDefault(
                                        c=>c.IsAlive && c.CombatId==d.GetProperty("target").GetInt32() && (card.TargetType==TargetType.AnyPlayer || c!=Support.Creature)),
                                    TargetType.Osty=>Support.Osty,
                                    _=>null
                                };
                                if (card.CanPlayTargeting(victim)) queue.RequestEnqueue(new PlayCardAction(card,victim));
                            }
                            if (op == "potion" && _allyBottles.FirstOrDefault(p=>p.Value==id).Key is {} bottle &&
                                Support.Potions.Contains(bottle))
                            {
                                bool attack = bottle.TargetType == TargetType.AnyEnemy;
                                if (!attack || target!=null) queue.RequestEnqueue(new UsePotionAction(bottle,attack?target:bottle.TargetType==TargetType.AnyPlayer?Support.Creature:null,true));
                            }
                        }
                    }
                }
                var frame = JsonSerializer.Serialize(new {
                    spentRelics=battle.SpentSlots(Support), relicUses=battle.RelicUses(Support),
                    key=_key, ack=_ack, turn=pc.TurnNumber, round=combat.RoundNumber, energy=pc.Energy, active,
                    scene=_encounterName, firstFx=_startFx, firstHit=_startHit, impacts=battle._impacts, fx=battle._cues, phase=queue.CombatState.ToString(), piles=battle.Piles(pc),
                    rng=State!.Rng.ToSerializable().Rngs.ToDictionary(r=>r.Key.ToString(),r=>r.Value.counter),
                    ownRng=Support.PlayerRng.ToSerializable().Rngs.ToDictionary(r=>r.Key.ToString(),r=>r.Value.counter),
                    done=cm.IsPlayerReadyToEndTurn(Support), enemy=combat.CurrentSide==CombatSide.Enemy,
                    draw=pc.DrawPile.Cards.Count, discard=pc.DiscardPile.Cards.Count,
                    choice=_choiceId, pick=_options.Select((c,i)=>new {id=i,key=battle.CardName(c),fee=c.EnergyCost.GetWithModifiers(CostModifiers.All),
                        title=c.Title,chosen=_chosen.Contains(i),sealSpent=c.Enchantment is CampSeal {Spent:true}}), min=_min,max=_limit,count=_chosen.Count,
                    team=combat.Players.OrderBy(p=>p==battle.Player?0:p==Support?1:battle.IsCompanion(p)?3:2).Select(p=>new {seat=battle._roster.GetValueOrDefault(p,-1),escort=battle.IsCompanion(p),story=battle.StoryName(p),id=p.Creature.CombatId,effects=Effects(p.Creature),energy=p.PlayerCombatState?.Energy??0,stars=p.PlayerCombatState?.Stars??0,hp=p.Creature.CurrentHp,max=p.Creature.MaxHp,block=p.Creature.Block,
                        seq=battle.HeroMotions.GetValueOrDefault(p).Seq, motion=battle.HeroMotions.GetValueOrDefault(p).Motion ?? "",
                        powers=Powers(p.Creature),done=cm.IsPlayerReadyToEndTurn(p)}),
                    foes=combat.Enemies.Where(c=>c.IsAlive).Select(c=>new {id=c.CombatId, name=(c.Monster as ForestMonster)?.Key ?? c.Monster!.Id.Entry.ToLowerInvariant(),
                        hatched=c.Monster is MegaCrit.Sts2.Core.Models.Monsters.ToughEgg {IsHatched:true},
                        model=c.Monster!.Id.Entry,slot=c.SlotName,move=c.Monster.NextMove?.Id,effects=Effects(c),
                        element=ForestDamage.IntentElement(c),finale=(c.Monster as FinaleBoss)?.Snapshot(),forecast=(c.Monster as FoundryMonster)?.Forecast(),
                        seq=(c.Monster as ForestMonster)?.MotionSerial ?? 0, motion=(c.Monster as ForestMonster)?.Motion ?? "",
                        motionElement=(c.Monster as ForestMonster)?.MotionElement ?? "",
                        title=c.Name,intent=Intent(c,combat),powers=Powers(c),hp=c.CurrentHp,max=c.MaxHp,block=c.Block,valid=c.IsHittable}),
                    hand=pc.Hand.Cards.Select(c=>new {id=NetCombatCardDb.Instance.GetCardId(c), key=battle.CardName(c),title=c.Title,
                        fee=c.EnergyCost.GetWithModifiers(CostModifiers.All), playable=active && c.CanPlay(), aim=c.TargetType==TargetType.AnyEnemy,
                        sealSpent=c.Enchantment is CampSeal {Spent:true}}),
                    potions=_allyBottles.Where(p=>Support.Potions.Contains(p.Key)).Select(p=>new {id=p.Value,aim=p.Key.TargetType==TargetType.AnyEnemy})
                });
                if (frame==_lastFrame) return "";
                return _lastFrame=frame;
            }
            catch (Exception e)
            {
                GD.PrintErr($"[SpireFrontier] Support exchange: {e}");
                return "";
            }
        }

        // Called before the turn captures playersStartingTurn, never during an action.
        internal void Admit(CombatManager manager,int firstFx,int firstHit)
        {
            if (_leaving || _pending is not {} request || Support != null || State == null ||
                manager.DebugOnlyGetState() is not {} combat || !ReferenceEquals(combat.RunState,State) ||
                combat.CurrentSide!=CombatSide.Player || combat.RoundNumber < 2 || !manager.IsInProgress ||
                manager.PlayersTakingExtraTurn.Count!=0) return;
            _pending = null;
            try
            {
                var run = RunManager.Instance;
                var p = Player.CreateForNewRun<Ironclad>(UnlockState.all,slot==0 ? 5UL : (ulong)(slot+1));
                p.Gold=0;
                p.Deck.Clear(silent:true);
                foreach (var relic in p.Relics.ToArray()) p.RemoveRelicInternal(relic,silent:true);
                foreach (var potion in p.Potions.ToArray()) p.DiscardPotionInternal(potion,silent:true);
                battle.RegisterGear(p,request);
                Loadout.Fill(p,request,battle.Cards,_allyBottles);
                _allyMax=request.GetProperty("max").GetInt32();
                p.Creature.SetMaxHpInternal(_allyMax);
                p.Creature.SetCurrentHpInternal(request.GetProperty("hp").GetInt32());

                _startFx=firstFx;
                _startHit=firstHit;
                battle._roster[p]=slot;
                battle.AttachActor(p,manager,combat);
                _selector=run.CardSelectorStack.PushSelector(p,this);
                Support=p;
                if(request.TryGetProperty("companions",out var stories))
                    foreach(var n in stories.EnumerateArray().Select(x=>x.GetString()).OfType<string>())
                        if(!battle._stories.ContainsValue(n))battle.RegisterCompanion(n);
                _starting=true;
                _ = StartAlly(manager,p);
                GD.Print($"[SpireFrontier] Reinforcement round={combat.RoundNumber} players={combat.Players.Count}");
            }
            catch (Exception e)
            {
                GD.PrintErr($"[SpireFrontier] Admission failed: {e}");
                battle.QueueReturn(new JsonObject { ["error"]="增援加载失败，本场已回退至开战前。" });
            }
        }

        private async Task StartAlly(CombatManager manager, Player p)
        {
            try
            {
                await manager.AfterCreatureAdded(p.Creature);
                foreach (var r in p.Relics) await r.BeforeCombatStart();
            }
            catch (Exception ex) { GD.PrintErr($"[SpireFrontier] Ally setup: {ex}"); }
            finally { _starting=false; }
        }

        internal readonly HashSet<string> Seen=new();
        internal JsonObject AllyResult(bool victory)
        {
            var p = Support!;
            bool win = victory && p.Creature.IsAlive;
            var used=new JsonArray();
            foreach (var (bottle,index) in _allyBottles)
                if (!p.Potions.Contains(bottle)) used.Add(index);
            return new JsonObject { ["key"]=_key, ["win"]=win, ["hp"]=win ? p.Creature.CurrentHp : 0,
                ["statuses"]=battle.StatusReport(p,win),
                ["tail"]=Loadout.TailUsed(p), ["relicUses"]=JsonSerializer.SerializeToNode(battle.RelicUses(p)),
                ["growth"]=Math.Max(0,p.Creature.MaxHp-_allyMax), ["used"]=used, ["participants"]=JsonSerializer.SerializeToNode(battle._seen), ["observed"]=JsonSerializer.SerializeToNode(battle.Mirage?Seen.Append("mirage_blade"):Seen), ["hunt"]=_allyHunt };
        }

        internal void Detach()
        {
            _selector?.Dispose();
            _selector=null;
            FinishSelection([]);
        }
    }
}

[HarmonyPatch(typeof(CombatManager),"StartTurn")]
internal static class AdmitAtTurn
{
    private static void Prefix(CombatManager __instance) => EngineSession.Current?.Admit(__instance);
}

[HarmonyPatch]
internal static class WaitForParty
{
    private static MethodBase TargetMethod() => AccessTools.GetDeclaredMethods(typeof(CombatManager))
        .Single(m=>m.Name=="AllPlayersReadyToEndTurn" && m.GetParameters().Length==1);
    private static void Postfix(CombatManager __instance, ref bool __result)
    {
        if (EngineSession.Current is {} s && (s.Support != null || s.Escort != null) && __instance.DebugOnlyGetState() is {} c &&
            ReferenceEquals(c.RunState,s.State))
            __result=c.CurrentSide==CombatSide.Player && c.Players.All(p=>p.Creature.IsDead || __instance.IsPlayerReadyToEndTurn(p));
    }
}

// A transient single-player room has no network cursor for remote seats.
// The actual action still executes through the normal executor.
[HarmonyPatch(typeof(MegaCrit.Sts2.Core.Nodes.Combat.NCardPlayQueue),"OnActionEnqueued")]
internal static class RemoteCardCursor
{
    private static bool Prefix(GameAction action) => EngineSession.Current is not {} s ||
        action is not PlayCardAction play || (play.Player == s.Player);
}
