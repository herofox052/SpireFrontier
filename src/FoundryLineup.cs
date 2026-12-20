using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.Rooms;

namespace SpireFrontier;

internal static class FoundryLineup
{
    internal static EncounterModel? Resolve(string? name) => name switch
    {
        nameof(SfScrapImpFight) => ModelDb.Encounter<SfScrapImpFight>(),
        nameof(SfScrapPressFight) => ModelDb.Encounter<SfScrapPressFight>(),
        nameof(SfFrostFaeFight) => ModelDb.Encounter<SfFrostFaeFight>(),
        nameof(SfFrostMassFight) => ModelDb.Encounter<SfFrostMassFight>(),
        nameof(SfColdBotFight) => ModelDb.Encounter<SfColdBotFight>(),
        nameof(SfFrostKingFight) => ModelDb.Encounter<SfFrostKingFight>(),
        nameof(SfPermafrostFight) => ModelDb.Encounter<SfPermafrostFight>(),
        nameof(SfIcicleFight) => ModelDb.Encounter<SfIcicleFight>(),
        nameof(SfArmBotFight) => ModelDb.Encounter<SfArmBotFight>(),
        nameof(SfTriForgeFight) => ModelDb.Encounter<SfTriForgeFight>(),
        nameof(SfMotherSevenFight) => ModelDb.Encounter<SfMotherSevenFight>(),
        nameof(SfAssemblyRedFight) => ModelDb.Encounter<SfAssemblyRedFight>(),
        nameof(SfAssemblyBlueFight) => ModelDb.Encounter<SfAssemblyBlueFight>(),
        nameof(SfSparkFaeFight) => ModelDb.Encounter<SfSparkFaeFight>(),
        nameof(SfSparkMassFight) => ModelDb.Encounter<SfSparkMassFight>(),
        nameof(SfRodForgeFight) => ModelDb.Encounter<SfRodForgeFight>(),
        nameof(SfRodFight) => ModelDb.Encounter<SfRodFight>(),
        nameof(SfSparkKingFight) => ModelDb.Encounter<SfSparkKingFight>(),
        nameof(SfVoltCoilFight) => ModelDb.Encounter<SfVoltCoilFight>(),
        nameof(SfBombCoilFight) => ModelDb.Encounter<SfBombCoilFight>(),
        nameof(SfSawBugFight) => ModelDb.Encounter<SfSawBugFight>(),
        nameof(SfShieldCarFight) => ModelDb.Encounter<SfShieldCarFight>(),
        nameof(SfSlaughterFight) => ModelDb.Encounter<SfSlaughterFight>(),
        nameof(SfCultureFight) => ModelDb.Encounter<SfCultureFight>(),
        nameof(SfCopyDummyFight) => ModelDb.Encounter<SfCopyDummyFight>(),
        nameof(SfChimeraFight) => ModelDb.Encounter<SfChimeraFight>(),
        nameof(SfTwinRedFight) => ModelDb.Encounter<SfTwinRedFight>(),
        nameof(SfTwinGreenFight) => ModelDb.Encounter<SfTwinGreenFight>(),
        nameof(SfJunkPairFight) => ModelDb.Encounter<SfJunkPairFight>(),
        nameof(SfBoxTeamFight) => ModelDb.Encounter<SfBoxTeamFight>(),
        nameof(SfIceThreeFight) => ModelDb.Encounter<SfIceThreeFight>(),
        nameof(SfIcePairFight) => ModelDb.Encounter<SfIcePairFight>(),
        nameof(SfIceLineFight) => ModelDb.Encounter<SfIceLineFight>(),
        nameof(SfPatrolFight) => ModelDb.Encounter<SfPatrolFight>(),
        nameof(SfVoltThreeFight) => ModelDb.Encounter<SfVoltThreeFight>(),
        nameof(SfCulturePairFight) => ModelDb.Encounter<SfCulturePairFight>(),
        nameof(SfTwinsFight) => ModelDb.Encounter<SfTwinsFight>(),
        nameof(SfStoneFinchFight) => ModelDb.Encounter<SfStoneFinchFight>(),
        nameof(SfStairDogFight) => ModelDb.Encounter<SfStairDogFight>(),
        nameof(SfGraveImpFight) => ModelDb.Encounter<SfGraveImpFight>(),
        nameof(SfDoorWardFight) => ModelDb.Encounter<SfDoorWardFight>(),
        nameof(SfCourtClerkFight) => ModelDb.Encounter<SfCourtClerkFight>(),
        nameof(SfEchoWispFight) => ModelDb.Encounter<SfEchoWispFight>(),
        nameof(SfSteleTopFight) => ModelDb.Encounter<SfSteleTopFight>(),
        nameof(SfSteleMidFight) => ModelDb.Encounter<SfSteleMidFight>(),
        nameof(SfSteleFootFight) => ModelDb.Encounter<SfSteleFootFight>(),
        nameof(SfMobiusFight) => ModelDb.Encounter<SfMobiusFight>(),
        nameof(SfCandlePageFight) => ModelDb.Encounter<SfCandlePageFight>(),
        nameof(SfFlameAxeFight) => ModelDb.Encounter<SfFlameAxeFight>(),
        nameof(SfFlameArmorFight) => ModelDb.Encounter<SfFlameArmorFight>(),
        nameof(SfFizzFight) => ModelDb.Encounter<SfFizzFight>(),
        nameof(SfFumeFight) => ModelDb.Encounter<SfFumeFight>(),
        nameof(SfPotionTableFight) => ModelDb.Encounter<SfPotionTableFight>(),
        nameof(SfLabCoatFight) => ModelDb.Encounter<SfLabCoatFight>(),
        nameof(SfBalanceFight) => ModelDb.Encounter<SfBalanceFight>(),
        nameof(SfAlchForgeFight) => ModelDb.Encounter<SfAlchForgeFight>(),
        nameof(SfSpringShellFight) => ModelDb.Encounter<SfSpringShellFight>(),
        nameof(SfRiverOtterFight) => ModelDb.Encounter<SfRiverOtterFight>(),
        nameof(SfBoneWhaleFight) => ModelDb.Encounter<SfBoneWhaleFight>(),
        nameof(SfWhaleEchoFight) => ModelDb.Encounter<SfWhaleEchoFight>(),
        nameof(SfFaeGuardFight) => ModelDb.Encounter<SfFaeGuardFight>(),
        nameof(SfWildIceFight) => ModelDb.Encounter<SfWildIceFight>(),
        nameof(SfWildThunderFight) => ModelDb.Encounter<SfWildThunderFight>(),
        nameof(SfWildSeaFight) => ModelDb.Encounter<SfWildSeaFight>(),
        nameof(SfWildWaveFight) => ModelDb.Encounter<SfWildWaveFight>(),
        nameof(SfWildDarkFight) => ModelDb.Encounter<SfWildDarkFight>(),
        nameof(SfWildIceKingFight) => ModelDb.Encounter<SfWildIceKingFight>(),
        nameof(SfWildSparkKingFight) => ModelDb.Encounter<SfWildSparkKingFight>(),
        nameof(SfWildSeaKingFight) => ModelDb.Encounter<SfWildSeaKingFight>(),
        nameof(SfWildDarkKingFight) => ModelDb.Encounter<SfWildDarkKingFight>(),
        nameof(SfWildColdFight) => ModelDb.Encounter<SfWildColdFight>(),
        nameof(SfWildBoltFight) => ModelDb.Encounter<SfWildBoltFight>(),
        nameof(SfWildVoidFight) => ModelDb.Encounter<SfWildVoidFight>(),
        nameof(SfFinchThreeFight) => ModelDb.Encounter<SfFinchThreeFight>(),
        nameof(SfImpPairFight) => ModelDb.Encounter<SfImpPairFight>(),
        nameof(SfStepGuardFight) => ModelDb.Encounter<SfStepGuardFight>(),
        nameof(SfTrialCourtFight) => ModelDb.Encounter<SfTrialCourtFight>(),
        nameof(SfEchoFourFight) => ModelDb.Encounter<SfEchoFourFight>(),
        nameof(SfSteleFight) => ModelDb.Encounter<SfSteleFight>(),
        nameof(SfInfinityFight) => ModelDb.Encounter<SfInfinityFight>(),
        nameof(SfExecutionFight) => ModelDb.Encounter<SfExecutionFight>(),
        nameof(SfFlameGuardFight) => ModelDb.Encounter<SfFlameGuardFight>(),
        nameof(SfFailedPairFight) => ModelDb.Encounter<SfFailedPairFight>(),
        nameof(SfCoatPairFight) => ModelDb.Encounter<SfCoatPairFight>(),
        nameof(SfInkTrioFight) => ModelDb.Encounter<SfInkTrioFight>(),
        nameof(SfFaePairFight) => ModelDb.Encounter<SfFaePairFight>(),
        nameof(SfFaeFourFight) => ModelDb.Encounter<SfFaeFourFight>(),
        nameof(SfFaeTrialFight) => ModelDb.Encounter<SfFaeTrialFight>(),
        nameof(SfEchoWindFight) => ModelDb.Encounter<SfEchoWindFight>(),
        nameof(SfEchoFireFight) => ModelDb.Encounter<SfEchoFireFight>(),
        nameof(SfEchoEarthFight) => ModelDb.Encounter<SfEchoEarthFight>(),
        nameof(SfSmallIcicleFight) => ModelDb.Encounter<SfSmallIcicleFight>(),
        nameof(SfSmallRodFight) => ModelDb.Encounter<SfSmallRodFight>(),
        nameof(SfSmallGunFight) => ModelDb.Encounter<SfSmallGunFight>(),
        nameof(SfSmallStoneFight) => ModelDb.Encounter<SfSmallStoneFight>(),
        nameof(SfSmallFlameFight) => ModelDb.Encounter<SfSmallFlameFight>(),
        nameof(SfSmallShadowFight) => ModelDb.Encounter<SfSmallShadowFight>(),
        nameof(SfSmallShadeFight) => ModelDb.Encounter<SfSmallShadeFight>(),
        _ => null
    };
}

