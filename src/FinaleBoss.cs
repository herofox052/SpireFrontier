using System.Text.Json;
using MegaCrit.Sts2.Core.Saves;
using MegaCrit.Sts2.Core.Settings;
using BaseLib.Abstracts;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.HoverTips;
using MegaCrit.Sts2.Core.Nodes.HoverTips;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Rooms;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

public sealed record FinalePlan(string Title,string Detail,string[] Options,int Damage=0,int Hits=1,string Element="")
{
    public int Tactic {get; init;}=-1;
    public string[] Hints {get; init;}=[];
    public int[] Parts {get; init;}=[];
    public string[] MirrorHand {get;init;}=[];
    public string DamageReport {get;init;}="";
}

public abstract class FinaleEncounter<T>() : CustomEncounterModel(RoomType.Monster,autoAdd:false),ILocalizationProvider where T:FinaleBoss
{
    public override bool IsValidForAct(ActModel act)=>false;
    public override IEnumerable<MonsterModel> AllPossibleMonsters=>[ModelDb.Monster<T>()];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters()=>[(ModelDb.Monster<T>().ToMutable(),null)];
    public List<(string,string)> Localization=>new EncounterLoc(ModelDb.Monster<T>().StoryTitle,"门后的回声渐渐沉寂。");
}

public sealed class SfHidden0 : SfHidden { protected override int Index => 0; }
public sealed class SfHidden0Fight : FinaleEncounter<SfHidden0>;
public sealed class SfHidden1 : SfHidden { protected override int Index => 1; }
public sealed class SfHidden1Fight : FinaleEncounter<SfHidden1>;
public sealed class SfHidden2 : SfHidden { protected override int Index => 2; }
public sealed class SfHidden2Fight : FinaleEncounter<SfHidden2>;
public sealed class SfHidden3 : SfHidden { protected override int Index => 3; }
public sealed class SfHidden3Fight : FinaleEncounter<SfHidden3>;
public sealed class SfHidden4 : SfHidden { protected override int Index => 4; }
public sealed class SfHidden4Fight : FinaleEncounter<SfHidden4>;
public sealed class SfHidden5 : SfHidden { protected override int Index => 5; }
public sealed class SfHidden5Fight : FinaleEncounter<SfHidden5>;
public sealed class SfHidden6 : SfHidden { protected override int Index => 6; }
public sealed class SfHidden6Fight : FinaleEncounter<SfHidden6>;
public sealed class SfHidden7 : SfHidden { protected override int Index => 7; }
public sealed class SfHidden7Fight : FinaleEncounter<SfHidden7>;
public sealed class SfGate0 : SfGate { protected override int Index => 0; }
public sealed class SfGate0Fight : FinaleEncounter<SfGate0>;
public sealed class SfGate1 : SfGate { protected override int Index => 1; }
public sealed class SfGate1Fight : FinaleEncounter<SfGate1>;
public sealed class SfGate2 : SfGate { protected override int Index => 2; }
public sealed class SfGate2Fight : FinaleEncounter<SfGate2>;
public sealed class SfGate3 : SfGate { protected override int Index => 3; }
public sealed class SfGate3Fight : FinaleEncounter<SfGate3>;
public sealed class SfGate4 : SfGate { protected override int Index => 4; }
public sealed class SfGate4Fight : FinaleEncounter<SfGate4>;
public sealed class SfGate5 : SfGate { protected override int Index => 5; }
public sealed class SfGate5Fight : FinaleEncounter<SfGate5>;
public sealed class SfGate6 : SfGate { protected override int Index => 6; }
public sealed class SfGate6Fight : FinaleEncounter<SfGate6>;
public sealed class SfGate7 : SfGate { protected override int Index => 7; }
public sealed class SfGate7Fight : FinaleEncounter<SfGate7>;
public sealed class SfArchitectFight : FinaleEncounter<SfArchitect>;

