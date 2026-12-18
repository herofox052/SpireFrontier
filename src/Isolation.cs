using HarmonyLib;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Screens.Map;
using MegaCrit.Sts2.Core.Platform;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Saves;

namespace SpireFrontier;

// All hooks are no-ops as soon as this machine leaves its temporary expedition.
[HarmonyPatch]
internal static class Isolation
{
    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.Progress), MethodType.Getter)]
    private static bool Progress(ref ProgressState __result)
    {
        if (EngineSession.Current?.Progress is not { } copy) return true;
        __result = copy;
        return false;
    }

    // These methods access the underlying progress store directly.
    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.SeenFtue))]
    private static bool Tutorial(ref bool __result)
    {
        if (!EngineSession.Active) return true;
        __result = true;
        return false;
    }

    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.MarkFtueAsComplete))]
    private static bool Ftue() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.MarkPotionAsSeen))]
    private static bool Potion() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.MarkCardAsSeen))]
    private static bool Card() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.MarkRelicAsSeen))]
    private static bool Relic() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.SaveRunHistory))]
    private static bool History() => !EngineSession.Active;

    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.SaveRun))]
    private static bool Save(ref Task __result)
    {
        if (!EngineSession.Active) return true;
        __result = Task.CompletedTask;
        return false;
    }

    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.SaveProgressFile))]
    private static bool SaveProgress() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.UpdateProgressAfterCombatWon))]
    private static bool ProgressWin() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(SaveManager), nameof(SaveManager.DeleteCurrentRun))]
    private static bool Delete() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(AchievementsUtil), nameof(AchievementsUtil.Unlock))]
    private static bool Achievement() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(RunManager), nameof(RunManager.WriteReplay))]
    private static bool Replay() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(NCombatUi), "OnCombatWon")]
    private static bool SuppressVanillaRewards() => !EngineSession.Active;
    [HarmonyPrefix, HarmonyPatch(typeof(NRun), nameof(NRun.ShowGameOverScreen))]
    private static bool GameOver() => !EngineSession.Active;

    [HarmonyPrefix, HarmonyPatch(typeof(RunManager), nameof(RunManager.OnEnded))]
    private static bool EndRun(bool isVictory)
    {
        if (EngineSession.Current is not { } active) return true;
        active.Complete(isVictory);
        return false;
    }

    [HarmonyPrefix, HarmonyPatch(typeof(RunManager), nameof(RunManager.Abandon))]
    private static bool Abandon()
    {
        if (EngineSession.Current is not { } active) return true;
        active.Complete(false);
        return false;
    }

    [HarmonyPrefix, HarmonyPatch(typeof(NMapScreen), nameof(NMapScreen.Open))]
    private static bool BlockTowerMap(NMapScreen __instance, ref NMapScreen __result, bool isOpenedFromTopBar)
    {
        if (!EngineSession.Active) return true;
        if (isOpenedFromTopBar) EngineSession.Current?.ShowExpeditionMap();
        __result = __instance;
        return false;
    }
}
