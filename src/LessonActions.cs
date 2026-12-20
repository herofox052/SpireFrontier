using System.Reflection;
using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.CardSelection;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Factories;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Localization;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Orbs;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes.CommonUi;

namespace SpireFrontier;

internal sealed partial class EngineSession
{
    // Keep the host's actual tier table, including player edits and single-grade
    // entries. A random result is a combat copy, never a change to the deck.
    private Dictionary<int,Dictionary<CardModel,CardSpec>>? _grades;
    internal Dictionary<CardModel,CardSpec> Choices(int tier)
    {
        if(_grades==null)
        {
            _grades=Enumerable.Range(0,4).ToDictionary(n=>n,_=>new Dictionary<CardModel,CardSpec>());
            var models=Loadout.Models();
            foreach(var record in _overlay.Get("g").AsGodotObject().Get("cards").AsGodotDictionary().Values)
            {
                var item=record.AsGodotDictionary();
                if(item.TryGetValue("inactive",out var inactive) && inactive.AsBool())continue;
                var id=item["id"].AsString();
                if(!models.TryGetValue(id,out var card) || card.Rarity==CardRarity.Basic)continue;
                var t=item["tier"].AsInt32();
                var pair=item["v"].AsGodotArray();
                _grades[t][card]=new CardSpec(id,t,pair[0].AsInt32Array(),pair[1].AsInt32Array());
            }
        }
        return _grades[tier];
    }
}

[HarmonyPatch]
internal static class LessonActions
{
    private sealed class Charge {internal int Count;}
    private static readonly ConditionalWeakTable<PowerModel,Charge> Enhanced=new();
    private static readonly ConditionalWeakTable<Player,Charge> Reading=new();
    private static bool installed;
    internal static void WatcherHooks(Dictionary<string,CardModel> pool)
    {
        if(installed || !pool.TryGetValue("WatcherOmniscience",out var sample))return;
        var harmony=new Harmony("spirefrontier.optional.watcher");
        var type=sample.GetType().Assembly.GetType("WatcherMod.OmniscienceDoublePower");
        if(type==null)return;
        harmony.Patch(AccessTools.Method(type,"ModifyCardPlayCount"),postfix:new HarmonyMethod(typeof(LessonActions),nameof(ThirdPlay)));
        foreach(var key in new[]{"WatcherForeignInfluence","WatcherStudy","WatcherOmniscience"})
            if(pool.TryGetValue(key,out var card))
                harmony.Patch(AccessTools.DeclaredMethod(card.GetType(),"OnPlay"),
                    prefix:new HarmonyMethod(typeof(LessonActions),nameof(WatchStart)),
                    postfix:new HarmonyMethod(typeof(LessonActions),nameof(WatchEnd)));
        installed=true;
    }
    private static bool Spec(CardModel c,out int tier)
    {
        tier=0;
        if(EngineSession.Current is not {IsReplica:false} s || !s.Cards.TryGetValue(c,out var spec))return false;
        tier=spec.Tier;
        return true;
    }
    private static bool WatchStart(CardModel __instance,PlayerChoiceContext __0,ref Task __result)
    {
        if(!Spec(__instance,out int t))return true;
        if(__instance.GetType().Name=="WatcherForeignInfluence")
        {
            __result=Generate(__instance,__0,t);
            return false;
        }
        if(t==3 && __instance.GetType().Name=="WatcherOmniscience")
            Reading.GetOrCreateValue(__instance.Owner).Count++;
        return true;
    }
    private static void WatchEnd(CardModel __instance,PlayerChoiceContext __0,ref Task __result)
    {
        if(!Spec(__instance,out int t))return;
        if(__instance.GetType().Name=="WatcherOmniscience" && t==3)
            __result=FinishRead(__result,Reading.GetOrCreateValue(__instance.Owner));
        if(__instance.GetType().Name=="WatcherStudy" && t>1)
            __result=FinishStudy(__result,__instance,__0,t-1);
    }
    private static async Task FinishRead(Task task,Charge reading)
    {
        try{await task;}finally{reading.Count--;}
    }
    private static void ThirdPlay(PowerModel __instance,CardModel __0,int __2,ref int __result)
    {
        if(__result>__2 && __instance.Owner==__0.Owner.Creature &&
           Reading.TryGetValue(__0.Owner,out var marker) && marker.Count>0)__result++;
    }
    private static async Task FinishStudy(Task task,CardModel card,PlayerChoiceContext context,int extra)
    {
        await task;
        var c=card.Owner.Creature;
        if(c.Powers.FirstOrDefault(p=>p.GetType().FullName=="WatcherMod.StudyPower") is {} power)
            await PowerCmd.ModifyAmount(context,power,extra,c,card);
    }

