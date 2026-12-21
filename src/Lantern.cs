using BaseLib.Abstracts;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Rooms;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// The trial has no map entry, expedition receipt or compendium unlock.
public sealed class SfLampFight() : CustomEncounterModel(RoomType.Monster, autoAdd:false), ILocalizationProvider
{
    public override bool IsValidForAct(ActModel act) => false;
    public override IEnumerable<MonsterModel> AllPossibleMonsters => [ModelDb.Monster<SfLamp>()];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() => [(ModelDb.Monster<SfLamp>().ToMutable(),null)];
    public List<(string,string)> Localization => new EncounterLoc("沉钟之门","最后一盏灯沉入了海底。");
}

public sealed class SfLamp : CustomMonsterModel, ILocalizationProvider
{
    public override bool HasDeathSfx => false;
    public override bool ShouldShowInCompendium => false;
    public override int MinInitialHp => 184;
    public override int MaxInitialHp => MinInitialHp;
    protected override string VisualsPath => ForestMonster.ArtRoot+"art/lantern/maw.png";
    public List<(string,string)> Localization => new MonsterLoc("万船灯母",
        [("FIRST_MOVE","第一次引航"),("SECOND_MOVE","第二次引航"),("TIDE_MOVE","巨浪"),
         ("CREW_MOVE","亡魂"),("GULP_MOVE","吞港"),("DEPTH_MOVE","深海重压")]);
    public override NCreatureVisuals CreateCustomVisuals() =>
        PaintedActor.Build("Silvertide",ResourceLoader.Load<PackedScene>(ForestMonster.ArtRoot+"lamp_actor.tscn").Instantiate<Node2D>(),644,416);

    internal string Element => NextMove?.Id switch {
        "CREW_MOVE"=>"dark", "TIDE_MOVE" or "DEPTH_MOVE"=>"water", _=>"" };
    internal bool Inside {get;private set;}
    internal int Ships {get;private set;}
    internal int Water {get;private set;}
    private int _calls;
    private bool _wreck;
    private bool _transition;
    private EngineSession? _session;
    private GodotObject? Panel => _session!=null && EngineSession.Current==_session ? _session.Lantern : null;

    internal void Bind(EngineSession session)
    {
        _session=session;
        var screen=NCombatRoom.Instance?.GetNodeOrNull<TextureRect>("%BgContainer/LampSea");
        if (screen!=null)
        {
            screen.GlobalPosition=Vector2.Zero;
            Panel?.Call("mount",screen);
        }
        if(Inside)
        {
            if(screen!=null)screen.Texture=ResourceLoader.Load<Texture2D>(ForestMonster.ArtRoot+"art/lantern/belly.png");
            var body=NCombatRoom.Instance?.GetCreatureNode(Creature)?.Visuals.Body;
            body?.Call("perform","Heart");
        }
        Panel?.Call("board",Inside?3:_calls==2?2:0,Ships,Inside?Water:_calls);
    }

