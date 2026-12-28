using System.Text.Json;
using HarmonyLib;
using BaseLib.Patches.Content;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Models;
using Enchants = MegaCrit.Sts2.Core.Models.Enchantments;

namespace SpireFrontier;

internal sealed record CardSpec(string Id, int Tier, int[] Base, int[] Up)
{
    // Bind only a variable the card already owns. Leave target selection,
    // keywords, X costs, triggers, piles and timing to the game's own class.
    private int Column(string variable) => variable switch
    {
        "Essence" => 14,
        "Damage" => 1, "CalculationBase" when Id is "AshenStrike" or "PerfectedStrike" or "BodySlam" or
            "Bully" or "Murder" or "PreciseCut" => 1,
        "HitCount" or "Repeat" => 2, "Block" or "CrimsonMantlePower" => 3,
        "Cards" when Id is "BladeDance" or "BladeOfInk" or "BladeSymphony" or
            "CloakAndDagger" or "UpMySleeve" => 13,
        "Cards" when Id is "HiddenDaggers" or "PactsEnd" or "Vicious" => 14,
        "Cards" when Id != "ShadowStep" => 4,
        "StrengthPower" => 5, "DexterityPower" => 6, "PoisonPower" or "PoisonPerTurn" => 7,
        "WeakPower" => 8, "VulnerablePower" => 9, "Energy" when Id == "ExpectAFight" => 14,
        "Energy" => 10, "Heal" => 11, "HpLoss" => 12, "Shivs" => 13,
        "Power" when Id == "Uppercut" => 8, "Power" when Id == "Expose" => 9,
        "Power" when Id is "Rage" or "FeelNoPain" or "Stampede" => 14,
        "ExtraDamage" when Id != "BodySlam" => 14,
        "IntangiblePower" or "StrengthLoss" or "Increase" or "EnemyStrength" or "StrengthPerVulnerable"
            or "ThornsPower" or "MaxHp" or "DamageBack" or "Accelerant" or "Attacks" or "Skills"
            or "CorrosiveWave" or "AccuracyPower" or "AfterimagePower" or "ConcoctPower" or "CrueltyPower"
            or "EnvenomPower" or "InfernoPower" or "JuggernautPower" or "PhantomBladesPower"
            or "PlatingPower" or "SerpentFormPower" or "SneakyPower" or "SpeedsterPower" or "StranglePower" => 14,
        _ => -1
    };

    internal void Apply(CardModel card, bool upgraded)
    {
        var row = upgraded ? Up : Base;
        if (row.Length==0) return; // Display-only replicas receive their values from the battle owner.
        if (!card.EnergyCost.CostsX && Id != "WatcherDeusExMachina") card.EnergyCost.SetCustomBaseCost(row[0]);
        if (MentorStats.Apply(card,Id,row)) return;
        foreach (var (name, variable) in card.DynamicVars)
        {
            int column = Column(name);
            if (column > 0 && variable.BaseValue != row[column]) variable.BaseValue = row[column];
        }
    }
}

public static class ExpeditionKeywords
{
    [CustomEnum, KeywordProperties(AutoKeywordPosition.After)]
    public static CardKeyword Hearthward;
}

internal static class Loadout
{
    // Pickups, rest sites and post-combat rewards span transient engine runs.
    private static readonly Dictionary<string,string[]> JourneyStats=ReadStats();
    private static Dictionary<string,string[]> ReadStats()
    {
        using var data=typeof(Loadout).Assembly.GetManifestResourceStream("journey_relics.json")!;
        using var file=JsonDocument.Parse(data);
        return file.RootElement.EnumerateObject().ToDictionary(r=>r.Name,r=>
            r.Value.TryGetProperty("scale",out var scale)?scale.Deserialize<string[]>()! : []);
    }

    internal static bool TailUsed(Player player) => player.Relics.Any(r=>r.Id.Entry=="LIZARD_TAIL" && r.IsUsedUp);

    // The trip model owns persistent rewards and counters. The engine owns
    // per-fight cards, enchantments and combat hooks, including reinforcements.
    private static bool Mark(CardModel card, EnchantmentModel seal, int amount=1)
    {
        if(card.Enchantment != null || !seal.CanEnchant(card))return false;
        var copy=seal.ToMutable();
        card.EnchantInternal(copy,amount);
        copy.ModifyCard();
        return true;
    }

