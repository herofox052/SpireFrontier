using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Rooms;

namespace SpireFrontier;

internal static class WasteLineup
{
    internal static EncounterModel? Resolve(string? name) => name switch
    {
        nameof(SfRotSkeletonFight) => ModelDb.Encounter<SfRotSkeletonFight>(),
        nameof(SfCurseTreeFight) => ModelDb.Encounter<SfCurseTreeFight>(),
        nameof(SfBoneWarriorFight) => ModelDb.Encounter<SfBoneWarriorFight>(),
        nameof(SfChaosCallerFight) => ModelDb.Encounter<SfChaosCallerFight>(),
        nameof(SfNightWatchFight) => ModelDb.Encounter<SfNightWatchFight>(),
        nameof(SfBoneLancerFight) => ModelDb.Encounter<SfBoneLancerFight>(),
        nameof(SfBoneArcherFight) => ModelDb.Encounter<SfBoneArcherFight>(),
        nameof(SfBoneSentryFight) => ModelDb.Encounter<SfBoneSentryFight>(),
        nameof(SfBoneGunnerFight) => ModelDb.Encounter<SfBoneGunnerFight>(),
        nameof(SfGunCaptainFight) => ModelDb.Encounter<SfGunCaptainFight>(),
        nameof(SfBoneKingFight) => ModelDb.Encounter<SfBoneKingFight>(),
        nameof(SfDarkFaeFight) => ModelDb.Encounter<SfDarkFaeFight>(),
        nameof(SfRavenGuardFight) => ModelDb.Encounter<SfRavenGuardFight>(),
        nameof(SfDuskKingFight) => ModelDb.Encounter<SfDuskKingFight>(),
        nameof(SfNightMachineFight) => ModelDb.Encounter<SfNightMachineFight>(),
        nameof(SfWardModuleFight) => ModelDb.Encounter<SfWardModuleFight>(),
        nameof(SfChargeModuleFight) => ModelDb.Encounter<SfChargeModuleFight>(),
        nameof(SfSlayModuleFight) => ModelDb.Encounter<SfSlayModuleFight>(),
        nameof(SfWalkerFight) => ModelDb.Encounter<SfWalkerFight>(),
        nameof(SfPlagueToadFight) => ModelDb.Encounter<SfPlagueToadFight>(),
        nameof(SfSickPitcherFight) => ModelDb.Encounter<SfSickPitcherFight>(),
        nameof(SfSchismBloomFight) => ModelDb.Encounter<SfSchismBloomFight>(),
        nameof(SfPlagueBishopFight) => ModelDb.Encounter<SfPlagueBishopFight>(),
        nameof(SfGraveGrubFight) => ModelDb.Encounter<SfGraveGrubFight>(),
        nameof(SfGiantHandFight) => ModelDb.Encounter<SfGiantHandFight>(),
        nameof(SfDoomVultureFight) => ModelDb.Encounter<SfDoomVultureFight>(),
        nameof(SfGiantSkullFight) => ModelDb.Encounter<SfGiantSkullFight>(),
        nameof(SfGiantHeartFight) => ModelDb.Encounter<SfGiantHeartFight>(),
        nameof(SfBoatWispFight) => ModelDb.Encounter<SfBoatWispFight>(),
        nameof(SfGiantShadeFight) => ModelDb.Encounter<SfGiantShadeFight>(),
        nameof(SfUnderSoldierFight) => ModelDb.Encounter<SfUnderSoldierFight>(),
        nameof(SfGhostSkiffFight) => ModelDb.Encounter<SfGhostSkiffFight>(),
        nameof(SfDeathEnvoyFight) => ModelDb.Encounter<SfDeathEnvoyFight>(),
        nameof(SfMutantHareFight) => ModelDb.Encounter<SfMutantHareFight>(),
        nameof(SfShadeWolfFight) => ModelDb.Encounter<SfShadeWolfFight>(),
        nameof(SfTaintedBearFight) => ModelDb.Encounter<SfTaintedBearFight>(),
        nameof(SfBlackGolemFight) => ModelDb.Encounter<SfBlackGolemFight>(),
        nameof(SfDarkBeaconFight) => ModelDb.Encounter<SfDarkBeaconFight>(),
        nameof(SfBuildingGolemFight) => ModelDb.Encounter<SfBuildingGolemFight>(),
        nameof(SfWasteElementalFight) => ModelDb.Encounter<SfWasteElementalFight>(),
        nameof(SfRotPairFight) => ModelDb.Encounter<SfRotPairFight>(),
        nameof(SfCursedPairFight) => ModelDb.Encounter<SfCursedPairFight>(),
        nameof(SfShieldLineFight) => ModelDb.Encounter<SfShieldLineFight>(),
        nameof(SfGunSquadFight) => ModelDb.Encounter<SfGunSquadFight>(),
        nameof(SfFaeTrioFight) => ModelDb.Encounter<SfFaeTrioFight>(),
        nameof(SfShadowPairFight) => ModelDb.Encounter<SfShadowPairFight>(),
        nameof(SfDuskTrinityFight) => ModelDb.Encounter<SfDuskTrinityFight>(),
        nameof(SfWalkerTrioFight) => ModelDb.Encounter<SfWalkerTrioFight>(),
        nameof(SfToadPairFight) => ModelDb.Encounter<SfToadPairFight>(),
        nameof(SfToadTrioFight) => ModelDb.Encounter<SfToadTrioFight>(),
        nameof(SfPlagueChoirFight) => ModelDb.Encounter<SfPlagueChoirFight>(),
        nameof(SfGrubPairFight) => ModelDb.Encounter<SfGrubPairFight>(),
        nameof(SfHandGrubsFight) => ModelDb.Encounter<SfHandGrubsFight>(),
        nameof(SfCarrionFlockFight) => ModelDb.Encounter<SfCarrionFlockFight>(),
        nameof(SfCarrionHandFight) => ModelDb.Encounter<SfCarrionHandFight>(),
        nameof(SfShadePairFight) => ModelDb.Encounter<SfShadePairFight>(),
        nameof(SfSoldierPairFight) => ModelDb.Encounter<SfSoldierPairFight>(),
        nameof(SfLastPatrolFight) => ModelDb.Encounter<SfLastPatrolFight>(),
        nameof(SfHareTrioFight) => ModelDb.Encounter<SfHareTrioFight>(),
        nameof(SfHarePackFight) => ModelDb.Encounter<SfHarePackFight>(),
        nameof(SfWolfPairFight) => ModelDb.Encounter<SfWolfPairFight>(),
        nameof(SfWolfPackFight) => ModelDb.Encounter<SfWolfPackFight>(),
        _ => null
    };
}

