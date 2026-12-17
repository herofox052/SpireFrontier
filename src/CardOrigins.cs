using Godot;
using HarmonyLib;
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

[HarmonyPatch]
internal static class CardOrigins
{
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
            ____ancientBorder.Material=pool.Ink;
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
