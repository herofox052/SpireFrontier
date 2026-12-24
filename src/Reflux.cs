using System.Reflection;
using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.HoverTips;
using MegaCrit.Sts2.Core.Localization.DynamicVars;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// Both models use the same artwork and title. A separate canonical keyword
// list keeps copies and remote previews correct even before the next snapshot.
public abstract class SfRefluxBase() : ExpeditionStatus("dune/reflux","流沙倒灌",
    "回合结束时，若这张牌在手中，获得1层时延并受到[blue]{Reflux}[/blue]点伤害。")
{
    protected override IEnumerable<DynamicVar> CanonicalVars=>[new DynamicVar("Reflux",2)];
    public override bool HasTurnEndInHandEffect=>true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx)
    {
        var hero=Owner.Creature;
        if(!hero.IsAlive || EngineSession.Current is not {IsReplica:false})return;
        await PowerCmd.Apply<SfLag>(ctx,hero,1,null,this);
        if(hero.IsAlive)
            await CreatureCmd.Damage(ctx,hero,DynamicVars["Reflux"].IntValue,ValueProp.Unpowered,null,this,null);
    }
}
public sealed class SfReflux : SfRefluxBase { }
public sealed class SfLastingReflux : SfRefluxBase
{
    public override IEnumerable<CardKeyword> CanonicalKeywords=>[CardKeyword.Unplayable];
}

// The counter is per player, including reinforcements that arrive mid-fight.
// Counter, damage, card variables and keywords travel in the normal snapshot.
public sealed class SfRefluxCount() : EssencePower("","流沙计数",
    "你已打出{Amount}张牌。每打出6张，手中加入1张带有虚无的「流沙倒灌」，计数归零。")
{
    public override string CustomPackedIconPath=>ForestMonster.ArtRoot+"art/burrow/slow_sand.tres";
}
public sealed class SfRefluxTide() : EssencePower("","流沙倒灌",
    "每名玩家每打出6张牌，手中加入1张带有虚无的「流沙倒灌」。回合结束时，手中每张「流沙倒灌」让你获得1层时延并受到{Amount}点伤害。沙漏每次强化使伤害增加2点。")
{
    public override string CustomPackedIconPath=>ForestMonster.ArtRoot+"art/burrow/time_glass.tres";
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        var hero=play.Player.Creature;
        if(EngineSession.Current is not {IsReplica:false} session || !Owner.IsAlive || !hero.IsAlive ||
            session.IsCompanion(play.Player))return;
        if(hero.GetPower<SfRefluxCount>() is not {Amount:>=5} counter)
        {
            await PowerCmd.Apply<SfRefluxCount>(ctx,hero,1,Owner,null);
            return;
        }
        await PowerCmd.Remove(counter);
        Flash();
        await CardPileCmd.AddToCombatAndPreview<SfReflux>(hero,PileType.Hand,1,null);
    }

    public override Task AfterCardGeneratedForCombat(CardModel card,Player? creator)
    {
        if(card is SfRefluxBase)card.DynamicVars["Reflux"].BaseValue=Amount;
        return Task.CompletedTask;
    }
}

internal sealed class RefluxWarning(int count) : StatusIntent(count),Disruption.IDetail
{
    public string Label=>$"流沙倒灌 ×{CardCount}（无虚无）";
    public HoverTip Tooltip(HoverTip original)=>new(IntentTitle,
        $"所有「流沙倒灌」的伤害增加2点，并将{CardCount}张没有虚无的「流沙倒灌」加入你的牌堆。回合结束时，手中每张让你获得1层时延并受到伤害。",original.Icon);
}

[HarmonyPatch]
internal static class SandseaReflux
{
    private static bool InExpedition(Creature boss) =>
        EngineSession.Current is {Region:"dune",IsReplica:false} session &&
        boss.Monster is Aeonglass && boss.CombatState is {} fight && ReferenceEquals(fight.RunState,session.State);

    [HarmonyPostfix,HarmonyPatch(typeof(Aeonglass),nameof(Aeonglass.AfterAddedToRoom))]
    private static void Passive(Aeonglass __instance,ref Task __result)
    {
        if(InExpedition(__instance.Creature))__result=Install(__result,__instance.Creature);
    }

    private static async Task Install(Task setup,Creature boss)
    {
        await setup;
        if(!InExpedition(boss))return;
        foreach(var old in boss.Powers.OfType<WitheringPresencePower>().ToArray())await PowerCmd.Remove(old);
        await PowerCmd.Apply<SfRefluxTide>(new ThrowingPlayerChoiceContext(),boss,2,boss,null);
    }

    // Replace only the native cast's card emission. Do not patch the shared
    // generic pile command or Wither itself: the giant skull still uses Wither.
    [HarmonyPatch]
    private static class Empower
    {
        [HarmonyTargetMethod]
        private static MethodBase Target() =>
            AccessTools.Method(typeof(Aeonglass),"IncreasingIntensityMove")
                .GetCustomAttribute<AsyncStateMachineAttribute>()!.StateMachineType.GetMethod("MoveNext",BindingFlags.Instance|BindingFlags.NonPublic)!;

        [HarmonyTranspiler]
        private static IEnumerable<CodeInstruction> Replace(IEnumerable<CodeInstruction> code)
        {
            foreach(var op in code)
            {
                if(op.operand is MethodInfo m && m.DeclaringType==typeof(CardPileCmd) &&
                   m.Name==nameof(CardPileCmd.AddToCombatAndPreview) && m.IsGenericMethod &&
                   m.GetGenericArguments()[0]==typeof(Wither) && m.GetParameters()[0].ParameterType==typeof(IEnumerable<Creature>))
                    op.operand=AccessTools.Method(typeof(Empower),nameof(Deal));
                yield return op;
            }
        }

        private static async Task Deal(IEnumerable<Creature> targets,PileType pile,int count,Player? creator,CardPilePosition position)
        {
            var all=targets.ToArray();
            if(all.FirstOrDefault()?.CombatState?.Enemies.FirstOrDefault(InExpedition) is not {} boss)
            {
                await CardPileCmd.AddToCombatAndPreview<Wither>(all,pile,count,creator,position);
                return;
            }
            var ctx=new ThrowingPlayerChoiceContext();
            await PowerCmd.Apply<SfRefluxTide>(ctx,boss,2,boss,null);
            int damage=boss.GetPower<SfRefluxTide>()!.Amount;
            foreach(var player in boss.CombatState!.Players)
                if(player.PlayerCombatState is {} pc)
                    foreach(var card in pc.AllCards.OfType<SfRefluxBase>())
                        card.DynamicVars["Reflux"].BaseValue=damage;

            var heroes=all.Where(h=>h.Player!=null && !EngineSession.Current!.IsCompanion(h.Player));
            await CardPileCmd.AddToCombatAndPreview<SfLastingReflux>(heroes,pile,count,creator,position);
        }
    }
}
