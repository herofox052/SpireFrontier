using System.Runtime.CompilerServices;
using BaseLib.Abstracts;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Commands.Builders;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

[Flags]
public enum ForestElement { Physical=0, Wind=1, Poison=2, Water=4, Dark=8, Doom=16, Light=32, Stardust=64, Earth=128, Fire=256, Ice=512, Volt=1024 }
public sealed record DamageMark(ForestElement Element, bool IsAttack);

// Attach provenance to the native result. Only the explicit attack branch can
// apply on-hit effects. Poison's unpowered damage is also used by other effects,
// so scope its type to the native poison callback rather than guessing from flags.
[HarmonyPatch]
public static class ForestDamage
{
    private static readonly AsyncLocal<Creature?> Ticking = new();
    private sealed record Bonus(Creature Source, Creature Target);
    private static readonly AsyncLocal<Bonus?> Extra = new();
    private static readonly ConditionalWeakTable<DamageResult,DamageMark> Marks = new();
    public static DamageMark Read(DamageResult result) => Marks.TryGetValue(result,out var mark)
        ? mark : new(ForestElement.Physical, result.Props.HasFlag(ValueProp.Move));

    [HarmonyPrefix, HarmonyPatch(typeof(PoisonPower), nameof(PoisonPower.Trigger))]
    private static void BeginTick(PoisonPower __instance, out Creature? __state)
    {
        __state = Ticking.Value;
        if (EngineSession.Active) Ticking.Value = __instance.Owner;
    }

    // Trigger is async. Its continuations capture the scope, callers do not.
    [HarmonyFinalizer, HarmonyPatch(typeof(PoisonPower), nameof(PoisonPower.Trigger))]
    private static void LeaveTick(Creature? __state) => Ticking.Value = __state;

    [HarmonyPrefix, HarmonyPatch(typeof(PoisonPower),nameof(PoisonPower.CalculateTotalDamageNextTurn))]
    private static void BeginPreview(PoisonPower __instance,out Creature? __state)=>BeginTick(__instance,out __state);

    [HarmonyFinalizer, HarmonyPatch(typeof(PoisonPower),nameof(PoisonPower.CalculateTotalDamageNextTurn))]
    private static void LeavePreview(Creature? __state)=>LeaveTick(__state);

    private static bool IsTick(Creature? target, Creature? dealer, ValueProp props, CardModel? card) =>
        target!=null && dealer==null && card==null && ReferenceEquals(Ticking.Value,target) &&
        props.HasFlag(ValueProp.Unblockable|ValueProp.Unpowered);

    private static bool IsExtra(Creature? target, Creature? dealer, ValueProp props, CardModel? card) =>
        Extra.Value is {} hit && hit.Source==dealer && hit.Target==target && card==null && props==ValueProp.Unpowered;

    private static readonly AsyncLocal<(Creature Source,Creature Target,ForestElement Element)?> Relic = new();
    internal static async Task RelicHit(PlayerChoiceContext ctx,Creature source,Creature target,int n,ForestElement element,int hits=1)
    {
        var old=Relic.Value;
        Relic.Value=(source,target,element);
        try
        {
            // Relic bursts use unpowered damage rather than AttackCommand. Keep the
            // burst together so reactive block cannot stop its later hits.
            int through=0;
            for(int i=0;i<hits && target.IsAlive;i++)
            {
                VfxCmd.PlayOnCreatureCenter(target,element==ForestElement.Wind?"vfx/vfx_attack_slash":"vfx/vfx_attack_blunt");
                var results=await CreatureCmd.Damage(ctx,target,n,ValueProp.Unpowered,source,null,null);
                through+=results.Count(r=>r.Receiver==target && r.UnblockedDamage>0);
            }
            if(through>0 && target.IsAlive && target.GetPower<SfMalleable>() is {} skin)
                await skin.RewardHits(ctx,through);
        }
        finally { Relic.Value=old; }
    }

