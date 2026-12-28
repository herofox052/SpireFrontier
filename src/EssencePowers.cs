using BaseLib.Abstracts;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models.Powers;

namespace SpireFrontier;

public abstract class EssencePower(string art,string title,string desc) : CustomPowerModel
{
    public override PowerType Type => PowerType.Buff;
    public override PowerStackType StackType => PowerStackType.Counter;
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/essences/"+art+".svg";
    public override string CustomBigIconPath => CustomPackedIconPath;
    public override List<(string,string)> Localization =>
        [("title",title),("description",desc.Replace("{Amount}","1")),("smartDescription",desc)];
}
public sealed class SfSway() : EssencePower("sway","摇曳","每层使受到的风属性伤害提高 15%。自身回合结束时失去 1 层。")
{
    public override PowerType Type => PowerType.Debuff;
    public override async Task AfterSideTurnEnd(PlayerChoiceContext ctx,CombatSide side,IEnumerable<Creature> participants)
    {
        if (participants.Contains(Owner)) await PowerCmd.Decrement(this);
    }
}
public sealed class SfImbuePower() : EssencePower("imbue","风附魔","每次造成伤害时，额外造成 {Amount} 点风属性伤害。附伤不会再次触发附魔。");
public sealed class SfMasteryPower() : EssencePower("mastery","剧毒掌控","无属性伤害转为毒属性伤害，毒属性伤害提高 {Amount}%。");
public sealed class SfConcentrate() : EssencePower("concentrate","浓缩毒液","每层使造成的毒属性伤害提高 10%。");
public sealed class SfChimePower() : EssencePower("chime","风鸣","每段风属性伤害未被完全格挡时，获得 {Amount} 点格挡。");
public sealed class SfBarrierPower() : EssencePower("barrier","风之屏障","直到下回合开始，免疫属性伤害。")
{
    public override async Task BeforeSideTurnStart(PlayerChoiceContext ctx,CombatSide side,IReadOnlyList<Creature> participants,ICombatState state)
    {
        if (participants.Contains(Owner)) await PowerCmd.Remove(this);
    }
}
public sealed class SfGalePower() : EssencePower("gale","逆风场","回合开始时，给予所有敌人 {Amount} 层摇曳。")
{
    public override async Task AfterSideTurnStart(CombatSide side,IReadOnlyList<Creature> participants,ICombatState state)
    {
        if (participants.Contains(Owner)) await PowerCmd.Apply<SfSway>(new ThrowingPlayerChoiceContext(),state.HittableEnemies,Amount,Owner,null);
    }
}
public sealed class SfSacPower() : EssencePower("sac","孢子囊","回合开始时，给予所有敌人 {Amount} 层中毒。")
{
    public override async Task AfterSideTurnStart(CombatSide side,IReadOnlyList<Creature> participants,ICombatState state)
    {
        if (participants.Contains(Owner)) await PowerCmd.Apply<PoisonPower>(new ThrowingPlayerChoiceContext(),state.HittableEnemies,Amount,Owner,null);
    }
}
