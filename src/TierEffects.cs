using System.Reflection;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Commands.Builders;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Powers;

namespace SpireFrontier;

// These amounts are constants in the native actions. Only expedition cards
// with an explicit CSV record are eligible. Leave unmodified game runs alone.
[HarmonyPatch]
internal static class TierEffects
{
    internal static bool UsesExtra(string id) => id is "Anger" or "BodySlam" or "Havoc" or "Cascade"
        or "Malaise" or "Aggression" or "CrimsonMantle" or "Colossus";

    private static bool Stats(CardModel card, out int[] values)
    {
        values=[];
        if (EngineSession.Current is not {IsReplica:false} run || !run.Cards.TryGetValue(card,out var spec))return false;
        values=card.IsUpgraded?spec.Up:spec.Base;
        return values.Length==15;
    }

    [HarmonyPostfix,HarmonyPatch(typeof(AttackCommand),nameof(AttackCommand.FromCard))]
    private static void ExtraHits(AttackCommand __instance,CardModel card)
    {
        if (card is Anger or BodySlam && Stats(card,out var row) && row[2]>1)
            __instance.WithHitCount(row[2]);
    }

    [HarmonyPostfix,HarmonyPatch(typeof(CardModel),nameof(CardModel.ResolveEnergyXValue))]
    private static void ExtraX(CardModel __instance,ref int __result)
    {
        if (__instance is Cascade or Malaise && Stats(__instance,out var row)) __result+=row[14];
    }

    [HarmonyPrefix,HarmonyPatch(typeof(Havoc),"OnPlay")]
    private static bool TopCards(Havoc __instance,PlayerChoiceContext choiceContext,ref Task __result)
    {
        if (!Stats(__instance,out var row) || row[14]<=1)return true;
        __result=CardPileCmd.AutoPlayFromDrawPile(choiceContext,__instance.Owner,row[14],CardPilePosition.Top,forceExhaust:true);
        return false;
    }

    [HarmonyPostfix,HarmonyPatch(typeof(Aggression),"OnPlay")]
    private static void Retrieve(Aggression __instance,PlayerChoiceContext choiceContext,ref Task __result)
    {
        if(Stats(__instance,out var row) && row[14]>1)
            __result=MoreAttacks(__result,__instance,choiceContext,row[14]-1);
    }

    private static async Task MoreAttacks(Task original,Aggression card,PlayerChoiceContext choice,int extra)
    {
        await original;
        var owner=card.Owner.Creature;
        if(owner.IsAlive && owner.GetPower<AggressionPower>()!=null)
            await PowerCmd.Apply<AggressionPower>(choice,owner,extra,owner,card);
    }

    [HarmonyPostfix,HarmonyPatch(typeof(CrimsonMantle),"OnPlay")]
    private static void Mantle(CrimsonMantle __instance,ref Task __result)
    {
        if(Stats(__instance,out var row) && row[12]!=1)
            __result=AdjustLoss(__result,__instance,row[12]);
    }

    private static async Task AdjustLoss(Task original,CardModel card,int loss)
    {
        await original;
        if(card.Owner.Creature.GetPower<CrimsonMantlePower>() is {} power)
            power.DynamicVars["SelfDamage"].BaseValue+=loss-1;
    }

    [HarmonyPrefix,HarmonyPatch(typeof(Colossus),"OnPlay")]
    private static void RememberReduction(Colossus __instance,out bool __state)
    {
        __state=Stats(__instance,out _) && __instance.Owner.Creature.GetPower<ColossusPower>()!=null;
    }

    [HarmonyPostfix,HarmonyPatch(typeof(Colossus),"OnPlay")]
    private static void Reduction(Colossus __instance,ref Task __result,bool __state)
    {
        if(Stats(__instance,out var row))
            __result=ApplyReduction(__result,__instance,row[14],__state);
    }

    private static async Task ApplyReduction(Task original,CardModel card,int percent,bool stacking)
    {
        await original;
        if(card.Owner.Creature.GetPower<ColossusPower>() is not {} power)return;
        var fraction=power.DynamicVars["DamageDecrease"];
        decimal multiplier=percent==0 ? 0.5m : 1m-Math.Clamp(percent,0,100)/100m;
        fraction.BaseValue=stacking?Math.Min(fraction.BaseValue,multiplier):multiplier;
    }

    internal static string Describe(string description,CardSpec spec,bool plus)
    {
        var row=plus?spec.Up:spec.Base;
        if(row.Length!=15)return description;
        int extra=row[14];
        string x=plus?"X+1":"X";
        return spec.Id switch {
            "Anger" when row[2]>1 =>description.Replace("点伤害。",$"点伤害 [blue]{row[2]}[/blue] 次。"),
            "BodySlam" when row[1]>0 || row[2]>1 =>description.Replace("值的伤害。",
                (row[1]>0?$"值加 [blue]{row[1]}[/blue] 点的伤害":"值的伤害")+(row[2]>1?$" [blue]{row[2]}[/blue] 次。":"。")),
            "Havoc" when extra>1 =>description.Replace("顶部的牌",$"顶部的 [blue]{extra}[/blue] 张牌"),
            "Cascade" or "Malaise" when extra>0 => description.Replace(x,$"X+{extra+(plus?1:0)}"),
            "Aggression" when extra>1 =>description.Replace("一张随机攻击牌",$" [blue]{extra}[/blue] 张随机攻击牌"),
            "CrimsonMantle" when row[12]!=1 =>description.Replace("失去1点生命",$"失去 [blue]{row[12]}[/blue] 点生命"),
            "Colossus" when extra>0 =>description.Replace("降低50%",$"降低{Math.Min(100,extra)}%"),
            _=>description
        };
    }
}

[HarmonyPatch]
internal static class TierDescription
{
    private static MethodBase TargetMethod()=>AccessTools.GetDeclaredMethods(typeof(CardModel))
        .Single(m=>m.Name=="GetDescriptionForPile" && m.GetParameters().Length==3);
    private static void Postfix(CardModel __instance,ref string __result)
    {
        if(EngineSession.Current is {} session && session.Cards.TryGetValue(__instance,out var spec))
            __result=TierEffects.Describe(__result,spec,__instance.IsUpgraded);
    }
}