public sealed class SfRotSkeleton() : WasteMonster("rot_skeleton");
public sealed class SfCurseTree() : WasteMonster("curse_tree");
public sealed class SfBoneWarrior() : WasteMonster("bone_warrior");
public sealed class SfChaosCaller() : WasteMonster("chaos_caller");
public sealed class SfNightWatch() : WasteMonster("night_watch");
public sealed class SfBoneLancer() : WasteMonster("bone_lancer");
public sealed class SfBoneArcher() : WasteMonster("bone_archer");
public sealed class SfBoneSentry() : WasteMonster("bone_sentry");
public sealed class SfBoneGunner() : WasteMonster("bone_gunner");
public sealed class SfGunCaptain() : WasteMonster("gun_captain");
public sealed class SfBoneKing() : WasteMonster("bone_king");
public sealed class SfDarkFae() : WasteMonster("dark_fae");
public sealed class SfRavenGuard() : WasteMonster("raven_guard");
public sealed class SfDuskKing() : WasteMonster("dusk_king");
public sealed class SfNightMachine() : WasteMonster("night_machine");
public sealed class SfWardModule() : WasteMonster("ward_module");
public sealed class SfChargeModule() : WasteMonster("charge_module");
public sealed class SfSlayModule() : WasteMonster("slay_module");
public sealed class SfWalker() : WasteMonster("walker");
public sealed class SfPlagueToad() : WasteMonster("plague_toad");
public sealed class SfSickPitcher() : WasteMonster("sick_pitcher");
public sealed class SfSchismBloom() : WasteMonster("schism_bloom");
public sealed class SfPlagueBishop() : WasteMonster("plague_bishop");
public sealed class SfGraveGrub() : WasteMonster("grave_grub");
public sealed class SfGiantHand() : WasteMonster("giant_hand");
public sealed class SfDoomVulture() : WasteMonster("doom_vulture");
public sealed class SfGiantSkull() : WasteMonster("giant_skull");
public sealed class SfGiantHeart() : WasteMonster("giant_heart");
public sealed class SfBoatWisp() : WasteMonster("boat_wisp");
public sealed class SfGiantShade() : WasteMonster("giant_shade");
public sealed class SfUnderSoldier() : WasteMonster("under_soldier");
public sealed class SfGhostSkiff() : WasteMonster("ghost_skiff");
public sealed class SfDeathEnvoy() : WasteMonster("death_envoy");
public sealed class SfMutantHare() : WasteMonster("mutant_hare");
public sealed class SfShadeWolf() : WasteMonster("shade_wolf");
public sealed class SfTaintedBear() : WasteMonster("tainted_bear");
public sealed class SfBlackGolem() : WasteMonster("black_golem");
public sealed class SfDarkBeacon() : WasteMonster("dark_beacon");
public sealed class SfBuildingGolem() : WasteMonster("building_golem");
public sealed class SfWasteElemental() : WasteMonster("waste_elemental");

