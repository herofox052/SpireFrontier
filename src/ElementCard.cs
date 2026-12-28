using System.Text.Json;
using BaseLib.Abstracts;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Localization.DynamicVars;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// One data file supplies the camp, the deck serializer and native card models.
internal sealed record EssenceSpec(string Name,string Kind,string Element,int Cost,string Text,
    int[] Damage,int Hits,int[] Block,int[] Amount,bool Aoe,bool Exhaust,string Art,
    string? Region=null,string? Effect=null)
{
    private static readonly Dictionary<string,EssenceSpec> All=Read();
    private static Dictionary<string,EssenceSpec> Read()
    {
        using var stream=typeof(EssenceSpec).Assembly.GetManifestResourceStream("element_cards.json")!;
        return JsonSerializer.Deserialize<Dictionary<string,EssenceSpec>>(stream,new JsonSerializerOptions{PropertyNameCaseInsensitive=true})!;
    }
    internal static EssenceSpec Get(string id)=>All[id];
    internal CardType Type => Kind switch { "攻击"=>CardType.Attack,"技能"=>CardType.Skill,_=>CardType.Power };
    internal TargetType Target => Aoe ? TargetType.AllEnemies :
        Type==CardType.Attack || Name is "扬尘" or "淬毒护甲" ? TargetType.AnyEnemy : TargetType.Self;
}

public abstract class ElementCard : CustomCardModel
{
    private readonly EssenceSpec _spec;
    private protected ElementCard(string id) : this(EssenceSpec.Get(id)) { }
    private ElementCard(EssenceSpec spec) : base(spec.Cost,spec.Type,CardRarity.Common,spec.Target,false,false) => _spec=spec;
    internal ForestElement Element => FoundryElements.Parse(_spec.Element);
    internal virtual PowerModel? Imbuement => null;
    public override CardPoolModel Pool => _spec.Region is null ? ModelDb.CardPool<BeastPool>() : ModelDb.CardPool<WandererPool>();
    public override string CustomPortraitPath => ForestMonster.ArtRoot+"art/"+_spec.Art;
    public override IEnumerable<CardKeyword> CanonicalKeywords => _spec.Exhaust ? [CardKeyword.Exhaust] : [];
    public override List<(string,string)> Localization =>
        [("title",_spec.Name),("description",_spec.Text.Replace("{Power}","[blue]{Essence}[/blue]")
          .Replace("{Damage}","[blue]{Damage}[/blue]").Replace("{Block}","[blue]{Block}[/blue]"))];
    protected override IEnumerable<DynamicVar> CanonicalVars
    {
        get
        {
            if (_spec.Damage[0]>0) yield return new DamageVar(_spec.Damage[0],ValueProp.Move);
            if (_spec.Block[0]>0) yield return new BlockVar(_spec.Block[0],ValueProp.Move);
            if (_spec.Amount[0]>0) yield return new DynamicVar("Essence",_spec.Amount[0]);
        }
    }
    protected override async Task OnPlay(PlayerChoiceContext ctx,CardPlay play)
    {
        var self=Owner.Creature;
        var n=_spec.Amount[0]>0 ? DynamicVars["Essence"].IntValue : 0;
        if (Imbuement is {} imbue)
        {
            await PowerCmd.Apply(ctx,imbue.ToMutable(),self,n,self,this);
            return;
        }
        // Conditions refer to marks already on the enemy before this play.
        bool marked=_spec.Effect switch
        {
            "wet"=>play.Target!.HasPower<SfWet>(), "dust"=>play.Target!.HasPower<SfStarDust>(),
            "scorch"=>play.Target!.HasPower<SfScorch>(), "plague"=>play.Target!.HasPower<PoisonPower>(),
            _=>false
        };
        if (this is SfGust or SfDust) await PowerCmd.Apply<SfSway>(ctx,play.Target!,n,self,this);
        if (_spec.Damage[0]>0)
        {
            var attack=DamageCmd.Attack(DynamicVars.Damage.BaseValue).FromCard(this,play).WithHitCount(_spec.Hits);
            if (_spec.Aoe) attack.TargetingAllOpponents(CombatState!);
            else attack.Targeting(play.Target!);
            await attack.WithHitFx("vfx/vfx_attack_slash").Execute(ctx);
        }
        if (_spec.Block[0]>0) await CreatureCmd.GainBlock(self,DynamicVars.Block,play);
        // Bonus effects resolve once per play, after all hits and block.
        switch (_spec.Effect)
        {
            case "frost": await PowerCmd.Apply<SfIceSphere>(ctx,self,n,self,this); break;
            case "exchange": await CardPileCmd.Draw(ctx,n,Owner); await PlayerCmd.GainEnergy(1,Owner); break;
            case "plague" or "scorch" when marked: await CreatureCmd.GainBlock(self,n,ValueProp.Move,play); break;
            case "wet" when marked: await PlayerCmd.GainEnergy(n,Owner); break;
            case "dust" when marked: await CardPileCmd.Draw(ctx,n,Owner); break;
            case "draw": await CardPileCmd.Draw(ctx,n,Owner); break;
            case "energy": await PlayerCmd.GainEnergy(n,Owner); break;
            case "weak": await PowerCmd.Apply<WeakPower>(ctx,CombatState!.HittableEnemies,n,self,this); break;
            case "expose": await PowerCmd.Apply<VulnerablePower>(ctx,CombatState!.HittableEnemies,n,self,this); break;
            case "venom": await PowerCmd.Apply<PoisonPower>(ctx,CombatState!.HittableEnemies,n,self,this); break;
            case "thorns": await PowerCmd.Apply<ThornsPower>(ctx,self,n,self,this); break;
            case "plate": await PowerCmd.Apply<PlatingPower>(ctx,self,n,self,this); break;
            case "artifact": await PowerCmd.Apply<ArtifactPower>(ctx,self,n,self,this); break;
            case "surge": await PowerCmd.Apply<SfDarkSurge>(ctx,self,n,self,this); break;
            case "heat": await PowerCmd.Apply<SfHeat>(ctx,self,n,self,this); break;
            case "stone": await PowerCmd.Apply<SfBedrock>(ctx,self,n,self,this); break;
            case "dex": await PowerCmd.Apply<DexterityPower>(ctx,self,n,self,this); break;
            case "str": await PowerCmd.Apply<StrengthPower>(ctx,self,n,self,this); break;
        }
        switch (this)
        {
            case SfBarrier: await PowerCmd.Apply<SfBarrierPower>(ctx,self,1,self,this); break;
            case SfMastery: await PowerCmd.Apply<SfMasteryPower>(ctx,self,n,self,this); break;
            case SfDust or SfStep: await CardPileCmd.Draw(ctx,Owner); break;
            case SfChime: await PowerCmd.Apply<SfChimePower>(ctx,self,n,self,this); break;
            case SfGale: await PowerCmd.Apply<SfGalePower>(ctx,self,n,self,this); break;
            case SfCloud: await PowerCmd.Apply<PoisonPower>(ctx,CombatState!.HittableEnemies,n,self,this); break;
            case SfCoat: await PowerCmd.Apply<PoisonPower>(ctx,play.Target!,n,self,this); break;
            case SfSac: await PowerCmd.Apply<SfSacPower>(ctx,self,n,self,this); break;
        }
    }

