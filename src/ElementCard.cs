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
    int[] Damage,int Hits,int[] Block,int[] Amount,bool Aoe,bool Exhaust,string Art)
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
    internal ForestElement Element => _spec.Element=="wind" ? ForestElement.Wind : ForestElement.Poison;
    public override CardPoolModel Pool => ModelDb.CardPool<BeastPool>();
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
        if (this is SfGust or SfDust) await PowerCmd.Apply<SfSway>(ctx,play.Target!,n,self,this);
        if (_spec.Damage[0]>0)
        {
            var attack=DamageCmd.Attack(DynamicVars.Damage.BaseValue).FromCard(this,play).WithHitCount(_spec.Hits);
            if (_spec.Aoe) attack.TargetingAllOpponents(CombatState!);
            else attack.Targeting(play.Target!);
            await attack.WithHitFx("vfx/vfx_attack_slash").Execute(ctx);
        }
        if (_spec.Block[0]>0) await CreatureCmd.GainBlock(self,DynamicVars.Block,play);
        switch (this)
        {
            case SfBarrier: await PowerCmd.Apply<SfBarrierPower>(ctx,self,1,self,this); break;
            case SfImbue: await PowerCmd.Apply<SfImbuePower>(ctx,self,n,self,this); break;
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
    }
}

public sealed class SfGust() : ElementCard(nameof(SfGust));
public sealed class SfImbue() : ElementCard(nameof(SfImbue));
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