    internal static bool Rolled(CardModel __instance,PlayerChoiceContext choiceContext,ref Task __result)
    {
        if(!Spec(__instance,out int t))return true;
        __result=Generate(__instance,choiceContext,t);
        return false;
    }
    private static async Task Generate(CardModel source,PlayerChoiceContext context,int tier)
    {
        var s=EngineSession.Current!;
        var p=source.Owner;
        var foreign=source.GetType().Name=="WatcherForeignInfluence";
        var entries=s.Choices(tier).Where(e=>e.Key.IsAllowedInRun(p.RunState) && (source switch {
            BlotOutTheSky=>e.Key.Tags.Contains(CardTag.Shoot),
            WhiteNoise=>e.Key.Type==CardType.Power && e.Key.Pool==source.Pool,
            _=>e.Key.Type==CardType.Attack && (foreign ? e.Key.Pool!=source.Pool : e.Key.Pool==source.Pool)
        })).ToDictionary(e=>e.Key.GetType(),e=>e.Value);
        var choices=CardFactory.GetDistinctForCombat(p,s.Choices(tier).Keys.Where(c=>entries.ContainsKey(c.GetType())),
            foreign?3:1,p.RunState.Rng.CombatCardGeneration).ToList();
        foreach(var result in choices)
        {
            var spec=entries[result.GetType()];
            s.Cards[result]=spec;
            spec.Apply(result,result.IsUpgraded);
        }
        var pick=foreign && choices.Count>0 ? (await CardSelectCmd.FromSimpleGrid(context,choices,p,
            new CardSelectorPrefs(new LocString("card_selection","CHOOSE_A_CARD"),1))).FirstOrDefault():choices.FirstOrDefault();
        if(pick==null)return;
        if(!foreign || source.IsUpgraded)pick.SetToFreeThisTurn();
        await CardPileCmd.AddGeneratedCardToCombat(pick,PileType.Hand,p);
    }

    internal static bool Multiply(CardModel __instance,PlayerChoiceContext choiceContext,ref Task __result)
    {
        if(!Spec(__instance,out int t))return true;
        if(t<(__instance is Dualcast ? 1 : __instance is DoubleEnergy or Tempest ? 2 : 3))return true;
        __result=Multiplied(__instance,choiceContext,t);
        return false;
    }
    internal static int Channels(bool tempest,int tier,int x,bool plus) =>
        (tempest ? Math.Max(1,tier) : tier==3 ? 2 : 1)*(x+(plus?1:0));

    private static async Task Multiplied(CardModel card,PlayerChoiceContext ctx,int tier)
    {
        var p=card.Owner;
        await CreatureCmd.TriggerAnim(p.Creature,"Cast",p.Character.CastAnimDelay);
        if(card is DoubleEnergy)
        {
            await PlayerCmd.GainEnergy(p.PlayerCombatState!.Energy*tier,p);
            return;
        }
        int n=card is Dualcast ? tier+2 : Channels(card is Tempest,tier,card.ResolveEnergyXValue(),card.IsUpgraded);
        for(int i=0;i<n;i++)
            if(card is Tempest)await OrbCmd.Channel<LightningOrb>(ctx,p);
            else await OrbCmd.EvokeNext(ctx,p,i==n-1);
    }