    internal static string IntentElement(Creature c)
    {
        if(c.Monster is FinaleBoss final)return final.CurrentElement;
        if(c.Monster is SfLamp lamp)return lamp.Element;
        if(EngineSession.Current is {Region:"factory" or "ruins"}) {
            if(c.Monster is FoundryMonster f && f.Announced is {} a)return f.Effective(a).Element;
            if(c.Monster is not ForestMonster)return c.Monster?.GetType().Name switch {
                "Zapbot" or "GlobeHead"=>"volt","TheLost" or "TheForgotten"=>"doom",
                "FlailKnight" or "SpectralKnight" or "MagiKnight" or "Queen" or "TorchHeadAmalgam"=>"fire",_=>"" };
        }
        if(EngineSession.Current is {Mirage:true} && c.IsEnemy)return "water+wind";
        if(EngineSession.Current is {Region:"dune"} && c.Monster is not ForestMonster)
            return c.Monster?.GetType().Name switch {
                "SoulNexus" or "DevotedSculptor"=>"earth","TurretOperator"=>"fire",_=>""
            };
        if(c.Monster is ForestMonster m)return m.Announced?.Element ?? "";
        if(EngineSession.Current is not {IsHarbor:true})return "";
        return c.Monster?.GetType().Name switch
        {
            "SludgeSpinner" or "Toadpole" or "SewerClam" or "PunchConstruct" or "TerrorEel" or
            "WaterfallGiant" or "Seapunk" or "DampCultist" or "SkulkingColony" => "water",
            "TwoTailedRat" or "GremlinMerc" or "FatGremlin" or "SneakyGremlin" or "CorpseSlug" or
            "HauntedShip" or "LivingFog" or "GasBomb" or "PhantasmalGardener" or "SoulFysh" or
            "CalcifiedCultist" or "FossilStalker" or "LagavulinMatriarch" => "dark",
            _ => ""
        };
    }

    private static DamageMark Classify(Creature? target,Creature? dealer,ValueProp props,CardModel? card)
    {
        if (dealer==null && target!=null && FoundryElements.Pulse.Value.Target==target)return new(FoundryElements.Pulse.Value.Type,false);
        if (SfScorch.IsTick(target,dealer,card)) return new(ForestElement.Fire,false);
        if (IsTick(target,dealer,props,card)) return new(ForestElement.Poison,false);
        if (IsExtra(target,dealer,props,card)) return new(ForestElement.Wind,false);
        bool relicHit=props==ValueProp.Unpowered && card==null && Relic.Value is {} hit &&
            hit.Source==dealer && hit.Target==target;
        if (relicHit && Relic.Value is {Element:not ForestElement.Physical} item) return new(item.Element,true);
        var attack=props.HasFlag(ValueProp.Move) || relicHit;
        if (attack && card is ElementCard elemental) return new(elemental.Element,true);
        if (attack && dealer?.Monster!=null && card==null)
        {
            string type=dealer.Monster is ForestMonster {Strike.Length:>0} m ? m.Strike : IntentElement(dealer);
            if (type!="") return new(type switch {
                "earth"=>ForestElement.Earth, "fire"=>ForestElement.Fire,
                "earth+dark"=>ForestElement.Earth|ForestElement.Dark,
                "fire+earth"=>ForestElement.Fire|ForestElement.Earth,
                "poison+water"=>ForestElement.Poison|ForestElement.Water,
                "poison+wind"=>ForestElement.Poison|ForestElement.Wind,
                "poison+earth"=>ForestElement.Poison|ForestElement.Earth,
                "water+wind"=>ForestElement.Water|ForestElement.Wind,
                "water+earth"=>ForestElement.Water|ForestElement.Earth,
                "light+dust"=>ForestElement.Light | ForestElement.Stardust,
                "light"=>ForestElement.Light, "dust"=>ForestElement.Stardust,
                "doom"=>ForestElement.Doom, "dark+doom"=>ForestElement.Dark | ForestElement.Doom,
                "wind+doom"=>ForestElement.Wind | ForestElement.Doom,
                "wind+doom+dark"=>ForestElement.Wind | ForestElement.Dark | ForestElement.Doom,
                "water"=>ForestElement.Water, "dark"=>ForestElement.Dark, "wind"=>ForestElement.Wind,
                "poison"=>ForestElement.Poison, _=>FoundryElements.Parse(type) },true);
        }
        if (dealer!=null && dealer!=target && dealer.GetPowerAmount<SfMasteryPower>()>0)
            return new(ForestElement.Poison,attack);
        return new(ForestElement.Physical,attack);
    }