internal static class FinaleRoster
{
    internal static EncounterModel? Resolve(string name)=>name switch
    {
        nameof(SfHidden0Fight)=>ModelDb.Encounter<SfHidden0Fight>(),
        nameof(SfHidden1Fight)=>ModelDb.Encounter<SfHidden1Fight>(),
        nameof(SfHidden2Fight)=>ModelDb.Encounter<SfHidden2Fight>(),
        nameof(SfHidden3Fight)=>ModelDb.Encounter<SfHidden3Fight>(),
        nameof(SfHidden4Fight)=>ModelDb.Encounter<SfHidden4Fight>(),
        nameof(SfHidden5Fight)=>ModelDb.Encounter<SfHidden5Fight>(),
        nameof(SfHidden6Fight)=>ModelDb.Encounter<SfHidden6Fight>(),
        nameof(SfHidden7Fight)=>ModelDb.Encounter<SfHidden7Fight>(),
        nameof(SfGate0Fight)=>ModelDb.Encounter<SfGate0Fight>(),
        nameof(SfGate1Fight)=>ModelDb.Encounter<SfGate1Fight>(),
        nameof(SfGate2Fight)=>ModelDb.Encounter<SfGate2Fight>(),
        nameof(SfGate3Fight)=>ModelDb.Encounter<SfGate3Fight>(),
        nameof(SfGate4Fight)=>ModelDb.Encounter<SfGate4Fight>(),
        nameof(SfGate5Fight)=>ModelDb.Encounter<SfGate5Fight>(),
        nameof(SfGate6Fight)=>ModelDb.Encounter<SfGate6Fight>(),
        nameof(SfGate7Fight)=>ModelDb.Encounter<SfGate7Fight>(),
        nameof(SfArchitectFight)=>ModelDb.Encounter<SfArchitectFight>(),
        _=>null
    };
}

