using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Monsters;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.ValueProps;

using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;

namespace SpireFrontier;


public abstract class FoundryPower(string icon,string title,string text):EssencePower("",title,text)
{
    public override string CustomPackedIconPath=>ForestMonster.ArtRoot+"art/foundry/"+icon+".tres";
}
public sealed class SfRime() : FoundryPower("rime","凝霜","每打出一张牌失去1层。自身回合结束每层受到2点冰伤，层数保留。最多5层，溢出使攻击者生成冰霜充能球。")
{
    public override PowerType Type=>PowerType.Debuff;
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if(play.Player.Creature==Owner)await PowerCmd.Decrement(this);
    }
    public override async Task AfterSideTurnEnd(PlayerChoiceContext ctx,CombatSide side,IEnumerable<Creature> participants)
    {
        if(participants.Contains(Owner) && Owner.IsAlive)
            await FoundryElements.Tick(ctx,Owner,Amount*2,ForestElement.Ice);
    }
}
public sealed class SfShock() : FoundryPower("shock","感电","每回合首次被非雷攻击打穿格挡时，每层追加2点雷伤。触发后保留，自身回合结束减少1层。最多4层，溢出使攻击者生成闪电充能球。")
{
    public override PowerType Type=>PowerType.Debuff;
    private int _last=-1;
    internal async Task Trigger(PlayerChoiceContext ctx)
    {
        int turn=Owner.CombatState!.RoundNumber;
        if(_last==turn)return;
        _last=turn;
        await FoundryElements.Tick(ctx,Owner,Amount*2,ForestElement.Volt);
    }
    public override async Task AfterSideTurnEnd(PlayerChoiceContext ctx,CombatSide side,IEnumerable<Creature> participants)
    {
        if(participants.Contains(Owner))await PowerCmd.Decrement(this);
    }
}
public sealed class SfIceSphere() : FoundryPower("ice_orb","冰霜充能球","持有者回合结束时，每颗获得2点格挡。")
{
    public override async Task AfterSideTurnEnd(PlayerChoiceContext ctx,CombatSide side,IEnumerable<Creature> participants)
    {
        if(participants.Contains(Owner)&&Owner.IsAlive)await CreatureCmd.GainBlock(Owner,Amount*2,ValueProp.Unpowered,null);
    }
}
public sealed class SfVoltSphere() : FoundryPower("volt_orb","闪电充能球","持有者回合结束时，每颗对一个敌人造成3点雷属性伤害。不会叠加感电。")
{
    public override async Task AfterSideTurnEnd(PlayerChoiceContext ctx,CombatSide side,IEnumerable<Creature> participants)
    {
        if(!participants.Contains(Owner)||!Owner.IsAlive)return;
        for(int i=0;i<Amount && Owner.IsAlive;i++)
        {
            var targets=Owner.CombatState!.Creatures.Where(c=>c.Side!=side && c.IsHittable).ToArray();
            if(targets.Length==0)break;
            await FoundryElements.Tick(ctx,targets[(Owner.CombatState.RoundNumber+i)%targets.Length],3,ForestElement.Volt);
        }
    }
}
internal static class FoundryElements
{
    internal static ForestElement Parse(string tag)
    {
        ForestElement value=0;
        foreach(string v in tag.Split('+'))value|=v switch {
            "light"=>ForestElement.Light,"dust"=>ForestElement.Stardust,
            "wind"=>ForestElement.Wind,"dark"=>ForestElement.Dark,"earth"=>ForestElement.Earth,
            "ice"=>ForestElement.Ice,"volt"=>ForestElement.Volt,"water"=>ForestElement.Water,
            "fire"=>ForestElement.Fire,"poison"=>ForestElement.Poison,"doom"=>ForestElement.Doom,_=>0 };
        return value;
    }
    internal static readonly AsyncLocal<(Creature? Target,ForestElement Type)> Pulse=new();
    internal static async Task Tick(PlayerChoiceContext ctx,Creature target,int n,ForestElement type)
    {
        var old=Pulse.Value;
        Pulse.Value=(target,type);
        try{await CreatureCmd.Damage(ctx,target,n,ValueProp.Unpowered,null,null,null);}
        finally{Pulse.Value=old;}
    }
    internal static async Task Stack(PlayerChoiceContext ctx,Creature target,Creature? source,bool volt,int n)
    {
        int spare=volt?4-target.GetPowerAmount<SfShock>():5-target.GetPowerAmount<SfRime>();
        int add=Math.Clamp(spare,0,n);
        if(add>0)
        {
            if(volt)await PowerCmd.Apply<SfShock>(ctx,target,add,source,null);
            else await PowerCmd.Apply<SfRime>(ctx,target,add,source,null);
        }
        if(n>add && source is {IsAlive:true})
        {
            if(volt)await PowerCmd.Apply<SfVoltSphere>(ctx,source,n-add,source,null);
            else await PowerCmd.Apply<SfIceSphere>(ctx,source,n-add,source,null);
        }
    }
}
public sealed class SfFrozen():ExpeditionStatus("foundry/frozen","冻锁",Text)
{
    internal const string Text="回合结束时留在手中，获得2层凝霜。";
    public override bool HasTurnEndInHandEffect=>true;
    protected override Task OnTurnEndInHand(PlayerChoiceContext ctx)=>FoundryElements.Stack(ctx,Owner.Creature,null,false,2);
}
public sealed class SfOverload():ExpeditionStatus("foundry/overload","过载",Text)
{
    internal const string Text="抽到时获得1层感电。";
    public override Task AfterCardDrawn(PlayerChoiceContext ctx,CardModel card,bool hand)=>
        card==this?FoundryElements.Stack(ctx,Owner.Creature,null,true,1):Task.CompletedTask;
}
public sealed class SfWrit():ExpeditionStatus("foundry/writ","传票",Text)
{
    internal const string Text="回合结束时留在手中，向弃牌堆加入一张晕眩。";
    public override bool HasTurnEndInHandEffect=>true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx)=>
        // The player-owned Writ creates this Dazed, not another enemy intent.
        await CardPileCmd.AddToCombatAndPreview<Dazed>([Owner.Creature],PileType.Discard,1,Owner);
}
public sealed class SfSpill():ExpeditionStatus("foundry/spill","泼洒",Text)
{
    internal const string Text="回合结束时留在手中，获得2层中毒。";
    public override bool HasTurnEndInHandEffect=>true;
    protected override async Task OnTurnEndInHand(PlayerChoiceContext ctx)=>
        await PowerCmd.Apply<PoisonPower>(ctx,Owner.Creature,2,null,this);
}
