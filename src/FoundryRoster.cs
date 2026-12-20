using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.ValueProps;

using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;

namespace SpireFrontier;


[HarmonyPatch]
internal static class FoundryRoster
{
    internal static readonly string[] Elements=["wind","fire","earth","water","ice","volt","dark"];
    private static readonly string[] Cores=["wind","fire_core","earth_core","water_core","ice_core","volt_core","dark_core"];
    private static MonsterModel[] Sprites=>[ModelDb.Monster<SfBreezeWisp>(),ModelDb.Monster<SfFlameFae>(),ModelDb.Monster<SfClayFae>(),ModelDb.Monster<SfWildSea>(),ModelDb.Monster<SfWildIce>(),ModelDb.Monster<SfWildThunder>(),ModelDb.Monster<SfWildDark>()];
    internal static MonsterModel[] Masses=>[ModelDb.Monster<SfAirElemental>(),ModelDb.Monster<SfFlameMass>(),ModelDb.Monster<SfClayMass>(),ModelDb.Monster<SfWildWave>(),ModelDb.Monster<SfWildCold>(),ModelDb.Monster<SfWildBolt>(),ModelDb.Monster<SfWildVoid>()];
    internal static MonsterModel[] Kings=>[ModelDb.Monster<SfEchoWind>(),ModelDb.Monster<SfEchoFire>(),ModelDb.Monster<SfEchoEarth>(),ModelDb.Monster<SfWildSeaKing>(),ModelDb.Monster<SfWildIceKing>(),ModelDb.Monster<SfWildSparkKing>(),ModelDb.Monster<SfWildDarkKing>()];
    internal static MonsterModel[] Bots=>[ModelDb.Monster<Zapbot>(),ModelDb.Monster<Stabbot>(),ModelDb.Monster<Guardbot>(),ModelDb.Monster<Noisebot>()];
    internal static int[] Order(int n=7)
    {
        int[] values=Enumerable.Range(0,n).ToArray();
        new Random(unchecked((int)(EngineSession.Current?.FormationSeed??0))).Shuffle(values.AsSpan());
        return values;
    }
    internal static IReadOnlyList<(MonsterModel,string?)> Form(string type)
    {
        var p=Order();
        IEnumerable<MonsterModel> seats=type switch {
            "patrol"=>Order(4).Take(3).Select(i=>Bots[i]),
            "fae_trial"=>p.Take(3).Select(i=>Kings[i]),
            "fae_pair"=>p.Take(2).Select(i=>Sprites[i]),
            _=>p.Take(2).Select(i=>Sprites[i]).Concat(p.Take(2).Select(i=>Masses[i]))
        };
        return seats.Select((m,i)=>(m.ToMutable(),(string?)("Seat"+i))).ToArray();
    }

    [HarmonyPostfix,HarmonyPatch(typeof(Hook),nameof(Hook.AfterCreatureAddedToCombat))]
    private static void Notice(Creature creature,ref Task __result)
    {
        if(EngineSession.Current is not {IsReplica:false,Region:"factory" or "ruins"} s || creature.Monster==null)return;
        Mark(s,creature);
        if(IsMachine(creature))
            __result=Grant(__result,creature);
    }
    internal static bool IsMachine(Creature c)=>c.Monster is Guardbot or Zapbot or Stabbot or Noisebot or CubexConstruct or Fabricator or GlobeHead or Axebot or MechaKnight or BattleFriendV1 or BattleFriendV2 or BattleFriendV3;
    internal static void Mark(EngineSession s,Creature creature)
    {
        if(creature.Monster is not {} m)return;
        s._seen.Add(m is ForestMonster actor?actor.Key:m.Id.Entry.ToLowerInvariant());
        if(creature.CombatState?.Encounter is SfFaeTrialFight or SfFaePairFight or SfFaeFourFight or SfFaeGuardFight)
        {
            var id=Array.FindIndex(Kings,k=>k.Id==m.Id);
            if(id<0)id=Array.FindIndex(Sprites,k=>k.Id==m.Id);
            if(id<0 && m is SfFaeGuard)id=Order()[0];
            if(id>=0)s._seen.Add("essence_"+Cores[id]);
        }
    }
    private static async Task Grant(Task old,Creature creature){await old;await Constructs.Grant(creature);}

    [HarmonyPrefix,HarmonyPatch(typeof(Guardbot),"GuardMove")]
    private static bool Guard(Guardbot __instance,ref Task __result)
    {
        if(EngineSession.Current is not {IsReplica:false,Region:"factory"} ||
            __instance.Creature.CombatState?.Encounter is not (SfPatrolFight or SfMotherSevenFight))return true;
        __result=Protect(__instance.Creature);
        return false;
    }
    private static async Task Protect(Creature bot)
    {
        var target=bot.CombatState!.Enemies.Where(c=>c.IsAlive && c!=bot).MinBy(c=>c.CurrentHp)??bot;
        await CreatureCmd.GainBlock(target,9,ValueProp.Move,null);
    }

