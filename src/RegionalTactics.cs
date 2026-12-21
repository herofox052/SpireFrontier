using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.HoverTips;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;

namespace SpireFrontier;

// Native and regional statuses are never added to the expedition deck.
internal sealed record Disruption(string Debuff="",int Layers=1,string Card="",bool Shuffle=false)
{
    internal string DebuffName => Debuff switch
    {
        "frost"=>"凝霜","lag"=>"时延","wet"=>"潮湿","blind"=>"视野受限","weak"=>"虚弱","frail"=>"脆弱",
        _=>throw new ArgumentException(Debuff)
    };
    internal string CardName => Card switch
    {
        "slimed"=>"黏液","debris"=>"碎屑","dazed"=>"晕眩","void"=>"虚空",
        "soot"=>"煤灰","wither"=>"凋萎","beckon"=>"呼唤",
        "drowning"=>"溺水","eclipse"=>"噬光","pod"=>"孢囊","lost"=>"迷途",
        "frozen"=>"冻锁","overload"=>"过载","writ"=>"传票","spill"=>"泼洒","grit"=>"沙幕","gnaw"=>"蛀页","splinter"=>"碎光","drift"=>"浮尘",
        "glare"=>"残照",
        "searing"=>"过热",
        "farewell"=>"失联","rejected"=>"废稿",
        _=>throw new ArgumentException(Card)
    };
    private string CardHint => Card switch
    {
        "drowning"=>SfDrowning.Text,
        "eclipse"=>SfEclipse.Text,
        "pod"=>"可用 1 点能量消耗。"+SfSporePod.Text,
        "lost"=>SfLostTrail.Text,
        "frozen"=>SfFrozen.Text,"overload"=>SfOverload.Text,"writ"=>SfWrit.Text,"spill"=>SfSpill.Text,
        "grit"=>SfGrit.Text,"gnaw"=>SfGnaw.Text,"splinter"=>SfSplinter.Text,
        "drift"=>"可用1点能量消耗。"+SfDrift.Text,
        "glare"=>SfGlare.Text,
        "searing"=>SfSearing.Text,
        "farewell"=>SfFarewell.Text,
        "rejected"=>"可以花1点能量消耗它。"+SfRejectedDraft.Text,
        _=>""
    };
    internal IEnumerable<AbstractIntent> Intents(string name)
    {
        if(Debuff!="")yield return new Hindrance(name,this);
        if(Card!="")yield return new Obstruction(name,this);
    }

    internal async Task Apply(Creature source,IReadOnlyList<Creature> targets)
    {
        var heroes=targets.Where(c=>c.IsAlive && c.Player!=null).Distinct().ToArray();
        if(heroes.Length==0)return;
        var ctx=new ThrowingPlayerChoiceContext();
        async Task Weaken<T>() where T:PowerModel =>
            await PowerCmd.Apply<T>(ctx,heroes,Layers,source,null);
        switch(Debuff)
        {
            case "frost":foreach(var hero in heroes)await FoundryElements.Stack(ctx,hero,source,false,Layers);break;
            case "lag":await Weaken<SfLag>();break;
            case "wet":await Weaken<SfWet>();break;
            case "blind":await Weaken<SfBlind>();break;
            case "weak":await Weaken<WeakPower>();break;
            case "frail":await Weaken<FrailPower>();break;
        }
        Task Deal<T>() where T:CardModel => CardPileCmd.AddToCombatAndPreview<T>(heroes,
            Shuffle?PileType.Draw:PileType.Discard,1,null,Shuffle?CardPilePosition.Random:CardPilePosition.Bottom);
        switch(Card)
        {
            case "frozen":await Deal<SfFrozen>();break;
            case "overload":await Deal<SfOverload>();break;
            case "writ":await Deal<SfWrit>();break;
            case "spill":await Deal<SfSpill>();break;
            case "gnaw":await Deal<SfGnaw>();break;
            case "grit":await Deal<SfGrit>();break;
            case "splinter":await Deal<SfSplinter>();break;
            case "drift":await Deal<SfDrift>();break;
            case "glare":await Deal<SfGlare>();break;
            case "searing":await Deal<SfSearing>();break;
            case "farewell":await Deal<SfFarewell>();break;
            case "rejected":await Deal<SfRejectedDraft>();break;
            case "slimed":await Deal<Slimed>();break;
            case "debris":await Deal<Debris>();break;
            case "dazed":await Deal<Dazed>();break;
            case "void":await Deal<MegaCrit.Sts2.Core.Models.Cards.Void>();break;
            case "soot":await Deal<Soot>();break;
            case "drowning":await Deal<SfDrowning>();break;
            case "eclipse":await Deal<SfEclipse>();break;
            case "pod":await Deal<SfSporePod>();break;
            case "lost":await Deal<SfLostTrail>();break;
            case "wither":await Deal<Wither>();break;
            case "beckon":await Deal<Beckon>();break;
        }
    }

