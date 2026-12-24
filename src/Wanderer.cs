using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Helpers;
using MegaCrit.Sts2.Core.Localization;
using MegaCrit.Sts2.Core.HoverTips;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.sts2.Core.Nodes.TopBar;

namespace SpireFrontier;

internal static class PaintedActor
{
    internal static NCreatureVisuals Build(string name, Node2D unit, float width, float height)
    {
        var root = new NCreatureVisuals { Name = name };
        void Add(Node node, string name)
        {
            node.Name=name;
            root.AddChild(node);
            node.Owner=root;
            node.UniqueNameInOwner=true;
        }
        Add(unit,"Visuals");
        Add(new Control {Position = new(-width/2,-height), Size=new(width,height),
            MouseFilter=Control.MouseFilterEnum.Ignore},"Bounds");
        Add(new Marker2D {Position = new(0,-height-72)},"IntentPos");
        Add(new Marker2D {Position = new(0,-height*.52f)},"CenterPos");
        Add(new Marker2D {Position = new(0,-height-22)},"OrbPos");
        Add(new Marker2D {Position = new(-width*.3f,-height*.83f)},"TalkPos");
        Add(new Control {MouseFilter=Control.MouseFilterEnum.Ignore},"FormVfx");
        return root;
    }
}

[HarmonyPatch]
internal static class Wanderer
{
    private static bool InExpedition(Creature creature) =>
        creature.Player is { } p && EngineSession.Current is {} s && !s.IsCompanion(p) && s.State?.Players.Contains(p) == true;

    [HarmonyPrefix, HarmonyPatch(typeof(Creature),nameof(Creature.CreateVisuals))]
    private static bool Create(Creature __instance, ref NCreatureVisuals __result)
    {
        if(__instance.Player is {} p && EngineSession.Current is {} battle && battle.StoryName(p) is {Length:>0} name)
        {
            var art=CompanionArt.Create(name,p);
            if(art==null)return true;
            __result=art;
            return false;
        }
        if (!InExpedition(__instance)) return true;
        var unit = ResourceLoader.Load<PackedScene>(ForestMonster.ArtRoot+"wanderer.tscn").Instantiate<Node2D>();
        unit.Call("configure",295, __instance.Player != EngineSession.Current!.Player);
        __result = PaintedActor.Build("Wanderer",unit,223,295);
        return false;
    }

    [HarmonyPostfix, HarmonyPatch(typeof(Creature),nameof(Creature.Name),MethodType.Getter)]
    private static void Name(Creature __instance, ref string __result)
    {
        if (InExpedition(__instance)) __result = EngineSession.Current!.DisplayName(__instance.Player!);
        else if(__instance.Player is {} p && EngineSession.Current?.StoryName(p) is {Length:>0} name)__result=EngineSession.PublicName(name);
    }

    [HarmonyPrefix, HarmonyPatch(typeof(NTopBarPortrait),nameof(NTopBarPortrait.Initialize))]
    private static bool Portrait(NTopBarPortrait __instance, Player player)
    {
        if (EngineSession.Current?.Player != player) return true;
        var portrait = new TextureRect
        {
            Name="WandererPortrait", MouseFilter=Control.MouseFilterEnum.Ignore,
            ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize, StretchMode=TextureRect.StretchModeEnum.KeepAspectCentered,
            Texture=new AtlasTexture { Atlas=ResourceLoader.Load<Texture2D>(ForestMonster.ArtRoot+"art/wanderer.png"),
                Region=new Rect2(147,9,206,206), FilterClip=true }
        };
        __instance.AddChild(portrait);
        portrait.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        return false;
    }

    [HarmonyPostfix, HarmonyPatch(typeof(AscensionHelper),nameof(AscensionHelper.GetPortraitHoverTip))]
    private static void Tip(IRunState runState, ref HoverTip __result)
    {
        if (!ReferenceEquals(EngineSession.Current?.State,runState)) return;
        var title = new LocString("ascension","PORTRAIT_TITLE_NO_ASCENSION");
        title.Add("character","游荡者");
        __result = new HoverTip(title,"余烬远征");
    }

    [HarmonyPostfix, HarmonyPatch(typeof(NEnergyCounter),"RefreshLabel")]
    private static void Orb(Player ____player, Control ____layers, Control ____rotationLayers)
    {
        if (EngineSession.Current?.Player != ____player || ____player?.PlayerCombatState?.Energy is not > 0) return;
        var ink=ModelDb.CardPool<WandererPool>().Ink;
        foreach (var layer in ____layers.GetChildren().Concat(____rotationLayers.GetChildren()).OfType<TextureRect>())
            layer.Material=ink;
    }

    [HarmonyPostfix, HarmonyPatch(typeof(NCreature),nameof(NCreature.SetAnimationTrigger))]
    private static void Animate(NCreature __instance,string trigger)
    {
        if (InExpedition(__instance.Entity) && trigger is "Attack" or "Attack2" or "Hit" or "Cast" or "Skill" or "Defend" or "Buff" or "PowerUp" or "Dead" or "Revive")
        {
            __instance.Visuals.Body.Call("perform",trigger);
            var motions=EngineSession.Current!.HeroMotions;
            var player=__instance.Entity.Player!;
            motions[player]=(motions.GetValueOrDefault(player).Seq+1,trigger);
        }
    }

    [HarmonyPrefix, HarmonyPatch(typeof(NCreature),nameof(NCreature.StartDeathAnim))]
    private static void Death(NCreature __instance) => Animate(__instance,"Dead");
}