public sealed class SfScrapImp() : FoundryMonster("scrap_imp");
public sealed class SfScrapPress() : FoundryMonster("scrap_press");
public sealed class SfFrostFae() : FoundryMonster("frost_fae");
public sealed class SfFrostMass() : FoundryMonster("frost_mass");
public sealed class SfColdBot() : FoundryMonster("cold_bot");
public sealed class SfFrostKing() : FoundryMonster("frost_king");
public sealed class SfPermafrost() : FoundryMonster("permafrost");
public sealed class SfIcicle() : FoundryMonster("icicle");
public sealed class SfArmBot() : FoundryMonster("arm_bot");
public sealed class SfTriForge() : FoundryMonster("tri_forge");
public sealed class SfMotherSeven() : FoundryMonster("mother_seven");
public sealed class SfAssemblyRed() : FoundryMonster("assembly_red");
public sealed class SfAssemblyBlue() : FoundryMonster("assembly_blue");
public sealed class SfSparkFae() : FoundryMonster("spark_fae");
public sealed class SfSparkMass() : FoundryMonster("spark_mass");
public sealed class SfRodForge() : FoundryMonster("rod_forge");
public sealed class SfRod() : FoundryMonster("rod");
public sealed class SfSparkKing() : FoundryMonster("spark_king");
public sealed class SfVoltCoil() : FoundryMonster("volt_coil");
public sealed class SfBombCoil() : FoundryMonster("bomb_coil");
public sealed class SfSawBug() : FoundryMonster("saw_bug");
public sealed class SfShieldCar() : FoundryMonster("shield_car");
public sealed class SfSlaughter() : FoundryMonster("slaughter");
public sealed class SfCulture() : FoundryMonster("culture");
public sealed class SfCopyDummy() : FoundryMonster("copy_dummy");
public sealed class SfChimera() : FoundryMonster("chimera");
public sealed class SfTwinRed() : FoundryMonster("twin_red");
public sealed class SfTwinGreen() : FoundryMonster("twin_green");
public sealed class SfStoneFinch() : FoundryMonster("stone_finch");
public sealed class SfStairDog() : FoundryMonster("stair_dog");
public sealed class SfGraveImp() : FoundryMonster("grave_imp");
public sealed class SfDoorWard() : FoundryMonster("door_ward");
public sealed class SfCourtClerk() : FoundryMonster("court_clerk");
public sealed class SfEchoWisp() : FoundryMonster("echo_wisp");
public sealed class SfSteleTop() : FoundryMonster("stele_top");
public sealed class SfSteleMid() : FoundryMonster("stele_mid");
public sealed class SfSteleFoot() : FoundryMonster("stele_foot");
public sealed class SfMobius() : FoundryMonster("mobius");
public sealed class SfCandlePage() : FoundryMonster("candle_page");
public sealed class SfFlameAxe() : FoundryMonster("flame_axe");
public sealed class SfFlameArmor() : FoundryMonster("flame_armor");
public sealed class SfFizz() : FoundryMonster("fizz");
public sealed class SfFume() : FoundryMonster("fume");
public sealed class SfPotionTable() : FoundryMonster("potion_table");
public sealed class SfLabCoat() : FoundryMonster("lab_coat");
public sealed class SfBalance() : FoundryMonster("balance");
public sealed class SfAlchForge() : FoundryMonster("alch_forge");
public sealed class SfSpringShell() : FoundryMonster("spring_shell");
public sealed class SfRiverOtter() : FoundryMonster("river_otter");
public sealed class SfBoneWhale() : FoundryMonster("bone_whale");
public sealed class SfWhaleEcho() : FoundryMonster("whale_echo");
public sealed class SfFaeGuard() : FoundryMonster("fae_guard");
public sealed class SfWildIce() : FoundryMonster("wild_ice");
public sealed class SfWildThunder() : FoundryMonster("wild_thunder");
public sealed class SfWildSea() : FoundryMonster("wild_sea");
public sealed class SfWildWave() : FoundryMonster("wild_wave");
public sealed class SfWildDark() : FoundryMonster("wild_dark");
public sealed class SfWildIceKing() : FoundryMonster("wild_ice_king");
public sealed class SfWildSparkKing() : FoundryMonster("wild_spark_king");
public sealed class SfWildSeaKing() : FoundryMonster("wild_sea_king");
public sealed class SfWildDarkKing() : FoundryMonster("wild_dark_king");
public sealed class SfWildCold() : FoundryMonster("wild_cold");
public sealed class SfWildBolt() : FoundryMonster("wild_bolt");
public sealed class SfWildVoid() : FoundryMonster("wild_void");
public sealed class SfEchoWind() : FoundryMonster("echo_wind");
public sealed class SfEchoFire() : FoundryMonster("echo_fire");
public sealed class SfEchoEarth() : FoundryMonster("echo_earth");
public sealed class SfSmallIcicle() : FoundryMonster("small_icicle");
public sealed class SfSmallRod() : FoundryMonster("small_rod");
public sealed class SfSmallGun() : FoundryMonster("small_gun");
public sealed class SfSmallStone() : FoundryMonster("small_stone");
public sealed class SfSmallFlame() : FoundryMonster("small_flame");
public sealed class SfSmallShadow() : FoundryMonster("small_shadow");
public sealed class SfSmallShade() : FoundryMonster("small_shade");

