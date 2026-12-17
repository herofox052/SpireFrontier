using BaseLib;
using HarmonyLib;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Logging;
using MegaCrit.Sts2.Core.Map;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Multiplayer.Game;
using MegaCrit.Sts2.Core.Nodes.Screens.Map;
using MegaCrit.Sts2.Core.Runs;
using Logger = MegaCrit.Sts2.Core.Logging.Logger;

namespace SpireFrontier;

[ModInitializer(nameof(Initialize))]
public static class Entry
{
    public const string ModId = "SpireFrontier";

    // This first build verifies the mod entry point without patching gameplay or writing saves.
    public static void Initialize()
    {
        var log = new Logger(ModId, LogType.Generic);
        var labels = Godot.FileAccess.FileExists("res://SpireFrontier/ui/labels.json");
        log.Info($"Game {ModHelper.GetGameVersion()} | labels={labels} | " +
                 $"BaseLib={typeof(BaseLibMain).Assembly.GetName().Version} | " +
                 $"Harmony={typeof(Harmony).Assembly.GetName().Version}");
        log.Info($"Map={typeof(NMapScreen).Name}, {nameof(ActMap.GetPoint)}, " +
                 $"{nameof(RunState.VisitedMapCoords)} | " +
                 $"Co-op={typeof(MapSelectionSynchronizer).Name}.{nameof(MapSelectionSynchronizer.OnLocalPlayerVotedFor)}, " +
                 $"{typeof(ActionQueueSynchronizer).Name}.{nameof(ActionQueueSynchronizer.RequestEnqueue)}");
    }
}
