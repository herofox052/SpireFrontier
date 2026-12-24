using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.Rooms;

namespace SpireFrontier;

internal static class BurrowLineup
{
    internal static EncounterModel? Resolve(string? name) => name switch
    {
        nameof(SfDrumTadFight) => ModelDb.Encounter<SfDrumTadFight>(),
        nameof(SfDrumToadFight) => ModelDb.Encounter<SfDrumToadFight>(),
        nameof(SfChoirNewtFight) => ModelDb.Encounter<SfChoirNewtFight>(),
        nameof(SfThreadlingFight) => ModelDb.Encounter<SfThreadlingFight>(),
        nameof(SfShroudMothFight) => ModelDb.Encounter<SfShroudMothFight>(),
        nameof(SfCoffinWeaverFight) => ModelDb.Encounter<SfCoffinWeaverFight>(),
        nameof(SfLoomMotherFight) => ModelDb.Encounter<SfLoomMotherFight>(),
        nameof(SfWhitePodFight) => ModelDb.Encounter<SfWhitePodFight>(),
        nameof(SfClayFaeFight) => ModelDb.Encounter<SfClayFaeFight>(),
        nameof(SfClayMassFight) => ModelDb.Encounter<SfClayMassFight>(),
        nameof(SfStoneGuardFight) => ModelDb.Encounter<SfStoneGuardFight>(),
        nameof(SfClayKingFight) => ModelDb.Encounter<SfClayKingFight>(),
        nameof(SfTerraformFight) => ModelDb.Encounter<SfTerraformFight>(),
        nameof(SfPurplePodFight) => ModelDb.Encounter<SfPurplePodFight>(),
        nameof(SfMutantGrubFight) => ModelDb.Encounter<SfMutantGrubFight>(),
        nameof(SfShellMothFight) => ModelDb.Encounter<SfShellMothFight>(),
        nameof(SfWhiteWispFight) => ModelDb.Encounter<SfWhiteWispFight>(),
        nameof(SfSpinyPackFight) => ModelDb.Encounter<SfSpinyPackFight>(),
        nameof(SfGrubThreeFight) => ModelDb.Encounter<SfGrubThreeFight>(),
        nameof(SfDrumPairFight) => ModelDb.Encounter<SfDrumPairFight>(),
        nameof(SfToadNestFight) => ModelDb.Encounter<SfToadNestFight>(),
        nameof(SfSilkThreeFight) => ModelDb.Encounter<SfSilkThreeFight>(),
        nameof(SfWidowMothFight) => ModelDb.Encounter<SfWidowMothFight>(),
        nameof(SfClayThreeFight) => ModelDb.Encounter<SfClayThreeFight>(),
        nameof(SfClayPairFight) => ModelDb.Encounter<SfClayPairFight>(),
        nameof(SfClayWallFight) => ModelDb.Encounter<SfClayWallFight>(),
        nameof(SfSandRatFight) => ModelDb.Encounter<SfSandRatFight>(),
        nameof(SfSunVultureFight) => ModelDb.Encounter<SfSunVultureFight>(),
        nameof(SfDuneSnakeFight) => ModelDb.Encounter<SfDuneSnakeFight>(),
        nameof(SfAntLionFight) => ModelDb.Encounter<SfAntLionFight>(),
        nameof(SfTimeMistFight) => ModelDb.Encounter<SfTimeMistFight>(),
        nameof(SfBackDialFight) => ModelDb.Encounter<SfBackDialFight>(),
        nameof(SfTomorrowFight) => ModelDb.Encounter<SfTomorrowFight>(),
        nameof(SfYesterdayFight) => ModelDb.Encounter<SfYesterdayFight>(),
        nameof(SfMaskGolemFight) => ModelDb.Encounter<SfMaskGolemFight>(),
        nameof(SfMaskSoulFight) => ModelDb.Encounter<SfMaskSoulFight>(),
        nameof(SfMaskIdolFight) => ModelDb.Encounter<SfMaskIdolFight>(),
        nameof(SfCannonLizardFight) => ModelDb.Encounter<SfCannonLizardFight>(),
        nameof(SfStandardBearerFight) => ModelDb.Encounter<SfStandardBearerFight>(),
        nameof(SfSunSniperFight) => ModelDb.Encounter<SfSunSniperFight>(),
        nameof(SfDewFrogFight) => ModelDb.Encounter<SfDewFrogFight>(),
        nameof(SfToxinBirdFight) => ModelDb.Encounter<SfToxinBirdFight>(),
        nameof(SfToxinViperFight) => ModelDb.Encounter<SfToxinViperFight>(),
        nameof(SfLakeTurtleFight) => ModelDb.Encounter<SfLakeTurtleFight>(),
        nameof(SfGlassSpiderFight) => ModelDb.Encounter<SfGlassSpiderFight>(),
        nameof(SfMirrorLizardFight) => ModelDb.Encounter<SfMirrorLizardFight>(),
        nameof(SfGlassMothFight) => ModelDb.Encounter<SfGlassMothFight>(),
        nameof(SfCrystalMantisFight) => ModelDb.Encounter<SfCrystalMantisFight>(),
        nameof(SfPrismDrakeFight) => ModelDb.Encounter<SfPrismDrakeFight>(),
        nameof(SfShardMirrorFight) => ModelDb.Encounter<SfShardMirrorFight>(),
        nameof(SfFlameFaeFight) => ModelDb.Encounter<SfFlameFaeFight>(),
        nameof(SfFlameMassFight) => ModelDb.Encounter<SfFlameMassFight>(),
        nameof(SfLiveTorchFight) => ModelDb.Encounter<SfLiveTorchFight>(),
        nameof(SfKilnGuardFight) => ModelDb.Encounter<SfKilnGuardFight>(),
        nameof(SfFlameKingFight) => ModelDb.Encounter<SfFlameKingFight>(),
        nameof(SfBlazeMassFight) => ModelDb.Encounter<SfBlazeMassFight>(),
        nameof(SfMirageBladeFight) => ModelDb.Encounter<SfMirageBladeFight>(),
        nameof(SfTorchChildFight) => ModelDb.Encounter<SfTorchChildFight>(),
        nameof(SfMirrorLeftFight) => ModelDb.Encounter<SfMirrorLeftFight>(),
        nameof(SfMirrorRightFight) => ModelDb.Encounter<SfMirrorRightFight>(),
        nameof(SfMirrorFireFight) => ModelDb.Encounter<SfMirrorFireFight>(),
        nameof(SfMirrorEarthFight) => ModelDb.Encounter<SfMirrorEarthFight>(),
        nameof(SfRatPairFight) => ModelDb.Encounter<SfRatPairFight>(),
        nameof(SfVultureRatsFight) => ModelDb.Encounter<SfVultureRatsFight>(),
        nameof(SfDuneHuntFight) => ModelDb.Encounter<SfDuneHuntFight>(),
        nameof(SfTwoTimesFight) => ModelDb.Encounter<SfTwoTimesFight>(),
        nameof(SfMaskPairFight) => ModelDb.Encounter<SfMaskPairFight>(),
        nameof(SfGunPairFight) => ModelDb.Encounter<SfGunPairFight>(),
        nameof(SfFlagPairFight) => ModelDb.Encounter<SfFlagPairFight>(),
        nameof(SfGateShotFight) => ModelDb.Encounter<SfGateShotFight>(),
        nameof(SfGateSquadFight) => ModelDb.Encounter<SfGateSquadFight>(),
        nameof(SfDewPairFight) => ModelDb.Encounter<SfDewPairFight>(),
        nameof(SfBirdPairFight) => ModelDb.Encounter<SfBirdPairFight>(),
        nameof(SfOasisPairFight) => ModelDb.Encounter<SfOasisPairFight>(),
        nameof(SfGlassPairFight) => ModelDb.Encounter<SfGlassPairFight>(),
        nameof(SfMirrorPairFight) => ModelDb.Encounter<SfMirrorPairFight>(),
        nameof(SfFlareThreeFight) => ModelDb.Encounter<SfFlareThreeFight>(),
        nameof(SfFlarePairFight) => ModelDb.Encounter<SfFlarePairFight>(),
        nameof(SfFlareTorchFight) => ModelDb.Encounter<SfFlareTorchFight>(),
        _ => null
    };
}

