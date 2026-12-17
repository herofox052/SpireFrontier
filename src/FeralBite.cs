using BaseLib.Abstracts;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Localization.DynamicVars;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.CardPools;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// Listen only to this instance's own hits. Native previews, strength, weak,
// vulnerable and damage caps use the same hook as the resolved attack.
public sealed class FeralBite : CustomCardModel
{
    public FeralBite() : base(1, CardType.Attack, CardRarity.Common, TargetType.AnyEnemy, false, false) { }
    public override CardPoolModel Pool => ModelDb.CardPool<ColorlessCardPool>();
    public override string CustomPortraitPath => "res://SpireFrontier/demo/art/bite.png";
    public override List<(string,string)> Localization =>
        [("title","撕咬"),("description","造成 [blue]{Damage}[/blue] 点伤害 [blue]{HitCount}[/blue] 次。\n获得 [blue]{Block}[/blue] 点格挡。\n对小啃兽、蛮兽造成 [gold]1.5[/gold] 倍伤害。")];
    protected override IEnumerable<DynamicVar> CanonicalVars =>
        [new DamageVar(2m,ValueProp.Move),new HitCountVar(2),new BlockVar(2m,ValueProp.Move)];

    public override decimal ModifyDamageMultiplicative(Creature? target, decimal amount, ValueProp props,
        Creature? dealer, CardModel? cardSource, CardPlay? cardPlay) =>
        ReferenceEquals(this,cardSource) && target?.Monster is Nibbit or Mawler ? 1.5m : 1m;

    protected override async Task OnPlay(PlayerChoiceContext choiceContext, CardPlay cardPlay)
    {
        await DamageCmd.Attack(DynamicVars.Damage.BaseValue).WithHitCount(DynamicVars.HitCount.IntValue)
            .FromCard(this,cardPlay).Targeting(cardPlay.Target!)
            .WithHitFx("vfx/vfx_attack_slash").Execute(choiceContext);
        await CreatureCmd.GainBlock(Owner.Creature,DynamicVars.Block,cardPlay);
    }
}
