using System.Reflection;
using System.Text.Json;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.Nodes.Vfx.Cards;
using MegaCrit.Sts2.Core.Nodes.Vfx.Forms;

namespace SpireFrontier;

// Only local, explicitly registered presentation calls can be replayed. No scene
// supplied by another machine is loaded and no combat command is re-executed.
internal sealed partial class EngineSession
{
    private sealed record Cue(int seq,string kind,int layer,object?[] args);
    private readonly Queue<Cue> _cues=new();
    private int _visualSeq,_seenVisual;
    private readonly Dictionary<int,NFormVfx> _forms=[];
    internal static EngineSession? Recording=>Current is {IsReplica:false,_leaving:false,Support:not null} s ? s : null;

    private static readonly HashSet<string> Paths=typeof(VfxCmd).GetFields(BindingFlags.Public|BindingFlags.Static)
        .Where(f=>f.IsLiteral && f.FieldType==typeof(string)).Select(f=>(string)f.GetRawConstantValue()!)
        .Concat(["vfx/vfx_blood_wall","vfx/vfx_dramatic_entrance_fullscreen","vfx/vfx_kin_poof","vfx/vfx_molten_fist"]).ToHashSet();

    internal void CueEvent(string name,int layer,params object?[] args)
    {
        _cues.Enqueue(new(++_visualSeq,name,layer,args));
        while(_cues.Count>80)_cues.Dequeue();
        _overlay.Call("combat_visual_dirty");
#if FRONTIER_TEST
        GD.Print($"SF_TEST ORIGIN {_visualSeq} {name} {layer}");
#endif
    }

