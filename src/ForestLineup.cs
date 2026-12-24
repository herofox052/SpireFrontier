using MegaCrit.Sts2.Core.Models.Monsters;
using BaseLib.Abstracts;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Rooms;

namespace SpireFrontier;

// Explicit IDs keep encounters out of the normal act generator and its bestiary.
internal static class ForestLineup
{
    internal static EncounterModel? Resolve(string? name) => name switch
    {
        nameof(SfLampFight) => ModelDb.Encounter<SfLampFight>(),
        nameof(SfFirstTideFight) => ModelDb.Encounter<SfFirstTideFight>(),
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
        nameof(SfFlyconidSolo) => ModelDb.Encounter<SfFlyconidSolo>(),
        nameof(SfMawlerPack) => ModelDb.Encounter<SfMawlerPack>(),
        nameof(SfNibbitPair) => ModelDb.Encounter<SfNibbitPair>(),
        nameof(SfWispOak) => ModelDb.Encounter<SfWispOak>(),
        nameof(SfWispBear) => ModelDb.Encounter<SfWispBear>(),
        nameof(SfTwinAir) => ModelDb.Encounter<SfTwinAir>(),
        nameof(SfMarshTrio) => ModelDb.Encounter<SfMarshTrio>(),
        _ => FinaleRoster.Resolve(name??"") ?? FoundryLineup.Resolve(name) ?? BurrowLineup.Resolve(name) ?? AstralLineup.Resolve(name) ?? WasteLineup.Resolve(name) ?? HarborLineup.Resolve(name)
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
// Keep the original species for art and discovery. Each pair splits odd
// amounts between the two models so displayed intents and damage agree.
public abstract class SfSapling : ForestMonster
{
    private readonly WildSpec _half;
    protected SfSapling(int extra) : base("oak_walker")
    {
        var tree=WildSpec.For("oak_walker");
        _half=tree with
        {
            Name="幼树人", Size=170, Hp=(tree.Hp+extra)/2,
            Moves=tree.Moves.Select(m=>m with { Damage=(m.Damage+extra)/2, Block=(m.Block+extra)/2 }).ToArray()
        };
    }
    internal override WildSpec Spec => _half;
}
public sealed class SfLeftSapling() : SfSapling(0);
public sealed class SfRightSapling() : SfSapling(1);
public sealed class SfGroveWarden() : ForestMonster("grove_warden");
public sealed class SfGroveWardenFight() : ForestEncounter<SfGroveWarden>(RoomType.Boss)
{
    protected override string ScenePath => ForestMonster.ArtRoot+"grove_court.tscn";
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() =>
        [(ModelDb.Monster<SfGroveWarden>().ToMutable(),"Crown")];
}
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

// Give every seat its own mutable model, including duplicate species.
public abstract class Formation(string name, RoomType type=RoomType.Monster) : CustomEncounterModel(type,autoAdd:false), ILocalizationProvider
{
    protected abstract MonsterModel[] Seats { get; }
    internal int VisualCount => Seats.Length;
    public override bool IsValidForAct(ActModel act) => false;
    public override IEnumerable<MonsterModel> AllPossibleMonsters => Seats.Distinct();
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() =>
        Seats.Select(m=>(m.ToMutable(),(string?)null)).ToArray();
    public List<(string,string)> Localization => new EncounterLoc(name,"倒在了远征途中。");
}
public sealed class SfFlyconidSolo() : Formation("飞蝇菌子")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<Flyconid>()];
}
public sealed class SfMawlerPack() : Formation("强化蛮兽 ×2",RoomType.Elite)
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<Mawler>(), ModelDb.Monster<Mawler>()];
}
public sealed class SfNibbitPair() : Formation("小啃兽 ×2")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<Nibbit>(), ModelDb.Monster<Nibbit>()];
}
public sealed class SfWispOak() : Formation("风精灵与树人")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfBreezeWisp>(), ModelDb.Monster<SfOakWalker>()];
}
public sealed class SfWispBear() : Formation("风精灵与熊怪")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfBreezeWisp>(), ModelDb.Monster<SfBrambleBear>()];
}
public sealed class SfTwinAir() : Formation("风元素 ×2")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfAirElemental>(), ModelDb.Monster<SfAirElemental>()];
}
public sealed class SfMarshTrio() : Formation("尖牙蛇、蛤蟆与黑寡妇")
{
    protected override MonsterModel[] Seats => [ModelDb.Monster<SfViper>(), ModelDb.Monster<SfBogToad>(), ModelDb.Monster<SfWidow>()];
}