    protected override MonsterMoveStateMachine GenerateMoveStateMachine()
    {
        var a=new MoveState("FIRST_MOVE",_=>SignalShip(),new UnknownIntent());
        var b=new MoveState("SECOND_MOVE",_=>SignalShip(),new UnknownIntent());
        var wave=new MoveState("TIDE_MOVE",_=>Surge(12,1),new SingleAttackIntent(12));
        var dead=new MoveState("CREW_MOVE",_=>Surge(4,3),new MultiAttackIntent(4,3));
        var gulp=new MoveState("GULP_MOVE",_=>Swallow(),new UnknownIntent());
        var depth=new MoveState("DEPTH_MOVE",_=>Submerged(),new SingleAttackIntent(10));
        var ship=new ConditionalBranchState("VESSEL");
        ship.AddState(dead,()=>_wreck);
        ship.AddState(wave,()=>true);
        var next=new ConditionalBranchState("BELLS");
        next.AddState(b,()=>_calls<2);
        next.AddState(gulp,()=>true);
        a.FollowUpState=b.FollowUpState=ship;
        wave.FollowUpState=dead.FollowUpState=next;
        gulp.FollowUpState=depth.FollowUpState=depth;
        // Developer starts create a fresh mutable enemy, never rewind a live combat.
        int checkpoint=EngineSession.Current?.LampCheckpoint??0;
        _calls=Math.Min(2,checkpoint);
        Ships=_calls;
        Inside=checkpoint>=3;
        Water=checkpoint==4?3:0;
        return new MonsterMoveStateMachine([a,b,wave,dead,ship,next,gulp,depth],
            checkpoint switch {1=>b,2=>gulp,3 or 4=>depth,_=>a});
    }
    private Task Strike(int damage,int hits) => DamageCmd.Attack(damage).FromMonster(this).WithHitCount(hits)
        .WithAttackerAnim("Attack",.34f).WithHitFx("vfx/vfx_attack_blunt").Execute(null);
    private Task Broadside(int damage) => CreatureCmd.Damage(new ThrowingPlayerChoiceContext(),Creature,damage,ValueProp.Unpowered,null,null,null);
    private async Task SignalShip()
    {
        _calls++;
        _wreck=Panel?.Call("read_order").AsInt32()==1;
        if(_wreck) Ships++;
        Panel?.Call("board",1,Ships,_calls);
        if (_wreck) await Broadside(12);
        else if(_session?.Player is {} player) await CreatureCmd.Heal(player.Creature,8);
    }
    private async Task Surge(int n,int count)
    {
        await Strike(n,count);
        Panel?.Call("board",_calls==2 ? 2 : 0,Ships,_calls);
    }
    // Transition within the card action. No second encounter, re-deal or free turn.
    // Passing with no card still triggers the same scene in GULP_MOVE.
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if (!Inside && NextMove?.Id=="GULP_MOVE") await Swallow();
    }
    public override bool ShouldDie(Creature creature) => creature!=Creature || Inside;
    public override bool ShouldStopCombatFromEnding() => !Inside && Creature.IsDead;
    public override async Task AfterPreventingDeath(Creature creature)
    {
        if (creature!=Creature || Inside) return;
        await CreatureCmd.Heal(Creature,38);
        await Swallow();
        if (_session!=null && _session==EngineSession.Current)
            SetMoveImmediate((MoveState)MoveStateMachine!.States["DEPTH_MOVE"],forceTransition:true);
    }
    private static async Task Pause(double seconds)
    {
        var tree=(SceneTree)Engine.GetMainLoop();
        await tree.ToSignal(tree.CreateTimer(seconds,processAlways:false),SceneTreeTimer.SignalName.Timeout);
    }
    private async Task Swallow()
    {
        if(Inside || _transition || Panel==null)return;
        _transition=true;
        var pc=_session!.Player!.PlayerCombatState!;
        var before=pc.Hand.Cards.ToArray();
        int energy=pc.Energy;
        Panel.Call("swallow");
        await Pause(1.04);
        if (Panel==null) return;
        Inside=true;
        if (NCombatRoom.Instance?.GetNodeOrNull<TextureRect>("%BgContainer/LampSea") is {} screen)
            screen.Texture=ResourceLoader.Load<Texture2D>(ForestMonster.ArtRoot+"art/lantern/belly.png");
        else GD.PrintErr("[SpireFrontier] Missing trial backdrop");
        await CreatureCmd.TriggerAnim(Creature,"Heart",0);
        await Pause(1.02);
        if (Panel==null)return;
        Panel.Call("board",3,Ships,Water);
        _transition=false;
        GD.Print($"[SpireFrontier] Lamp phase hand={before.Length} same={before.SequenceEqual(pc.Hand.Cards)} energy={energy}/{pc.Energy} ships={Ships}");
    }
    private async Task Submerged()
    {
        int order=Panel?.Call("read_order").AsInt32()??0;
        if(order==1 && Ships>0){Ships--;await Broadside(24);}
        else if(order==2)Water=Math.Max(0,Water-2);
        else if(order==3 && Water>=3){Water=0;await Broadside(42+Ships*12);Ships=0;}
        if(!Creature.IsAlive || Panel==null)return;
        await Strike(10,1);
        if(Panel==null)return;
        Water=Math.Min(3,Water+1);
        if (Water>=3 && _session?.Player?.Creature is {IsAlive:true} hero)
            await PowerCmd.Apply<SfWet>(new ThrowingPlayerChoiceContext(),hero,1,Creature,null);
        Panel.Call("board",3,Ships,Water);
    }
}

[HarmonyPatch]
internal static class LampScene
{
    [HarmonyPostfix,HarmonyPatch(typeof(NCombatRoom),nameof(NCombatRoom.SetUpBackground))]
    private static void Backdrop(NCombatRoom __instance)
    {
        if (EngineSession.Current is not {IsLamp:true})return;
        var sky=new TextureRect {Name="LampSea",Texture=ResourceLoader.Load<Texture2D>(ForestMonster.ArtRoot+"art/lantern/sea.png"),
            MouseFilter=Control.MouseFilterEnum.Ignore,ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize,
            StretchMode=TextureRect.StretchModeEnum.KeepAspectCovered,Size=new Vector2(1920,1080)};
        __instance.GetNode<Control>("%BgContainer").AddChild(sky);
        // BgContainer's origin is the room center, not the viewport corner.
        sky.Size=sky.GetViewportRect().Size;
        sky.GlobalPosition=Vector2.Zero;
    }
    [HarmonyPostfix,HarmonyPatch(typeof(NCreature),nameof(NCreature.SetAnimationTrigger))]
    private static void Animate(NCreature __instance,string trigger)
    {
        if (__instance.Entity.Monster is SfLamp && trigger is "Hit" or "Attack" or "Heart")
            __instance.Visuals.Body.Call("perform",trigger,FinaleBoss.AttackWindup);
    }
}