public sealed class SfScrapImpFight() : ForestEncounter<SfScrapImp>(RoomType.Monster);

public sealed class SfScrapPressFight() : ForestEncounter<SfScrapPress>(RoomType.Elite);

public sealed class SfFrostFaeFight() : ForestEncounter<SfFrostFae>(RoomType.Monster);

public sealed class SfFrostMassFight() : ForestEncounter<SfFrostMass>(RoomType.Monster);

public sealed class SfColdBotFight() : ForestEncounter<SfColdBot>(RoomType.Monster);

public sealed class SfFrostKingFight() : WasteGroup("冰精灵王",RoomType.Elite,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFrostKing>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfIcicle>()];
}

public sealed class SfPermafrostFight() : ForestEncounter<SfPermafrost>(RoomType.Boss);

public sealed class SfIcicleFight() : ForestEncounter<SfIcicle>(RoomType.Elite);

public sealed class SfArmBotFight() : ForestEncounter<SfArmBot>(RoomType.Monster);

public sealed class SfTriForgeFight() : WasteGroup("元素构造体",RoomType.Elite,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfTriForge>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfAirElemental>(), ModelDb.Monster<SfFlameMass>(), ModelDb.Monster<SfClayMass>(), ModelDb.Monster<SfWildWave>(), ModelDb.Monster<SfWildCold>(), ModelDb.Monster<SfWildBolt>(), ModelDb.Monster<SfWildVoid>()];
}