public abstract partial class FinaleBoss : CustomMonsterModel, ILocalizationProvider
{
    private static readonly string[] Names=["万枝鹿母","吞灯的海眼","抬城的巨尸","先子星·第七千次复原",
        "万巢一身","行走的正午","自造母机","最幸运的人","猎尽密林之人","万船灯母","为你送葬的亡者之城",
        "回应望乡号的东西","身披千代的女王","斩日者","废案·行走的尖塔","门内的游荡者","建筑师"];
    protected abstract int Index {get;}
    internal float? ReplayWindup;
    internal int DisplayForm { get; private set; } = -1;
    internal static float AttackWindup => SaveManager.Instance.PrefsSave.FastMode switch
    {
        FastModeType.Fast => .16f, FastModeType.Instant => 0f, _ => .32f
    };
    internal int Art => this is SfArchitect ? 16 : this is SfGate ? Index+8 : Index;
    internal string StoryTitle=>Names[Art];
    public override int MaxInitialHp=>MinInitialHp;
    public override bool HasDeathSfx=>false;
    public override bool ShouldShowInCompendium=>false;
    protected override string VisualsPath=>ForestMonster.ArtRoot+"art/finale/maker.png";
    public List<(string,string)> Localization=>new MonsterLoc(StoryTitle,[("CHAPTER_MOVE","门后的回响")]);
    public override NCreatureVisuals CreateCustomVisuals()
    {
        var actor=ResourceLoader.Load<PackedScene>(ForestMonster.ArtRoot+"finale_actor.tscn").Instantiate<Node2D>();
        actor.Call("form",Art);
        return PaintedActor.Build("Finale",actor,Art==9?620:490,418);
    }
    // All encounter scripts work with unscaled base hits. Scale once at each
    // boundary: preview and native command. Extra hits retain the same value.
    internal static int AttackValue(int raw,int hits=1) => raw<=0 || hits<=0 ? 0 : (raw*3+1)/2;
    public abstract FinalePlan BasePlan();
    protected virtual string[] ReflectedCards()=>[];
    protected virtual int TacticForm=>Art;
    protected virtual int TacticTurn=>Turn;
    private bool _preparing;
    public FinalePlan Plan()
    {
        var raw=BasePlan();
        int id=raw.Damage>0 || raw.Title=="墨影生枝" ? FinaleTactics.Select(TacticForm,TacticTurn,raw.Element,Choice) : -1;
        var extra=FinaleTactics.Lookup(id);
        if(extra?.Prepare==true)
            return raw with { Damage=0,Hits=1,Element="",Detail="本轮不攻击。"+raw.Detail,Tactic=id };
        return FinaleBrief.Describe(raw with {Damage=AttackValue(raw.Damage,raw.Hits),Tactic=id});
    }
    public virtual int[] Scenery()=>[];
    public virtual string Explain(int option)=>"";
    protected abstract Task Resolve();
    public virtual bool Exposed=>false;
    protected virtual void OnChosen(int i){}
    protected int Turn {get;private set;}=1;
    protected int Choice {get;private set;}
    protected Player Hero=>EngineSession.Current!.Player!;
    protected bool IsHearth(CardModel card)=>card.Keywords.Contains(ExpeditionKeywords.Hearthward);
    private bool _resolving;
    private string? _element;
    private string _signature="";
    private string _intent="";
    private Control? _panel;
    private bool _belly;
    private FinalePlan? _shown;
    private static readonly System.Reflection.PropertyInfo Intents=typeof(MoveState).GetProperty("Intents")!;
    internal string CurrentElement=>_element??_shown?.Element??"";
    protected override MonsterMoveStateMachine GenerateMoveStateMachine()
    {
        var move=new MoveState("CHAPTER_MOVE",_=>Execute(),new UnknownIntent());
        move.FollowUpState=move;
        return new MonsterMoveStateMachine([move],move);
    }
    private async Task Execute()
    {
        _resolving=true;
        try
        {
            // Lock in the displayed effect before the script advances phases.
            // A diverted attack has no rider. A destroyed body cannot cast on behalf of its successor.
            var phase=Visual;
            var extra=FinaleTactics.Lookup(Plan().Tactic);
            _preparing=extra?.Prepare==true;
            await Resolve();
            if(extra!=null && Creature.IsAlive && EngineSession.Current is {IsReplica:false} session && Visual==phase)
                await extra.Apply(this,session);
            if(Creature.IsAlive && EngineSession.Current is {IsReplica:false})RepairOne();
        }
        finally
        {
            _preparing=false;
            _resolving=false;
            Choice=0;
            Turn++;
            _intent="";
            if(Creature.IsAlive && EngineSession.Current!=null)Refresh();
        }
    }
    protected Task Strike(int damage,int hits=1,string element="") =>
        Fire(AttackValue(damage,hits),hits,element);
    // Copies use the original printed values. Only authored boss attacks scale.
    protected async Task Fire(int damage,int hits,string element,Creature? chosen=null)
    {
        if(_preparing || damage<=0 || hits<=0 || !Creature.IsAlive || EngineSession.Current==null)return;
        _element=element;
        try
        {
            if(chosen==null)
                await DamageCmd.Attack(damage).FromMonster(this).WithHitCount(hits)
                    .WithAttackerAnim("Attack",.32f).WithHitFx("vfx/vfx_attack_blunt").Execute(null);
            else
            {
                var ctx=new ThrowingPlayerChoiceContext();
                await CreatureCmd.TriggerAnim(Creature,"Attack",.32f);
                for(int i=0;i<hits && chosen.IsAlive && Creature.IsAlive;i++)
                    await CreatureCmd.Damage(ctx,chosen,damage,ValueProp.Move,Creature,null,null);
            }
        }
        finally {_element=null;}
    }
    protected async Task Hurt(int n)
    {
        if(n<=0 || !Creature.IsAlive)return;
        await CreatureCmd.Damage(new ThrowingPlayerChoiceContext(),Creature,n,ValueProp.Unpowered|ValueProp.Unblockable,null,null,null);
    }
    protected async Task Guard(int n){if(n>0 && Creature.IsAlive)await CreatureCmd.GainBlock(Creature,n,ValueProp.Unpowered,null);}
    protected async Task Shield(int n){if(n>0 && Hero.Creature.IsAlive)await CreatureCmd.GainBlock(Hero.Creature,n,ValueProp.Unpowered,null);}
    protected async Task Mend(int n){if(n>0 && Creature.IsAlive)await CreatureCmd.Heal(Creature,n);}
    protected async Task HealHero(int n){if(n>0 && Hero.Creature.IsAlive)await CreatureCmd.Heal(Hero.Creature,n);}
    internal void Bind(Control panel)
    {
        _panel=panel;
        panel.Call("init_boss",Art,Callable.From<int>(Choose),EngineSession.Current?.IsReplica==true);
        Refresh();
    }
    private void Choose(int i)
    {
        if(_resolving || EngineSession.Current is not {IsReplica:false} session || !session.CanChooseFinale() ||
           _shown==null || i<0 || i>=_shown.Options.Length || i==Choice)return;
        Choice=i;
        OnChosen(i);
        Refresh();
    }
    internal void Tick()
    {
        if (!_resolving && Creature.IsAlive && EngineSession.Current is {IsReplica:false})Refresh();
    }
    protected void Refresh()
    {
        if(_resolving || !GodotObject.IsInstanceValid(_panel) || EngineSession.Current is not {IsReplica:false})return;
        var plan=Plan();
        if(Choice>=plan.Options.Length && Choice!=0){Choice=0;plan=Plan();}
        plan=plan with { Hints=Enumerable.Range(0,plan.Options.Length).Select(Explain).ToArray(),Parts=Scenery(),DamageReport=DamageReport(),MirrorHand=ReflectedCards() };
        _shown=plan;
        Publish(plan,Choice,Turn,Visual);
    }
    protected virtual int Visual=>_belly?18:Art;
    internal object? Snapshot()=>_shown is not {} p?null:new {plan=p,choice=Choice,turn=Turn,form=Visual};
    internal void Replica(JsonElement row)
    {
        if(!row.TryGetProperty("finale",out var data) || data.ValueKind!=JsonValueKind.Object)return;
        _shown=data.GetProperty("plan").Deserialize<FinalePlan>();
        if(_shown!=null)Publish(_shown,data.GetProperty("choice").GetInt32(),data.GetProperty("turn").GetInt32(),
            data.GetProperty("form").GetInt32());
    }
    private void Publish(FinalePlan p,int choice,int turn,int form)
    {
        if(!GodotObject.IsInstanceValid(_panel))return;
        var extra=FinaleTactics.Lookup(p.Tactic);
        string intent=$"{p.Damage}/{p.Hits}/{p.Element}/{p.Tactic}/{p.Title}";
        if(NextMove!=null && !_resolving && !IsPerformingMove && _intent!=intent)
        {
            _intent=intent;
            List<AbstractIntent> icons=[];
            if(p.Damage>0)icons.Add(p.Hits>1?new MultiAttackIntent(p.Damage,p.Hits):new SingleAttackIntent(p.Damage));
            if(p.Title=="墨影生枝")icons.Add(new BuffIntent());
            if(extra!=null)icons.AddRange(extra.Icons());
            if(icons.Count==0)icons.Add(p.Title=="墨影生枝"?new BuffIntent():new UnknownIntent());
            Intents.SetValue(NextMove,icons.ToArray());
            SetMoveImmediate(NextMove,true);
        }
        var signature=$"{turn}|{choice}|{p.Title}|{p.Detail}|{p.DamageReport}|{intent}|{string.Join('/',p.Options)}|{form}|{string.Join('/',p.Hints)}|{string.Join(',',p.Parts)}";
        if(_signature==signature)return;
        _signature=signature;
        var body=NCombatRoom.Instance?.GetCreatureNode(Creature)?.Visuals.Body;
        if(body==null){_signature="";return;}
        DisplayForm=form;
        body.Call("form",form);
        body.Call("sync",turn,choice,p.Parts);
        if(form==15 && body.Get("parts").AsGodotObject() is {} part)part.Call("mirror_hand",p.MirrorHand);
        _panel!.Call("present",p.Title,p.Detail,p.Options,choice,turn,p.Hints,form,body,p.Parts,(extra?.Text??"")+p.DamageReport);
        if(form==18 && NCombatRoom.Instance?.GetNodeOrNull<TextureRect>("%BgContainer/EndSky") is {} sky)
            sky.Texture=ResourceLoader.Load<Texture2D>(ForestMonster.ArtRoot+"art/lantern/belly.png");
    }
    protected async Task Swallow()
    {
        if(_belly)return;
        if(GodotObject.IsInstanceValid(_panel))
        {
            EngineSession.Recording?.CueEvent("finaleBite",0);
            _panel!.Call("bite");
        }
        await Pause(1.04);
        _belly=true;
        if(EngineSession.Current==null || !GodotObject.IsInstanceValid(_panel))return;
        NCombatRoom.Instance?.GetCreatureNode(Creature)?.Visuals.Body.Call("form",18);
        if(NCombatRoom.Instance?.GetNodeOrNull<TextureRect>("%BgContainer/EndSky") is {} sky)
            sky.Texture=ResourceLoader.Load<Texture2D>(ForestMonster.ArtRoot+"art/lantern/belly.png");
        await Pause(1.02);
    }
    protected static async Task Pause(double seconds)
    {
        var tree=(SceneTree)Engine.GetMainLoop();
        await tree.ToSignal(tree.CreateTimer(seconds,processAlways:false),SceneTreeTimer.SignalName.Timeout);
    }
    protected void Announce(string message)
    {
        if(!GodotObject.IsInstanceValid(_panel))return;
        // A cue is a one-shot event, not part of the persistent body/HP snapshot.
        EngineSession.Recording?.CueEvent("finaleAnnouncement",0,message);
        _panel!.Call("announce",message);
    }
}