    // The same calculation also feeds the native attack and poison forecasts.
    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.ModifyDamage))]
    private static void Modify(Creature? target,Creature? dealer,ValueProp props,CardModel? cardSource,
        ModifyDamageHookType modifyDamageHookType,ref decimal __result)
    {
        if (__result<=0 || !modifyDamageHookType.HasFlag(ModifyDamageHookType.Multiplicative) ||
            EngineSession.Current is not {} session || !ReferenceEquals((target??dealer)?.CombatState?.RunState,session.State)) return;
        var element=Classify(target,dealer,props,cardSource).Element;
        if(target?.Monster is SfMobius segment && !segment.Active && cardSource!=null){__result=0;return;}
        if (element!=ForestElement.Physical && target?.GetPowerAmount<SfBarrierPower>()>0) { __result=0; return; }
        if (target?.Monster is WasteMonster {Protected:true}) { __result=0; return; }
        if(dealer!=null)
        {
            if(dealer.HasPower<SfRecall>())__result*=1.2m;
            __result*=Math.Max(0,1m-.1m*dealer.GetPowerAmount<SfBurden>());
            if(element.HasFlag(ForestElement.Fire)) __result*=1m+.1m*dealer.GetPowerAmount<SfHeat>();
            if(element.HasFlag(ForestElement.Earth)) __result*=1m+.1m*dealer.GetPowerAmount<SfBedrock>();
        }
        if (element.HasFlag(ForestElement.Dark)) __result*=1m+.1m*(dealer?.GetPowerAmount<SfDarkSurge>()??0);
        if (element.HasFlag(ForestElement.Poison)) __result*=1m+.2m*(target?.GetPowerAmount<SfImmuneWeakness>()??0);
        if (element.HasFlag(ForestElement.Wind)) __result*=1m+.15m*(target?.GetPowerAmount<SfSway>()??0);
        if (element.HasFlag(ForestElement.Poison) && (dealer??target?.GetPower<PoisonPower>()?.Applier) is {} source)
            __result*=1m+.01m*source.GetPowerAmount<SfMasteryPower>()+.1m*source.GetPowerAmount<SfConcentrate>();
        // Relic bursts and poison ticks are not AttackCommands. Only a real
        // attack consumes blindness, after all targets and hits have resolved.
        if (props.HasFlag(ValueProp.Move) && Relic.Value==null && dealer?.GetPowerAmount<SfBlind>() is >0 and var blind)
            __result=Math.Max(0,__result-blind);
    }

    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.ModifyBlock))]
    private static void WetBlock(Creature target,ref decimal __result)
    {
        if (EngineSession.Active && target.HasPower<SfRecall>())__result*=1.2m;
        if (EngineSession.Active && target.GetPowerAmount<SfBurden>() is >0 and var weight)
            __result*=1m+.1m*weight;
        if (EngineSession.Active && target.GetPowerAmount<SfWet>() is >0 and var layers)
            __result=decimal.Floor(Math.Max(0,__result*(1m-.15m*layers)));
    }

    // Forecasts call ModifyBlock/ModifyDamage, but never the two completion
    // hooks. One actual block attempt consumes all Wet even when rounded to 0.
    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.AfterBlockGained))]
    private static void Dry(Creature creature,ref Task __result)
    {
        if (EngineSession.Current is {IsReplica:false} && creature.GetPower<SfWet>() is {} wet)
            __result=Expire(__result,wet);
    }

    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.AfterAttack))]
    private static void ClearSight(AttackCommand command,ref Task __result)
    {
        if (EngineSession.Current is {IsReplica:false} && command.Attacker?.GetPower<SfBlind>() is {} blind)
            __result=Expire(__result,blind);
    }

    private static async Task Expire(Task previous,PowerModel power)
    {
        await previous;
        if(power.Owner.IsAlive && power.Owner.Powers.Contains(power)) await PowerCmd.Remove(power);
    }

    // Custom units carry their new values in wildlife.json. Only the native
    // enemy's own move gets the extra point here, never a player buff or setup.
    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.ModifyPowerAmountGiven))]
    private static void NativeStrength(ICombatState combatState,Creature giver,Creature? target,PowerModel power,
        decimal amount,ref decimal __result)
    {
        if(power is ThornsPower && target?.Monster is MegaCrit.Sts2.Core.Models.Monsters.SpinyToad &&
            combatState is CombatState {Encounter:SfSpinyPackFight})
            __result=Math.Round(__result*2m/3,MidpointRounding.AwayFromZero);
        if (amount>0 && __result>0 && power is StrengthPower && target?.IsEnemy==true &&
            giver.IsEnemy && giver.Monster is { IsPerformingMove:true } and not (ForestMonster or FinaleBoss) &&
            EngineSession.Current is {IsHarbor:false,Region:not ("hive" or "dune" or "factory" or "ruins")} session && ReferenceEquals(combatState.RunState,session.State))
            __result+=1;
    }

    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.AfterPowerAmountChanged))]
    private static void Venom(ref Task __result,PlayerChoiceContext choiceContext,PowerModel power,decimal amount)
    {
        if (amount>0 && power is StrengthPower && power.Owner.Monster is ForestMonster { Toxic:true } && EngineSession.Active)
            __result=Concentrate(__result,choiceContext,power.Owner);
    }
    private static async Task Concentrate(Task previous,PlayerChoiceContext context,Creature owner)
    {
        await previous;
        if (owner.IsAlive) await PowerCmd.Apply<SfConcentrate>(context,owner,1,owner,null);
    }

    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.BeforeCombatStart))]
    private static void Pack(ref Task __result,ICombatState? combatState)
    {
        if (EngineSession.Active && combatState is CombatState { Encounter:SfMawlerPack } pack)
            __result=PackStrength(__result,pack);
    }
    private static async Task PackStrength(Task previous,CombatState pack)
    {
        await previous;
        foreach (var enemy in pack.Enemies)
            await PowerCmd.Apply<StrengthPower>(new ThrowingPlayerChoiceContext(),enemy,1,enemy,null);
    }

    // AfterDamageGiven also runs on lethal hits. A fully absorbed hit has no rider.
    [HarmonyPostfix, HarmonyPatch(typeof(Hook),nameof(Hook.AfterDamageGiven))]
    private static void OnHit(ref Task __result,PlayerChoiceContext choiceContext,Creature target,
        DamageResult results,Creature? dealer,ValueProp props,CardModel? cardSource)
    {
        if (EngineSession.Current is not {} session || !ReferenceEquals(target.CombatState?.RunState,session.State)) return;
        var mark=Classify(target,dealer,props,cardSource);
        Marks.AddOrUpdate(results,mark);
        session.RecordImpact(results);
        bool tick=IsTick(target,dealer,props,cardSource);
#if FRONTIER_TEST
        if (tick) Godot.GD.Print("SF_TEST POISON TICK "+mark);
#endif
        var source=tick ? target.GetPower<PoisonPower>()?.Applier : dealer;
        if (results.UnblockedDamage<=0 || source==null || source==results.Receiver) return;
        int bonus=IsExtra(target,dealer,props,cardSource) ? 0 : source.GetPowerAmount<SfImbuePower>();
        if (bonus>0 || target.HasPower<SfShock>() || mark.Element!=ForestElement.Physical)
            __result=Inflict(__result,choiceContext,mark,results.Receiver,source,bonus,results.UnblockedDamage);
    }

    private static async Task Inflict(Task previous,PlayerChoiceContext context,DamageMark mark,Creature target,Creature source,int bonus,int unblocked)
    {
        await previous;
        if (source.IsAlive && mark.Element.HasFlag(ForestElement.Wind) && source.GetPowerAmount<SfChimePower>() is >0 and var block)
            await CreatureCmd.GainBlock(source,block,ValueProp.Unpowered,null);
        if (!target.IsAlive) return;
        if (mark.IsAttack && target.CanReceivePowers)
        {
            if(mark.Element.HasFlag(ForestElement.Ice))await FoundryElements.Stack(context,target,source,false,1);
            if(mark.Element.HasFlag(ForestElement.Volt))await FoundryElements.Stack(context,target,source,true,1);
            else if(target.GetPower<SfShock>() is {} electric)await electric.Trigger(context);
            if(!target.IsAlive)return;
            if(mark.Element.HasFlag(ForestElement.Earth))await PowerCmd.Apply<SfBurden>(context,target,1,source,null);
            if(mark.Element.HasFlag(ForestElement.Fire))await PowerCmd.Apply<SfScorch>(context,target,1,source,null);
            if(mark.Element.HasFlag(ForestElement.Light))await PowerCmd.Apply<SfOverflow>(context,target,1,source,null);
            if(mark.Element.HasFlag(ForestElement.Stardust))await PowerCmd.Apply<SfStarDust>(context,target,1,source,null);
            if(mark.Element.HasFlag(ForestElement.Doom)) await PowerCmd.Apply<DoomPower>(context,target,unblocked,source,null);
            if (mark.Element.HasFlag(ForestElement.Water)) await PowerCmd.Apply<SfWet>(context,target,1,source,null);
            if (mark.Element.HasFlag(ForestElement.Dark)) await PowerCmd.Apply<SfBlind>(context,target,1,source,null);
            if (mark.Element.HasFlag(ForestElement.Poison)) await PowerCmd.Apply<PoisonPower>(context,target,1,source,null);
            if (mark.Element.HasFlag(ForestElement.Wind))
            {
                int before=target.GetPowerAmount<DexterityPower>();
                await PowerCmd.Apply<DexterityPower>(context,target,-1,source,null);
                int lost=before-target.GetPowerAmount<DexterityPower>();
                if (lost>0) await PowerCmd.Apply<SfWindRecovery>(context,target,lost,source,null,true);
            }
        }
        if (bonus<=0 || !target.IsAlive || !source.IsAlive) return;
        var old=Extra.Value;
        Extra.Value=new(source,target);
        try { await CreatureCmd.Damage(context,target,bonus,ValueProp.Unpowered,source,null,null); }
        finally { Extra.Value=old; }
    }
}

// Record the amount actually removed (Artifact may have blocked it).
public sealed class SfWindRecovery : CustomPowerModel
{
    public override PowerType Type => PowerType.Buff;
    public override PowerStackType StackType => PowerStackType.Counter;
    public override string CustomPackedIconPath => "res://images/atlases/power_atlas.sprites/dexterity_down_power.tres";
    public override string CustomBigIconPath => "res://images/powers/dexterity_down_power.png";
    public override List<(string,string)> Localization =>
        [("title","风压"),("description","自己的回合结束时，恢复因风压失去的敏捷。"),
         ("smartDescription","自己的回合结束时，恢复 [blue]{Amount}[/blue] 点敏捷。")];
    public override async Task AfterSideTurnEnd(PlayerChoiceContext context, CombatSide side, IEnumerable<Creature> participants)
    {
        if (!participants.Contains(Owner)) return;
        int amount = Amount;
        var target=Owner;
        await PowerCmd.Remove(this);
        if (target.IsAlive && amount>0) await PowerCmd.Apply<DexterityPower>(context,target,amount,target,null,true);
    }
}