    internal interface IDetail
    {
        string Label {get;}
        HoverTip Tooltip(HoverTip original);
    }
    private sealed class Hindrance(string name,Disruption rule) : DebuffIntent, IDetail
    {
        public string Label => $"{rule.DebuffName} {rule.Layers}";
        public HoverTip Tooltip(HoverTip original) => new(IntentTitle,
            $"{name}将施加 {rule.Layers} 层{rule.DebuffName}。"+(rule.Debuff switch
            {
                "lag"=>"下一张牌立即付费，下回合开始结算。原目标死亡则失效。",
                "wet"=>"每层使下次获得的格挡减少 15%。",
                "blind"=>"下一次攻击的每段伤害按层数降低。",
                _=>""
            }),original.Icon);
    }
    private sealed class Obstruction(string name,Disruption rule) : StatusIntent(1), IDetail
    {
        public string Label => $"{rule.CardName} ×1";
        public HoverTip Tooltip(HoverTip original) => new(IntentTitle,
            $"{name}将 1 张「{rule.CardName}」"+(rule.Shuffle?"洗入抽牌堆。":"放入弃牌堆。")+rule.CardHint,original.Icon);
    }
}

[HarmonyPatch]
internal static class RegionalTactics
{
    [HarmonyPostfix,HarmonyPatch(typeof(AbstractIntent),nameof(AbstractIntent.GetHoverTip))]
    private static void Details(AbstractIntent __instance,ref HoverTip __result)
    {
        if(__instance is Disruption.IDetail tip)__result=tip.Tooltip(__result);
    }

    // These three moves are not opening states. Native follow-ups and random
    // branches look up the same ID in the per-combat state dictionary.
    [HarmonyPostfix,HarmonyPatch(typeof(MonsterModel),nameof(MonsterModel.SetUpForCombat))]
    private static void Harbor(MonsterModel __instance)
    {
        if(EngineSession.Current is not ({IsHarbor:true} or {Region:"hive"}) || EngineSession.Current is not {} session ||
            !ReferenceEquals(__instance.Creature.CombatState?.RunState,session.State))return;
        switch(__instance)
        {
            case BowlbugSilk:Replace("THRASH_MOVE","缚足丝",new("frail",1));break;
            case Myte:Replace("BITE_MOVE","蚀甲",new("weak",1));break;
            case PunchConstruct:Replace("STRONG_PUNCH_MOVE","液压泄漏",new("wet",Card:"slimed"));break;
            case HauntedShip:Replace("STOMP_MOVE","迷航雾笛",new("blind",2));break;
            case FossilStalker:Replace("LASH_MOVE","剥落骨片",new(Card:"debris"));break;
        }

        void Replace(string id,string name,Disruption rule)
        {
            var machine=__instance.MoveStateMachine!;
            if(machine.States.GetValueOrDefault(id) is not MoveState original)return;
            machine.States[id]=new MoveState(id,async targets=>
            {
                var source=__instance.Creature;
                await CreatureCmd.TriggerAnim(source,"Cast",.4f);
                if(source.IsAlive)await rule.Apply(source,targets);
            },rule.Intents(name).ToArray())
            {
                FollowUpState=original.FollowUpState, FollowUpStateId=original.FollowUpStateId,
                MustPerformOnceBeforeTransitioning=original.MustPerformOnceBeforeTransitioning
            };
        }
    }
}