public sealed class SfMotherSevenFight() : WasteGroup("第七装配母机",RoomType.Boss,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfMotherSeven>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfAssemblyRed>(), ModelDb.Monster<SfAssemblyBlue>(), ModelDb.Monster<Zapbot>(), ModelDb.Monster<Stabbot>(), ModelDb.Monster<Guardbot>(), ModelDb.Monster<Noisebot>()];
}

public sealed class SfAssemblyRedFight() : ForestEncounter<SfAssemblyRed>(RoomType.Boss);

public sealed class SfAssemblyBlueFight() : ForestEncounter<SfAssemblyBlue>(RoomType.Boss);

public sealed class SfSparkFaeFight() : ForestEncounter<SfSparkFae>(RoomType.Monster);

public sealed class SfSparkMassFight() : ForestEncounter<SfSparkMass>(RoomType.Monster);

public sealed class SfRodForgeFight() : WasteGroup("引雷构造体",RoomType.Elite,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfRodForge>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfRod>()];
}

public sealed class SfRodFight() : ForestEncounter<SfRod>(RoomType.Elite);

public sealed class SfSparkKingFight() : WasteGroup("雷精灵王",RoomType.Boss,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfSparkKing>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfVoltCoil>(), ModelDb.Monster<SfBombCoil>()];
}

