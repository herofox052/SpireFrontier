using Godot;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.Commands;
using HarmonyLib;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Nodes.CommonUi;
using MegaCrit.Sts2.Core.Nodes.Screens.MainMenu;
using MegaCrit.Sts2.Core.Runs;

namespace SpireFrontier;

[ModInitializer(nameof(Initialize))]
public static class Entry
{
    public const string ModId = "SpireFrontier";
    public static void Initialize()
    {
        new Harmony("spirefrontier.expedition").PatchAll(typeof(Entry).Assembly);
        SteamExpedition.Listen();
        GD.Print("[SpireFrontier] Native expedition registered");
    }
}

// A release can arrive after the press already opened a frontier encounter.
// Vanilla's resume error handler otherwise clears the encounter's RunState.
[HarmonyPatch(typeof(NMainMenu), "OnContinueButtonPressed")]
internal static class ResumeGuard
{
    [HarmonyPrefix]
    internal static bool Prefix()
    {
        if (EngineSession.Active) return false;
        var overlay=NGame.Instance?.GetNodeOrNull<CanvasLayer>("FrontierMenu");
        return overlay == null || !overlay.Get("opened").AsBool();
    }
}

[HarmonyPatch(typeof(NMainMenu), nameof(NMainMenu._Ready))]
internal static class MenuHook
{
    private const string FileName = "camp-v2.json";

    [HarmonyPostfix]
    private static void Postfix(NMainMenu __instance)
    {
        var menu = __instance;
        Callable.From(() => Attach(menu)).CallDeferred();
    }

    private static void Attach(NMainMenu menu)
    {
        var game = NGame.Instance;
        if (game == null || !GodotObject.IsInstanceValid(menu) || !menu.IsInsideTree()) return;
        try
        {
            // The main menu is freed on each entry into NRun. Keep the campaign
            // and its peer on the persistent game node instead.
            if (game.GetNodeOrNull<CanvasLayer>("FrontierMenu") is { } retained)
            {
                EngineSession.MenuReturned();
                return;
            }
            var storage = ModStorage.For(Entry.ModId);
            var scene = ResourceLoader.Load<PackedScene>("res://SpireFrontier/demo/frontier.tscn");
            var overlay = scene.Instantiate<CanvasLayer>();
            overlay.Name = "FrontierMenu";
            overlay.ProcessMode = Node.ProcessModeEnum.Always;
            overlay.Set("embedded", true);
            var descriptions = new CardText();
            var catalogue=Loadout.Models();
            LessonActions.WatcherHooks(catalogue);
            var model=overlay.Get("g").AsGodotObject();
            model.Set("phobia_mode",Callable.From(() => MegaCrit.Sts2.Core.Saves.SaveManager.Instance.PrefsSave.PhobiaMode));
            model.Set("watcher",catalogue.ContainsKey("WatcherEruption_P"));
            model.Set("portrait_path",Callable.From<string,string>(key=>catalogue.TryGetValue(key,out var c)?c.PortraitPath:""));
            overlay.Get("g").AsGodotObject().Set("render_card",
                Callable.From<Godot.Collections.Dictionary,bool,bool,bool,Godot.Collections.Dictionary>(descriptions.Render));
            overlay.Set("sheet", storage.ReadModFolderText("cards.csv") ?? "");
            overlay.Set("can_open", Callable.From(() => !RunManager.Instance.IsInProgress &&
                NModalContainer.Instance?.OpenModal == null && game.MainMenu is { } current && current.IsVisibleInTree() && !current.SubmenuStack.SubmenusOpen));
            overlay.Set("sound", Callable.From<string>(evt =>
            {
                switch (evt)
                {
                    case "hover": SfxCmd.Play("event:/sfx/ui/clicks/ui_hover", .55f); break;
                    case "click": SfxCmd.Play("event:/sfx/ui/clicks/ui_click", .75f); break;
                    case "move": SfxCmd.Play("event:/sfx/ui/map/map_select", .8f); break;
                    case "gain": SfxCmd.Play("event:/sfx/ui/cards/card_movement_B_into_deck", .65f); break;
                }
            }));
            overlay.Set("assist_tick", Callable.From<int,string,string,string>((slot,join,order) =>
                EngineSession.Current?.Exchange(slot,join,order) ?? ""));
            overlay.Set("sync_mirror", Callable.From<string,bool>(frame => EngineSession.Current?.SyncReplica(frame) == true));
            // The campaign card face is a Control. NCardFlyVfx would send it
            // to a combat pile, so reuse its trail with our own destination.
            overlay.Set("card_trail", Callable.From<Control,bool>((card,silent) =>
            {
                var path = "res://scenes/vfx/card_trail_" + (silent ? "silent" : "ironclad") + ".tscn";
                if (!ResourceLoader.Exists(path)) return;
                var trail=NCardTrailVfx.Create(card,path);
                if (trail == null) return;
                trail.Name="StorageTrail";
                trail.ZIndex=card.ZIndex-1;
                card.GetParent().AddChild(trail);
                card.TreeExiting += () => {
                    if (GodotObject.IsInstanceValid(trail) && trail.IsInsideTree())
                        _ = trail.FadeOut();
                };
            }));
            RelicInspection.Bind(overlay);
            overlay.Set("gear_left", Callable.From<int,int>(slot => EngineSession.Current?.GearLeft(slot)??0));
            overlay.Set("gear_locked", Callable.From<int,bool>(slot => EngineSession.Current?.GearLocked(slot)??true));
            overlay.Set("gear_state", Callable.From<int>(() => EngineSession.Current?.GearState()??-1));
            overlay.Set("use_gear", Callable.From<int,bool>(slot => EngineSession.Current?.ClickRelic(slot)==true));
            overlay.Set("leave_lamp",Callable.From(()=>EngineSession.Current?.LeaveLamp()??false));
            overlay.Set("launch_engine", Callable.From<string>(json => EngineSession.Start(overlay, json)));
            overlay.Set("read_save", Callable.From(() => storage.ReadText(FileName) ?? ""));
            overlay.Set("backup_save", Callable.From<string, bool>(json => storage.WriteText("camp-before-reset.json", json)));
            overlay.Set("write_save", Callable.From<string, bool>(json => storage.WriteText(FileName, json)));
            var steam = new SteamExpedition(overlay);
            overlay.Set("steam_api",Callable.From<string,string,byte[],Godot.Collections.Dictionary>(steam.Request));
            overlay.TreeExiting += steam.Dispose;
            game.AddChild(overlay);
            GD.Print("[SpireFrontier] Menu attached");
#if FRONTIER_TEST
            EngineProbe.Start(overlay);
#endif
        }
        catch (Exception error)
        {
            GD.PrintErr($"[SpireFrontier] Menu setup failed: {error}");
        }
    }
}