public abstract class WasteGroup(string title, RoomType room, int capacity) : Formation(title,room)
{
    protected override string ScenePath => ForestMonster.ArtRoot+$"waste{capacity}.tscn";
    internal string VisualScene => ScenePath;
    protected virtual MonsterModel[] Reserves => [];
    public override IEnumerable<MonsterModel> AllPossibleMonsters => Seats.Concat(Reserves).Distinct();
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() =>
        Seats.Select((m,i)=>(m.ToMutable(), (string?)$"Seat{i}")).ToArray();
}

public sealed class SfRotSkeletonFight() : ForestEncounter<SfRotSkeleton>(RoomType.Monster);

public sealed class SfCurseTreeFight() : ForestEncounter<SfCurseTree>(RoomType.Monster);

public sealed class SfBoneWarriorFight() : ForestEncounter<SfBoneWarrior>(RoomType.Monster);

public sealed class SfChaosCallerFight() : WasteGroup("混沌召唤师",RoomType.Elite,6)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfChaosCaller>(), ModelDb.Monster<SfRotSkeleton>(), ModelDb.Monster<SfRotSkeleton>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfBoneWarrior>(), ModelDb.Monster<SfBoneLancer>(), ModelDb.Monster<SfBoneArcher>()];
}

public sealed class SfNightWatchFight() : WasteGroup("腐朽骷髅守夜人",RoomType.Monster,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfNightWatch>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfBoneWarrior>(), ModelDb.Monster<SfBoneArcher>()];
}

public sealed class SfBoneLancerFight() : ForestEncounter<SfBoneLancer>(RoomType.Monster);

public sealed class SfBoneArcherFight() : ForestEncounter<SfBoneArcher>(RoomType.Monster);

public sealed class SfBoneSentryFight() : ForestEncounter<SfBoneSentry>(RoomType.Monster);

public sealed class SfBoneGunnerFight() : ForestEncounter<SfBoneGunner>(RoomType.Elite);

public sealed class SfGunCaptainFight() : ForestEncounter<SfGunCaptain>(RoomType.Monster);

public sealed class SfBoneKingFight() : WasteGroup("腐朽骷髅王",RoomType.Boss,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfBoneKing>(), ModelDb.Monster<SfBoneSentry>(), ModelDb.Monster<SfBoneSentry>()];
}

public sealed class SfDarkFaeFight() : ForestEncounter<SfDarkFae>(RoomType.Monster);

public sealed class SfRavenGuardFight() : ForestEncounter<SfRavenGuard>(RoomType.Monster);

public sealed class SfDuskKingFight() : WasteGroup("暗精灵王",RoomType.Elite,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDuskKing>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfDarkFae>(), ModelDb.Monster<SfWasteElemental>()];
}

public sealed class SfNightMachineFight() : WasteGroup("暗能量屠杀机器",RoomType.Boss,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfNightMachine>(), ModelDb.Monster<SfSlayModule>(), ModelDb.Monster<SfWardModule>(), ModelDb.Monster<SfChargeModule>(), ModelDb.Monster<SfSlayModule>()];
}