    private static void AncientLoadout(Player player, JsonElement gifts, Dictionary<string,CardModel> pool)
    {
        foreach (var list in gifts.GetProperty("seals").EnumerateArray())
        {
            var key=list[0].GetString();
            var remaining=list[1].GetInt32();
            var type=list[2].GetString();
            EnchantmentModel seal=key switch {
                "Goopy"=>ModelDb.Enchantment<Enchants.Goopy>(),
                "Swift"=>ModelDb.Enchantment<Enchants.Swift>(),
                "Imbued"=>ModelDb.Enchantment<Enchants.Imbued>(),
                "Clone"=>ModelDb.Enchantment<Enchants.Clone>(),
                "Instinct"=>ModelDb.Enchantment<Enchants.Instinct>(),
                "TezcatarasEmber"=>ModelDb.Enchantment<Enchants.TezcatarasEmber>(),
                _=>throw new FormatException("Unknown ancient enchantment")
            };
            foreach(var card in player.Deck.Cards)
            {
                if(type=="攻击" && card.Type!=CardType.Attack || type=="技能" && card.Type!=CardType.Skill)continue;
                if(type=="防御" && card.GetType().Name is not ("WanderDefend" or "DefendIronclad" or "DefendSilent"))continue;
                if(type=="打击" && card.GetType().Name is not ("WanderStrike" or "StrikeIronclad" or "StrikeSilent"))continue;
                if(Mark(card,seal,key=="Swift"?2:1) && --remaining==0)break;
            }
        }
        foreach(var key in gifts.GetProperty("cards").EnumerateArray())
        {
            var entry=pool[key.GetString()!].ToMutable();
            entry.FloorAddedToDeck=1;
            player.Deck.AddInternal(entry,silent:true);
        }
        foreach(var key in gifts.GetProperty("native").EnumerateArray())
        {
            var relic=ModelDb.AllRelics.First(r=>r.Id.Entry.Equals(key.GetString(),StringComparison.OrdinalIgnoreCase)).ToMutable();
            if(relic is MegaCrit.Sts2.Core.Models.Relics.PumpkinCandle candle)candle.KindleCount=1;
            player.AddRelicInternal(relic,silent:true);
        }
    }

    private static int[] Values(JsonElement item, string key)
    {
        var values = item.GetProperty(key).EnumerateArray().Select(n => n.GetInt32()).ToArray();
        if (values.Length != 15 || values.Any(n => n < 0 || n > 999)) throw new FormatException("Invalid card stats");
        return values;
    }

    internal static Dictionary<string, CardModel> Models()
    {
        var models = ModelDb.AllCards.GroupBy(c => c.GetType().Name).ToDictionary(group => group.Key, group => group.First());
        models[nameof(WanderStrike)] = ModelDb.Card<WanderStrike>();
        models[nameof(WanderDefend)] = ModelDb.Card<WanderDefend>();
        models[nameof(WayfarerElixir)] = ModelDb.Card<WayfarerElixir>();
        models[nameof(CrushingSweep)] = ModelDb.Card<CrushingSweep>();
        foreach (var card in ElementCard.Catalog()) models[card.GetType().Name]=card;
        models[nameof(FeralBite)] = ModelDb.Card<FeralBite>();
        models[nameof(SfDrowning)] = ModelDb.Card<SfDrowning>();
        models[nameof(SfEclipse)] = ModelDb.Card<SfEclipse>();
        models[nameof(SfSporePod)] = ModelDb.Card<SfSporePod>();
        models[nameof(SfLostTrail)] = ModelDb.Card<SfLostTrail>();
        models[nameof(SfFrozen)] = ModelDb.Card<SfFrozen>();
        models[nameof(SfOverload)] = ModelDb.Card<SfOverload>();
        models[nameof(SfRejectedDraft)] = ModelDb.Card<SfRejectedDraft>();
        models[nameof(SfWrit)] = ModelDb.Card<SfWrit>();
        models[nameof(SfSpill)] = ModelDb.Card<SfSpill>();
        models[nameof(SfSilken)] = ModelDb.Card<SfSilken>();
        models[nameof(SfGrit)] = ModelDb.Card<SfGrit>();
        models[nameof(SfReflux)] = ModelDb.Card<SfReflux>();
        models[nameof(SfLastingReflux)] = ModelDb.Card<SfLastingReflux>();
        models[nameof(SfGnaw)] = ModelDb.Card<SfGnaw>();
        models[nameof(SfSplinter)] = ModelDb.Card<SfSplinter>();
        models[nameof(SfDrift)] = ModelDb.Card<SfDrift>();
        models[nameof(SfGlare)] = ModelDb.Card<SfGlare>();
        models[nameof(SfSearing)] = ModelDb.Card<SfSearing>();
        models[nameof(SfFarewell)] = ModelDb.Card<SfFarewell>();
        return models;
    }