    internal static void Added(CardModel __instance,PlayerChoiceContext choiceContext,ref Task __result)
    {
        if(Spec(__instance,out int t))
            __result=Finish(__result,__instance,choiceContext,t);
    }
    private static async Task Finish(Task task,CardModel card,PlayerChoiceContext ctx,int t)
    {
        var p=card.Owner;
        var enemies=card is Chill ? p.Creature.CombatState!.HittableEnemies.Count : 0;
        await task;
        if(!p.Creature.IsAlive || p.PlayerCombatState==null)return;
        switch(card)
        {
            case Zap:
                for(int i=0;i<t;i++)await OrbCmd.Channel<LightningOrb>(ctx,p);
                break;
            case Chill:
                for(int i=0;i<enemies*(t-1);i++)await OrbCmd.Channel<FrostOrb>(ctx,p);
                break;
            case Darkness:
                foreach(var orb in p.PlayerCombatState.OrbQueue.Orbs.OfType<DarkOrb>().ToArray())
                    for(int i=1;i<t;i++)await OrbCmd.Passive(ctx,orb,null);
                break;
            case Rainbow when t==3:
                await OrbCmd.Channel<LightningOrb>(ctx,p);
                await OrbCmd.Channel<FrostOrb>(ctx,p);
                await OrbCmd.Channel<DarkOrb>(ctx,p);
                break;
            case Tyranny when t==3:
                await PowerCmd.Apply<TyrannyPower>(ctx,p.Creature,1,p.Creature,card);
                break;
            case HammerTime when t==3:
                if(p.Creature.GetPower<HammerTimePower>() is {} forge)Enhanced.GetOrCreateValue(forge).Count=1;
                break;
            case MythicForm when t==3:
                if(p.Creature.GetPower<MythicFormPower>() is {} tarot)Enhanced.GetOrCreateValue(tarot).Count++;
                break;
        }
    }

    [HarmonyPrefix,HarmonyPatch(typeof(Sacrifice),"OnPlay")]
    private static bool Offering(Sacrifice __instance,CardPlay cardPlay,ref Task __result)
    {
        if(!Spec(__instance,out var tier) || tier!=3 || !__instance.Owner.IsOstyAlive)return true;
        __result=PayOffering(__instance,cardPlay);
        return false;
    }

    private static async Task PayOffering(Sacrifice card,CardPlay play)
    {
        var owner=card.Owner;
        var pet=owner.Osty!;
        var gain=pet.MaxHp*4m;
        await CreatureCmd.TriggerAnim(owner.Creature,"Cast",owner.Character.CastAnimDelay);
        await CreatureCmd.Kill(pet,card);
        await CreatureCmd.GainBlock(owner.Creature,gain,card.DynamicVars.CalculatedBlock.Props,play);
    }