    // Use the local actor's position when possible. The camera and ordering
    // of the party on the two screens are not necessarily the same.
    private static float[] Point(Vector2 origin)
    {
        var room=NCombatRoom.Instance!;
        foreach(var node in room.CreatureNodes)
        {
            if(node.Entity.CombatId is not uint id)continue;
            if(origin.DistanceSquaredTo(node.VfxSpawnPosition)<1)return [1,id];
            if(origin.DistanceSquaredTo(node.GetBottomOfHitbox())<1)return [2,id];
            if(origin.DistanceSquaredTo(node.GlobalPosition)<1)return [3,id];
        }
        var size=room.GetViewportRect().Size;
        return [0,origin.X/size.X,origin.Y/size.Y];
    }
    private Vector2 ResolvePoint(JsonElement p)
    {
        int kind=p[0].GetInt32();
        if(kind==0 && p.GetArrayLength()==3)
            return new Vector2(Math.Clamp(p[1].GetSingle(),-2,3),Math.Clamp(p[2].GetSingle(),-2,3))*NCombatRoom.Instance!.GetViewportRect().Size;
        if(kind is <1 or >3 || p.GetArrayLength()!=2)throw new InvalidDataException("Invalid effect anchor");
        var node=NCombatRoom.Instance!.GetCreatureNode(_actors[p[1].GetInt32()])!;
        return kind switch {1=>node.VfxSpawnPosition,2=>node.GetBottomOfHitbox(),_=>node.GlobalPosition};
    }
    internal void RecordScene(Vector2 pos,string path)
    {
        if(Paths.Contains(path))CueEvent("scene",0,path,Point(pos));
    }
    internal void RecordFull(Creature? source,string path)
    {
        if(source?.CombatId is uint id && Paths.Contains(path))CueEvent("full",0,path,id);
    }
    internal void RecordSpecial(Node sender,string name,object? arg)
    {
        foreach(var node in NCombatRoom.Instance!.CreatureNodes)
            if(node.IsAncestorOf(sender) && node.Entity.CombatId is uint id){CueEvent(name,0,id,arg);break;}
    }
    private static object? Encode(object? x)=>x switch {
        Creature c=>c.CombatId,
        // Copy the IDs now; the targeting list can change before TreeEntered.
        List<Creature> targets=>targets.Select(c=>c.CombatId).ToArray(),
        PowerModel p=>new object?[]{p.Owner.CombatId,p.Id.Entry},
        Color c=>new[]{c.R,c.G,c.B,c.A},
        Vector2 v=>Point(v),
        Texture2D texture=>ModelDb.AllPotions.FirstOrDefault(p=>p.ImagePath==texture.ResourcePath)?.Id.Entry,
        ICombatState=>null,
        _=>x
    };
    private object? Decode(Type t,JsonElement x,CombatState battle)
    {
        if(t==typeof(ICombatState))return battle;
        if(t==typeof(Creature))return _actors[x.GetInt32()];
        if(t==typeof(List<Creature>))
        {
            if(x.GetArrayLength() is <1 or >32)throw new InvalidDataException("Invalid sweep size");
            var targets=new List<Creature>(x.GetArrayLength());
            foreach(var id in x.EnumerateArray())
            {
                if(!_actors.TryGetValue(id.GetInt32(),out var target) || targets.Contains(target))
                    throw new InvalidDataException("Invalid sweep target");
                targets.Add(target);
            }
            return targets;
        }
        if(x.ValueKind==JsonValueKind.Null && (Nullable.GetUnderlyingType(t)!=null || t==typeof(Texture2D)))return null;
        if(t==typeof(PowerModel))return _actors[x[0].GetInt32()].Powers.First(p=>p.Id.Entry==x[1].GetString());
        if(t==typeof(Color) && x.GetArrayLength()==4)
        {
            float Component(int i)=>Math.Clamp(x[i].GetSingle(),0,16);
            return new Color(Component(0),Component(1),Component(2),Component(3));
        }
        if(t==typeof(Vector2))return ResolvePoint(x);
        if(t==typeof(Vector2?))return new Vector2(x[0].GetSingle(),x[1].GetSingle());
        if(t==typeof(Texture2D))return ModelDb.AllPotions.FirstOrDefault(p=>p.Id.Entry==x.GetString())?.Image;
        if(t==typeof(string) && x.GetString() is {Length:<=512} text)return text;
        if(t==typeof(bool))return x.GetBoolean();
        if(t==typeof(float))return Math.Clamp(x.GetSingle(),-1000f,1000f);
        if(t==typeof(double)||t==typeof(double?))return Math.Clamp(x.GetDouble(),0,30);
        if(t==typeof(decimal))return x.GetDecimal();
        if(t.IsEnum && Enum.IsDefined(t,Enum.ToObject(t,x.GetInt32())))return Enum.ToObject(t,x.GetInt32());
        throw new InvalidDataException("Unsupported effect parameter");
    }
    internal void RecordCall(MethodBase m,object?[] args,Node? node)
    {
        try
        {
            string name=CombatCues.Key(m);
            var values=args.Select(Encode).ToArray();
            if(m.DeclaringType==typeof(NItemThrowVfx) && args[3] is Vector2 scale)values[3]=new[]{scale.X,scale.Y};
            if(node==null){CueEvent(name,0,values);return;}
            void Emit()
            {
                if(Recording!=this || NCombatRoom.Instance is not {} room)return;
                var parent=node.GetParent();
                int layer=parent==room.BackCombatVfxContainer?1:parent==NRun.Instance?.GlobalUi?2:0;
                CueEvent(name,layer,values);
            }
            if(node.IsInsideTree())Emit();
            else node.Connect(Node.SignalName.TreeEntered,Callable.From(Emit),(uint)GodotObject.ConnectFlags.OneShot);
        }
        catch(Exception ex){GD.PrintErr($"[SpireFrontier] Capture {m.Name}: {ex.Message}");}
    }
    private void PlayCues(JsonElement f,CombatState battle,NCombatRoom room)
    {
        foreach(var e in f.GetProperty("fx").EnumerateArray())
        {
            int seq=e.GetProperty("seq").GetInt32();
            if(seq<=_seenVisual)continue;
            _seenVisual=seq;
            var key=e.GetProperty("kind").GetString()!;
            try
            {
                var a=e.GetProperty("args");
                NCreature Actor()=>room.GetCreatureNode(_actors[a[0].GetInt32()])!;
                switch(key)
                {
                    case "scene":
                        if(a[0].GetString() is {} path && Paths.Contains(path))
                            VfxCmd.PlayVfx(ResolvePoint(a[1]),path,room.CombatVfxContainer);
                        break;
                    case "full":
                        if(a[0].GetString() is {} screen && Paths.Contains(screen))
                            VfxCmd.PlayFullScreenInCombat(screen,_actors[a[1].GetInt32()]);
                        break;
                    // The boss can be temporarily absent from the living-enemy
                    // list during a resurrection. Its room HUD stays attached.
                    case "finaleAnnouncement":
                        if(IsReplica && GodotObject.IsInstanceValid(_finaleHud) &&
                           a.GetArrayLength()==1 && a[0].GetString() is { Length: >0 and <=512 } message)
                            _finaleHud!.Call("announce",message);
                        break;
                    case "finaleBite":
                        if(IsReplica && _encounterName==nameof(SfGate1Fight) && GodotObject.IsInstanceValid(_finaleHud))
                            _finaleHud!.Call("bite");
                        break;
                    case "anim":
                        if(a[1].GetString() is not {Length:>0 and <=80} trigger)break;
                        // StartDeathAnim owns both the visual and the lifetime of the corpse.
                        if(trigger=="Dead")break;
                        var actor=Actor();
                        if(actor.Entity.Monster is FinaleBoss finale && a.GetArrayLength()>=5)
                        {
                            // A delayed bite must not turn into a bell attack after the transition.
                            if(a[4].GetInt32()!=finale.DisplayForm)break;
                            finale.ReplayWindup=Math.Clamp(a[3].GetSingle(),0f,.32f);
                            try { actor.SetAnimationTrigger(trigger); }
                            finally { finale.ReplayWindup=null; }
                            break;
                        }
                        if(actor.Entity.Monster is ForestMonster wild)
                            wild.ReplayElement=a[2].GetString() is {} tag && ElementIntent.Known(tag)?tag:"";
                        if(trigger!="Hatch" || actor.Entity.Monster is not MegaCrit.Sts2.Core.Models.Monsters.ToughEgg {IsHatched:true})
                            actor.SetAnimationTrigger(trigger);
                        break;
                    case "beam":Actor().GetSpecialNode<NKinPriestBeamVfx>("Visuals/Beam")?.Fire();break;
                    case "aim":Actor().GetSpecialNode<NSnappingJaxfruitVfx>("Visuals/NSnappingJaxfruitVfx")?.SetTarget(_actors[a[1].GetInt32()]);break;
                    case "spores":Actor().Visuals.GetCurrentBody().GetNodeOrNull<NFlyconidSporesVfx>("%VfxController")?.SetSporeTypeIsVulnerable(a[1].GetBoolean());break;
                    case "form":
                        if(_forms.TryGetValue(a[0].GetInt32(),out var form) && GodotObject.IsInstanceValid(form))
                            form.OnEffectTriggered();
                        break;
                    default:
                        if(!CombatCues.Allowed.TryGetValue(key,out var call))continue;
                        var parameters=call.GetParameters();
                        if(a.GetArrayLength()!=parameters.Length)continue;
                        var args=parameters.Select((p,i)=>Decode(p.ParameterType,a[i],battle)).ToArray();
                        object? receiver=call.IsStatic?null:call.DeclaringType==typeof(NGame)?NGame.Instance:room;
                        if(call.Invoke(receiver,args) is Node fx && fx.GetParent()==null)
                        {
                            Node parent=e.GetProperty("layer").GetInt32() switch {1=>room.BackCombatVfxContainer,2=>NRun.Instance!.GlobalUi,_=>room.CombatVfxContainer};
                            parent.AddChild(fx);
                        }
                        break;
                }
#if FRONTIER_TEST
                GD.Print($"SF_TEST MIRROR {seq} {key} {e.GetProperty("layer")}");
#endif
            }
            catch(Exception ex){GD.PrintErr($"[SpireFrontier] Visual {key}: {ex.GetBaseException().Message}");}
        }
    }
    private void SyncForm(int id,Creature creature)
    {
        if(!creature.IsPlayer)return;
        var power=creature.Powers.FirstOrDefault(p=>p is DemonFormPower or SerpentFormPower);
        if(_forms.TryGetValue(id,out var form))
        {
            if(power!=null && GodotObject.IsInstanceValid(form))return;
            if(GodotObject.IsInstanceValid(form))form.SetActive(false);
            _forms.Remove(id);
        }
        if(power==null)return;
        NFormVfx? next=power is DemonFormPower?NDemonFormVfx.Create(creature):NSerpentFormVfx.Create(creature);
        if(next!=null)_forms[id]=next;
    }
}

