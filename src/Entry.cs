using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Nodes.Screens.MainMenu;

namespace SpireFrontier;

[ModInitializer(nameof(Initialize))]
public static class Entry
{
    public const string ModId = "SpireFrontier";
    public static void Initialize()
    {
        new Harmony("spirefrontier.expedition").PatchAll(typeof(Entry).Assembly);
        GD.Print("[SpireFrontier] Expedition menu registered");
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
        if (!GodotObject.IsInstanceValid(menu) || !menu.IsInsideTree() || menu.HasNode("FrontierMenu")) return;
        try
        {
            var storage = ModStorage.For(Entry.ModId);
            var scene = ResourceLoader.Load<PackedScene>("res://SpireFrontier/demo/frontier.tscn");
            var overlay = scene.Instantiate<CanvasLayer>();
            overlay.Name = "FrontierMenu";
            overlay.Set("embedded", true);
            overlay.Set("sheet", storage.ReadModFolderText("cards.csv") ?? "");
            overlay.Set("can_open", Callable.From(() => menu.IsVisibleInTree() && !menu.SubmenuStack.SubmenusOpen));
            overlay.Set("read_save", Callable.From(() => storage.ReadText(FileName) ?? ""));
            overlay.Set("write_save", Callable.From<string, bool>(json => storage.WriteText(FileName, json)));
            menu.AddChild(overlay);
            GD.Print("[SpireFrontier] Menu attached");
        }
        catch (Exception error)
        {
            GD.PrintErr($"[SpireFrontier] Menu setup failed: {error.Message}");
        }
    }
}
