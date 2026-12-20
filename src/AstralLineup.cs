using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Rooms;

namespace SpireFrontier;

internal static class AstralLineup
{
    internal static EncounterModel? Resolve(string? name) => name switch
    {
        nameof(SfLightFaeFight) => ModelDb.Encounter<SfLightFaeFight>(),
        nameof(SfLastWishFight) => ModelDb.Encounter<SfLastWishFight>(),
        nameof(SfOldTurretFight) => ModelDb.Encounter<SfOldTurretFight>(),
        nameof(SfLightElementalFight) => ModelDb.Encounter<SfLightElementalFight>(),
        nameof(SfPlanktonFight) => ModelDb.Encounter<SfPlanktonFight>(),
        nameof(SfStarFalconFight) => ModelDb.Encounter<SfStarFalconFight>(),
        nameof(SfStarBloomFight) => ModelDb.Encounter<SfStarBloomFight>(),
        nameof(SfFallenAcolyteFight) => ModelDb.Encounter<SfFallenAcolyteFight>(),
        nameof(SfStarEaterFight) => ModelDb.Encounter<SfStarEaterFight>(),
        nameof(SfLightLampFight) => ModelDb.Encounter<SfLightLampFight>(),
        nameof(SfLightGolemFight) => ModelDb.Encounter<SfLightGolemFight>(),
        nameof(SfAwakenedSpiritFight) => ModelDb.Encounter<SfAwakenedSpiritFight>(),
        nameof(SfSpiritShardFight) => ModelDb.Encounter<SfSpiritShardFight>(),
        nameof(SfDivineAttendantFight) => ModelDb.Encounter<SfDivineAttendantFight>(),
        nameof(SfStigmaWormFight) => ModelDb.Encounter<SfStigmaWormFight>(),
        nameof(SfLightMothFight) => ModelDb.Encounter<SfLightMothFight>(),
        nameof(SfStarSaintFight) => ModelDb.Encounter<SfStarSaintFight>(),
        nameof(SfReflectionFight) => ModelDb.Encounter<SfReflectionFight>(),
        nameof(SfRepairBeeFight) => ModelDb.Encounter<SfRepairBeeFight>(),
        nameof(SfLooseGunFight) => ModelDb.Encounter<SfLooseGunFight>(),
        nameof(SfCrewGhostFight) => ModelDb.Encounter<SfCrewGhostFight>(),
        nameof(SfFrigateBowFight) => ModelDb.Encounter<SfFrigateBowFight>(),
        nameof(SfFrigateDeckFight) => ModelDb.Encounter<SfFrigateDeckFight>(),
        nameof(SfFrigateSternFight) => ModelDb.Encounter<SfFrigateSternFight>(),
        nameof(SfHomesickFight) => ModelDb.Encounter<SfHomesickFight>(),
        nameof(SfSlagEaterFight) => ModelDb.Encounter<SfSlagEaterFight>(),
        nameof(SfMoltenIronFight) => ModelDb.Encounter<SfMoltenIronFight>(),
        nameof(SfSmithBeeFight) => ModelDb.Encounter<SfSmithBeeFight>(),
        nameof(SfStarSmithFight) => ModelDb.Encounter<SfStarSmithFight>(),
        nameof(SfForgeCoreFight) => ModelDb.Encounter<SfForgeCoreFight>(),
        nameof(SfGuideBugFight) => ModelDb.Encounter<SfGuideBugFight>(),
        nameof(SfMailGullFight) => ModelDb.Encounter<SfMailGullFight>(),
        nameof(SfLampBeastFight) => ModelDb.Encounter<SfLampBeastFight>(),
        nameof(SfBridgeGuardFight) => ModelDb.Encounter<SfBridgeGuardFight>(),
        nameof(SfLighthouseFight) => ModelDb.Encounter<SfLighthouseFight>(),
        nameof(SfHullBeeFight) => ModelDb.Encounter<SfHullBeeFight>(),
        nameof(SfSunPairFight) => ModelDb.Encounter<SfSunPairFight>(),
        nameof(SfAstralEliteFight) => ModelDb.Encounter<SfAstralEliteFight>(),
        nameof(SfPlanktonSwarmFight) => ModelDb.Encounter<SfPlanktonSwarmFight>(),
        nameof(SfHawkPairFight) => ModelDb.Encounter<SfHawkPairFight>(),
        nameof(SfHawkBloomFight) => ModelDb.Encounter<SfHawkBloomFight>(),
        nameof(SfBloomClusterFight) => ModelDb.Encounter<SfBloomClusterFight>(),
        nameof(SfLightTrioFight) => ModelDb.Encounter<SfLightTrioFight>(),
        nameof(SfSolarDuoFight) => ModelDb.Encounter<SfSolarDuoFight>(),
        nameof(SfAttendantsFight) => ModelDb.Encounter<SfAttendantsFight>(),
        nameof(SfSacredProcessionFight) => ModelDb.Encounter<SfSacredProcessionFight>(),
        nameof(SfEclipseMothsFight) => ModelDb.Encounter<SfEclipseMothsFight>(),
        nameof(SfRepairSwarmFight) => ModelDb.Encounter<SfRepairSwarmFight>(),
        nameof(SfDefenseBatteryFight) => ModelDb.Encounter<SfDefenseBatteryFight>(),
        nameof(SfBrokenFrigateFight) => ModelDb.Encounter<SfBrokenFrigateFight>(),
        nameof(SfSlagTwinsFight) => ModelDb.Encounter<SfSlagTwinsFight>(),
        nameof(SfOreFeastFight) => ModelDb.Encounter<SfOreFeastFight>(),
        nameof(SfGuideSwarmFight) => ModelDb.Encounter<SfGuideSwarmFight>(),
        nameof(SfMailFlockFight) => ModelDb.Encounter<SfMailFlockFight>(),
        nameof(SfLampConvoyFight) => ModelDb.Encounter<SfLampConvoyFight>(),
        _=>null
    };
}