[HarmonyPatch]
internal static class CombatCues
{
    private static readonly Type[] Factories=[
        typeof(NBigSlashVfx),typeof(NBigSlashImpactVfx),typeof(NDaggerSprayFlurryVfx),typeof(NDaggerSprayImpactVfx),
        typeof(NFireBurningVfx),typeof(NFireBurstVfx),typeof(NFireSmokePuffVfx),typeof(NGaseousImpactVfx),
        typeof(NGrandFinaleVfx),typeof(NGrandFinaleImpactVfx),typeof(NGroundFireVfx),typeof(NHealNumVfx),
        typeof(NHorizontalLinesVfx),typeof(NItemThrowVfx),typeof(NKinPriestGrenadeVfx),typeof(NLineBurstVfx),
        typeof(NLiquidOverlayVfx),typeof(NPoisonImpactVfx),typeof(NShivThrowVfx),typeof(NSmokePuffVfx),
        typeof(NSmokyVignetteVfx),typeof(NSplashVfx),typeof(NSporeImpactVfx),typeof(NStabVfx),typeof(NStunnedVfx),
        typeof(NThinSliceVfx),typeof(NWormyImpactVfx),typeof(NFanOfKnivesVfx),typeof(NHellraiserVfx),
        typeof(NNightmareHandsVfx),typeof(NSpikeSplashVfx),typeof(NPowerUpVfx),typeof(NPowerFlashVfx),typeof(NSpeechBubbleVfx)
    ];
    // Patch only the entry point called by the card, not every overload.
    // Sweeping Beam spawns its own impacts, and Spike Splash already spawns
    // both foreground and background ground spikes. Hyperbeam's impact is a
    // separate call by the card and must be forwarded independently.
    private static MethodInfo? Factory(Type type,params Type[] signature)=>
        type.GetMethod("Create",BindingFlags.Public|BindingFlags.Static,signature);
    private static readonly MethodInfo?[] SkillFactories=[
        Factory(typeof(NHyperbeamVfx),typeof(Creature),typeof(Creature)),
        Factory(typeof(NHyperbeamImpactVfx),typeof(Creature),typeof(Creature)),
        Factory(typeof(NSweepingBeamVfx),typeof(Creature),typeof(List<Creature>)),
        Factory(typeof(NMinionDiveBombVfx),typeof(Creature),typeof(Creature)),
        Factory(typeof(NSmallMagicMissileVfx),typeof(Vector2),typeof(Color)),
        Factory(typeof(NLargeMagicMissileVfx),typeof(Vector2),typeof(Color)),
        Factory(typeof(NBolasVfx),typeof(Creature),typeof(Creature)),
        Factory(typeof(NScratchVfx),typeof(Creature),typeof(bool)),
        Factory(typeof(NGoopyImpactVfx),typeof(Creature)),
        Factory(typeof(NChoVfx),typeof(Creature)),
        Factory(typeof(NKiVfx),typeof(Creature)),
        Factory(typeof(NWahVfx),typeof(Creature)),
        Factory(typeof(NTestSubjectBurnVfx)),
        // VfxCmd normally instantiates these scenes directly. Direct calls
        // to Create bypass VfxCmd and are therefore a different path.
        Factory(typeof(NStarryImpactVfx),typeof(Vector2)),
        Factory(typeof(NHeavyBluntVfx),typeof(Vector2))
    ];
    internal static string Key(MethodBase m)=>m.DeclaringType!.Name+"."+m.Name+"."+m.GetParameters().FirstOrDefault()?.ParameterType.Name;
    private static IEnumerable<MethodInfo> TargetMethods()=>Factories.SelectMany(t=>t.GetMethods(BindingFlags.Static|BindingFlags.Public))
        .Where(m=>m.Name is "Create" or "CreateNormal" or "CreateGhostly" &&
             (m.GetParameters().Length==0 || m.GetParameters()[0].ParameterType!=typeof(Vector2) ||
              m.DeclaringType==typeof(NItemThrowVfx) || m.DeclaringType==typeof(NSplashVfx) || m.DeclaringType==typeof(NGaseousImpactVfx)) &&
             (m.DeclaringType!=typeof(NSpeechBubbleVfx) || m.GetParameters()[1].ParameterType==typeof(Creature)) &&
             (m.DeclaringType!=typeof(NGaseousImpactVfx) || m.GetParameters()[0].ParameterType==typeof(Vector2)))
        .Concat(SkillFactories.OfType<MethodInfo>());
    internal static readonly Dictionary<string,MethodInfo> Allowed=TargetMethods().Concat(CameraCues.Methods()).ToDictionary(Key);
    private static void Postfix(MethodBase __originalMethod,object[] __args,Node? __result)
    {
        if(__result!=null)EngineSession.Recording?.RecordCall(__originalMethod,__args,__result);
    }
}