public sealed class SfDrumTad() : BurrowMonster("drum_tad");
public sealed class SfDrumToad() : BurrowMonster("drum_toad");
public sealed class SfChoirNewt() : BurrowMonster("choir_newt");
public sealed class SfThreadling() : BurrowMonster("threadling");
public sealed class SfShroudMoth() : BurrowMonster("shroud_moth");
public sealed class SfCoffinWeaver() : BurrowMonster("coffin_weaver");
public sealed class SfLoomMother() : BurrowMonster("loom_mother");
public sealed class SfWhitePod() : BurrowMonster("white_pod");
public sealed class SfClayFae() : BurrowMonster("clay_fae");
public sealed class SfClayMass() : BurrowMonster("clay_mass");
public sealed class SfStoneGuard() : BurrowMonster("stone_guard");
public sealed class SfClayKing() : BurrowMonster("clay_king");
public sealed class SfTerraform() : BurrowMonster("terraform");
public sealed class SfPurplePod() : BurrowMonster("purple_pod");
public sealed class SfMutantGrub() : BurrowMonster("mutant_grub");
public sealed class SfShellMoth() : BurrowMonster("shell_moth");
public sealed class SfWhiteWisp() : BurrowMonster("white_wisp");
public sealed class SfSandRat() : BurrowMonster("sand_rat");
public sealed class SfSunVulture() : BurrowMonster("sun_vulture");
public sealed class SfDuneSnake() : BurrowMonster("dune_snake");
public sealed class SfAntLion() : BurrowMonster("ant_lion");
public sealed class SfTimeMist() : BurrowMonster("time_mist");
public sealed class SfBackDial() : BurrowMonster("back_dial");
public sealed class SfTomorrow() : BurrowMonster("tomorrow");
public sealed class SfYesterday() : BurrowMonster("yesterday");
public sealed class SfMaskGolem() : BurrowMonster("mask_golem");
public sealed class SfMaskSoul() : BurrowMonster("mask_soul");
public sealed class SfMaskIdol() : BurrowMonster("mask_idol");
public sealed class SfCannonLizard() : BurrowMonster("cannon_lizard");
public sealed class SfStandardBearer() : BurrowMonster("standard_bearer");
public sealed class SfSunSniper() : BurrowMonster("sun_sniper");
public sealed class SfDewFrog() : BurrowMonster("dew_frog");
public sealed class SfToxinBird() : BurrowMonster("toxin_bird");
public sealed class SfToxinViper() : BurrowMonster("toxin_viper");
public sealed class SfLakeTurtle() : BurrowMonster("lake_turtle");
public sealed class SfGlassSpider() : BurrowMonster("glass_spider");
public sealed class SfMirrorLizard() : BurrowMonster("mirror_lizard");
public sealed class SfGlassMoth() : BurrowMonster("glass_moth");
public sealed class SfCrystalMantis() : BurrowMonster("crystal_mantis");
public sealed class SfPrismDrake() : BurrowMonster("prism_drake");
public sealed class SfShardMirror() : BurrowMonster("shard_mirror");
public sealed class SfFlameFae() : BurrowMonster("flame_fae");
public sealed class SfFlameMass() : BurrowMonster("flame_mass");
public sealed class SfLiveTorch() : BurrowMonster("live_torch");
public sealed class SfKilnGuard() : BurrowMonster("kiln_guard");
public sealed class SfFlameKing() : BurrowMonster("flame_king");
public sealed class SfBlazeMass() : BurrowMonster("blaze_mass");
public sealed class SfMirageBlade() : BurrowMonster("mirage_blade");
public sealed class SfTorchChild() : BurrowMonster("torch_child");
public sealed class SfMirrorLeft() : BurrowMonster("mirror_left");
public sealed class SfMirrorRight() : BurrowMonster("mirror_right");
public sealed class SfMirrorFire() : BurrowMonster("mirror_fire");
public sealed class SfMirrorEarth() : BurrowMonster("mirror_earth");

