using Godot;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Combat.History.Entries;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Unlocks;

namespace SpireFrontier;

internal sealed partial class EngineSession
{
    internal Player? Escort { get; private set; }
    private sealed class StoryActor(Action<Player> play)
    {
        internal int LastTurn=-1;
        internal readonly Action<Player> Play=play;
    }
    private readonly Dictionary<Player,StoryActor> _companions=[];
    private readonly List<Player> _arriving=[];
    internal int CompanionCount=>_companions.Count;
    internal bool IsCompanion(Player p)=>_companions.ContainsKey(p);
    private readonly Dictionary<Player,string> _stories=[];
    internal string StoryName(Player p)=>_stories.GetValueOrDefault(p,"");
    internal void RegisterEscort()=>RegisterCompanion("铁甲战士");
    internal void RegisterCompanion(string name)
    {
        var plan=StoryPlan.For(name);
        RegisterStoryActor(number=>
        {
            var p=CreateEscort(number,name,plan);
            _stories.Add(p,name);
            return p;
        },p=>PlayCompanion(p,plan));
    }

    private static Player Traveler(ulong id,string name)
        =>Player.CreateForNewRun(StoryHero(name),UnlockState.all,id);

    private static CharacterModel StoryHero(string name)=>name switch
        {
            "静默猎手"=>ModelDb.Character<Silent>(),
            "储君"=>ModelDb.Character<Regent>(),
            "故障机器人"=>ModelDb.Character<Defect>(),
            "愚者"=>ModelDb.Character<Fool>(),
            "亡灵契约师"=>ModelDb.Character<Necrobinder>(),
            "观者"=>ModelDb.AllCharacters.FirstOrDefault(c=>c.GetType().Assembly.GetName().Name=="Watcher") ?? ModelDb.Character<Ironclad>(),
            _=>ModelDb.Character<Ironclad>()
        };


    // Seats are independent of Steam peers. Reserve places for the other
    // humans in the expedition even if they have not reached this node yet.
    internal bool RegisterStoryActor(Func<ulong,Player> create,Action<Player> play)
    {
        if(IsReplica || _leaving || _companions.Count+Math.Max(_seats.Count,PartySize-1)>=MaxReinforcements)return false;
        var actor=create((ulong)(10+_companions.Count));
        _companions.Add(actor,new StoryActor(play));
        Escort??=actor;
        if(State!=null)_arriving.Add(actor);
        return true;
    }

    private void AdmitStoryActors(CombatManager cm)
    {
        if(_leaving || IsReplica || _arriving.Count==0 || !cm.IsInProgress || cm.PlayersTakingExtraTurn.Count!=0 ||
            cm.DebugOnlyGetState() is not {} combat || combat.CurrentSide!=CombatSide.Player ||
            combat.RoundNumber<2 || !ReferenceEquals(combat.RunState,State))return;
        foreach(var actor in _arriving.ToArray())
        {
            if(State!.Players.Count>MaxReinforcements)break;
            _arriving.Remove(actor);
            AttachActor(actor,cm,combat);
            _=cm.AfterCreatureAdded(actor.Creature);
        }
    }

    // One area attack and the remaining energy in guards. Opening percentages
    // describe three turns of cards, never a direct edit of enemy health.
    private readonly record struct StoryPlan(CardModel Attack,int Hits,int Guards,int Guard,int First,int Second,int Third)
    {
        internal static StoryPlan For(string name)=>name switch
        {
            "铁甲战士"=>new(ModelDb.Card<Breakthrough>(),1,2,16,19,17,16),
            "捏奥" or "涅奥"=>new(ModelDb.Card<SfEchoChorus>(),2,1,15,16,18,21),
            "达弗" or "巡林人·萨因"=>new(ModelDb.Card<SfTempest>(),2,1,13,21,17,14),
            "静默猎手" or "药师·芦苇"=>new(ModelDb.Card<SfCloud>(),1,1,14,15,15,16),
            "瓦库" or "亡灵契约师"=>new(ModelDb.Card<SfBlackWake>(),1,1,15,14,18,22),
            "诺奴佩普" or "佩尔"=>new(ModelDb.Card<SfUndertow>(),1,2,18,16,17,18),
            "铁匠·烬锤" or "特兹卡塔拉"=>new(ModelDb.Card<SfDustCharge>(),1,2,18,15,17,18),
            "欧洛巴斯" or "观者"=>new(ModelDb.Card<SfEchoChorus>(),2,1,14,20,16,17),
            "储君" or "故障机器人"=>new(ModelDb.Card<SfTempest>(),2,1,14,13,18,23),
            "坦克斯" or "愚者"=>new(ModelDb.Card<CrushingSweep>(),1,2,16,22,14,18),
            _=>new(ModelDb.Card<CrushingSweep>(),1,2,16,17,17,17)
        };
    }

