using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

public abstract class BurrowPower(string icon,string title,string description) : EssencePower("",title,description)
{
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/burrow/"+icon+".tres";
}
public sealed class SfHeat() : BurrowPower("heat","燃烧增幅","每层使造成的火属性伤害提高10%。");
public sealed class SfBedrock() : BurrowPower("bedrock","凝岩","每层使造成的土属性伤害提高10%。");
public sealed class SfBurden() : BurrowPower("weight","岩石包袱","每层使获得的格挡增加10%，造成的伤害减少10%。自身回合结束时清空。")
{
    public override async Task AfterSideTurnEnd(PlayerChoiceContext ctx, CombatSide side, IEnumerable<Creature> participants)
    {
        if(participants.Contains(Owner))await PowerCmd.Remove(this);
    }
}
public sealed class SfScorch() : BurrowPower("scorch","灼烧","自身回合结束时，每层受到2点火属性伤害，随后失去2层。")
{
    private static readonly AsyncLocal<Creature?> Burning=new();
    internal static bool IsTick(Creature? target,Creature? source,CardModel? card) =>
        target!=null && Burning.Value==target && source==null && card==null;
    public override async Task AfterSideTurnEnd(PlayerChoiceContext ctx,CombatSide side,IEnumerable<Creature> participants)
    {
        var target=Owner;
        if(!target.IsAlive || !participants.Contains(target) || Amount<=0)return;
        var previous=Burning.Value;
        Burning.Value=target;
        try {await CreatureCmd.Damage(ctx,target,2*Amount,ValueProp.Unpowered,null,null,null);}
        finally {Burning.Value=previous;}
        if(target.IsAlive && target.GetPower<SfScorch>()==this)
            await PowerCmd.ModifyAmount(ctx,this,-Math.Min(Amount,2),null,null);
    }
}
public sealed class SfLag() : BurrowPower("lag","时延","下一张牌立即支付费用，推迟到下回合开始生效。原目标死亡则失效。每张消耗1层。")
{
    public override PowerType Type=>PowerType.Debuff;
}
public sealed class SfPending() : BurrowPower("slow_sand","等待结算","下回合开始时，按打出顺序结算{Amount}张已支付费用的牌。")
{
    private List<(CardModel Card, Creature? Target, ResourceInfo Cost)>? _queue;
    internal List<(CardModel Card, Creature? Target, ResourceInfo Cost)> Queue=>_queue??=[];
    public override async Task AfterPlayerTurnStart(PlayerChoiceContext ctx, Player player)
    {
        if(Owner.Player!=player || EngineSession.Current is not {IsReplica:false})return;
        var ready=Queue.ToArray();
        Queue.Clear();
        await PowerCmd.Remove(this);
        foreach(var (card,target,cost) in ready)
        {
            if(!player.Creature.IsAlive || card.CombatState!=player.Creature.CombatState)continue;
            if(target is not null && (!target.IsAlive || target.CombatState!=card.CombatState ||
                target.IsEnemy && !card.CombatState!.HittableEnemies.Contains(target)))
            {
                await CardPileCmd.Add(card,PileType.Discard);
                continue;
            }
            await card.OnPlayWrapper(ctx,target,true,cost);
        }
    }
}

[HarmonyPatch]
internal static class BurrowHooks
{
    // Payment happens in the native action before OnPlayWrapper. Hold this exact
    // copy outside the draw/discard cycle. On release the wrapper consumes no energy.
    [HarmonyPrefix,HarmonyPatch(typeof(CardModel),nameof(CardModel.OnPlayWrapper))]
    private static bool Delay(CardModel __instance,PlayerChoiceContext choiceContext, Creature? target,
        bool isAutoPlay,ResourceInfo resources,ref Task __result)
    {
        if(isAutoPlay || EngineSession.Current is not {IsReplica:false} ||
           __instance.Owner.Creature.GetPower<SfLag>() is not {} lag)return true;
        __result=Hold(__instance,choiceContext,target,resources,lag);
        return false;
    }
    private static async Task Hold(CardModel card,PlayerChoiceContext ctx,Creature? target,ResourceInfo resources,SfLag lag)
    {
        var self=card.Owner.Creature;
        await CardPileCmd.AddDuringManualCardPlay(card);
        await PowerCmd.Decrement(lag);
        await PowerCmd.Apply<SfPending>(ctx,self,1,self,null);
        self.GetPower<SfPending>()!.Queue.Add((card,target,resources));
    }

