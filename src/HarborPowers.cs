using MegaCrit.Sts2.Core.Entities.Powers;

namespace SpireFrontier;

public sealed class SfWet() : EssencePower("wet","潮湿",
    "每层使下一次获得的格挡减少 15%，向下取整。结算后移除全部潮湿。")
{
    public override PowerType Type => PowerType.Debuff;
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/harbor/wet.tres";
}

public sealed class SfBlind() : EssencePower("blind","视野受限",
    "下一次攻击的每段伤害降低 {Amount} 点。整次攻击结束后移除全部层数。")
{
    public override PowerType Type => PowerType.Debuff;
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/harbor/blind.tres";
}
