using System.Reflection;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Nodes.Cards;

namespace SpireFrontier;

// No cards are injected into the game's draft tables. The original fallback
// paths are real, preloadable resources. The final pigment comes from our pack.
public abstract class ExpeditionPool : CardPoolModel
{
    public override bool IsColorless => false;
    public override string CardFrameMaterialPath => "card_frame_red";
    public override string EnergyColorName => "ironclad";
    protected override CardModel[] GenerateAllCards() => [];
    private ShaderMaterial? _ink;
    internal ShaderMaterial Ink
    {
        get
        {
            if (_ink != null && GodotObject.IsInstanceValid(_ink)) return _ink;
            _ink = new ShaderMaterial { Shader=ResourceLoader.Load<Shader>(ForestMonster.ArtRoot+"origin.gdshader") };
            _ink.SetShaderParameter("beast", this is BeastPool);
            return _ink;
        }
    }
}

public sealed class WandererPool : ExpeditionPool
{
    public override string Title => "游荡者";
    public override Color DeckEntryCardColor => new("3979d6");
    public override Color EnergyOutlineColor => new("18285c");
}

public sealed class BeastPool : ExpeditionPool
{
    public override string Title => "怪物";
    public override Color DeckEntryCardColor => new("e87922");
    public override Color EnergyOutlineColor => new("712407");
}

// Use the normal card layout exclusively in expedition rendering. Keeping
// CardModel.Rarity unchanged is important for effects, clones and net snapshots.
// The frame and banner getters also check Ancient (returning a beta frame and
// special banner), even after the NCard node itself has selected normal artwork.
[HarmonyPatch]
internal static class ExpeditionCardLayout
{
    [HarmonyTargetMethods]
    private static IEnumerable<MethodBase> Targets()
    {
        foreach (string method in new[] { "Reload", "UpdatePortrait", nameof(NCard.SetPortraitTexture), "ReloadOverlay" })
            yield return AccessTools.Method(typeof(NCard), method);
        yield return AccessTools.PropertyGetter(typeof(CardModel), "FramePath");
        yield return AccessTools.PropertyGetter(typeof(CardModel), "BannerTexturePath");
    }

    private static CardRarity LayoutRarity(CardModel card)
    {
        var rarity = card.Rarity;
        return EngineSession.Active && rarity == CardRarity.Ancient ? CardRarity.Common : rarity;
    }

    [HarmonyTranspiler]
    private static IEnumerable<CodeInstruction> SelectLayout(IEnumerable<CodeInstruction> instructions) =>
        instructions.MethodReplacer(
            AccessTools.PropertyGetter(typeof(CardModel), nameof(CardModel.Rarity)),
            AccessTools.Method(typeof(ExpeditionCardLayout), nameof(LayoutRarity)));
}

[HarmonyPatch]
internal static class CardOrigins
{
    // NCard assigns this to the normal banner, portrait rim and type plaque.
    // Recycled non-mythic cards reload their original material automatically.
    private static Material? _mythic;
    [HarmonyPrefix, HarmonyPatch(typeof(CardModel),nameof(CardModel.BannerMaterial),MethodType.Getter)]
    private static bool Banner(CardModel __instance,ref Material __result)
    {
        if (!EngineSession.Active || __instance.Rarity != CardRarity.Ancient) return true;
        if (_mythic == null || !GodotObject.IsInstanceValid(_mythic))
            _mythic = ResourceLoader.Load<ShaderMaterial>(ForestMonster.ArtRoot+"mythic_card.tres");
        if (_mythic == null) return true;
        __result = _mythic;
        return false;
    }

    [HarmonyPrefix, HarmonyPatch(typeof(CardPoolModel),nameof(CardPoolModel.FrameMaterial),MethodType.Getter)]
    private static bool Frame(CardPoolModel __instance,ref Material __result)
    {
        if (__instance is not ExpeditionPool pool) return true;
        __result=pool.Ink;
        return false;
    }

    [HarmonyPostfix, HarmonyPatch(typeof(NCard),"Reload")]
    private static void Accent(NCard __instance, TextureRect ____energyIcon, TextureRect ____ancientBorder)
    {
        if (!__instance.IsNodeReady() || __instance.Model == null) return;
        if (EngineSession.Active &&
            __instance.Model.VisualCardPool is ExpeditionPool pool)
        {
            ____energyIcon.Material=pool.Ink;
            ____ancientBorder.Material=null;
        }
        else if (____energyIcon.Material is ShaderMaterial shader &&
                 shader.Shader?.ResourcePath==ForestMonster.ArtRoot+"origin.gdshader")
        {
            // The game recycles NCard nodes between hands.
            ____energyIcon.Material=null;
            ____ancientBorder.Material=null;
        }
    }
}
