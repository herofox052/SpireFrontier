using System.Text.RegularExpressions;
using Godot;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Models;
using GDict = Godot.Collections.Dictionary;

namespace SpireFrontier;

// This provider belongs to one menu, not to a saved character. Never mutate
// canonical cards or share a preview instance with the combat engine.
internal sealed class CardText
{
    private Dictionary<string,CardModel>? _pool;
    private static readonly Regex Icons = new(@"\[img[^\]]*\]([^\[]*)\[/img\]", RegexOptions.IgnoreCase);
    private static readonly Regex Markup = new(@"\[/?[a-zA-Z_][^\]]*\]");

    internal static string Plain(string rich)
    {
        var text=Icons.Replace(rich, m=>m.Groups[1].Value.Contains("star_icon") ? "★" : "⚡");
        return Markup.Replace(text,"").Trim();
    }

    internal GDict Render(GDict row, bool plus, bool hearth, bool broken)
    {
        var id=row["id"].AsString();
        try
        {
            _pool ??= Loadout.Models();
            var vars=row["v"].AsGodotArray();
            var spec=new CardSpec(id,row["tier"].AsInt32(),vars[0].AsInt32Array(),vars[1].AsInt32Array());
            var card=_pool[id].ToMutable();
            Loadout.Configure(card,spec,plus,hearth,broken);
            var rich=TierEffects.Describe(card.GetDescriptionForPile(PileType.Deck),spec,plus);
            var preview=new GDict { ["rich"]=rich, ["plain"]=Plain(rich) };
            // Read the configured preview model, including third-party visual pools.
            // Keep only paths and values in the menu cache, never a mutable card.
            var pool=card.VisualCardPool;
            if (pool is not ExpeditionPool)
            {
                preview["framePath"]=pool.FrameMaterialPath;
                preview["energyPath"]=pool.EnergyIconPath;
                preview["energyOutline"]=pool.EnergyOutlineColor;
            }
            preview["starPrice"]=card.HasStarCostX ? "X" :
                card.CurrentStarCost >= 0 ? card.CurrentStarCost.ToString() : "";
            return preview;
        }
        catch (Exception error)
        {
            GD.PrintErr($"[SpireFrontier] Card preview failed for {id}: {error.Message}");
            return new GDict();
        }
    }
}
