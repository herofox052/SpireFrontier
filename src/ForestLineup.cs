using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Rooms;

namespace SpireFrontier;

// Explicit IDs keep encounters out of the normal act generator and its bestiary.
internal static class ForestLineup
{
    internal static EncounterModel? Resolve(string? name) => name switch
    {
        nameof(SfBreezeWispFight) => ModelDb.Encounter<SfBreezeWispFight>(),
        nameof(SfOakWalkerFight) => ModelDb.Encounter<SfOakWalkerFight>(),
        nameof(SfBrambleBearFight) => ModelDb.Encounter<SfBrambleBearFight>(),
        nameof(SfBlightOakFight) => ModelDb.Encounter<SfBlightOakFight>(),
        nameof(SfGroveWardenFight) => ModelDb.Encounter<SfGroveWardenFight>(),
        nameof(SfAirElementalFight) => ModelDb.Encounter<SfAirElementalFight>(),
        nameof(SfGaleSentinelFight) => ModelDb.Encounter<SfGaleSentinelFight>(),
        nameof(SfCycloneEngineFight) => ModelDb.Encounter<SfCycloneEngineFight>(),
        nameof(SfSylphCrownFight) => ModelDb.Encounter<SfSylphCrownFight>(),
        nameof(SfViperFight) => ModelDb.Encounter<SfViperFight>(),
        nameof(SfWidowFight) => ModelDb.Encounter<SfWidowFight>(),
        nameof(SfBogToadFight) => ModelDb.Encounter<SfBogToadFight>(),
        nameof(SfHuskCentipedeFight) => ModelDb.Encounter<SfHuskCentipedeFight>(),
        nameof(SfScorpionRegentFight) => ModelDb.Encounter<SfScorpionRegentFight>(),
        _ => null
    };
}

public sealed class SfBreezeWisp() : ForestMonster("breeze_wisp");
public sealed class SfBreezeWispFight() : ForestEncounter<SfBreezeWisp>(RoomType.Monster);
public sealed class SfOakWalker() : ForestMonster("oak_walker");
public sealed class SfOakWalkerFight() : ForestEncounter<SfOakWalker>(RoomType.Monster);
public sealed class SfBrambleBear() : ForestMonster("bramble_bear");
public sealed class SfBrambleBearFight() : ForestEncounter<SfBrambleBear>(RoomType.Monster);
public sealed class SfBlightOak() : ForestMonster("blight_oak");
public sealed class SfBlightOakFight() : ForestEncounter<SfBlightOak>(RoomType.Elite);
public sealed class SfGroveWarden() : ForestMonster("grove_warden");
public sealed class SfGroveWardenFight() : ForestEncounter<SfGroveWarden>(RoomType.Boss);
public sealed class SfAirElemental() : ForestMonster("air_elemental");
public sealed class SfAirElementalFight() : ForestEncounter<SfAirElemental>(RoomType.Monster);
public sealed class SfGaleSentinel() : ForestMonster("gale_sentinel");
public sealed class SfGaleSentinelFight() : ForestEncounter<SfGaleSentinel>(RoomType.Monster);
public sealed class SfCycloneEngine() : ForestMonster("cyclone_engine");
public sealed class SfCycloneEngineFight() : ForestEncounter<SfCycloneEngine>(RoomType.Elite);
public sealed class SfSylphCrown() : ForestMonster("sylph_crown");
public sealed class SfSylphCrownFight() : ForestEncounter<SfSylphCrown>(RoomType.Boss);
public sealed class SfViper() : ForestMonster("viper");
public sealed class SfViperFight() : ForestEncounter<SfViper>(RoomType.Monster);
public sealed class SfWidow() : ForestMonster("widow");
public sealed class SfWidowFight() : ForestEncounter<SfWidow>(RoomType.Monster);
public sealed class SfBogToad() : ForestMonster("bog_toad");
public sealed class SfBogToadFight() : ForestEncounter<SfBogToad>(RoomType.Monster);
public sealed class SfHuskCentipede() : ForestMonster("husk_centipede");
public sealed class SfHuskCentipedeFight() : ForestEncounter<SfHuskCentipede>(RoomType.Elite);
public sealed class SfScorpionRegent() : ForestMonster("scorpion_regent");
public sealed class SfScorpionRegentFight() : ForestEncounter<SfScorpionRegent>(RoomType.Boss);
