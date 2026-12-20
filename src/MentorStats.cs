using System.Text.Json;
using MegaCrit.Sts2.Core.Models;

namespace SpireFrontier;

// The 15 numbers already travel with the deck. A model-specific mapping keeps
// star cost separate from star gain and never writes through a calculated value.
internal static class MentorStats
{
    private static readonly Dictionary<string,Dictionary<string,int>> Fields=Read();
    private static readonly System.Reflection.PropertyInfo Price=typeof(CardModel).GetProperty(nameof(CardModel.BaseStarCost))!;
    private static Dictionary<string,Dictionary<string,int>> Read()
    {
        using var stream=typeof(MentorStats).Assembly.GetManifestResourceStream("lessons.json")!;
        using var doc=JsonDocument.Parse(stream);
        return doc.RootElement.EnumerateObject().ToDictionary(x=>x.Name,
            x=>x.Value.GetProperty("columns").EnumerateObject().ToDictionary(f=>f.Name,f=>f.Value.GetInt32()));
    }

    internal static bool Known(string id)=>Fields.ContainsKey(id);
    internal static void SetStars(CardModel card,int stars)
    {
        if(stars>=0 && !card.HasStarCostX && card.BaseStarCost>=0 && card.BaseStarCost!=stars)
            Price.SetValue(card,stars);
    }
    internal static bool Apply(CardModel card,string id,int[] values)
    {
        if(!Fields.TryGetValue(id,out var map))return false;
        if(map.TryGetValue("StarCost",out var star))SetStars(card,values[star]);
        foreach(var (name,variable) in card.DynamicVars)
            if(map.TryGetValue(name,out var column) && values[column]!=variable.BaseValue)
                variable.BaseValue=values[column];
        return true;
    }
}