public sealed class SfVoltCoilFight() : ForestEncounter<SfVoltCoil>(RoomType.Boss);

public sealed class SfBombCoilFight() : ForestEncounter<SfBombCoil>(RoomType.Boss);

public sealed class SfSawBugFight() : ForestEncounter<SfSawBug>(RoomType.Monster);

public sealed class SfShieldCarFight() : ForestEncounter<SfShieldCar>(RoomType.Monster);

public sealed class SfSlaughterFight() : ForestEncounter<SfSlaughter>(RoomType.Boss);

public sealed class SfCultureFight() : ForestEncounter<SfCulture>(RoomType.Monster);

public sealed class SfCopyDummyFight() : ForestEncounter<SfCopyDummy>(RoomType.Monster);

public sealed class SfChimeraFight() : ForestEncounter<SfChimera>(RoomType.Monster);

public sealed class SfTwinRedFight() : ForestEncounter<SfTwinRed>(RoomType.Elite);

public sealed class SfTwinGreenFight() : ForestEncounter<SfTwinGreen>(RoomType.Elite);

public sealed class SfJunkPairFight() : WasteGroup("拾荒机仆",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfScrapImp>(), ModelDb.Monster<SfScrapImp>()];
}

public sealed class SfBoxTeamFight() : WasteGroup("构装协作组",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<PunchConstruct>(), ModelDb.Monster<CubexConstruct>(), ModelDb.Monster<CubexConstruct>()];
}

public sealed class SfIceThreeFight() : WasteGroup("冰精灵群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFrostFae>(), ModelDb.Monster<SfFrostFae>(), ModelDb.Monster<SfFrostFae>()];
}

public sealed class SfIcePairFight() : WasteGroup("冰元素与双翼",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFrostMass>(), ModelDb.Monster<SfFrostFae>(), ModelDb.Monster<SfFrostFae>()];
}