public sealed class SfWardModuleFight() : ForestEncounter<SfWardModule>(RoomType.Monster);

public sealed class SfChargeModuleFight() : ForestEncounter<SfChargeModule>(RoomType.Monster);

public sealed class SfSlayModuleFight() : ForestEncounter<SfSlayModule>(RoomType.Monster);

public sealed class SfWalkerFight() : ForestEncounter<SfWalker>(RoomType.Monster);

public sealed class SfPlagueToadFight() : ForestEncounter<SfPlagueToad>(RoomType.Monster);

public sealed class SfSickPitcherFight() : ForestEncounter<SfSickPitcher>(RoomType.Monster);

public sealed class SfSchismBloomFight() : ForestEncounter<SfSchismBloom>(RoomType.Elite);

public sealed class SfPlagueBishopFight() : WasteGroup("瘟疫主教",RoomType.Boss,8)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfPlagueBishop>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfWalker>(), ModelDb.Monster<SfPlagueToad>(), ModelDb.Monster<SfSickPitcher>(), ModelDb.Monster<SfSchismBloom>()];
}

public sealed class SfGraveGrubFight() : ForestEncounter<SfGraveGrub>(RoomType.Monster);

public sealed class SfGiantHandFight() : ForestEncounter<SfGiantHand>(RoomType.Monster);

public sealed class SfDoomVultureFight() : ForestEncounter<SfDoomVulture>(RoomType.Monster);

public sealed class SfGiantSkullFight() : ForestEncounter<SfGiantSkull>(RoomType.Elite);

public sealed class SfGiantHeartFight() : WasteGroup("复苏的巨人之心",RoomType.Boss,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGiantHeart>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfGiantSkull>(), ModelDb.Monster<SfGiantHand>()];
}

public sealed class SfBoatWispFight() : ForestEncounter<SfBoatWisp>(RoomType.Monster);

public sealed class SfGiantShadeFight() : ForestEncounter<SfGiantShade>(RoomType.Monster);

public sealed class SfUnderSoldierFight() : ForestEncounter<SfUnderSoldier>(RoomType.Monster);

public sealed class SfGhostSkiffFight() : WasteGroup("摆渡船",RoomType.Elite,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGhostSkiff>(), ModelDb.Monster<SfBoatWisp>(), ModelDb.Monster<SfBoatWisp>(), ModelDb.Monster<SfBoatWisp>()];
}

public sealed class SfDeathEnvoyFight() : WasteGroup("死神的传话人",RoomType.Boss,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDeathEnvoy>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfUnderSoldier>(), ModelDb.Monster<SfGiantShade>(), ModelDb.Monster<SfBoatWisp>()];
}

public sealed class SfMutantHareFight() : ForestEncounter<SfMutantHare>(RoomType.Monster);

public sealed class SfShadeWolfFight() : ForestEncounter<SfShadeWolf>(RoomType.Monster);

public sealed class SfTaintedBearFight() : ForestEncounter<SfTaintedBear>(RoomType.Monster);

public sealed class SfBlackGolemFight() : ForestEncounter<SfBlackGolem>(RoomType.Elite);

public sealed class SfDarkBeaconFight() : WasteGroup("充满暗能量的信标",RoomType.Boss,6)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDarkBeacon>(), ModelDb.Monster<SfBuildingGolem>()];
    protected override MonsterModel[] Reserves => [ModelDb.Monster<SfMutantHare>(), ModelDb.Monster<SfShadeWolf>(), ModelDb.Monster<SfTaintedBear>()];
}

public sealed class SfBuildingGolemFight() : ForestEncounter<SfBuildingGolem>(RoomType.Monster);

public sealed class SfWasteElementalFight() : ForestEncounter<SfWasteElemental>(RoomType.Monster);

public sealed class SfRotPairFight() : WasteGroup("腐朽骷髅双人组",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfRotSkeleton>(), ModelDb.Monster<SfRotSkeleton>()];
}

public sealed class SfCursedPairFight() : WasteGroup("枯骨林",RoomType.Monster,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfCurseTree>(), ModelDb.Monster<SfCurseTree>(), ModelDb.Monster<SfRotSkeleton>(), ModelDb.Monster<SfRotSkeleton>()];
}