    private static Player CreateEscort(ulong number,string name,StoryPlan plan)
    {
        var p=Traveler(number,name);
        p.Deck.Clear(silent:true);
        foreach (var r in p.Relics.ToArray()) p.RemoveRelicInternal(r,silent:true);
        CardModel guard=name=="铁甲战士"?ModelDb.Card<DefendIronclad>():ModelDb.Card<WanderDefend>();
        foreach (var c in Enumerable.Repeat(guard,plan.Guards).Append(plan.Attack))
        {
            var copy = c.ToMutable();
            copy.FloorAddedToDeck = 1;
            p.Deck.AddInternal(copy,silent:true);
        }
        return p;
    }

    private void DriveEscort()
    {
        var cm = CombatManager.Instance;
        if (_leaving || IsReplica || _companions.Count==0 || !cm.IsInProgress || cm.IsPaused ||
            cm.DebugOnlyGetState() is not {} combat || combat.CurrentSide != CombatSide.Player ||
            !ReferenceEquals(combat.RunState,State)) return;
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        if(queue.CombatState.ToString()!="PlayPhase")return;
        foreach(var (p,actor) in _companions)
        {
            if(p.PlayerCombatState is not {} pc || !p.Creature.IsAlive || actor.LastTurn==pc.TurnNumber ||
                cm.IsPlayerReadyToEndTurn(p) || _arriving.Contains(p))continue;
            actor.LastTurn=pc.TurnNumber;
            try { actor.Play(p); }
            catch(Exception ex) { GD.PrintErr($"[SpireFrontier] Escort action: {ex}"); }
            finally { queue.RequestEnqueue(new EndPlayerTurnAction(p,pc.TurnNumber)); }
        }
    }
    private int _storyHealth, _storyStart;
    private void PlayCompanion(Player p,StoryPlan plan)
    {
        var cm=CombatManager.Instance;
        var combat=cm.DebugOnlyGetState()!;
        var foes=combat.HittableEnemies;
        if(foes.Count==0)return;
        if(_storyHealth==0)
        {
            // Snapshot after map and multiplayer scaling. Summons, revivals and
            // later joins never reset the party's opening damage allowance.
            _storyStart=combat.RoundNumber;
            _storyHealth=combat.Enemies.Where(e=>e.IsAlive).Sum(e=>_storyStart==1?e.MaxHp:e.CurrentHp);
        }
        int round=combat.RoundNumber-_storyStart;
        int allies=Math.Max(1,combat.Players.Count(a=>IsCompanion(a) && a.Creature.IsAlive));
        int rate=round switch {0=>plan.First,1=>plan.Second,2=>plan.Third,_=>6};
        // Count real health lost to the entire NPC team, excluding block,
        // overkill, the Ironclad's self-damage and all human attacks.
        if(round>0)
        {
            int dealt=cm.History.Entries.OfType<DamageReceivedEntry>()
                .Where(e=>e.Receiver.IsEnemy && e.Dealer?.Player is {} a && IsCompanion(a))
                .Sum(e=>e.Result.UnblockedDamage);
            int expected=round switch {1=>plan.First,2=>plan.First+plan.Second,_=>plan.First+plan.Second+plan.Third};
            rate+=Math.Clamp(expected-100*dealt/_storyHealth,0,6);
        }
        int damage=Math.Max(1,(int)Math.Round(_storyHealth*rate/(100m*foes.Count*plan.Hits*allies),MidpointRounding.AwayFromZero));
        int block=(int)Math.Ceiling(plan.Guard*Scale/plan.Guards);
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        var pc=p.PlayerCombatState!;
        foreach(var card in pc.Hand.Cards.OrderBy(c=>c.Id==plan.Attack.Id ? (pc.Energy<3?-1:1) : 0).ToArray())
        {
            if(card.Id==plan.Attack.Id)card.DynamicVars.Damage.BaseValue=damage;
            else if(card is DefendIronclad or WanderDefend)card.DynamicVars.Block.BaseValue=block;
            else continue;
            if(card.CanPlayTargeting(null))queue.RequestEnqueue(new PlayCardAction(card,null));
        }
    }
}