public sealed class SfIceLineFight() : WasteGroup("冷凝队列",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFrostMass>(), ModelDb.Monster<SfColdBot>(), ModelDb.Monster<SfFrostFae>()];
}

public sealed class SfPatrolFight() : WasteGroup("机器人巡逻队",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<Zapbot>(), ModelDb.Monster<Stabbot>(), ModelDb.Monster<Guardbot>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<Zapbot>(), ModelDb.Monster<Stabbot>(), ModelDb.Monster<Guardbot>(), ModelDb.Monster<Noisebot>()];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() => FoundryRoster.Form("patrol");
}

public sealed class SfVoltThreeFight() : WasteGroup("雷精灵群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfSparkFae>(), ModelDb.Monster<SfSparkFae>(), ModelDb.Monster<SfSparkFae>()];
}

public sealed class SfCulturePairFight() : WasteGroup("逃逸培养团",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfCulture>(), ModelDb.Monster<SfCulture>()];
}

public sealed class SfTwinsFight() : WasteGroup("未编号的双生体",RoomType.Elite,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfTwinRed>(), ModelDb.Monster<SfTwinGreen>()];
}

public sealed class SfStoneFinchFight() : ForestEncounter<SfStoneFinch>(RoomType.Monster);

public sealed class SfStairDogFight() : ForestEncounter<SfStairDog>(RoomType.Monster);

public sealed class SfGraveImpFight() : ForestEncounter<SfGraveImp>(RoomType.Monster);

public sealed class SfDoorWardFight() : ForestEncounter<SfDoorWard>(RoomType.Elite);

public sealed class SfCourtClerkFight() : ForestEncounter<SfCourtClerk>(RoomType.Elite);

public sealed class SfEchoWispFight() : ForestEncounter<SfEchoWisp>(RoomType.Monster);

public sealed class SfSteleTopFight() : ForestEncounter<SfSteleTop>(RoomType.Elite);

public sealed class SfSteleMidFight() : ForestEncounter<SfSteleMid>(RoomType.Elite);

public sealed class SfSteleFootFight() : ForestEncounter<SfSteleFoot>(RoomType.Elite);

public sealed class SfMobiusFight() : ForestEncounter<SfMobius>(RoomType.Boss);

public sealed class SfCandlePageFight() : ForestEncounter<SfCandlePage>(RoomType.Monster);

public sealed class SfFlameAxeFight() : ForestEncounter<SfFlameAxe>(RoomType.Monster);

public sealed class SfFlameArmorFight() : ForestEncounter<SfFlameArmor>(RoomType.Monster);

public sealed class SfFizzFight() : ForestEncounter<SfFizz>(RoomType.Monster);

public sealed class SfFumeFight() : ForestEncounter<SfFume>(RoomType.Monster);

public sealed class SfPotionTableFight() : ForestEncounter<SfPotionTable>(RoomType.Monster);

public sealed class SfLabCoatFight() : ForestEncounter<SfLabCoat>(RoomType.Monster);

public sealed class SfBalanceFight() : ForestEncounter<SfBalance>(RoomType.Elite);

public sealed class SfAlchForgeFight() : ForestEncounter<SfAlchForge>(RoomType.Boss);

public sealed class SfSpringShellFight() : ForestEncounter<SfSpringShell>(RoomType.Monster);

public sealed class SfRiverOtterFight() : ForestEncounter<SfRiverOtter>(RoomType.Monster);

public sealed class SfBoneWhaleFight() : ForestEncounter<SfBoneWhale>(RoomType.Elite);

public sealed class SfWhaleEchoFight() : ForestEncounter<SfWhaleEcho>(RoomType.Boss);

public sealed class SfFaeGuardFight() : WasteGroup("圣所守卫",RoomType.Elite,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFaeGuard>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfAirElemental>(), ModelDb.Monster<SfFlameMass>(), ModelDb.Monster<SfClayMass>(), ModelDb.Monster<SfWildWave>(), ModelDb.Monster<SfWildCold>(), ModelDb.Monster<SfWildBolt>(), ModelDb.Monster<SfWildVoid>()];
}