    internal static IEnumerable<CardModel> Catalog()
    {
        yield return ModelDb.Card<SfGust>();
        yield return ModelDb.Card<SfImbue>();
        yield return ModelDb.Card<SfPoisonImbue>();
        yield return ModelDb.Card<SfWaterImbue>();
        yield return ModelDb.Card<SfDarkImbue>();
        yield return ModelDb.Card<SfDoomImbue>();
        yield return ModelDb.Card<SfLightImbue>();
        yield return ModelDb.Card<SfStardustImbue>();
        yield return ModelDb.Card<SfEarthImbue>();
        yield return ModelDb.Card<SfFireImbue>();
        yield return ModelDb.Card<SfIceImbue>();
        yield return ModelDb.Card<SfVoltImbue>();
        yield return ModelDb.Card<SfBarrier>();
        yield return ModelDb.Card<SfMastery>();
        yield return ModelDb.Card<SfSickle>();
        yield return ModelDb.Card<SfTempest>();
        yield return ModelDb.Card<SfDust>();
        yield return ModelDb.Card<SfStep>();
        yield return ModelDb.Card<SfChime>();
        yield return ModelDb.Card<SfGale>();
        yield return ModelDb.Card<SfFangs>();
        yield return ModelDb.Card<SfCloud>();
        yield return ModelDb.Card<SfCoat>();
        yield return ModelDb.Card<SfSac>();
        yield return ModelDb.Card<SfUndertow>();
        yield return ModelDb.Card<SfEelSnare>();
        yield return ModelDb.Card<SfShearWake>();
        yield return ModelDb.Card<SfDustCharge>();
        yield return ModelDb.Card<SfPestBeak>();
        yield return ModelDb.Card<SfTitanShell>();
        yield return ModelDb.Card<SfSolarArc>();
        yield return ModelDb.Card<SfStarTrail>();
        yield return ModelDb.Card<SfLoomOfStars>();
        yield return ModelDb.Card<SfBroodWings>();
        yield return ModelDb.Card<SfSoftCarapace>();
        yield return ModelDb.Card<SfHiveCall>();
        yield return ModelDb.Card<SfOilScatter>();
        yield return ModelDb.Card<SfQuench>();
        yield return ModelDb.Card<SfMirageSkin>();
        yield return ModelDb.Card<SfIceStorm>();
        yield return ModelDb.Card<SfFlashWeld>();
        yield return ModelDb.Card<SfFrostCircuit>();
        yield return ModelDb.Card<SfFadeMark>();
        yield return ModelDb.Card<SfRunicEcho>();
        yield return ModelDb.Card<SfScaleBalance>();
        yield return ModelDb.Card<SfRipcurrent>();
        yield return ModelDb.Card<SfPearlVeil>();
        yield return ModelDb.Card<SfInkBank>();
        yield return ModelDb.Card<SfBlackWake>();
        yield return ModelDb.Card<SfReefSkin>();
        yield return ModelDb.Card<SfOssuary>();
        yield return ModelDb.Card<SfPaleFare>();
        yield return ModelDb.Card<SfGreySeed>();
        yield return ModelDb.Card<SfNightFurnace>();
        yield return ModelDb.Card<SfLastToll>();
        yield return ModelDb.Card<SfPinprick>();
        yield return ModelDb.Card<SfWireHull>();
        yield return ModelDb.Card<SfLastPost>();
        yield return ModelDb.Card<SfGuidingLamp>();
        yield return ModelDb.Card<SfBeaconVolley>();
        yield return ModelDb.Card<SfBroodSting>();
        yield return ModelDb.Card<SfTightWeb>();
        yield return ModelDb.Card<SfRockJaw>();
        yield return ModelDb.Card<SfMoltAgain>();
        yield return ModelDb.Card<SfEarthNest>();
        yield return ModelDb.Card<SfScaldFeather>();
        yield return ModelDb.Card<SfBurialMask>();
        yield return ModelDb.Card<SfRippleShade>();
        yield return ModelDb.Card<SfLostNoon>();
        yield return ModelDb.Card<SfAshSun>();
        yield return ModelDb.Card<SfArcLance>();
        yield return ModelDb.Card<SfColdPress>();
        yield return ModelDb.Card<SfSpareCell>();
        yield return ModelDb.Card<SfBraceRig>();
        yield return ModelDb.Card<SfRedline>();
        yield return ModelDb.Card<SfGateFang>();
        yield return ModelDb.Card<SfWaxSeal>();
        yield return ModelDb.Card<SfVacantVerdict>();
        yield return ModelDb.Card<SfOldFoundation>();
        yield return ModelDb.Card<SfEchoChorus>();
    }
}

