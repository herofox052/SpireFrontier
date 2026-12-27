using BaseLib.Abstracts;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Localization.DynamicVars;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// Register the models, but never add them to normal runs' reward pools.
public sealed class WanderStrike : CustomCardModel
{
    public WanderStrike() : base(1, CardType.Attack, CardRarity.Basic, TargetType.AnyEnemy, false, false) { }
    public override CardPoolModel Pool => ModelDb.CardPool<WandererPool>();
    public override string CustomPortraitPath => "res://SpireFrontier/demo/art/cards/WanderStrike.tres";
    public override List<(string, string)> Localization =>
        [("title", "打击"), ("description", "造成 [blue]{Damage}[/blue] 点伤害。")];
    protected override HashSet<CardTag> CanonicalTags => [CardTag.Strike];
    protected override IEnumerable<DynamicVar> CanonicalVars => [new DamageVar(6,ValueProp.Move)];
    protected override async Task OnPlay(PlayerChoiceContext context, CardPlay play)
    {
        var hit=DamageCmd.Attack(DynamicVars.Damage.BaseValue).FromCard(this,play);
        await hit.Targeting(play.Target!).WithHitFx("vfx/vfx_attack_slash").Execute(context);
    }
    protected override void OnUpgrade() => DynamicVars.Damage.UpgradeValueBy(3);
}

public sealed class WanderDefend : CustomCardModel
{
    public WanderDefend() : base(1, CardType.Skill, CardRarity.Basic, TargetType.Self, false, false) { }
    public override CardPoolModel Pool => ModelDb.CardPool<WandererPool>();
    public override string CustomPortraitPath => "res://SpireFrontier/demo/art/cards/WanderDefend.tres";
    public override List<(string, string)> Localization =>
        [("title", "防御"), ("description", "获得 [blue]{Block}[/blue] 点格挡。")];
    protected override HashSet<CardTag> CanonicalTags => [CardTag.Defend];
    protected override IEnumerable<DynamicVar> CanonicalVars => [new BlockVar(5,ValueProp.Move)];
    protected override async Task OnPlay(PlayerChoiceContext context, CardPlay play)
    {
        await CreatureCmd.TriggerAnim(Owner.Creature,"Defend",0f);
        await CreatureCmd.GainBlock(Owner.Creature,DynamicVars.Block,play);
    }
    protected override void OnUpgrade() => DynamicVars.Block.UpgradeValueBy(3);
}

public sealed class WayfarerElixir : CustomCardModel
{
    public WayfarerElixir() : base(0, CardType.Skill, CardRarity.Basic, TargetType.Self, false, false) { }
    public override CardPoolModel Pool => ModelDb.CardPool<WandererPool>();
    public override string CustomPortraitPath => "res://SpireFrontier/demo/art/cards/WayfarerElixir.tres";
    public override List<(string, string)> Localization =>
        [("title", "游荡者的秘药"), ("description", "恢复 [green]{Heal}[/green] 点生命。\n获得 [gold]{Energy}[/gold] 点能量。")];
    protected override IEnumerable<DynamicVar> CanonicalVars => [new HealVar(1), new EnergyVar(1)];
    protected override void OnUpgrade() => DynamicVars["Heal"].UpgradeValueBy(1);
    protected override async Task OnPlay(PlayerChoiceContext choiceContext, CardPlay cardPlay)
    {
        await CreatureCmd.TriggerAnim(Owner.Creature,"Cast",.12f);
        await CreatureCmd.Heal(Owner.Creature, DynamicVars["Heal"].BaseValue);
        await PlayerCmd.GainEnergy(DynamicVars.Energy.IntValue, Owner);
    }
}
public sealed class CrushingSweep : CustomCardModel
{
    public CrushingSweep() : base(1, CardType.Attack, CardRarity.Basic, TargetType.AllEnemies, false, false) { }
    public override CardPoolModel Pool => ModelDb.CardPool<WandererPool>();
    public override string CustomPortraitPath => "res://SpireFrontier/demo/art/cards/CrushingSweep.tres";
    public override List<(string, string)> Localization =>
        [("title", "猛击"), ("description", "对所有敌人造成 [blue]{Damage}[/blue] 点伤害。")];
    protected override IEnumerable<DynamicVar> CanonicalVars => [new DamageVar(5m, ValueProp.Move)];
    // The expedition applies the CSV row for the actual tier after the native upgrade.
    protected override void OnUpgrade() => DynamicVars.Damage.UpgradeValueBy(2);
    protected override async Task OnPlay(PlayerChoiceContext choiceContext, CardPlay cardPlay)
    {
        await DamageCmd.Attack(DynamicVars.Damage.BaseValue).FromCard(this, cardPlay)
            .TargetingAllOpponents(CombatState!).WithHitFx("vfx/vfx_attack_blunt").Execute(choiceContext);
    }
}

// Apply to native enemies and reinforcements only. Damage goes through the
// same calculation for the displayed intent and for the move itself.
[HarmonyPatch(typeof(CombatState), nameof(CombatState.CreateCreature))]
internal static class EnemyHealth
{
    private static void Postfix(CombatState __instance, Creature __result)
    {
        if (!__result.IsEnemy || EngineSession.Current is not { } s ||
            !ReferenceEquals(s.State, __instance.RunState)) return;
        var factor=s.EnemyFactor(__result);
        if(factor==1 && !s.FragileEncounter)return;
        var hp = s.FragileEncounter ? 1m : Math.Round(__result.MaxHp * factor, MidpointRounding.AwayFromZero);
        __result.SetMaxHpInternal(hp);
        __result.SetCurrentHpInternal(hp);
    }
}

[HarmonyPatch(typeof(Hook), nameof(Hook.ModifyDamage))]
internal static class EnemyAttack
{
    private static void Prefix(Creature? dealer, Creature? target, ValueProp props,
        ModifyDamageHookType modifyDamageHookType, ref decimal damage)
    {
        if (dealer?.IsEnemy != true || target?.IsEnemy == true ||
            !modifyDamageHookType.HasFlag(ModifyDamageHookType.Multiplicative) ||
            !props.HasFlag(ValueProp.Move) || EngineSession.Current is not { } s ||
            !ReferenceEquals(dealer.CombatState?.RunState, s.State)) return;
        damage *= s.EnemyFactor(dealer);
    }
}

[HarmonyPatch(typeof(Hook), nameof(Hook.ModifyBlock))]
internal static class EnemyGuard
{
    private static void Prefix(Creature target, ref decimal block)
    {
        if (target.IsEnemy && EngineSession.Current is { } s &&
            ReferenceEquals(s.State, target.CombatState?.RunState)) block *= s.EnemyFactor(target);
    }
}
