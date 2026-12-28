using System.Text.Json;
using BaseLib.Abstracts;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Enchantments;
using MegaCrit.Sts2.Core.Entities.Multiplayer;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Localization;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// The campaign and the engine share one balance table. Only the battle owner
// applies effects, so reinforcements and the local player use the same clock.
internal sealed record Bond(string Name,string Kind,string Effect,int Amount,int Turn,int Step,string Text)
{
    private static readonly Dictionary<string,Bond> All=Read();
    private static Dictionary<string,Bond> Read()
    {
        using var file=typeof(Bond).Assembly.GetManifestResourceStream("bonds.json")!;
        return JsonSerializer.Deserialize<Dictionary<string,Bond>>(file,
            new JsonSerializerOptions{PropertyNameCaseInsensitive=true})!;
    }
    internal static Bond Get(string id)=>id switch
    {
        // These rank passives are calculated by the campaign. Cap the opening
        // bonuses at 8/8/1/1 when accepting a reinforcement loadout.
        "TanxVigor"=>new("坦克斯","charm","vigor",1,1,4,""),
        "TanxStretch"=>new("坦克斯","charm","stretch",1,1,4,""),
        "TanxDexterity"=>new("坦克斯","charm","dexterity",1,1,0,""),
        "TanxStrength"=>new("坦克斯","charm","strength",1,1,0,""),
        _=>All[id]
    };

    internal async Task Resolve(PlayerChoiceContext ctx,Player player,int n)
    {
        var self=player.Creature;
        if(!self.IsAlive || self.CombatState is not {} state)return;
        var enemies=state.HittableEnemies.Where(e=>e.IsAlive).ToArray();
        var target=enemies.MaxBy(e=>e.CurrentHp);
        switch(Effect)
        {
            case "guard":await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);return;
            case "star":await PlayerCmd.GainStars(n,player);return;
            case "heal":await CreatureCmd.Heal(self,n);return;
            case "energy":await PlayerCmd.GainEnergy(n,player);return;
            case "draw":await CardPileCmd.Draw(ctx,n,player);return;
            case "stretch":await PowerCmd.Apply<StretchPower>(ctx,self,n,self,null);return;
            case "vigor":await PowerCmd.Apply<VigorPower>(ctx,self,n,self,null);return;
            case "plating":await PowerCmd.Apply<PlatingPower>(ctx,self,n,self,null);return;
            case "thorns":await PowerCmd.Apply<ThornsPower>(ctx,self,n,self,null);return;
            case "strength":await PowerCmd.Apply<StrengthPower>(ctx,self,n,self,null);return;
            case "dexterity":await PowerCmd.Apply<DexterityPower>(ctx,self,n,self,null);return;
            case "lightning":await PowerCmd.Apply<SfVoltSphere>(ctx,self,n,self,null);return;
            case "frost":await PowerCmd.Apply<SfIceSphere>(ctx,self,n,self,null);return;
            case "shell":await PowerCmd.Apply<ArtifactPower>(ctx,self,n,self,null);return;
        }
        if(target==null)return;
        switch(Effect)
        {
            case "poison":await PowerCmd.Apply<PoisonPower>(ctx,target,n,self,null);return;
            case "blind":await PowerCmd.Apply<SfBlind>(ctx,target,n,self,null);return;
            case "wet":await PowerCmd.Apply<SfWet>(ctx,target,n,self,null);return;
            case "doom":await PowerCmd.Apply<DoomPower>(ctx,target,n,self,null);return;
            case "sway":await PowerCmd.Apply<SfSway>(ctx,target,n,self,null);return;
            case "weak":await PowerCmd.Apply<WeakPower>(ctx,target,n,self,null);return;
            case "vulnerable":await PowerCmd.Apply<VulnerablePower>(ctx,target,n,self,null);return;
            case "stardust":await PowerCmd.Apply<SfStarDust>(ctx,target,n,self,null);return;
            case "scorch":await PowerCmd.Apply<SfScorch>(ctx,target,n,self,null);return;
            case "shock":await PowerCmd.Apply<SfShock>(ctx,target,n,self,null);return;
            case "venom":await PowerCmd.Apply<PoisonPower>(ctx,enemies,n,self,null);return;
        }
        var element=Effect switch {
            "arrow" or "random"=>ForestElement.Physical,
            "air" or "wind"=>ForestElement.Wind,
            "wave" or "water"=>ForestElement.Water,
            "gloom" or "dark"=>ForestElement.Dark,
            "radiance" or "light"=>ForestElement.Light,
            "blaze" or "fire"=>ForestElement.Fire,
            "ice"=>ForestElement.Ice, "earth"=>ForestElement.Earth, "volt"=>ForestElement.Volt,
            _=>throw new InvalidDataException(Effect)
        };
        if(Effect=="random")target=enemies[Random.Shared.Next(enemies.Length)];
        if(Effect is "air" or "wave" or "gloom" or "radiance" or "blaze")
        {
            foreach(var enemy in enemies)
                if(enemy.IsAlive)await ForestDamage.RelicHit(ctx,self,enemy,n,element);
        }
        else await ForestDamage.RelicHit(ctx,self,target,n,element);
    }
}