public sealed class SfDrumTadFight() : ForestEncounter<SfDrumTad>(RoomType.Monster);

public sealed class SfDrumToadFight() : ForestEncounter<SfDrumToad>(RoomType.Elite);

public sealed class SfChoirNewtFight() : ForestEncounter<SfChoirNewt>(RoomType.Boss);

public sealed class SfThreadlingFight() : ForestEncounter<SfThreadling>(RoomType.Monster);

public sealed class SfShroudMothFight() : ForestEncounter<SfShroudMoth>(RoomType.Monster);

public sealed class SfCoffinWeaverFight() : ForestEncounter<SfCoffinWeaver>(RoomType.Elite);

public sealed class SfLoomMotherFight() : WasteGroup("悬茧蛛母",RoomType.Boss,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLoomMother>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfWhitePod>(), ModelDb.Monster<SfPurplePod>(), ModelDb.Monster<SfWhiteWisp>()];
    protected override string ScenePath => ForestMonster.ArtRoot+"loom_mother.tscn";
}

public sealed class SfWhitePodFight() : ForestEncounter<SfWhitePod>(RoomType.Boss);

public sealed class SfClayFaeFight() : ForestEncounter<SfClayFae>(RoomType.Monster);

public sealed class SfClayMassFight() : ForestEncounter<SfClayMass>(RoomType.Monster);

