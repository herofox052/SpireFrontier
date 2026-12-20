using BaseLib.Abstracts;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.CardPools;
using MegaCrit.Sts2.Core.Models.Powers;

namespace SpireFrontier;

// Use the native status frame without registering these in the global draft pool.
// All four expire at end of turn, including those with an in-hand penalty.
public abstract class ExpeditionStatus(string art,string name,string description,int cost=-1)
    : CustomCardModel(cost,CardType.Status,CardRarity.Status,TargetType.None,false,false)
{
    public override int MaxUpgradeLevel => 0;
    public override CardPoolModel Pool => ModelDb.CardPool<StatusCardPool>();
    public override string CustomPortraitPath => ForestMonster.ArtRoot+"art/disruption/"+art+".tres";
    public override List<(string,string)> Localization => [("title",name),("description",description)];
    public override IEnumerable<CardKeyword> CanonicalKeywords => [CardKeyword.Unplayable,CardKeyword.Ethereal];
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
    internal const string Text="这张牌在手中时，打出技能牌后，消耗这张牌并抽 1 张牌。";
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if(Pile?.Type!=PileType.Hand || play.Card.Owner!=Owner || play.Card.Type!=CardType.Skill)return;
        await CardCmd.Exhaust(ctx,this);
        if(Owner.Creature.IsAlive)await CardPileCmd.Draw(ctx,Owner);
    }
}