internal sealed partial class EngineSession
{
    private Control? _finaleHud;
    private FinaleBoss? _finale;
    private ulong _nextTell;
    internal int[] GateOrder=Enumerable.Range(0,8).ToArray();
    private void BindFinale(JsonElement request)
    {
        if(!IsFinale)return;
        if(request.TryGetProperty("gate_order",out var order) && order.ValueKind==JsonValueKind.Array)
        {
            var ids=order.EnumerateArray().Select(a=>a.GetInt32()).Where(i=>i is >=0 and <8).Distinct().ToArray();
            if(ids.Length==8)GateOrder=ids;
        }
        _finale=CombatManager.Instance.DebugOnlyGetState()?.Enemies.Select(e=>e.Monster).OfType<FinaleBoss>().SingleOrDefault();
        if(_finale==null)return;
        if(NCombatRoom.Instance?.GetNodeOrNull<TextureRect>("%BgContainer/EndSky") is {} bg)bg.GlobalPosition=Vector2.Zero;
        _finaleHud=ResourceLoader.Load<PackedScene>(ForestMonster.ArtRoot+"finale_hud.tscn").Instantiate<Control>();
        ((Node)_overlay.Get("field").AsGodotObject()).AddChild(_finaleHud);
        _finale.Bind(_finaleHud);
        _overlay.GetTree().ProcessFrame+=FinaleTick;
    }
    internal bool IsArchitect=>_encounterName==nameof(SfArchitectFight);
    internal bool IsFinale=>_encounterName.StartsWith("SfHidden") || _encounterName.StartsWith("SfGate") && _encounterName!=nameof(SfGateShotFight) || _encounterName==nameof(SfArchitectFight);
    // The boss and its individual intent icons both attach their native
    // tooltip to the creature hitbox. Keep native layout and dismissal, but
    // draw that set after the mechanics panel on the expedition canvas.
    internal void RaiseFinaleTip(Control owner,NHoverTipSet tip)
    {
        if(_finale==null || _leaving || !GodotObject.IsInstanceValid(_finaleHud) ||
           NCombatRoom.Instance?.GetCreatureNode(_finale.Creature)?.Hitbox!=owner)return;
        tip.Reparent(_overlay);
        // Use the nearest free side, keeping the full native tooltip stack
        // on screen and off the pointer. If none fits, the tip stays on top.
        if(_finaleHud!.Get("frame").As<Control>() is not { } frame || !frame.IsVisibleInTree())return;
        Rect2? stack=null;
        foreach(var child in tip.GetChildren().OfType<Control>())
        {
            if(!child.Visible || child.Size.X<=0 || child.Size.Y<=0)continue;
            var box=child.GetGlobalRect();
            stack=stack?.Merge(box)??box;
        }
        var panel=frame.GetGlobalRect().Grow(10);
        if(stack is not { } bounds || !panel.Intersects(bounds))return;
        float top=58*_finaleHud.GetGlobalTransformWithCanvas().Scale.Y;
        var area=tip.GetViewportRect().GrowIndividual(-8,-top,-8,-8);
        var pointer=tip.GetViewport().GetMousePosition();
        Vector2[] shifts=[new(panel.End.X-bounds.Position.X,0),new(panel.Position.X-bounds.End.X,0),
            new(0,panel.End.Y-bounds.Position.Y),new(0,panel.Position.Y-bounds.End.Y)];
        foreach(var shift in shifts.OrderBy(s=>s.LengthSquared()))
        {
            var next=new Rect2(bounds.Position+shift,bounds.Size);
            if(!area.Encloses(next) || next.Grow(12).HasPoint(pointer))continue;
            tip.Position+=shift;
            break;
        }
    }
    private void FinaleTick()
    {
        ulong now=Time.GetTicksMsec();
        if(now<_nextTell || _leaving)return;
        _nextTell=now+160;
        _finale?.Tick();
    }
    private void DetachFinale()
    {
        if(_finale==null)return;
        _overlay.GetTree().ProcessFrame-=FinaleTick;
        if(GodotObject.IsInstanceValid(_finaleHud))_finaleHud!.QueueFree();
        _finale=null;
    }
}