public sealed class SfStoneGuardFight() : ForestEncounter<SfStoneGuard>(RoomType.Monster);

public sealed class SfClayKingFight() : WasteGroup("土精灵王",RoomType.Elite,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfClayKing>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfStoneGuard>()];
}

public sealed class SfTerraformFight() : ForestEncounter<SfTerraform>(RoomType.Boss);

public sealed class SfPurplePodFight() : ForestEncounter<SfPurplePod>(RoomType.Boss);

public sealed class SfMutantGrubFight() : ForestEncounter<SfMutantGrub>(RoomType.Monster);

public sealed class SfShellMothFight() : ForestEncounter<SfShellMoth>(RoomType.Monster);

public sealed class SfWhiteWispFight() : ForestEncounter<SfWhiteWisp>(RoomType.Monster);

public sealed class SfSpinyPackFight() : WasteGroup("蟾蜍群",RoomType.Elite,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SpinyToad>(), ModelDb.Monster<SpinyToad>(), ModelDb.Monster<SpinyToad>()];
}

public sealed class SfGrubThreeFight() : WasteGroup("蛀虫群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfMutantGrub>(), ModelDb.Monster<SfMutantGrub>(), ModelDb.Monster<SfMutantGrub>()];
}

public sealed class SfDrumPairFight() : WasteGroup("鼓囊蝌蚪",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDrumTad>(), ModelDb.Monster<SfDrumTad>()];
}

public sealed class SfToadNestFight() : WasteGroup("共生鼓囊蟾蜍",RoomType.Elite,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDrumToad>(), ModelDb.Monster<SfDrumTad>(), ModelDb.Monster<SfDrumTad>()];
    protected override string ScenePath => ForestMonster.ArtRoot+"toad_nest.tscn";
}

public sealed class SfSilkThreeFight() : WasteGroup("垂丝幼蛛",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfThreadling>(), ModelDb.Monster<SfThreadling>(), ModelDb.Monster<SfThreadling>()];
}

public sealed class SfWidowMothFight() : WasteGroup("裹尸蛾与黑寡妇",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfWidow>(), ModelDb.Monster<SfShroudMoth>()];
}

public sealed class SfClayThreeFight() : WasteGroup("土精灵群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfClayFae>(), ModelDb.Monster<SfClayFae>(), ModelDb.Monster<SfClayFae>()];
}

public sealed class SfClayPairFight() : WasteGroup("土元素与土精灵",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfClayMass>(), ModelDb.Monster<SfClayFae>(), ModelDb.Monster<SfClayFae>()];
}