internal sealed partial class EngineSession
{
    private sealed class BondTurns
    {
        private readonly List<(Bond Entry,int Value)> _effects=[];
        private int _turns;
        internal BondTurns(JsonElement list)
        {
            foreach(var item in list.EnumerateArray())
            {
                var id=item.GetProperty("id").GetString()!;
                var spec=Bond.Get(id);
                if(spec.Kind=="card")continue;
                var value=Math.Clamp(item.GetProperty("n").GetInt32(),spec.Amount,
                    spec.Amount+(spec.Step==0?0:28/spec.Step));
                _effects.Add((spec,value));
            }
        }
        internal async Task Start(Player player)
        {
            int turn=++_turns;
            foreach(var (entry,value) in _effects)
                if(entry.Turn==turn && player.Creature.IsAlive)
                    await entry.Resolve(new ThrowingPlayerChoiceContext(),player,value);
        }
    }
    private readonly Dictionary<Player,BondTurns> _bondTurns=new();
}

// A distinct native EnchantmentModel per inscription gives each card its own
// icon, tooltip, combat-copy state and single enchantment slot.
public abstract class CampSeal(string code,string icon) : CustomEnchantmentModel
{
    protected override string CustomIconPath => ForestMonster.ArtRoot+"art/essences/"+icon+".svg";
    public override bool HasExtraCardText => true;
    internal string Code=>code;
    internal bool Spent=>Status!=EnchantmentStatus.Normal;

