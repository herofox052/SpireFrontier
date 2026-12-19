using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.Rooms;

namespace SpireFrontier;

internal static class HarborLineup
{
    internal static EncounterModel? Resolve(string? name) => name switch
    {
        nameof(SfTideSpriteFight) => ModelDb.Encounter<SfTideSpriteFight>(),
        nameof(SfTideElementalFight) => ModelDb.Encounter<SfTideElementalFight>(),
        nameof(SfJiaoPupFight) => ModelDb.Encounter<SfJiaoPupFight>(),
        nameof(SfJadeJiaoFight) => ModelDb.Encounter<SfJadeJiaoFight>(),
        nameof(SfOceanSpiritFight) => ModelDb.Encounter<SfOceanSpiritFight>(),
        nameof(SfLureFishFight) => ModelDb.Encounter<SfLureFishFight>(),
        nameof(SfGloomElementalFight) => ModelDb.Encounter<SfGloomElementalFight>(),
        nameof(SfUmbraOrcaFight) => ModelDb.Encounter<SfUmbraOrcaFight>(),
        nameof(SfAbyssMusselFight) => ModelDb.Encounter<SfAbyssMusselFight>(),
        nameof(SfDeepKrakenFight) => ModelDb.Encounter<SfDeepKrakenFight>(),
        nameof(SfDrownedSailorFight) => ModelDb.Encounter<SfDrownedSailorFight>(),
        nameof(SfCutlassOctopusFight) => ModelDb.Encounter<SfCutlassOctopusFight>(),
        nameof(SfLostDiverFight) => ModelDb.Encounter<SfLostDiverFight>(),
        nameof(SfVortexGuardFight) => ModelDb.Encounter<SfVortexGuardFight>(),
        nameof(SfVortexEngineFight) => ModelDb.Encounter<SfVortexEngineFight>(),
        nameof(SfSpinnerPair) => ModelDb.Encounter<SfSpinnerPair>(),
        nameof(SfJiaoDuo) => ModelDb.Encounter<SfJiaoDuo>(),
        nameof(SfJiaoSchool) => ModelDb.Encounter<SfJiaoSchool>(),
        nameof(SfTwinTide) => ModelDb.Encounter<SfTwinTide>(),
        nameof(SfTwinGloom) => ModelDb.Encounter<SfTwinGloom>(),
        nameof(SfSailorPair) => ModelDb.Encounter<SfSailorPair>(),
        nameof(SfWreckCrew) => ModelDb.Encounter<SfWreckCrew>(),
        nameof(SfAbyssCrew) => ModelDb.Encounter<SfAbyssCrew>(),
        nameof(SfDiverPair) => ModelDb.Encounter<SfDiverPair>(),
        _ => null
    };
}

public sealed class SfTideSprite() : ForestMonster("tide_sprite");
public sealed class SfTideSpriteFight() : ForestEncounter<SfTideSprite>(RoomType.Monster);

public sealed class SfTideElemental() : ForestMonster("tide_elemental");
public sealed class SfTideElementalFight() : ForestEncounter<SfTideElemental>(RoomType.Monster);

public sealed class SfJiaoPup() : ForestMonster("jiao_pup");
public sealed class SfJiaoPupFight() : ForestEncounter<SfJiaoPup>(RoomType.Monster);

public sealed class SfJadeJiao() : ForestMonster("jade_jiao");
public sealed class SfJadeJiaoFight() : ForestEncounter<SfJadeJiao>(RoomType.Elite)
{
    protected override string ScenePath => ForestMonster.ArtRoot+"jiao_pool.tscn";
    public override IEnumerable<MonsterModel> AllPossibleMonsters => [ModelDb.Monster<SfJadeJiao>(),ModelDb.Monster<SfJiaoPup>()];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() =>
        [(ModelDb.Monster<SfJadeJiao>().ToMutable(),"Jiao")];
}

public sealed class SfOceanSpirit() : ForestMonster("ocean_spirit");
public sealed class SfOceanSpiritFight() : ForestEncounter<SfOceanSpirit>(RoomType.Boss);

public sealed class SfLureFish() : ForestMonster("lure_fish");
public sealed class SfLureFishFight() : ForestEncounter<SfLureFish>(RoomType.Monster);

public sealed class SfGloomElemental() : ForestMonster("gloom_elemental");
public sealed class SfGloomElementalFight() : ForestEncounter<SfGloomElemental>(RoomType.Monster);

public sealed class SfUmbraOrca() : ForestMonster("umbra_orca");
public sealed class SfUmbraOrcaFight() : ForestEncounter<SfUmbraOrca>(RoomType.Monster);

public sealed class SfAbyssMussel() : ForestMonster("abyss_mussel");
public sealed class SfAbyssMusselFight() : ForestEncounter<SfAbyssMussel>(RoomType.Elite);

public sealed class SfDeepKraken() : ForestMonster("deep_kraken");
public sealed class SfDeepKrakenFight() : ForestEncounter<SfDeepKraken>(RoomType.Boss);

public sealed class SfDrownedSailor() : ForestMonster("drowned_sailor");
public sealed class SfDrownedSailorFight() : ForestEncounter<SfDrownedSailor>(RoomType.Monster);

public sealed class SfCutlassOctopus() : ForestMonster("cutlass_octopus");
public sealed class SfCutlassOctopusFight() : ForestEncounter<SfCutlassOctopus>(RoomType.Monster);

public sealed class SfLostDiver() : ForestMonster("lost_diver");
public sealed class SfLostDiverFight() : ForestEncounter<SfLostDiver>(RoomType.Monster);

public sealed class SfVortexGuard() : ForestMonster("vortex_guard");
public sealed class SfVortexGuardFight() : ForestEncounter<SfVortexGuard>(RoomType.Elite);

public sealed class SfVortexEngine() : ForestMonster("vortex_engine");
public sealed class SfVortexEngineFight() : ForestEncounter<SfVortexEngine>(RoomType.Boss);

public sealed class SfSpinnerPair() : Formation("双螺守泵",RoomType.Elite)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SludgeSpinner>(), ModelDb.Monster<SludgeSpinner>()];
}

public sealed class SfJiaoDuo() : Formation("幼蛟双生")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfJiaoPup>(), ModelDb.Monster<SfJiaoPup>()];
}

public sealed class SfJiaoSchool() : Formation("幼蛟群")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfJiaoPup>(), ModelDb.Monster<SfJiaoPup>(), ModelDb.Monster<SfJiaoPup>(), ModelDb.Monster<SfJiaoPup>()];
}

public sealed class SfTwinTide() : Formation("双生水元素")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfTideElemental>(), ModelDb.Monster<SfTideElemental>()];
}

public sealed class SfTwinGloom() : Formation("双生暗元素")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfGloomElemental>(), ModelDb.Monster<SfGloomElemental>()];
}

public sealed class SfSailorPair() : Formation("沉舟水手")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDrownedSailor>(), ModelDb.Monster<SfDrownedSailor>()];
}

public sealed class SfWreckCrew() : Formation("夺船恶客")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDrownedSailor>(), ModelDb.Monster<SfDrownedSailor>(), ModelDb.Monster<SfCutlassOctopus>()];
}

public sealed class SfAbyssCrew() : Formation("迷航船员")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfDrownedSailor>(), ModelDb.Monster<SfCutlassOctopus>(), ModelDb.Monster<SfLostDiver>()];
}

public sealed class SfDiverPair() : Formation("失联潜队")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfLostDiver>(), ModelDb.Monster<SfLostDiver>()];
}