    // Previews use the same mutation order and keyword handling as native fights.
    internal static void Configure(CardModel card, CardSpec spec, bool plus, bool hearth, bool broken)
    {
        card.FloorAddedToDeck = 1;
        if(!plus || !MentorStats.Known(spec.Id)) spec.Apply(card, false);
        if (plus)
        {
            card.UpgradeInternal(silent: true);
            spec.Apply(card, true);
            card.FinalizeUpgradeInternal();
        }
        if (hearth) card.AddKeyword(ExpeditionKeywords.Hearthward);
        if (broken) card.AddKeyword(CardKeyword.Unplayable);
    }

    internal static void Fill(Player player, JsonElement request, Dictionary<CardModel, CardSpec> specs,
        Dictionary<PotionModel, int> bottles)
    {
        var pool = Models();
        foreach (var entry in request.GetProperty("deck").EnumerateArray())
        {
            var id = entry.GetProperty("id").GetString()!;
            var spec = new CardSpec(id, entry.GetProperty("tier").GetInt32(), Values(entry, "base"), Values(entry, "up"));
            var card = pool[id].ToMutable();
            if(card.Pool.GetType().Name=="DefectCardPool")player.BaseOrbSlotCount=Math.Max(3,player.BaseOrbSlotCount);
            specs.Add(card, spec);
            Configure(card,spec,entry.GetProperty("plus").GetBoolean(),entry.GetProperty("hearth").GetBoolean(),
                entry.GetProperty("broken").GetBoolean());
            player.Deck.AddInternal(card, silent: true);
            if(entry.TryGetProperty("seal",out var sealKey) && sealKey.GetString() is {Length:>0} code)
            {
                var seal=CampSeal.Lookup(code);
                seal.RegisterText();
                Mark(card,seal);
            }
            if(entry.TryGetProperty("glam",out var glam) && glam.GetBoolean())Mark(card,ModelDb.Enchantment<Enchants.Glam>());
        }
        EncounterStatuses.Restore(player,request,pool);
        if (request.TryGetProperty("oath", out var oath) && oath.GetString() is "Wound" or "Dazed" or "Doubt" or "Void")
        {
            var drawback = pool[oath.GetString()!].ToMutable();
            drawback.FloorAddedToDeck = 1;
            player.Deck.AddInternal(drawback, silent:true);
        }
        if (request.TryGetProperty("ancient", out var gifts))
            AncientLoadout(player,gifts,pool);
        var bonuses = new Dictionary<string, int>();
        foreach (var relic in request.GetProperty("relics").EnumerateArray())
        {
            // Native players keep one instance per ID. Preserve each copy's
            // contribution while the expedition keeps the physical items.
            var id = relic.GetProperty("id").GetString()!;
            if (BiomeRelic.Known(id)) continue;
            if (relic.TryGetProperty("dormant",out var dormant) && dormant.GetBoolean()) continue;
            if (id is "cracked_core" or "infused_core" or "runic_capacitor" or "symbiotic_virus")
                player.BaseOrbSlotCount=Math.Max(3,player.BaseOrbSlotCount);
            bonuses[id] = bonuses.GetValueOrDefault(id) + relic.GetProperty("amount").GetInt32();
        }
        foreach (var (buff, key) in new[] { ("力量","vajra"), ("敏捷","oddly_smooth_stone"), ("首轮抽牌","bag_of_preparation"),
                    ("开场易伤","bag_of_marbles"), ("首轮回能","lantern"), ("初始格挡","anchor") })
            if (request.GetProperty("crew").TryGetProperty(buff, out var n) && n.GetInt32() > 0)
                bonuses[key] = bonuses.GetValueOrDefault(key) + n.GetInt32();
        int guard=bonuses.Where(p=>p.Key is "pen_nib" or "paper_krane" or "mummified_hand" or
            "unceasing_top" or "throwing_axe" or "ice_cream" or "bellows").Sum(p=>p.Value);
        if(guard>0)bonuses["anchor"]=bonuses.GetValueOrDefault("anchor")+guard;
        foreach (var (key, amount) in bonuses)
        {
            var relic = ModelDb.AllRelics.First(r => r.Id.Entry.Equals(key, StringComparison.OrdinalIgnoreCase)).ToMutable();
            if (JourneyStats.TryGetValue(key,out var fields))
            {
                foreach (var field in fields) relic.DynamicVars[field].BaseValue=amount;
                player.AddRelicInternal(relic,silent:true);
                continue;
            }
            // Scale the reward, never the turn, skill count or guard threshold.
            foreach (var (name,variable) in relic.DynamicVars)
            {
                if ((key=="intimidating_helmet" && name=="Energy") || (key=="kusarigama" && name=="Cards") || (key=="pocketwatch" && name=="CardThreshold") || (key=="the_boot" && name=="DamageThreshold") ||
                    (key=="brimstone" && name=="EnemyStrength") || (key=="nunchaku" && name=="Cards") ||
                    (key is "shuriken" or "ornamental_fan" or "kunai" or "letter_opener" && name=="Cards") ||
                    (key=="stone_calendar" && name=="DamageTurn") || (key=="galactic_dust" && name=="Stars") ||
                    (key=="happy_flower" && name=="Turns") || (key is "red_skull" or "meat_on_the_bone" && name=="HpThreshold") ||
                    (key=="pendulum" && name=="Turns") || (key=="tuning_fork" && name=="Cards") ||
                    (key=="parrying_shield" && name=="Block")) continue;
                variable.BaseValue = amount;
            }
            player.AddRelicInternal(relic, silent: true);
        }
        var list = request.GetProperty("potions");
        if (list.GetArrayLength() > player.MaxPotionCount)
            player.AddToMaxPotionCount(list.GetArrayLength() - player.MaxPotionCount);
        foreach (var item in list.EnumerateArray())
        {
            string key = item.GetProperty("id").GetString()!;
            var potion = ModelDb.AllPotions.First(p => p.Id.Entry.Equals(key, StringComparison.OrdinalIgnoreCase)).ToMutable();
            if (item.TryGetProperty("amount",out var amount))
            {
                if (key is "attack_potion" or "skill_potion" or "power_potion" or "liquid_memories" or "bottled_song"
                    or "droplet_of_precognition" or "duplicator" or "colorless_potion" or "touch_of_insanity"
                    or "soldiers_stew" or "gigantification_potion" or "orobic_acid" or "gamblers_brew" or "fortifier" or "ashwater" or "glowwater_potion" or "blessing_of_the_forge")
                    HarborPotion.Register(potion, amount.GetInt32());
                else
                    foreach (var (name,variable) in potion.DynamicVars)
                        if(key switch {
                            "foul_potion"=>name=="Damage",
                            "cure_all" or "clarity"=>name=="Cards",
                            "radiant_tincture"=>name=="RadiancePower",
                            "beetle_juice"=>name=="Repeat",
                            _=>true
                        }) variable.BaseValue=amount.GetInt32();
            }
            player.AddPotionInternal(potion, silent: true);
            bottles.Add(potion, item.GetProperty("index").GetInt32());
        }
    }
}

[HarmonyPatch(typeof(CombatState), nameof(CombatState.CloneCard))]
internal static class TierClone
{
    private static void Postfix(CardModel mutableCard, CardModel __result)
    {
        if (EngineSession.Current is { } session && session.Cards.TryGetValue(mutableCard, out var spec))
            session.Cards[__result] = spec;
    }
}

[HarmonyPatch(typeof(CardModel), nameof(CardModel.Rarity), MethodType.Getter)]
internal static class TierColor
{
    private static void Postfix(CardModel __instance, ref CardRarity __result)
    {
        if (EngineSession.Current is { } session && session.Cards.TryGetValue(__instance, out var spec))
            __result = spec.Tier switch { 1 => CardRarity.Uncommon, 2 => CardRarity.Rare, 3 => CardRarity.Ancient, _ => CardRarity.Common };
    }
}

[HarmonyPatch(typeof(CardModel), nameof(CardModel.UpgradeInternal))]
internal static class TierUpgrade
{
    private static void Postfix(CardModel __instance)
    {
        if (EngineSession.Current is { } session && session.Cards.TryGetValue(__instance, out var spec))
            spec.Apply(__instance, true);
    }
}