    // The authority already ran OnPlay. A replica only displays its state.
    internal static void Mirror(CardModel card, JsonElement mark)
    {
        string id=mark.GetProperty("code").GetString()!;
        if(card.Enchantment==null)
        {
            var model=Lookup(id);
            model.RegisterText();
            card.EnchantInternal(model.ToMutable(),1);
        }
        var status=mark.GetProperty("spent").GetBoolean() ? EnchantmentStatus.Disabled : EnchantmentStatus.Normal;
        if(card.Enchantment is CampSeal copy && copy.Code==id && copy.Status!=status)
            copy.Status=status;
    }
    internal void RegisterText()
    {
        var table=LocManager.Instance.GetTable("enchantments");
        if(table.HasEntry(Id.Entry+".title"))return;
        var row=Bond.Get(code);
        string description="每场首次打出时，"+row.Text.Replace("{n}",row.Amount.ToString())+"。";
        table.MergeWith(new Dictionary<string,string>{
            [Id.Entry+".title"]=row.Name,[Id.Entry+".description"]=description,
            [Id.Entry+".extraCardText"]=description
        });
    }
    public override async Task OnPlay(PlayerChoiceContext ctx,CardPlay? play)
    {
        if(Spent || EngineSession.Current?.IsReplica==true)return;
        Status=EnchantmentStatus.Disabled;
        var row=Bond.Get(code);
        await row.Resolve(ctx,Card.Owner,row.Amount);
    }
    internal static CampSeal Lookup(string code)=>code switch {
        "NeowA"=>ModelDb.Enchantment<SfSealNeowA>(),
        "NeowB"=>ModelDb.Enchantment<SfSealNeowB>(),
        "NeowC"=>ModelDb.Enchantment<SfSealNeowC>(),
        "LegionA"=>ModelDb.Enchantment<SfSealLegionA>(),
        "LegionB"=>ModelDb.Enchantment<SfSealLegionB>(),
        "LegionC"=>ModelDb.Enchantment<SfSealLegionC>(),
        "HuntA"=>ModelDb.Enchantment<SfSealHuntA>(),
        "HuntB"=>ModelDb.Enchantment<SfSealHuntB>(),
        "HuntC"=>ModelDb.Enchantment<SfSealHuntC>(),
        "DarvA"=>ModelDb.Enchantment<SfSealDarvA>(),
        "DarvB"=>ModelDb.Enchantment<SfSealDarvB>(),
        "DarvC"=>ModelDb.Enchantment<SfSealDarvC>(),
        "NonaA"=>ModelDb.Enchantment<SfSealNonaA>(),
        "NonaB"=>ModelDb.Enchantment<SfSealNonaB>(),
        "NonaC"=>ModelDb.Enchantment<SfSealNonaC>(),
        "BoneA"=>ModelDb.Enchantment<SfSealBoneA>(),
        "BoneB"=>ModelDb.Enchantment<SfSealBoneB>(),
        "BoneC"=>ModelDb.Enchantment<SfSealBoneC>(),
        "VakuuA"=>ModelDb.Enchantment<SfSealVakuuA>(),
        "VakuuB"=>ModelDb.Enchantment<SfSealVakuuB>(),
        "VakuuC"=>ModelDb.Enchantment<SfSealVakuuC>(),
        "CrownA"=>ModelDb.Enchantment<SfSealCrownA>(),
        "CrownB"=>ModelDb.Enchantment<SfSealCrownB>(),
        "CrownC"=>ModelDb.Enchantment<SfSealCrownC>(),
        "EyeA"=>ModelDb.Enchantment<SfSealEyeA>(),
        "EyeB"=>ModelDb.Enchantment<SfSealEyeB>(),
        "EyeC"=>ModelDb.Enchantment<SfSealEyeC>(),
        "FoolA"=>ModelDb.Enchantment<SfSealFoolA>(),
        "FoolB"=>ModelDb.Enchantment<SfSealFoolB>(),
        "FoolC"=>ModelDb.Enchantment<SfSealFoolC>(),
        "TanxA"=>ModelDb.Enchantment<SfSealTanxA>(),
        "TanxB"=>ModelDb.Enchantment<SfSealTanxB>(),
        "TanxC"=>ModelDb.Enchantment<SfSealTanxC>(),
        "EmberA"=>ModelDb.Enchantment<SfSealEmberA>(),
        "EmberB"=>ModelDb.Enchantment<SfSealEmberB>(),
        "EmberC"=>ModelDb.Enchantment<SfSealEmberC>(),
        "PaelA"=>ModelDb.Enchantment<SfSealPaelA>(),
        "PaelB"=>ModelDb.Enchantment<SfSealPaelB>(),
        "PaelC"=>ModelDb.Enchantment<SfSealPaelC>(),
        "CoreA"=>ModelDb.Enchantment<SfSealCoreA>(),
        "CoreB"=>ModelDb.Enchantment<SfSealCoreB>(),
        "CoreC"=>ModelDb.Enchantment<SfSealCoreC>(),
        "LotusA"=>ModelDb.Enchantment<SfSealLotusA>(),
        "LotusB"=>ModelDb.Enchantment<SfSealLotusB>(),
        "LotusC"=>ModelDb.Enchantment<SfSealLotusC>(),
        "ForgeA"=>ModelDb.Enchantment<SfSealForgeA>(),
        "ForgeB"=>ModelDb.Enchantment<SfSealForgeB>(),
        "ForgeC"=>ModelDb.Enchantment<SfSealForgeC>(),
        "ReedA"=>ModelDb.Enchantment<SfSealReedA>(),
        "ReedB"=>ModelDb.Enchantment<SfSealReedB>(),
        "ReedC"=>ModelDb.Enchantment<SfSealReedC>(),
        "ScoutA"=>ModelDb.Enchantment<SfSealScoutA>(),
        "ScoutB"=>ModelDb.Enchantment<SfSealScoutB>(),
        "ScoutC"=>ModelDb.Enchantment<SfSealScoutC>(),
        _=>throw new InvalidDataException("Unknown camp inscription")
    };
}