public sealed class SfWildIceFight() : ForestEncounter<SfWildIce>(RoomType.Monster);

public sealed class SfWildThunderFight() : ForestEncounter<SfWildThunder>(RoomType.Monster);

public sealed class SfWildSeaFight() : ForestEncounter<SfWildSea>(RoomType.Monster);

public sealed class SfWildWaveFight() : ForestEncounter<SfWildWave>(RoomType.Monster);

public sealed class SfWildDarkFight() : ForestEncounter<SfWildDark>(RoomType.Monster);

public sealed class SfWildIceKingFight() : ForestEncounter<SfWildIceKing>(RoomType.Boss);

public sealed class SfWildSparkKingFight() : ForestEncounter<SfWildSparkKing>(RoomType.Boss);

public sealed class SfWildSeaKingFight() : ForestEncounter<SfWildSeaKing>(RoomType.Boss);

public sealed class SfWildDarkKingFight() : ForestEncounter<SfWildDarkKing>(RoomType.Boss);

public sealed class SfWildColdFight() : ForestEncounter<SfWildCold>(RoomType.Monster);

public sealed class SfWildBoltFight() : ForestEncounter<SfWildBolt>(RoomType.Monster);

public sealed class SfWildVoidFight() : ForestEncounter<SfWildVoid>(RoomType.Monster);

public sealed class SfFinchThreeFight() : WasteGroup("啄碑雀",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfStoneFinch>(), ModelDb.Monster<SfStoneFinch>(), ModelDb.Monster<SfStoneFinch>()];
}

public sealed class SfImpPairFight() : WasteGroup("冥灯小鬼",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGraveImp>(), ModelDb.Monster<SfGraveImp>()];
}

public sealed class SfStepGuardFight() : WasteGroup("巡阶组合",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfStairDog>(), ModelDb.Monster<SfGraveImp>()];
}

public sealed class SfTrialCourtFight() : WasteGroup("无人出席的审判",RoomType.Boss,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<ScrollOfBiting>(), ModelDb.Monster<ScrollOfBiting>(), ModelDb.Monster<ScrollOfBiting>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<OwlMagistrate>(), ModelDb.Monster<SfCourtClerk>()];
}

public sealed class SfEchoFourFight() : WasteGroup("走廊回声",RoomType.Monster,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfEchoWisp>(), ModelDb.Monster<SfEchoWisp>(), ModelDb.Monster<SfEchoWisp>(), ModelDb.Monster<SfEchoWisp>()];
}

public sealed class SfSteleFight() : WasteGroup("被遗忘的石碑",RoomType.Elite,6)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfSteleTop>(), ModelDb.Monster<SfSteleMid>(), ModelDb.Monster<SfSteleFoot>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfEchoWisp>(), ModelDb.Monster<TheLost>(), ModelDb.Monster<TheForgotten>()];
    protected override string ScenePath => ForestMonster.ArtRoot+"stele.tscn";
}

public sealed class SfInfinityFight() : WasteGroup("无尽回廊",RoomType.Boss,8)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfMobius>(), ModelDb.Monster<SfMobius>(), ModelDb.Monster<SfMobius>(), ModelDb.Monster<SfMobius>(), ModelDb.Monster<SfMobius>(), ModelDb.Monster<SfMobius>(), ModelDb.Monster<SfMobius>(), ModelDb.Monster<SfMobius>()];
    protected override string ScenePath => ForestMonster.ArtRoot+"infinity.tscn";
}

public sealed class SfExecutionFight() : WasteGroup("行刑队",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFlameAxe>(), ModelDb.Monster<SfFlameAxe>(), ModelDb.Monster<SfFlameArmor>()];
}

public sealed class SfFlameGuardFight() : WasteGroup("守炬队",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFlameArmor>(), ModelDb.Monster<SfFlameArmor>(), ModelDb.Monster<SfFlameAxe>()];
}

public sealed class SfFailedPairFight() : WasteGroup("失败的炼金构造体",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFizz>(), ModelDb.Monster<SfFume>()];
}