// The mirror copies the same canonical power as the player. Each play creates
// a fresh instance so stacks always belong to the current caster.
public abstract class ImbueCard<T>(string id) : ElementCard(id) where T:ElementImbuePower
{
    internal override PowerModel Imbuement => ModelDb.Power<T>();
}
public sealed class SfImbue() : ImbueCard<SfImbuePower>(nameof(SfImbue));
public sealed class SfPoisonImbue() : ImbueCard<SfPoisonImbuePower>(nameof(SfPoisonImbue));
public sealed class SfWaterImbue() : ImbueCard<SfWaterImbuePower>(nameof(SfWaterImbue));
public sealed class SfDarkImbue() : ImbueCard<SfDarkImbuePower>(nameof(SfDarkImbue));
public sealed class SfDoomImbue() : ImbueCard<SfDoomImbuePower>(nameof(SfDoomImbue));
public sealed class SfLightImbue() : ImbueCard<SfLightImbuePower>(nameof(SfLightImbue));
public sealed class SfStardustImbue() : ImbueCard<SfStardustImbuePower>(nameof(SfStardustImbue));
public sealed class SfEarthImbue() : ImbueCard<SfEarthImbuePower>(nameof(SfEarthImbue));
public sealed class SfFireImbue() : ImbueCard<SfFireImbuePower>(nameof(SfFireImbue));
public sealed class SfIceImbue() : ImbueCard<SfIceImbuePower>(nameof(SfIceImbue));
public sealed class SfVoltImbue() : ImbueCard<SfVoltImbuePower>(nameof(SfVoltImbue));

public sealed class SfGust() : ElementCard(nameof(SfGust));
public sealed class SfBarrier() : ElementCard(nameof(SfBarrier));
public sealed class SfMastery() : ElementCard(nameof(SfMastery));
public sealed class SfSickle() : ElementCard(nameof(SfSickle));
public sealed class SfTempest() : ElementCard(nameof(SfTempest));
public sealed class SfDust() : ElementCard(nameof(SfDust));
public sealed class SfStep() : ElementCard(nameof(SfStep));
public sealed class SfChime() : ElementCard(nameof(SfChime));
public sealed class SfGale() : ElementCard(nameof(SfGale));
public sealed class SfFangs() : ElementCard(nameof(SfFangs));
public sealed class SfCloud() : ElementCard(nameof(SfCloud));
public sealed class SfCoat() : ElementCard(nameof(SfCoat));
public sealed class SfSac() : ElementCard(nameof(SfSac));