    [HarmonyPostfix,HarmonyPatch(typeof(Hook),nameof(Hook.AfterCreatureAddedToCombat))]
    private static void Seen(Creature creature)
    {
        if(EngineSession.Current is not {IsReplica:false,Region:"hive" or "dune"} s || creature.Monster is not {} m)return;
        s._seen.Add(s.Mirage ? "mirage_blade" : m is ForestMonster f ? f.Key : m.Id.Entry.ToLowerInvariant());
    }
    // The base game transforms the egg in place. Its model id never changes.
    [HarmonyPostfix,HarmonyPatch(typeof(ToughEgg),"Hatch")]
    private static void Hatched(ToughEgg __instance)
    {
        if(EngineSession.Current is {IsReplica:false,Region:"hive"} s && __instance.IsHatched)
            s._seen.Add("hatchling");
    }
    [HarmonyPrefix,HarmonyPatch(typeof(CreatureCmd),nameof(CreatureCmd.Escape))]
    private static void Leaving(Creature creature)
    {
        if(EngineSession.Current is {IsReplica:false,Region:"hive"} s && creature.Monster is ThievingHopper)
            s._seen.Add("escaped_hopper");
    }
    [HarmonyPostfix,HarmonyPatch(typeof(MonsterModel),nameof(MonsterModel.RollMove))]
    private static void Toads(MonsterModel __instance)
    {
        if(EngineSession.Current is not {Region:"hive"} || __instance is not SpinyToad toad ||
            toad.CombatState is not CombatState {Encounter:SfSpinyPackFight} || !First.Added(toad))return;
        if(toad.Creature.SlotName is not ("Seat1" or "Seat2"))return;
        var move=toad.Creature.SlotName=="Seat1"?"TONGUE_LASH_MOVE":"SPIKE_EXPLOSION_MOVE";
        toad.SetMoveImmediate((MoveState)toad.MoveStateMachine!.States[move],true);
    }
    private static class First
    {
        private static readonly ConditionalWeakTable<MonsterModel,object> Rolled=new();
        internal static bool Added(MonsterModel actor)=>Rolled.TryAdd(actor,new object());
    }
}
public sealed class SfSilken() : ExpeditionStatus("burrow/silken","缠丝","消耗。解除收网。或在本回合打出两张攻击牌自动解开。",1)
{
    public override IEnumerable<CardKeyword> CanonicalKeywords=>[CardKeyword.Exhaust,CardKeyword.Ethereal];
    protected override Task OnPlay(PlayerChoiceContext ctx,CardPlay play)
    {
        foreach(var spider in CombatState!.Enemies.Select(c=>c.Monster).OfType<SfCoffinWeaver>())
            spider.Release(Owner.Creature);
        return Task.CompletedTask;
    }
}
public sealed class SfGnaw() : ExpeditionStatus("burrow/gnaw","蛀页",Text)
{
    internal const string Text="回合结束时若仍在手中，失去1点生命。";
    public override bool HasTurnEndInHandEffect=>true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx)=>
        await CreatureCmd.Damage(ctx,Owner.Creature,1,ValueProp.Unblockable|ValueProp.Unpowered,null,null,null);
}
public sealed class SfGrit() : ExpeditionStatus("burrow/grit","沙幕",Text)
{
    internal const string Text="抽到时获得1层视野受限。";
    public override async Task AfterCardDrawn(PlayerChoiceContext ctx,CardModel card,bool fromHandDraw)
    {
        if(card==this)await PowerCmd.Apply<SfBlind>(ctx,Owner.Creature,1,null,this);
    }
}
public sealed class SfSplinter() : ExpeditionStatus("burrow/splinter","碎光",Text,1)
{
    internal const string Text="回合结束时若仍在手中，获得2层灼烧。";
    public override IEnumerable<CardKeyword> CanonicalKeywords=>[CardKeyword.Exhaust,CardKeyword.Ethereal];
    public override bool HasTurnEndInHandEffect=>true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx)=>
        await PowerCmd.Apply<SfScorch>(ctx,Owner.Creature,2,null,this);
}