[HarmonyPatch]
internal static class CameraCues
{
    // These effects call ScreenShake themselves, often several frames after
    // Create. Their native sequences run on the replica too. Filter the
    // originating sequence, never another simultaneous hit of the same size.
    private static readonly HashSet<Type> SelfShaking=[
        typeof(NHyperbeamVfx),typeof(NSweepingBeamVfx),typeof(NMinionDiveBombVfx),
        typeof(NSmallMagicMissileVfx),typeof(NLargeMagicMissileVfx),typeof(NScratchVfx),
        typeof(NStarryImpactVfx),typeof(NHeavyBluntVfx),typeof(NScreamVfx),
        typeof(NBigSlashImpactVfx),typeof(NDaggerSprayImpactVfx),typeof(NFireBurstVfx),
        typeof(NGrandFinaleVfx),typeof(NShivThrowVfx)
    ];
    [HarmonyTargetMethods]
    internal static IEnumerable<MethodInfo> Methods()=>typeof(NGame).GetMethods().Where(m=>
        m.Name is "ScreenShake" or "ScreenShakeTrauma" or "ScreenRumble" or "DoHitStop")
        .Append(AccessTools.Method(typeof(NCombatRoom),"RadialBlur"));
    private static void Postfix(MethodBase __originalMethod,object[] __args)
    {
        if(EngineSession.Recording is not {} session)return;
        if(__originalMethod.Name==nameof(NGame.ScreenShake))
        {
            foreach(var frame in new System.Diagnostics.StackTrace(1,false).GetFrames())
            {
                // MoveNext belongs to the generated nested async state machine.
                var type=frame.GetMethod()?.DeclaringType;
                if(type!=null && SelfShaking.Contains(type.DeclaringType??type))return;
            }
        }
        session.RecordCall(__originalMethod,__args,null);
    }
}