public sealed class SfShieldLineFight() : WasteGroup("盾卫队",RoomType.Monster,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfRotSkeleton>(), ModelDb.Monster<SfBoneWarrior>(), ModelDb.Monster<SfBoneWarrior>(), ModelDb.Monster<SfCurseTree>()];
}

public sealed class SfGunSquadFight() : WasteGroup("腐朽骷髅神射手小队",RoomType.Elite,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGunCaptain>(), ModelDb.Monster<SfBoneGunner>(), ModelDb.Monster<SfBoneGunner>(), ModelDb.Monster<SfBoneGunner>()];
}

public sealed class SfFaeTrioFight() : WasteGroup("暗精灵小队",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDarkFae>(), ModelDb.Monster<SfDarkFae>(), ModelDb.Monster<SfDarkFae>()];
}

public sealed class SfShadowPairFight() : WasteGroup("双生暗元素",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfWasteElemental>(), ModelDb.Monster<SfWasteElemental>()];
}

public sealed class SfDuskTrinityFight() : WasteGroup("圣所守军",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDarkFae>(), ModelDb.Monster<SfWasteElemental>(), ModelDb.Monster<SfRavenGuard>()];
}

public sealed class SfWalkerTrioFight() : WasteGroup("行尸群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfWalker>(), ModelDb.Monster<SfWalker>(), ModelDb.Monster<SfWalker>()];
}

public sealed class SfToadPairFight() : WasteGroup("瘟疫蟾蜍双生",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfPlagueToad>(), ModelDb.Monster<SfPlagueToad>()];
}

public sealed class SfToadTrioFight() : WasteGroup("蛙群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfPlagueToad>(), ModelDb.Monster<SfPlagueToad>(), ModelDb.Monster<SfPlagueToad>()];
}

public sealed class SfPlagueChoirFight() : WasteGroup("染疫唱诗班",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfWalker>(), ModelDb.Monster<SfPlagueToad>(), ModelDb.Monster<SfSickPitcher>()];
}

public sealed class SfGrubPairFight() : WasteGroup("食腐虫群",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGraveGrub>(), ModelDb.Monster<SfGraveGrub>()];
}

public sealed class SfHandGrubsFight() : WasteGroup("腐食者",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGiantHand>(), ModelDb.Monster<SfGraveGrub>(), ModelDb.Monster<SfGraveGrub>()];
}

public sealed class SfCarrionFlockFight() : WasteGroup("食腐鸟群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDoomVulture>(), ModelDb.Monster<SfDoomVulture>(), ModelDb.Monster<SfGraveGrub>()];
}

public sealed class SfCarrionHandFight() : WasteGroup("巨掌栖巢",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDoomVulture>(), ModelDb.Monster<SfGiantHand>()];
}

public sealed class SfShadePairFight() : WasteGroup("双重怨魂",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGiantShade>(), ModelDb.Monster<SfGiantShade>()];
}

public sealed class SfSoldierPairFight() : WasteGroup("冥界哨兵",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfUnderSoldier>(), ModelDb.Monster<SfUnderSoldier>()];
}

public sealed class SfLastPatrolFight() : WasteGroup("冥河巡队",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfUnderSoldier>(), ModelDb.Monster<SfGiantShade>(), ModelDb.Monster<SfBoatWisp>()];
}

public sealed class SfHareTrioFight() : WasteGroup("变异野兔群",RoomType.Monster,3)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfMutantHare>(), ModelDb.Monster<SfMutantHare>(), ModelDb.Monster<SfMutantHare>()];
}

public sealed class SfHarePackFight() : WasteGroup("变异野兔大群",RoomType.Monster,5)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfMutantHare>(), ModelDb.Monster<SfMutantHare>(), ModelDb.Monster<SfMutantHare>(), ModelDb.Monster<SfMutantHare>(), ModelDb.Monster<SfMutantHare>()];
}

public sealed class SfWolfPairFight() : WasteGroup("双狼",RoomType.Monster,2)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfShadeWolf>(), ModelDb.Monster<SfShadeWolf>()];
}

public sealed class SfWolfPackFight() : WasteGroup("暗影狼群",RoomType.Monster,4)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfShadeWolf>(), ModelDb.Monster<SfShadeWolf>(), ModelDb.Monster<SfShadeWolf>(), ModelDb.Monster<SfShadeWolf>()];
}