public sealed class SfLightFae() : AstralMonster("light_fae");
public sealed class SfLastWish() : AstralMonster("last_wish");
public sealed class SfOldTurret() : AstralMonster("old_turret");
public sealed class SfLightElemental() : AstralMonster("light_elemental");
public sealed class SfPlankton() : AstralMonster("plankton");
public sealed class SfStarFalcon() : AstralMonster("star_falcon");
public sealed class SfStarBloom() : AstralMonster("star_bloom");
public sealed class SfFallenAcolyte() : AstralMonster("fallen_acolyte");
public sealed class SfStarEater() : AstralMonster("star_eater");
public sealed class SfLightLamp() : AstralMonster("light_lamp");
public sealed class SfLightGolem() : AstralMonster("light_golem");
public sealed class SfAwakenedSpirit() : AstralMonster("awakened_spirit");
public sealed class SfSpiritShard() : AstralMonster("spirit_shard");
public sealed class SfDivineAttendant() : AstralMonster("divine_attendant");
public sealed class SfStigmaWorm() : AstralMonster("stigma_worm");
public sealed class SfLightMoth() : AstralMonster("light_moth");
public sealed class SfStarSaint() : AstralMonster("star_saint");
public sealed class SfReflection() : AstralMonster("reflection");
public sealed class SfRepairBee() : AstralMonster("repair_bee");
public sealed class SfLooseGun() : AstralMonster("loose_gun");
public sealed class SfCrewGhost() : AstralMonster("crew_ghost");
public sealed class SfFrigateBow() : AstralMonster("frigate_bow");
public sealed class SfFrigateDeck() : AstralMonster("frigate_deck");
public sealed class SfFrigateStern() : AstralMonster("frigate_stern");
public sealed class SfHomesick() : AstralMonster("homesick");
public sealed class SfSlagEater() : AstralMonster("slag_eater");
public sealed class SfMoltenIron() : AstralMonster("molten_iron");
public sealed class SfSmithBee() : AstralMonster("smith_bee");
public sealed class SfStarSmith() : AstralMonster("star_smith");
public sealed class SfForgeCore() : AstralMonster("forge_core");
public sealed class SfGuideBug() : AstralMonster("guide_bug");
public sealed class SfMailGull() : AstralMonster("mail_gull");
public sealed class SfLampBeast() : AstralMonster("lamp_beast");
public sealed class SfBridgeGuard() : AstralMonster("bridge_guard");
public sealed class SfLighthouse() : AstralMonster("lighthouse");
public sealed class SfHullBee() : AstralMonster("hull_bee");