public sealed class SfRipcurrent() : ElementCard(nameof(SfRipcurrent));
public sealed class SfPearlVeil() : ElementCard(nameof(SfPearlVeil));
public sealed class SfInkBank() : ElementCard(nameof(SfInkBank));
public sealed class SfBlackWake() : ElementCard(nameof(SfBlackWake));
public sealed class SfReefSkin() : ElementCard(nameof(SfReefSkin));
public sealed class SfOssuary() : ElementCard(nameof(SfOssuary));
public sealed class SfPaleFare() : ElementCard(nameof(SfPaleFare));
public sealed class SfGreySeed() : ElementCard(nameof(SfGreySeed));
public sealed class SfNightFurnace() : ElementCard(nameof(SfNightFurnace));
public sealed class SfLastToll() : ElementCard(nameof(SfLastToll));
public sealed class SfPinprick() : ElementCard(nameof(SfPinprick));
public sealed class SfWireHull() : ElementCard(nameof(SfWireHull));
public sealed class SfLastPost() : ElementCard(nameof(SfLastPost));
public sealed class SfGuidingLamp() : ElementCard(nameof(SfGuidingLamp));
public sealed class SfBeaconVolley() : ElementCard(nameof(SfBeaconVolley));
public sealed class SfBroodSting() : ElementCard(nameof(SfBroodSting));
public sealed class SfTightWeb() : ElementCard(nameof(SfTightWeb));
public sealed class SfRockJaw() : ElementCard(nameof(SfRockJaw));
public sealed class SfMoltAgain() : ElementCard(nameof(SfMoltAgain));
public sealed class SfEarthNest() : ElementCard(nameof(SfEarthNest));
public sealed class SfScaldFeather() : ElementCard(nameof(SfScaldFeather));
public sealed class SfBurialMask() : ElementCard(nameof(SfBurialMask));
public sealed class SfRippleShade() : ElementCard(nameof(SfRippleShade));
public sealed class SfLostNoon() : ElementCard(nameof(SfLostNoon));
public sealed class SfAshSun() : ElementCard(nameof(SfAshSun));
public sealed class SfArcLance() : ElementCard(nameof(SfArcLance));
public sealed class SfColdPress() : ElementCard(nameof(SfColdPress));
public sealed class SfSpareCell() : ElementCard(nameof(SfSpareCell));
public sealed class SfBraceRig() : ElementCard(nameof(SfBraceRig));
public sealed class SfRedline() : ElementCard(nameof(SfRedline));
public sealed class SfGateFang() : ElementCard(nameof(SfGateFang));
public sealed class SfWaxSeal() : ElementCard(nameof(SfWaxSeal));
public sealed class SfVacantVerdict() : ElementCard(nameof(SfVacantVerdict));
public sealed class SfOldFoundation() : ElementCard(nameof(SfOldFoundation));
public sealed class SfEchoChorus() : ElementCard(nameof(SfEchoChorus));

public sealed class SfUndertow() : ElementCard(nameof(SfUndertow));
public sealed class SfEelSnare() : ElementCard(nameof(SfEelSnare));
public sealed class SfShearWake() : ElementCard(nameof(SfShearWake));
public sealed class SfDustCharge() : ElementCard(nameof(SfDustCharge));
public sealed class SfPestBeak() : ElementCard(nameof(SfPestBeak));
public sealed class SfTitanShell() : ElementCard(nameof(SfTitanShell));
public sealed class SfSolarArc() : ElementCard(nameof(SfSolarArc));
public sealed class SfStarTrail() : ElementCard(nameof(SfStarTrail));
public sealed class SfLoomOfStars() : ElementCard(nameof(SfLoomOfStars));
public sealed class SfBroodWings() : ElementCard(nameof(SfBroodWings));
public sealed class SfSoftCarapace() : ElementCard(nameof(SfSoftCarapace));
public sealed class SfHiveCall() : ElementCard(nameof(SfHiveCall));
public sealed class SfOilScatter() : ElementCard(nameof(SfOilScatter));
public sealed class SfQuench() : ElementCard(nameof(SfQuench));
public sealed class SfMirageSkin() : ElementCard(nameof(SfMirageSkin));
public sealed class SfIceStorm() : ElementCard(nameof(SfIceStorm));
public sealed class SfFlashWeld() : ElementCard(nameof(SfFlashWeld));
public sealed class SfFrostCircuit() : ElementCard(nameof(SfFrostCircuit));
public sealed class SfFadeMark() : ElementCard(nameof(SfFadeMark));
public sealed class SfRunicEcho() : ElementCard(nameof(SfRunicEcho));
public sealed class SfScaleBalance() : ElementCard(nameof(SfScaleBalance));