public sealed class SfSealNeowA() : CampSeal("NeowA","spirit");
public sealed class SfSealNeowB() : CampSeal("NeowB","spirit");
public sealed class SfSealNeowC() : CampSeal("NeowC","spirit");
public sealed class SfSealLegionA() : CampSeal("LegionA","weapon");
public sealed class SfSealLegionB() : CampSeal("LegionB","weapon");
public sealed class SfSealLegionC() : CampSeal("LegionC","weapon");
public sealed class SfSealHuntA() : CampSeal("HuntA","venom");
public sealed class SfSealHuntB() : CampSeal("HuntB","venom");
public sealed class SfSealHuntC() : CampSeal("HuntC","venom");
public sealed class SfSealDarvA() : CampSeal("DarvA","gale");
public sealed class SfSealDarvB() : CampSeal("DarvB","gale");
public sealed class SfSealDarvC() : CampSeal("DarvC","gale");
public sealed class SfSealNonaA() : CampSeal("NonaA","slime");
public sealed class SfSealNonaB() : CampSeal("NonaB","slime");
public sealed class SfSealNonaC() : CampSeal("NonaC","slime");
public sealed class SfSealBoneA() : CampSeal("BoneA","bone");
public sealed class SfSealBoneB() : CampSeal("BoneB","bone");
public sealed class SfSealBoneC() : CampSeal("BoneC","bone");
public sealed class SfSealVakuuA() : CampSeal("VakuuA","ink");
public sealed class SfSealVakuuB() : CampSeal("VakuuB","ink");
public sealed class SfSealVakuuC() : CampSeal("VakuuC","ink");
public sealed class SfSealCrownA() : CampSeal("CrownA","chime");
public sealed class SfSealCrownB() : CampSeal("CrownB","chime");
public sealed class SfSealCrownC() : CampSeal("CrownC","chime");
public sealed class SfSealEyeA() : CampSeal("EyeA","sway");
public sealed class SfSealEyeB() : CampSeal("EyeB","sway");
public sealed class SfSealEyeC() : CampSeal("EyeC","sway");
public sealed class SfSealFoolA() : CampSeal("FoolA","byrd_egg");
public sealed class SfSealFoolB() : CampSeal("FoolB","byrd_egg");
public sealed class SfSealFoolC() : CampSeal("FoolC","byrd_egg");
public sealed class SfSealTanxA() : CampSeal("TanxA","fang");
public sealed class SfSealTanxB() : CampSeal("TanxB","fang");
public sealed class SfSealTanxC() : CampSeal("TanxC","fang");
public sealed class SfSealEmberA() : CampSeal("EmberA","rite");
public sealed class SfSealEmberB() : CampSeal("EmberB","rite");
public sealed class SfSealEmberC() : CampSeal("EmberC","rite");
public sealed class SfSealPaelA() : CampSeal("PaelA","sap");
public sealed class SfSealPaelB() : CampSeal("PaelB","sap");
public sealed class SfSealPaelC() : CampSeal("PaelC","sap");
public sealed class SfSealCoreA() : CampSeal("CoreA","parts");
public sealed class SfSealCoreB() : CampSeal("CoreB","parts");
public sealed class SfSealCoreC() : CampSeal("CoreC","parts");
public sealed class SfSealLotusA() : CampSeal("LotusA","spirit");
public sealed class SfSealLotusB() : CampSeal("LotusB","spirit");
public sealed class SfSealLotusC() : CampSeal("LotusC","spirit");
public sealed class SfSealForgeA() : CampSeal("ForgeA","beetle_shell");
public sealed class SfSealForgeB() : CampSeal("ForgeB","beetle_shell");
public sealed class SfSealForgeC() : CampSeal("ForgeC","beetle_shell");
public sealed class SfSealReedA() : CampSeal("ReedA","fungus");
public sealed class SfSealReedB() : CampSeal("ReedB","fungus");
public sealed class SfSealReedC() : CampSeal("ReedC","fungus");
public sealed class SfSealScoutA() : CampSeal("ScoutA","branch");
public sealed class SfSealScoutB() : CampSeal("ScoutB","branch");
public sealed class SfSealScoutC() : CampSeal("ScoutC","branch");