public sealed class SfCoatPairFight() : WasteGroup("无主的白袍",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLabCoat>(), ModelDb.Monster<SfLabCoat>()];
}

public sealed class SfInkTrioFight() : WasteGroup("墨灵",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<Inklet>(), ModelDb.Monster<Inklet>(), ModelDb.Monster<Inklet>()];
}

public sealed class SfFaePairFight() : WasteGroup("双生精灵",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfBreezeWisp>(), ModelDb.Monster<SfWildIce>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfBreezeWisp>(), ModelDb.Monster<SfFlameFae>(), ModelDb.Monster<SfClayFae>(), ModelDb.Monster<SfWildSea>(), ModelDb.Monster<SfWildIce>(), ModelDb.Monster<SfWildThunder>(), ModelDb.Monster<SfWildDark>()];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() => FoundryRoster.Form("fae_pair");
}

public sealed class SfFaeFourFight() : WasteGroup("元素共鸣",RoomType.Monster,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfBreezeWisp>(), ModelDb.Monster<SfWildIce>(), ModelDb.Monster<SfAirElemental>(), ModelDb.Monster<SfWildCold>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfBreezeWisp>(), ModelDb.Monster<SfFlameFae>(), ModelDb.Monster<SfClayFae>(), ModelDb.Monster<SfWildSea>(), ModelDb.Monster<SfWildIce>(), ModelDb.Monster<SfWildThunder>(), ModelDb.Monster<SfWildDark>(), ModelDb.Monster<SfAirElemental>(), ModelDb.Monster<SfFlameMass>(), ModelDb.Monster<SfClayMass>(), ModelDb.Monster<SfWildWave>(), ModelDb.Monster<SfWildCold>(), ModelDb.Monster<SfWildBolt>(), ModelDb.Monster<SfWildVoid>()];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() => FoundryRoster.Form("fae_four");
}

public sealed class SfFaeTrialFight() : WasteGroup("精灵族试炼",RoomType.Boss,16)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfWildIceKing>(), ModelDb.Monster<SfWildSeaKing>(), ModelDb.Monster<SfWildSparkKing>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfEchoWind>(), ModelDb.Monster<SfEchoFire>(), ModelDb.Monster<SfEchoEarth>(), ModelDb.Monster<SfWildSeaKing>(), ModelDb.Monster<SfWildIceKing>(), ModelDb.Monster<SfWildSparkKing>(), ModelDb.Monster<SfWildDarkKing>(), ModelDb.Monster<SfSmallIcicle>(), ModelDb.Monster<SfSmallRod>(), ModelDb.Monster<SfSmallGun>(), ModelDb.Monster<SfSmallStone>(), ModelDb.Monster<SfSmallFlame>(), ModelDb.Monster<SfSmallShadow>(), ModelDb.Monster<SfSmallShade>()];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() => FoundryRoster.Form("fae_trial");
    protected override string ScenePath => ForestMonster.ArtRoot+"fae_trial.tscn";
}

public sealed class SfEchoWindFight() : ForestEncounter<SfEchoWind>(RoomType.Monster);

public sealed class SfEchoFireFight() : ForestEncounter<SfEchoFire>(RoomType.Monster);

public sealed class SfEchoEarthFight() : ForestEncounter<SfEchoEarth>(RoomType.Monster);

public sealed class SfSmallIcicleFight() : ForestEncounter<SfSmallIcicle>(RoomType.Monster);

public sealed class SfSmallRodFight() : ForestEncounter<SfSmallRod>(RoomType.Monster);

public sealed class SfSmallGunFight() : ForestEncounter<SfSmallGun>(RoomType.Monster);

public sealed class SfSmallStoneFight() : ForestEncounter<SfSmallStone>(RoomType.Monster);

public sealed class SfSmallFlameFight() : ForestEncounter<SfSmallFlame>(RoomType.Monster);

public sealed class SfSmallShadowFight() : ForestEncounter<SfSmallShadow>(RoomType.Monster);

public sealed class SfSmallShadeFight() : ForestEncounter<SfSmallShade>(RoomType.Monster);