public sealed class SfLightFaeFight() : ForestEncounter<SfLightFae>(RoomType.Monster);

public sealed class SfLastWishFight() : ForestEncounter<SfLastWish>(RoomType.Monster);

public sealed class SfOldTurretFight() : ForestEncounter<SfOldTurret>(RoomType.Monster);

public sealed class SfLightElementalFight() : ForestEncounter<SfLightElemental>(RoomType.Monster);

public sealed class SfPlanktonFight() : ForestEncounter<SfPlankton>(RoomType.Monster);

public sealed class SfStarFalconFight() : ForestEncounter<SfStarFalcon>(RoomType.Monster);

public sealed class SfStarBloomFight() : ForestEncounter<SfStarBloom>(RoomType.Monster);

public sealed class SfFallenAcolyteFight() : ForestEncounter<SfFallenAcolyte>(RoomType.Elite);

public sealed class SfStarEaterFight() : ForestEncounter<SfStarEater>(RoomType.Boss);

public sealed class SfLightLampFight() : WasteGroup("光元素照明装置",RoomType.Monster,6)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLightLamp>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfSpiritShard>()];
}

public sealed class SfLightGolemFight() : ForestEncounter<SfLightGolem>(RoomType.Elite);

public sealed class SfAwakenedSpiritFight() : WasteGroup("苏醒的星灵",RoomType.Boss,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfAwakenedSpirit>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfLightElemental>(), ModelDb.Monster<SfLastWish>()];
}

public sealed class SfSpiritShardFight() : ForestEncounter<SfSpiritShard>(RoomType.Monster);

public sealed class SfDivineAttendantFight() : ForestEncounter<SfDivineAttendant>(RoomType.Monster);

public sealed class SfStigmaWormFight() : ForestEncounter<SfStigmaWorm>(RoomType.Monster);

public sealed class SfLightMothFight() : ForestEncounter<SfLightMoth>(RoomType.Monster);

public sealed class SfStarSaintFight() : ForestEncounter<SfStarSaint>(RoomType.Elite);

public sealed class SfReflectionFight() : ForestEncounter<SfReflection>(RoomType.Boss);

public sealed class SfRepairBeeFight() : ForestEncounter<SfRepairBee>(RoomType.Monster);

public sealed class SfLooseGunFight() : ForestEncounter<SfLooseGun>(RoomType.Monster);

public sealed class SfCrewGhostFight() : ForestEncounter<SfCrewGhost>(RoomType.Monster);

public sealed class SfFrigateBowFight() : ForestEncounter<SfFrigateBow>(RoomType.Elite);

public sealed class SfFrigateDeckFight() : ForestEncounter<SfFrigateDeck>(RoomType.Elite);

public sealed class SfFrigateSternFight() : ForestEncounter<SfFrigateStern>(RoomType.Elite);

public sealed class SfHomesickFight() : WasteGroup("仍在求救的旗舰「望乡号」",RoomType.Boss,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfHomesick>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfRepairBee>(), ModelDb.Monster<SfLooseGun>()];
    protected override string ScenePath => ForestMonster.ArtRoot+"flagship.tscn";
}

public sealed class SfSlagEaterFight() : ForestEncounter<SfSlagEater>(RoomType.Monster);

public sealed class SfMoltenIronFight() : ForestEncounter<SfMoltenIron>(RoomType.Monster);

public sealed class SfSmithBeeFight() : ForestEncounter<SfSmithBee>(RoomType.Monster);

public sealed class SfStarSmithFight() : ForestEncounter<SfStarSmith>(RoomType.Elite);

public sealed class SfForgeCoreFight() : ForestEncounter<SfForgeCore>(RoomType.Boss);

public sealed class SfGuideBugFight() : ForestEncounter<SfGuideBug>(RoomType.Monster);

public sealed class SfMailGullFight() : ForestEncounter<SfMailGull>(RoomType.Monster);

public sealed class SfLampBeastFight() : ForestEncounter<SfLampBeast>(RoomType.Monster);

public sealed class SfBridgeGuardFight() : ForestEncounter<SfBridgeGuard>(RoomType.Elite);

public sealed class SfLighthouseFight() : ForestEncounter<SfLighthouse>(RoomType.Boss);

