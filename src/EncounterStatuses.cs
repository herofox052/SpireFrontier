using System.Text.Json;
using System.Text.Json.Nodes;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;

namespace SpireFrontier;

// Use the same stable model names as Loadout and the replica card snapshots.
// An expedition can retain duplicates from different fights, but each player
// only earns one copy of each status model per victory.
[HarmonyPatch(typeof(Hook),nameof(Hook.AfterCardGeneratedForCombat))]
internal static class EncounterStatuses
{
    // Keep the expedition's Chinese journal independent of the engine locale.
    internal static string? Name(string id) => id switch
    {
        "Beckon"=>"呼唤", "Burn"=>"灼伤", "Dazed"=>"晕眩", "Debris"=>"碎屑",
        "FranticEscape"=>"狂乱逃离", "Infection"=>"感染", "Wither"=>"凋萎", "Sadness"=>"悲伤",
        "Slimed"=>"黏液", "Soot"=>"煤灰", "Toxic"=>"毒素", "Void"=>"虚空", "Wound"=>"伤口",
        nameof(SfDrowning)=>"溺水", nameof(SfEclipse)=>"噬光", nameof(SfSporePod)=>"孢囊",
        nameof(SfLostTrail)=>"迷途", nameof(SfFrozen)=>"冻锁", nameof(SfOverload)=>"过载",
        nameof(SfRejectedDraft)=>"废稿", nameof(SfWrit)=>"传票", nameof(SfSpill)=>"泼洒",
        nameof(SfSilken)=>"缠丝", nameof(SfGrit)=>"沙幕",
        nameof(SfReflux) or nameof(SfLastingReflux)=>"流沙倒灌",
        nameof(SfGnaw)=>"蛀页", nameof(SfSplinter)=>"碎光", nameof(SfDrift)=>"浮尘",
        nameof(SfGlare)=>"残照", nameof(SfSearing)=>"过热", nameof(SfFarewell)=>"失联",
        _=>null
    };

    internal static void Restore(Player player, JsonElement request, Dictionary<string,CardModel> pool)
    {
        if(!request.TryGetProperty("retained",out var list))return;
        foreach(var item in list.EnumerateArray())
        {
            if(item.GetString() is not {} id || Name(id)==null ||
                !pool.TryGetValue(id,out var model) || model.Type!=CardType.Status)
                throw new FormatException("Invalid retained status");
            var copy=model.ToMutable();
            copy.FloorAddedToDeck=1;
            player.Deck.AddInternal(copy,silent:true);
        }
    }

    // The native pile command calls this after the actual addition. Enemy
    // creations pass a null creator, player cards/relics/potions pass a player.
    // Record here instead of scanning piles after the fight: many are Ethereal.
    [HarmonyPrefix]
    private static void Capture(ICombatState combatState, CardModel card, Player? creator)
    {
        if(creator!=null || card.Type!=CardType.Status || card.DeckVersion!=null ||
            EngineSession.Current is not {IsReplica:false} battle ||
            !ReferenceEquals(combatState.RunState,battle.State))return;
        battle.RememberStatus(card.Owner,card.GetType().Name);
    }
}

internal sealed partial class EngineSession
{
    private readonly Dictionary<Player,HashSet<string>> _enemyStatuses=new(ReferenceEqualityComparer.Instance);

    internal void RememberStatus(Player player,string id)
    {
        if(!_roster.ContainsKey(player) || EncounterStatuses.Name(id)==null)return;
        if(!_enemyStatuses.TryGetValue(player,out var ids))_enemyStatuses[player]=ids=[];
        ids.Add(id);
    }

    internal JsonArray StatusReport(Player player,bool win)
    {
        var items=new JsonArray();
        if(win && _enemyStatuses.TryGetValue(player,out var ids))
            foreach(var id in ids)
                items.Add(new JsonObject { ["id"]=id, ["name"]=EncounterStatuses.Name(id) });
        return items;
    }
}