    private sealed class Sequence
    {
        internal int Wave=1,Next=3;
        internal readonly HashSet<Creature> Lost=[];
    }
    private static readonly ConditionalWeakTable<ICombatState,Sequence> Sequences=new();
    [HarmonyPostfix,HarmonyPatch(typeof(Hook),nameof(Hook.AfterDeath))]
    private static void Loss(ICombatState? combatState,Creature creature,bool wasRemovalPrevented,ref Task __result)
    {
        if(EngineSession.Current is {IsReplica:false,Region:"factory" or "ruins"} && combatState!=null && !wasRemovalPrevented && creature.IsEnemy)
            __result=Advance(__result,combatState,creature);
    }
    private static async Task Advance(Task previous,ICombatState state,Creature fallen)
    {
        await previous;
        var seq=Sequences.GetValue(state,_=>new());
        if(!seq.Lost.Add(fallen))return;
        async Task<Creature> Spawn(MonsterModel m,string? slot)=>await CreatureCmd.Add(m.ToMutable(),state,CombatSide.Enemy,slot);
        if(state.Encounter is SfTrialCourtFight && !state.Enemies.Any(c=>c.IsAlive) && seq.Wave<3)
        {
            seq.Wave++;
            await Spawn(ModelDb.Monster<ScrollOfBiting>(),"Seat0");
            if(seq.Wave==2)await Spawn(ModelDb.Monster<OwlMagistrate>(),"Seat1");
            else
            {
                await Spawn(ModelDb.Monster<ScrollOfBiting>(),"Seat1");
                await Spawn(ModelDb.Monster<SfCourtClerk>(),"Seat2");
            }
        }
        if(state.Encounter is SfSteleFight && fallen.Monster is SfSteleTop or SfSteleMid or SfSteleFoot)
        {
            async Task Boost(MonsterModel model,string slot)
            {
                var c=await Spawn(model,slot);
                c.SetMaxHpInternal(Math.Ceiling(c.MaxHp*1.2m));
                c.SetCurrentHpInternal(c.MaxHp);
                await PowerCmd.Apply<SfRecall>(new ThrowingPlayerChoiceContext(),c,1,c,null);
            }
            if(fallen.Monster is SfSteleTop)
            {
                await Boost(ModelDb.Monster<SfEchoWisp>(),"Seat3");
                await Boost(ModelDb.Monster<SfEchoWisp>(),"Seat4");
            }
            else if(fallen.Monster is SfSteleMid)await Boost(ModelDb.Monster<TheLost>(),"Seat5");
            else await Boost(ModelDb.Monster<TheForgotten>(),"Seat2");
        }
        if(state.Encounter is SfFaeTrialFight && fallen.Monster is FoundryMonster king && king.King && seq.Next<7)
            await Spawn(Kings[Order()[seq.Next++]],fallen.SlotName);
        if(state.Encounter is SfTwinsFight)
        {
            var other=state.Enemies.FirstOrDefault(c=>c!=fallen && c.IsAlive);
            if(other!=null)await CreatureCmd.Kill(other,force:true);
        }
        foreach(var enemy in state.Enemies.Select(c=>c.Monster).OfType<FoundryMonster>().Where(m=>m.Creature.IsAlive).ToArray())
            enemy.Loss(fallen);
    }
    // One native Damage call is one hit. Coalesce only the pair within that
    // call. A subsequent hit from the very same attack gets its own roll.
}

[HarmonyPatch]
internal static class TwinDamage
{
    [HarmonyTargetMethod]
    private static System.Reflection.MethodBase DamageOverload()=>
        typeof(CreatureCmd).GetMethods().Single(m=>m.Name==nameof(CreatureCmd.Damage) &&
            m.GetParameters()[1].ParameterType==typeof(IEnumerable<DamageTargetData>));
    [HarmonyPrefix]
    private static void Share(ref IEnumerable<DamageTargetData>? targetData)
    {
        if(EngineSession.Current is not {Region:"factory",IsReplica:false} || targetData==null)return;
        var pair=targetData.ToArray();
        if(pair.Length<2 || !pair.Any(c=>c.target.Monster is SfTwinRed) || !pair.Any(c=>c.target.Monster is SfTwinGreen))return;
        targetData=pair.Where(c=>c.target.Monster is not FoundryMonster {Twin:true} t || t.Growing).ToArray();
    }
}
public sealed class SfRecall():FoundryPower("loop","回廊回声","攻击和格挡提高20%。");
