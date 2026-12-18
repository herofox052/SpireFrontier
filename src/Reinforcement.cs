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

internal sealed partial class EngineSession : ICardSelector
{
    internal readonly Dictionary<Player,(int Seq,string Motion)> HeroMotions = new();
    private JsonElement? _pending;
    internal Player? Support { get; private set; }
    private readonly Dictionary<PotionModel,int> _allyBottles = new(ReferenceEqualityComparer.Instance);
    private readonly List<(CardPile pile, Action changed)> _piles = new();
    private int _allyMax, _allyHunt, _ack;
    // A snapshot can cover multiple hits and can be sent more than once.
    // Keep a rolling tail of individual native results, keyed within this fight.
    private readonly record struct Impact(int seq,uint target,int damage,bool blocked);
    private readonly Queue<Impact> _impacts=new();
    private int _impactSerial;
    internal void RecordImpact(DamageResult result)
    {
        if(IsReplica || Support==null || _offline || _leaving || result.Receiver.CombatId is not uint id)return;
        int amount=result.UnblockedDamage+result.OverkillDamage;
        _impacts.Enqueue(new Impact(++_impactSerial,id,amount,result.WasFullyBlocked));
        if(_impacts.Count>48)_impacts.Dequeue();
    }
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
    private static string Powers(Creature c) =>
        string.Join("  ",c.Powers.Select(p=>p.Title.GetFormattedText()+p.DisplayAmount));
    private static object[] Effects(Creature c) => c.Powers.Select(p=>(object)new {
        id=p.Id.Entry,amount=p.Amount,source=p.Applier?.CombatId
    }).ToArray();

    // A card is addressed by combat ID, never by its name or hand position.
    private object SnapshotCard(CardModel c) => new {
        id=NetCombatCardDb.Instance.GetCardId(c),model=c.GetType().Name,key=CardName(c),
        tier=Cards.TryGetValue(c,out var spec)?spec.Tier:0,level=c.CurrentUpgradeLevel,
        cost=c.EnergyCost.GetWithModifiers(CostModifiers.All), keywords=c.Keywords.Select(k=>(int)k),
        vars=c.DynamicVars.ToDictionary(v=>v.Key,v=>v.Value.BaseValue)
    };
    private object Piles(PlayerCombatState pc) => pc.AllPiles.Select(p=>new {
        name=p.Type.ToString(),cards=p.Cards.Select(SnapshotCard)
    });
    private static string Intent(Creature c, CombatState combat)
    {
        if (c.Monster==null || c.Monster.IsPerformingMove) return "";
        var targets=combat.Players.Select(p=>p.Creature).Where(p=>p.IsAlive).ToArray();
        string label = (c.Monster as ForestMonster)?.Announced?.Element switch
        {
            "wind" => "风攻 ", "poison" => "毒攻 ", _ => "攻击 "
        };
        return string.Join(" · ",c.Monster!.NextMove.Intents.Select(i=>i is AttackIntent a ?
            label+a.GetTotalDamage(targets,c) : i.IntentType.ToString() switch {
                "Debuff" or "StrongDebuff" => "减益", "Buff"=>"强化", "Defend"=>"格挡",
                "Summon"=>"召唤","Sleep"=>"睡眠","Stun"=>"眩晕","Escape"=>"逃跑","Heal"=>"治疗",
                "Status"=>"状态牌","DeathBlow"=>"致命","Hidden"=>"？",_=>"特殊"
            }));
    }