public sealed class SfHullBeeFight() : ForestEncounter<SfHullBee>(RoomType.Monster);

public sealed class SfSunPairFight() : WasteGroup("残愿与光",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLightFae>(), ModelDb.Monster<SfLastWish>()];
}

public sealed class SfAstralEliteFight() : ForestEncounter<SfLightElemental>(RoomType.Elite);

public sealed class SfPlanktonSwarmFight() : WasteGroup("浮游星群",RoomType.Monster,6)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfPlankton>(), ModelDb.Monster<SfPlankton>(), ModelDb.Monster<SfPlankton>(), ModelDb.Monster<SfPlankton>(), ModelDb.Monster<SfPlankton>(), ModelDb.Monster<SfPlankton>()];
}

public sealed class SfHawkPairFight() : WasteGroup("掠食星群",RoomType.Monster,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfStarFalcon>(), ModelDb.Monster<SfStarFalcon>(), ModelDb.Monster<SfPlankton>(), ModelDb.Monster<SfPlankton>()];
}

public sealed class SfHawkBloomFight() : WasteGroup("隼与花",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfStarFalcon>(), ModelDb.Monster<SfStarBloom>()];
}

public sealed class SfBloomClusterFight() : WasteGroup("繁星花圃",RoomType.Monster,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfStarBloom>(), ModelDb.Monster<SfStarBloom>(), ModelDb.Monster<SfPlankton>(), ModelDb.Monster<SfPlankton>(), ModelDb.Monster<SfPlankton>()];
}

public sealed class SfLightTrioFight() : WasteGroup("光精灵小队",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLightFae>(), ModelDb.Monster<SfLightFae>(), ModelDb.Monster<SfLightFae>()];
}

public sealed class SfSolarDuoFight() : WasteGroup("双生光元素",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLightElemental>(), ModelDb.Monster<SfLightElemental>()];
}

public sealed class SfAttendantsFight() : WasteGroup("遗侍双人组",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDivineAttendant>(), ModelDb.Monster<SfDivineAttendant>()];
}

public sealed class SfSacredProcessionFight() : WasteGroup("圣痕行列",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfStigmaWorm>(), ModelDb.Monster<SfDivineAttendant>(), ModelDb.Monster<SfDivineAttendant>()];
}

public sealed class SfEclipseMothsFight() : WasteGroup("噬光群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLightMoth>(), ModelDb.Monster<SfLightMoth>(), ModelDb.Monster<SfStigmaWorm>()];
}

public sealed class SfRepairSwarmFight() : WasteGroup("维修蜂群",RoomType.Monster,6)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfRepairBee>(), ModelDb.Monster<SfRepairBee>(), ModelDb.Monster<SfRepairBee>(), ModelDb.Monster<SfRepairBee>(), ModelDb.Monster<SfRepairBee>(), ModelDb.Monster<SfRepairBee>()];
}

public sealed class SfDefenseBatteryFight() : WasteGroup("离舰炮组",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLooseGun>(), ModelDb.Monster<SfRepairBee>(), ModelDb.Monster<SfRepairBee>()];
}

public sealed class SfBrokenFrigateFight() : WasteGroup("断成三截的护卫舰",RoomType.Elite,7)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFrigateBow>(), ModelDb.Monster<SfFrigateDeck>(), ModelDb.Monster<SfFrigateStern>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfHullBee>()];
}

public sealed class SfSlagTwinsFight() : WasteGroup("炉渣食客",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfSlagEater>(), ModelDb.Monster<SfSlagEater>()];
}

public sealed class SfOreFeastFight() : WasteGroup("星铁盛宴",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfMoltenIron>(), ModelDb.Monster<SfSlagEater>(), ModelDb.Monster<SfSlagEater>()];
}

public sealed class SfGuideSwarmFight() : WasteGroup("引航萤群",RoomType.Monster,8)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>()];
}

public sealed class SfMailFlockFight() : WasteGroup("星海邮路",RoomType.Monster,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfMailGull>(), ModelDb.Monster<SfMailGull>(), ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>(), ModelDb.Monster<SfGuideBug>()];
}

public sealed class SfLampConvoyFight() : WasteGroup("驮灯信使",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLampBeast>(), ModelDb.Monster<SfMailGull>(), ModelDb.Monster<SfMailGull>()];
}