    [HarmonyPrefix,HarmonyPatch(typeof(HammerTimePower),nameof(HammerTimePower.AfterForge))]
    private static void Forge(HammerTimePower __instance,ref decimal amount)
    {
        if(Enhanced.TryGetValue(__instance,out _))amount*=2;
    }
    [HarmonyPrefix,HarmonyPatch(typeof(MythicFormPower),nameof(MythicFormPower.BeforeHandDraw))]
    private static bool Tarot(MythicFormPower __instance,Player player,ICombatState combatState,ref Task __result)
    {
        if(player!=__instance.Owner.Player || !Enhanced.TryGetValue(__instance,out var n))return true;
        __result=Deal(__instance,player,combatState,n.Count);
        return false;
    }
    private static async Task Deal(MythicFormPower power,Player player,ICombatState combat,int upgrades)
    {
        for(int i=0;i<power.Amount;i++)
        {
            var source=player.RunState.Rng.CombatCardSelection.NextItem(TarotCards.All.Where(c=>c.IsAllowedInRun(player.RunState)));
            if(source==null)continue;
            var generated=combat.CreateCard(source,player);
            if(i<upgrades && generated.IsUpgradable)CardCmd.Upgrade(generated,CardPreviewStyle.GridLayout);
            await CardPileCmd.AddGeneratedCardToCombat(generated,PileType.Hand,player);
        }
    }
    [HarmonyPostfix,HarmonyPatch(typeof(CardModel),nameof(CardModel.Title),MethodType.Getter)]
    private static void Rename(CardModel __instance,ref string __result)
    {
        if(EngineSession.Current is not {} s || !s.Cards.TryGetValue(__instance,out var spec))return;
        if(__instance is Dualcast && spec.Tier>0)__result=__result.Replace("双重释放","二三四五"[spec.Tier]+"重释放");
        if(__instance is DoubleEnergy && spec.Tier>1)__result=__result.Replace("双倍能量","一二三四"[spec.Tier]+"倍能量");
    }
    internal static string Description(string raw,CardSpec spec,bool plus)
    {
        int t=spec.Tier;
        string generated="（只生成"+new[]{"普通","稀有","传说","神话"}[t]+"牌）";
        string x=(spec.Id=="Tempest"?t:2)+(plus?"(X+1)":"X");
        return spec.Id switch {
            "Chill" when t>1=>$"当前每有一名敌人，就生成{t}个冰霜充能球。"+(plus?"":"\n消耗。"),
            "Darkness" when t>1=>$"生成1个黑暗充能球。\n触发所有黑暗充能球的被动{t+(plus?1:0)}次。",
            "DoubleEnergy" when t>1=>$"将你的能量变为原来的{t+1}倍。\n消耗。",
            "Dualcast" when t>0=>raw.Replace("两次",$"{t+2}次"),
            "MultiCast" when t==3=>$"激发你最右侧的充能球{x}次。",
            "Tempest" when t>=2=>$"生成{x}个闪电充能球。",
            "Rainbow" when t==3=>"依次生成闪电、冰霜和黑暗充能球各1个，重复两轮。"+(plus?"":"\n消耗。"),
            "WhiteNoise" or "BlotOutTheSky" or "WatcherForeignInfluence" or "InfernalBlade"=>raw+"\n"+generated,
            "Zap" when t>0=>$"生成{t+1}个闪电充能球。",
            "MythicForm" when t==3=>(plus?"":"虚无。\n")+"在你的回合开始时，将一张随机升级过的塔罗牌加入你的手牌。",
            "SteadyCadence" when t>1=>$"每种旋律抽{t}张牌。\n失去所有旋律。"+(plus?"":"\n消耗。"),
            "Sacrifice" when t==3=>"保留。\n如果奥斯提存活，则他死去，然后你获得等量于其最大生命值四倍的格挡。",
            "HammerTime" when t==3=>"每当你铸造时，所有盟友也都铸造该数值的两倍。",
            "Tyranny" when t==3=>(plus?"固有。\n":"")+"在你的回合开始时，抽2张牌，并从手牌中消耗2张牌。",
            "WatcherStudy" when t>1=>$"在你的回合结束时，在你的抽牌堆中加入{t}张洞见。",
            "WatcherOmniscience" when t==3=>raw.Replace("两次","三次"),
            _=>raw
        };
    }
}

[HarmonyPatch]
internal static class LessonRolled
{
    private static IEnumerable<MethodBase> TargetMethods()=>
        new[]{typeof(WhiteNoise),typeof(BlotOutTheSky),typeof(InfernalBlade)}.Select(t=>AccessTools.DeclaredMethod(t,"OnPlay"));
    private static bool Prefix(CardModel __instance,PlayerChoiceContext choiceContext,ref Task __result)=>
        LessonActions.Rolled(__instance,choiceContext,ref __result);
}

[HarmonyPatch]
internal static class LessonMultiply
{
    private static IEnumerable<MethodBase> TargetMethods()=>
        new[]{typeof(Dualcast),typeof(MultiCast),typeof(Tempest),typeof(DoubleEnergy)}.Select(t=>AccessTools.DeclaredMethod(t,"OnPlay"));
    private static bool Prefix(CardModel __instance,PlayerChoiceContext choiceContext,ref Task __result)=>
        LessonActions.Multiply(__instance,choiceContext,ref __result);
}

[HarmonyPatch]
internal static class LessonAdded
{
    private static IEnumerable<MethodBase> TargetMethods()=>
        new[]{typeof(Chill),typeof(Darkness),typeof(Rainbow),typeof(Zap),typeof(HammerTime),typeof(Tyranny),typeof(MythicForm)}.Select(t=>AccessTools.DeclaredMethod(t,"OnPlay"));
    private static void Postfix(CardModel __instance,PlayerChoiceContext choiceContext,ref Task __result)=>
        LessonActions.Added(__instance,choiceContext,ref __result);
}