[HarmonyPatch]
internal static class FinaleHooks
{
    [HarmonyPostfix,HarmonyPatch(typeof(NHoverTipSet),nameof(NHoverTipSet.CreateAndShow),
        new[]{typeof(Control),typeof(IEnumerable<IHoverTip>),typeof(HoverTipAlignment)})]
    private static void RaiseTip(Control owner,NHoverTipSet? __result)
    {
        if(__result!=null)EngineSession.Current?.RaiseFinaleTip(owner,__result);
    }
    [HarmonyPostfix,HarmonyPatch(typeof(NCreature),nameof(NCreature.SetAnimationTrigger))]
    private static void Animate(NCreature __instance,string trigger)
    {
        if(__instance.Entity.Monster is FinaleBoss boss && trigger is "Hit" or "Attack" or "Cast")
            __instance.Visuals.Body.Call("perform",trigger,boss.ReplayWindup ?? FinaleBoss.AttackWindup);
    }
    [HarmonyPostfix,HarmonyPatch(typeof(NCombatRoom),nameof(NCombatRoom.SetUpBackground))]
    private static void Stage(NCombatRoom __instance)
    {
        if(EngineSession.Current is not {IsFinale:true} run)return;
        string path=run.IsArchitect?"finale/summit":run.Region switch
        {
            "underdocks"=>"lantern/sea","wastes"=>"waste_field",
            "astral" or "hive" or "dune" or "factory" or "ruins"=>run.Region+"_field",
            _=>""
        };
        if(path=="")return;
        var sky=new TextureRect{Name="EndSky",Texture=ResourceLoader.Load<Texture2D>(ForestMonster.ArtRoot+"art/"+path+".png"),
            MouseFilter=Control.MouseFilterEnum.Ignore,ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize,
            StretchMode=TextureRect.StretchModeEnum.KeepAspectCovered};
        __instance.GetNode<Control>("%BgContainer").AddChild(sky);
        sky.Size=sky.GetViewportRect().Size;
        sky.GlobalPosition=Vector2.Zero;
    }
}