    internal string Exchange(string join, string order)
    {
        if (_leaving) return "";
        var cm = CombatManager.Instance;
        try
        {
            if (join == "leave")
            {
                _pending = null;
                _offline = true;
                FinishSelection(_options.Take(_min));
            }
            else if (join.Length > 0 && Support == null && !_offline && _pending == null)
            {
                var data = JsonSerializer.Deserialize<JsonElement>(join);
                if (data.GetProperty("key").GetString() == _key) _pending = data;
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
                        if (op == "end") queue.RequestEnqueue(new EndPlayerTurnAction(Support,pc.TurnNumber));
                        if (op == "play" && NetCombatCardDb.Instance.TryGetCard((uint)id,out var card) && card!=null &&
                            card.Owner==Support && pc.Hand.Cards.Contains(card))
                        {
                            var victim = card.TargetType == TargetType.AnyEnemy ? target : null;
                            if (card.CanPlayTargeting(victim)) queue.RequestEnqueue(new PlayCardAction(card,victim));
                        }
                        if (op == "potion" && _allyBottles.FirstOrDefault(p=>p.Value==id).Key is {} bottle &&
                            Support.Potions.Contains(bottle))
                        {
                            bool attack = bottle.TargetType == TargetType.AnyEnemy;
                            if (!attack || target!=null) queue.RequestEnqueue(new UsePotionAction(bottle,attack?target:null,true));
                        }
                    }
                }
            }
            var frame = JsonSerializer.Serialize(new {
                key=_key, ack=_ack, turn=pc.TurnNumber, round=combat.RoundNumber, energy=pc.Energy, active,
                scene=_encounterName, impacts=_impacts, phase=queue.CombatState.ToString(), piles=Piles(pc),
                rng=State!.Rng.ToSerializable().Rngs.ToDictionary(r=>r.Key.ToString(),r=>r.Value.counter),
                ownRng=Support.PlayerRng.ToSerializable().Rngs.ToDictionary(r=>r.Key.ToString(),r=>r.Value.counter),
                done=cm.IsPlayerReadyToEndTurn(Support), enemy=combat.CurrentSide==CombatSide.Enemy,
                draw=pc.DrawPile.Cards.Count, discard=pc.DiscardPile.Cards.Count,
                choice=_choiceId, pick=_options.Select((c,i)=>new {id=i,key=CardName(c),fee=c.EnergyCost.GetWithModifiers(CostModifiers.All),
                    title=c.Title,chosen=_chosen.Contains(i)}), min=_min,max=_limit,count=_chosen.Count,
                team=combat.Players.OrderBy(p=>p==Escort).Select(p=>new {escort=p==Escort,id=p.Creature.CombatId,effects=Effects(p.Creature),energy=p.PlayerCombatState?.Energy??0,hp=p.Creature.CurrentHp,max=p.Creature.MaxHp,block=p.Creature.Block,
                    seq=HeroMotions.GetValueOrDefault(p).Seq, motion=HeroMotions.GetValueOrDefault(p).Motion ?? "",
                    powers=Powers(p.Creature),done=cm.IsPlayerReadyToEndTurn(p)}),
                foes=combat.Enemies.Where(c=>c.IsAlive).Select(c=>new {id=c.CombatId, name=(c.Monster as ForestMonster)?.Key ?? c.Monster!.Id.Entry.ToLowerInvariant(),
                    model=c.Monster!.Id.Entry,slot=c.SlotName,move=c.Monster.NextMove?.Id,effects=Effects(c),
                    element=(c.Monster as ForestMonster)?.Announced?.Element ?? "",
                    seq=(c.Monster as ForestMonster)?.MotionSerial ?? 0, motion=(c.Monster as ForestMonster)?.Motion ?? "",
                    motionElement=(c.Monster as ForestMonster)?.MotionElement ?? "",
                    title=c.Name,intent=Intent(c,combat),powers=Powers(c),hp=c.CurrentHp,max=c.MaxHp,block=c.Block,valid=c.IsHittable}),
                hand=pc.Hand.Cards.Select(c=>new {id=NetCombatCardDb.Instance.GetCardId(c), key=CardName(c),title=c.Title,
                    fee=c.EnergyCost.GetWithModifiers(CostModifiers.All), playable=active && c.CanPlay(), aim=c.TargetType==TargetType.AnyEnemy}),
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

    private string CardName(CardModel c)
    {
        var id = Cards.TryGetValue(c,out var spec) ? $"{spec.Id}:{spec.Tier}" : c.GetType().Name+":0";
        if (c.Keywords.Contains(ExpeditionKeywords.Hearthward)) id+="!hearth";
        return id + (c.IsUpgraded ? "+" : "");
    }

    // Called before the turn captures playersStartingTurn, never during an action.
    internal void Admit(CombatManager manager)
    {
        if (_leaving || _pending is not {} request || Support != null || State == null ||
            manager.DebugOnlyGetState() is not {} combat || !ReferenceEquals(combat.RunState,State) ||
            combat.CurrentSide!=CombatSide.Player || combat.RoundNumber < 2 || !manager.IsInProgress ||
            manager.PlayersTakingExtraTurn.Count!=0) return;
        _pending = null;
        try
        {
            var run = RunManager.Instance;
            var p = Player.CreateForNewRun<Ironclad>(UnlockState.all,2UL);
            p.Gold=0;
            p.Deck.Clear(silent:true);
            foreach (var relic in p.Relics.ToArray()) p.RemoveRelicInternal(relic,silent:true);
            foreach (var potion in p.Potions.ToArray()) p.DiscardPotionInternal(potion,silent:true);
            Loadout.Fill(p,request,Cards,_allyBottles);
            _allyMax=request.GetProperty("max").GetInt32();
            p.Creature.SetMaxHpInternal(_allyMax);
            p.Creature.SetCurrentHpInternal(request.GetProperty("hp").GetInt32());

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
            State.AddPlayerDebug(p,-1);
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
            _selector=run.CardSelectorStack.PushSelector(p,this);
            Support=p;
            _starting=true;
            _ = StartAlly(manager,p);
            GD.Print($"[SpireFrontier] Reinforcement round={combat.RoundNumber} players={combat.Players.Count}");
        }
        catch (Exception e)
        {
            GD.PrintErr($"[SpireFrontier] Admission failed: {e}");
            QueueReturn(new JsonObject { ["error"]="增援加载失败，本场已回退至开战前。" });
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

    private JsonObject AllyResult(bool victory)
    {
        var p = Support!;
        bool win = victory && p.Creature.IsAlive;
        var used=new JsonArray();
        foreach (var (bottle,index) in _allyBottles)
            if (!p.Potions.Contains(bottle)) used.Add(index);
        return new JsonObject { ["key"]=_key, ["win"]=win, ["hp"]=win ? p.Creature.CurrentHp : 0,
            ["growth"]=Math.Max(0,p.Creature.MaxHp-_allyMax), ["used"]=used, ["hunt"]=_allyHunt };
    }

    private void RemoveSupportHooks()
    {
        _selector?.Dispose();
        _selector=null;
        FinishSelection([]);
        foreach (var (pile,changed) in _piles) pile.ContentsChanged-=changed;
        _piles.Clear();
    }
}

[HarmonyPatch(typeof(CombatManager),"StartTurn")]
internal static class AdmitAtTurn
{
    private static void Prefix(CombatManager __instance) => EngineSession.Current?.Admit(__instance);
}

[HarmonyPatch]
internal static class WaitForBoth
{
    private static MethodBase TargetMethod() => AccessTools.GetDeclaredMethods(typeof(CombatManager))
        .Single(m=>m.Name=="AllPlayersReadyToEndTurn" && m.GetParameters().Length==1);
    private static void Postfix(CombatManager __instance, ref bool __result)
    {
        if (EngineSession.Current is {} s && (s.Support != null || s.Escort != null) && __instance.DebugOnlyGetState() is {} c &&
            ReferenceEquals(c.RunState,s.State))
            __result=c.CurrentSide==CombatSide.Player && c.Players.All(__instance.IsPlayerReadyToEndTurn);
    }
}

// A transient single-player room has no network cursor for the second seat.
// The actual action still executes through the normal executor.
[HarmonyPatch(typeof(MegaCrit.Sts2.Core.Nodes.Combat.NCardPlayQueue),"OnActionEnqueued")]
internal static class RemoteCardCursor
{
    private static bool Prefix(GameAction action) => EngineSession.Current is not {} s ||
        action is not PlayCardAction play || (play.Player != s.Support && play.Player != s.Escort);
}