public sealed class SfClayWallFight() : WasteGroup("岩墙",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfClayMass>(), ModelDb.Monster<SfStoneGuard>()];
}

public sealed class SfSandRatFight() : ForestEncounter<SfSandRat>(RoomType.Monster);

public sealed class SfSunVultureFight() : ForestEncounter<SfSunVulture>(RoomType.Monster);

public sealed class SfDuneSnakeFight() : ForestEncounter<SfDuneSnake>(RoomType.Monster);

public sealed class SfAntLionFight() : ForestEncounter<SfAntLion>(RoomType.Elite);

public sealed class SfTimeMistFight() : ForestEncounter<SfTimeMist>(RoomType.Monster);

public sealed class SfBackDialFight() : ForestEncounter<SfBackDial>(RoomType.Monster);

public sealed class SfTomorrowFight() : ForestEncounter<SfTomorrow>(RoomType.Elite);

public sealed class SfYesterdayFight() : ForestEncounter<SfYesterday>(RoomType.Elite);

public sealed class SfMaskGolemFight() : ForestEncounter<SfMaskGolem>(RoomType.Monster);

public sealed class SfMaskSoulFight() : ForestEncounter<SfMaskSoul>(RoomType.Monster);

public sealed class SfMaskIdolFight() : ForestEncounter<SfMaskIdol>(RoomType.Boss);

public sealed class SfCannonLizardFight() : ForestEncounter<SfCannonLizard>(RoomType.Monster);

public sealed class SfStandardBearerFight() : ForestEncounter<SfStandardBearer>(RoomType.Monster);

public sealed class SfSunSniperFight() : ForestEncounter<SfSunSniper>(RoomType.Elite);

public sealed class SfDewFrogFight() : ForestEncounter<SfDewFrog>(RoomType.Monster);

public sealed class SfToxinBirdFight() : ForestEncounter<SfToxinBird>(RoomType.Monster);

public sealed class SfToxinViperFight() : ForestEncounter<SfToxinViper>(RoomType.Monster);

public sealed class SfLakeTurtleFight() : ForestEncounter<SfLakeTurtle>(RoomType.Boss);

public sealed class SfGlassSpiderFight() : ForestEncounter<SfGlassSpider>(RoomType.Monster);

public sealed class SfMirrorLizardFight() : ForestEncounter<SfMirrorLizard>(RoomType.Monster);

public sealed class SfGlassMothFight() : ForestEncounter<SfGlassMoth>(RoomType.Monster);

public sealed class SfCrystalMantisFight() : ForestEncounter<SfCrystalMantis>(RoomType.Elite);

public sealed class SfPrismDrakeFight() : WasteGroup("万花镜龙",RoomType.Boss,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfPrismDrake>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfMirrorLeft>(), ModelDb.Monster<SfMirrorRight>(), ModelDb.Monster<SfMirrorFire>(), ModelDb.Monster<SfMirrorEarth>()];
    protected override string ScenePath => ForestMonster.ArtRoot+"prism_drake.tscn";
}

public sealed class SfShardMirrorFight() : ForestEncounter<SfShardMirror>(RoomType.Boss);

public sealed class SfFlameFaeFight() : ForestEncounter<SfFlameFae>(RoomType.Monster);

public sealed class SfFlameMassFight() : ForestEncounter<SfFlameMass>(RoomType.Monster);

public sealed class SfLiveTorchFight() : ForestEncounter<SfLiveTorch>(RoomType.Monster);

public sealed class SfKilnGuardFight() : WasteGroup("焚燃构造体",RoomType.Elite,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfKilnGuard>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfTorchChild>()];
}

public sealed class SfFlameKingFight() : WasteGroup("火精灵王",RoomType.Boss,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFlameKing>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfBlazeMass>()];
}

public sealed class SfBlazeMassFight() : ForestEncounter<SfBlazeMass>(RoomType.Boss);

public sealed class SfMirageBladeFight() : ForestEncounter<SfMirageBlade>(RoomType.Elite);

