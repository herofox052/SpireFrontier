using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Potions;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// These models have no scalable DynamicVars. Attach the expedition
// bonus to the actual bottle, leaving selection and base effects native.
[HarmonyPatch(typeof(Hook), nameof(Hook.AfterPotionUsed))]
internal static class HarborPotion
{
    private sealed record Bonus(int Amount);
    private static readonly ConditionalWeakTable<PotionModel,Bonus> Upgrades=new();
    internal static void Register(PotionModel bottle,int amount)
    {
        if(amount>0)Upgrades.Add(bottle,new(amount));
    }

    private static void Postfix(PotionModel potion,Creature? target,ref Task __result)
    {
        if (EngineSession.Current is {IsReplica:false} && target?.Player!=null &&
            Upgrades.TryGetValue(potion,out var bonus))
            __result=Apply(__result,potion,target,bonus.Amount);
    }

    private static async Task Apply(Task previous,PotionModel potion,Creature target,int n)
    {
        await previous;
        if (!target.IsAlive || target.Player is not {} recipient) return;
        switch (potion)
        {
            case Fortifier:await CreatureCmd.GainBlock(target,n,ValueProp.Unpowered,null);break;
            case GamblersBrew:await CardPileCmd.Draw(new ThrowingPlayerChoiceContext(),n,recipient);break;
            case BlessingOfTheForge:
                await PowerCmd.Apply<MegaCrit.Sts2.Core.Models.Powers.StrengthPower>(new ThrowingPlayerChoiceContext(),target,n,target,null);
                break;
            case GlowwaterPotion:
            case Ashwater:await PlayerCmd.GainEnergy(n,recipient);break;
        }
    }
}