[HarmonyPatch]
internal static class SceneCues
{
    [HarmonyPostfix,HarmonyPatch(typeof(VfxCmd),nameof(VfxCmd.PlayVfx))]
    private static void Scene(Vector2 position,string path,Control? vfxContainer)
    {
        if(vfxContainer!=null)EngineSession.Recording?.RecordScene(position,path);
    }
    [HarmonyPostfix,HarmonyPatch(typeof(VfxCmd),nameof(VfxCmd.PlayFullScreenInCombat))]
    private static void Full(string path,Creature? spawner)=>EngineSession.Recording?.RecordFull(spawner,path);
    [HarmonyPostfix,HarmonyPatch(typeof(NCreature),nameof(NCreature.SetAnimationTrigger))]
    private static void Trigger(NCreature __instance,string trigger)
    {
        if(EngineSession.Recording is {} s && __instance.Entity.CombatId is uint id)
        {
            if(__instance.Entity.Monster is FinaleBoss boss)
                s.CueEvent("anim",0,id,trigger,"",FinaleBoss.AttackWindup,boss.DisplayForm);
            else s.CueEvent("anim",0,id,trigger,(__instance.Entity.Monster as ForestMonster)?.Strike??"");
        }
    }
    [HarmonyPostfix,HarmonyPatch(typeof(NKinPriestBeamVfx),nameof(NKinPriestBeamVfx.Fire))]
    private static void Beam(NKinPriestBeamVfx __instance)=>EngineSession.Recording?.RecordSpecial(__instance,"beam",null);
    [HarmonyPostfix,HarmonyPatch(typeof(NSnappingJaxfruitVfx),nameof(NSnappingJaxfruitVfx.SetTarget))]
    private static void Aim(NSnappingJaxfruitVfx __instance,Creature __0)=>EngineSession.Recording?.RecordSpecial(__instance,"aim",__0.CombatId);
    [HarmonyPostfix,HarmonyPatch(typeof(NFlyconidSporesVfx),nameof(NFlyconidSporesVfx.SetSporeTypeIsVulnerable))]
    private static void Spores(NFlyconidSporesVfx __instance,bool __0)=>EngineSession.Recording?.RecordSpecial(__instance,"spores",__0);
    [HarmonyPostfix,HarmonyPatch(typeof(NFormVfx),nameof(NFormVfx.OnEffectTriggered))]
    private static void Pulse(NFormVfx __instance)=>EngineSession.Recording?.RecordSpecial(__instance,"form",null);
}
