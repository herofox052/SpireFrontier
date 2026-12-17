using System.Runtime.CompilerServices;
using BaseLib.Abstracts;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

public enum ForestElement { Physical, Wind, Poison }
public sealed record DamageMark(ForestElement Element, bool IsAttack);

// Attach provenance to the native result. Only the explicit attack branch can
// apply on-hit effects. Poison's unpowered damage is also used by other effects,
// so scope its type to the native poison callback rather than guessing from flags.
[HarmonyPatch]
public static class ForestDamage
{
    private static readonly AsyncLocal<Creature?> Ticking = new();
    private static readonly ConditionalWeakTable<DamageResult,DamageMark> Marks = new();
    public static DamageMark Read(DamageResult result) => Marks.TryGetValue(result,out var mark)
        ? mark : new(ForestElement.Physical, result.Props.HasFlag(ValueProp.Move));

    [HarmonyPrefix, HarmonyPatch(typeof(PoisonPower), nameof(PoisonPower.Trigger))]
    private static void BeginTick(PoisonPower __instance, out Creature? __state)
    {
        __state = Ticking.Value;
        if (EngineSession.Active) Ticking.Value = __instance.Owner;
    }

    // Trigger is async. Its continuations capture the scope, callers do not.
    [HarmonyFinalizer, HarmonyPatch(typeof(PoisonPower), nameof(PoisonPower.Trigger))]
    private static void LeaveTick(Creature? __state) => Ticking.Value = __state;

    [HarmonyPrefix, HarmonyPatch(typeof(Hook),nameof(Hook.AfterDamageReceived))]
    private static void Tag(Creature target, DamageResult result, Creature? dealer, ValueProp props, CardModel? cardSource)
    {
        if (EngineSession.Current is not {} session || !ReferenceEquals(target.CombatState?.RunState,session.State)) return;
        if (dealer==null && cardSource==null && ReferenceEquals(Ticking.Value,result.OriginalTarget) &&
            props.HasFlag(ValueProp.Unblockable | ValueProp.Unpowered))
        {
            Marks.AddOrUpdate(result,new(ForestElement.Poison,false));
#if FRONTIER_TEST
            Godot.GD.Print("SF_TEST POISON TICK "+Read(result));
#endif
        }
        else if (dealer?.Monster is ForestMonster m && props.HasFlag(ValueProp.Move) && cardSource==null && m.Strike!="")
        {
            var element=m.Strike=="wind" ? ForestElement.Wind : ForestElement.Poison;
            Marks.AddOrUpdate(result,new(element,true));
        }
    }

    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.AfterDamageReceived))]
    private static void OnHit(ref Task __result, PlayerChoiceContext choiceContext, DamageResult result, Creature? dealer)
    {
        if (result.UnblockedDamage<=0 || !Marks.TryGetValue(result,out var mark) || !mark.IsAttack || dealer==null) return;
        __result = Inflict(__result,choiceContext,mark.Element,result.Receiver,dealer);
    }

    private static async Task Inflict(Task previous,PlayerChoiceContext context,ForestElement element,Creature target,Creature source)
    {
        await previous;
        if (!target.IsAlive || !target.CanReceivePowers) return;
        if (element==ForestElement.Poison)
            await PowerCmd.Apply<PoisonPower>(context,target,1,source,null);
        if (element!=ForestElement.Wind) return;
        int before=target.GetPowerAmount<DexterityPower>();
        await PowerCmd.Apply<DexterityPower>(context,target,-1,source,null);
        int lost=before-target.GetPowerAmount<DexterityPower>();
        if (lost>0) await PowerCmd.Apply<SfWindRecovery>(context,target,lost,source,null,true);
    }
}

// Record the amount actually removed (Artifact may have blocked it).
public sealed class SfWindRecovery : CustomPowerModel
{
    public override PowerType Type => PowerType.Buff;
    public override PowerStackType StackType => PowerStackType.Counter;
    public override string CustomPackedIconPath => "res://images/atlases/power_atlas.sprites/dexterity_down_power.tres";
    public override string CustomBigIconPath => "res://images/powers/dexterity_down_power.png";
    public override List<(string,string)> Localization =>
        [("title","风压"),("description","自己的回合结束时，恢复因风压失去的敏捷。"),
         ("smartDescription","自己的回合结束时，恢复 [blue]{Amount}[/blue] 点敏捷。")];
    public override async Task AfterSideTurnEnd(PlayerChoiceContext context, CombatSide side, IEnumerable<Creature> participants)
    {
        if (!participants.Contains(Owner)) return;
        int amount = Amount;
        var target=Owner;
        await PowerCmd.Remove(this);
        if (target.IsAlive && amount>0) await PowerCmd.Apply<DexterityPower>(context,target,amount,target,null,true);
    }
}