public sealed class SfTorchChildFight() : ForestEncounter<SfTorchChild>(RoomType.Elite);

public sealed class SfMirrorLeftFight() : ForestEncounter<SfMirrorLeft>(RoomType.Boss);

public sealed class SfMirrorRightFight() : ForestEncounter<SfMirrorRight>(RoomType.Boss);

public sealed class SfMirrorFireFight() : ForestEncounter<SfMirrorFire>(RoomType.Boss);

public sealed class SfMirrorEarthFight() : ForestEncounter<SfMirrorEarth>(RoomType.Boss);

public sealed class SfRatPairFight() : WasteGroup("沙鼠",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfSandRat>(), ModelDb.Monster<SfSandRat>()];
}

public sealed class SfVultureRatsFight() : WasteGroup("觅食",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfSunVulture>(), ModelDb.Monster<SfSandRat>(), ModelDb.Monster<SfSandRat>()];
}

public sealed class SfDuneHuntFight() : WasteGroup("沙丘食链",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDuneSnake>(), ModelDb.Monster<SfSunVulture>(), ModelDb.Monster<SfSandRat>()];
}

public sealed class SfTwoTimesFight() : WasteGroup("过去与未来",RoomType.Elite,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfTomorrow>(), ModelDb.Monster<SfYesterday>()];
}

public sealed class SfMaskPairFight() : WasteGroup("寄面游魂与盗面石像",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfMaskGolem>(), ModelDb.Monster<SfMaskSoul>()];
}

public sealed class SfGunPairFight() : WasteGroup("驮炮蜥",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfCannonLizard>(), ModelDb.Monster<SfCannonLizard>()];
}

public sealed class SfFlagPairFight() : WasteGroup("掌旗官与炮手",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfStandardBearer>(), ModelDb.Monster<TurretOperator>()];
}

public sealed class SfGateShotFight() : WasteGroup("余晖神射手",RoomType.Elite,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfSunSniper>(), ModelDb.Monster<LivingShield>()];
}

public sealed class SfGateSquadFight() : WasteGroup("守关小队",RoomType.Boss,5)
{
    // Native shields keep their full height. Stagger the rear line between their intent columns.
    protected override string ScenePath => ForestMonster.ArtRoot+"gate_squad.tscn";
    protected override MonsterModel[] Seats => [ModelDb.Monster<LivingShield>(), ModelDb.Monster<LivingShield>(), ModelDb.Monster<TurretOperator>(), ModelDb.Monster<SfCannonLizard>(), ModelDb.Monster<SfStandardBearer>()];
}

public sealed class SfDewPairFight() : WasteGroup("露珠跳蛙",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDewFrog>(), ModelDb.Monster<SfDewFrog>()];
}

public sealed class SfBirdPairFight() : WasteGroup("蓄毒伯劳",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfToxinBird>(), ModelDb.Monster<SfToxinBird>()];
}

public sealed class SfOasisPairFight() : WasteGroup("岩蛇与伯劳",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfToxinViper>(), ModelDb.Monster<SfToxinBird>()];
}

public sealed class SfGlassPairFight() : WasteGroup("琉璃跳蛛",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGlassSpider>(), ModelDb.Monster<SfGlassSpider>()];
}

public sealed class SfMirrorPairFight() : WasteGroup("折光双影",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGlassMoth>(), ModelDb.Monster<SfMirrorLizard>()];
}

public sealed class SfFlareThreeFight() : WasteGroup("火精灵群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFlameFae>(), ModelDb.Monster<SfFlameFae>(), ModelDb.Monster<SfFlameFae>()];
}

public sealed class SfFlarePairFight() : WasteGroup("火元素与火精灵",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFlameMass>(), ModelDb.Monster<SfFlameMass>(), ModelDb.Monster<SfFlameFae>()];
}

public sealed class SfFlareTorchFight() : WasteGroup("火元素与火炬",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfFlameMass>(), ModelDb.Monster<SfLiveTorch>(), ModelDb.Monster<SfLiveTorch>()];
}
