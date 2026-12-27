using BaseLib.Abstracts;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.CardPools;
using MegaCrit.Sts2.Core.Models.Powers;

namespace SpireFrontier;

// Use the native status frame without registering these in the global draft pool.
// Ethereal by default. Intent-generated Reflux overrides this to keep cycling.
public abstract class ExpeditionStatus(string art,string name,string description,int cost=-1)
    : CustomCardModel(cost,CardType.Status,CardRarity.Status,TargetType.None,false,false)
{
    public override int MaxUpgradeLevel => 0;
    public override CardPoolModel Pool => ModelDb.CardPool<StatusCardPool>();
    public override string CustomPortraitPath => ForestMonster.ArtRoot+"art/"+(art.Contains('/')?art:"disruption/"+art)+".tres";
    public override List<(string,string)> Localization => [("title",name),("description",description)];
    public override IEnumerable<CardKeyword> CanonicalKeywords => [CardKeyword.Unplayable,CardKeyword.Ethereal];
}

public sealed class SfRejectedDraft() : ExpeditionStatus("finale/rejected","废稿",Text,1)
{
    internal const string Text="回合结束时，若这张牌还在手中，获得1层虚弱。";
    public override IEnumerable<CardKeyword> CanonicalKeywords => [CardKeyword.Exhaust,CardKeyword.Ethereal];
    public override bool HasTurnEndInHandEffect => true;
    protected override Task OnTurnEndInHand(PlayerChoiceContext ctx) =>
        PowerCmd.Apply<WeakPower>(ctx,Owner.Creature,1,null,this);
}

public sealed class SfDrowning() : ExpeditionStatus("drowning","溺水",Text)
{
    internal const string Text="回合结束时，若这张牌在手中且你没有格挡，获得 2 层潮湿。";
    public override bool HasTurnEndInHandEffect => true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx)
    {
        if(Owner.Creature.Block==0)
            await PowerCmd.Apply<SfWet>(ctx,Owner.Creature,2,null,this);
    }
}

public sealed class SfEclipse() : ExpeditionStatus("eclipse","噬光",Text)
{
    internal const string Text="抽到这张牌时，获得 2 层视野受限。";
    public override async Task AfterCardDrawn(PlayerChoiceContext ctx,CardModel card,bool fromHandDraw)
    {
        if(card==this)
            await PowerCmd.Apply<SfBlind>(ctx,Owner.Creature,2,null,this);
    }
}

public sealed class SfSporePod() : ExpeditionStatus("pod","孢囊",Text,1)
{
    internal const string Text="回合结束时，若这张牌在手中，获得 2 层中毒。";
    public override IEnumerable<CardKeyword> CanonicalKeywords => [CardKeyword.Exhaust,CardKeyword.Ethereal];
    public override bool HasTurnEndInHandEffect => true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx)
    {
        await PowerCmd.Apply<PoisonPower>(ctx,Owner.Creature,2,null,this);
    }
}

public sealed class SfLostTrail() : ExpeditionStatus("lost","迷途",Text)
{
    internal const string Text="这张牌在手中时，打出技能牌后，消耗这张牌并获得 2 点格挡。";
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if(Pile?.Type!=PileType.Hand || play.Card.Owner!=Owner || play.Card.Type!=CardType.Skill)return;
        await CardCmd.Exhaust(ctx,this);
        if(Owner.Creature.IsAlive)await CreatureCmd.GainBlock(Owner.Creature,2,MegaCrit.Sts2.Core.ValueProps.ValueProp.Unpowered,null);
    }
}

public sealed class SfDrift() : ExpeditionStatus("astral/drift","浮尘",Text,1)
{
    internal const string Text="回合结束时，若这张牌在手中，获得1层星尘附着。";
    public override IEnumerable<CardKeyword> CanonicalKeywords => [CardKeyword.Exhaust,CardKeyword.Ethereal];
    public override bool HasTurnEndInHandEffect => true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx) =>
        await PowerCmd.Apply<SfStarDust>(ctx,Owner.Creature,1,null,this);
}

public sealed class SfGlare() : ExpeditionStatus("astral/glare","残照",Text)
{
    internal const string Text="抽到这张牌时，获得1层光能量溢出。";
    public override async Task AfterCardDrawn(PlayerChoiceContext ctx,CardModel card,bool fromHandDraw)
    {
        if(card==this)await PowerCmd.Apply<SfOverflow>(ctx,Owner.Creature,1,null,this);
    }
}

public sealed class SfSearing() : ExpeditionStatus("astral/searing","过热",Text)
{
    internal const string Text="回合结束时，若这张牌在手中且你没有格挡，受到3点伤害。";
    public override bool HasTurnEndInHandEffect => true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx)
    {
        if(Owner.Creature.Block==0)
            await CreatureCmd.Damage(ctx,Owner.Creature,3,MegaCrit.Sts2.Core.ValueProps.ValueProp.Unpowered,this,null);
    }
}

public sealed class SfFarewell() : ExpeditionStatus("astral/farewell","失联",Text)
{
    internal const string Text="抽到这张牌时，失去1点蓝星。若没有蓝星，获得1层视野受限。";
    public override async Task AfterCardDrawn(PlayerChoiceContext ctx,CardModel card,bool fromHandDraw)
    {
        if(card!=this)return;
        if(Owner.PlayerCombatState!.Stars>0)await PlayerCmd.LoseStars(1,Owner);
        else await PowerCmd.Apply<SfBlind>(ctx,Owner.Creature,1,null,this);
    }
}
