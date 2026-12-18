using BaseLib.Abstracts;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Rooms;

namespace SpireFrontier;

// Story only. No map, compendium, multiplayer or random encounter registration.
public sealed class SfFirstTideFight() : CustomEncounterModel(RoomType.Monster, autoAdd:false), ILocalizationProvider
{
    public override bool IsValidForAct(ActModel act) => false;
    public override IEnumerable<MonsterModel> AllPossibleMonsters => [ModelDb.Monster<SfFirstTide>()];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() =>
        [(ModelDb.Monster<SfFirstTide>().ToMutable(),null)];
    public List<(string,string)> Localization => new EncounterLoc("初潮","潮水带走了你的呼吸。");
}

public sealed class SfFirstTide : CustomMonsterModel, ILocalizationProvider
{
    public override bool HasDeathSfx => false;
    public override bool ShouldShowInCompendium => false;
    public override int MinInitialHp => 35;
    public override int MaxInitialHp => MinInitialHp;
    protected override string VisualsPath => ForestMonster.ArtRoot+"art/ancients/neow.png";
    public List<(string,string)> Localization => new MonsterLoc("涅奥",
        [("RIPPLE_MOVE","涟漪"),("SURF_MOVE","双潮"),("FLOOD_MOVE","没顶"),("UNDERTOW_MOVE","归潮")]);
    public override NCreatureVisuals CreateCustomVisuals()
    {
        var unit=ResourceLoader.Load<PackedScene>(ForestMonster.ArtRoot+"first_tide.tscn").Instantiate<Node2D>();
        return PaintedActor.Build("FirstTide",unit,574,390);
    }

    protected override MonsterMoveStateMachine GenerateMoveStateMachine()
    {
        var a=new MoveState("RIPPLE_MOVE",_=>Wave(5,1),new SingleAttackIntent(5));
        var b=new MoveState("SURF_MOVE",_=>Wave(4,2),new MultiAttackIntent(4,2));
        var c=new MoveState("FLOOD_MOVE",_=>Wave(11,1),new SingleAttackIntent(11));
        var end=new MoveState("UNDERTOW_MOVE",_=>Wave(_counterDamage,1),new SingleAttackIntent(()=>_counterDamage));
        end.FollowUpState=end;
        a.FollowUpState=b;
        b.FollowUpState=c;
        c.FollowUpState=a;
        return new MonsterMoveStateMachine([a,b,c,end],a);
    }
    private async Task Wave(int damage,int hits)
    {
        await DamageCmd.Attack(damage).FromMonster(this).WithHitCount(hits)
            .WithAttackerAnim("Attack",.34f).WithHitFx("vfx/vfx_attack_blunt").Execute(null);
    }

    // The normal Kill pipeline still fires. Only this mutable monster and
    // only its first life may hold the room open at zero HP.
    private const int SecondLife = 9999;
    private bool _risen;
    private int _counterDamage=60;
    public override bool ShouldDie(Creature creature) => creature!=Creature || _risen;
    public override bool ShouldStopCombatFromEnding() => !_risen && Creature.IsDead;

    // Keep the two beats legible even at the fastest combat setting.
    private static async Task Pause(double seconds)
    {
        var tree=(SceneTree)Engine.GetMainLoop();
        await tree.ToSignal(tree.CreateTimer(seconds,processAlways:false),SceneTreeTimer.SignalName.Timeout);
    }

    public override async Task AfterPreventingDeath(Creature creature)
    {
        if (creature!=Creature || _risen || EngineSession.Current is not { IsPrologue:true, Player: {} player } session) return;
        await CreatureCmd.TriggerAnim(creature,"Submerge",0);
        await Pause(.97);
        if (session!=EngineSession.Current) return;
        await CreatureCmd.SetMaxHp(creature,SecondLife);
        await CreatureCmd.Heal(creature,creature.MaxHp);
        _risen=true;
        _counterDamage=player.Creature.MaxHp+player.Creature.Block;
        SetMoveImmediate((MoveState)MoveStateMachine!.States["UNDERTOW_MOVE"],forceTransition:true);
        await CreatureCmd.TriggerAnim(creature,"Rise",0);
        await Pause(2.45);
        if (session!=EngineSession.Current || !player.Creature.IsAlive) return;
        session.Counterstroke=true;
        GD.Print($"[SpireFrontier] First tide: revived {creature.CurrentHp}, counterstroke");
        await Wave(_counterDamage,1);
    }
}

[HarmonyPatch(typeof(NCreature),nameof(NCreature.SetAnimationTrigger))]
internal static class TidePresentation
{
    [HarmonyPostfix]
    private static void Trigger(NCreature __instance,string trigger)
    {
        if (__instance.Entity.Monster is SfFirstTide && trigger is "Hit" or "Attack" or "Submerge" or "Rise")
            __instance.Visuals.Body.Call("perform",trigger);
    }
}
