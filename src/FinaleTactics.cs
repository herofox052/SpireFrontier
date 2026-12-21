using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;

namespace SpireFrontier;

// The host publishes the row index along with the move. Neither a late spectator
// nor a client hovering an alternative may roll or apply a second effect.
internal sealed record FinaleTactic(int Slot,string Name,Disruption? Effect=null,int Strength=0,
                                    int Artifact=0,bool Prepare=false)
{
    internal string Text
    {
        get
        {
            string effect=Effect switch
            {
                {Card.Length:>0} e=>$"将1张「{e.CardName}」"+(e.Shuffle?"洗入每位玩家的抽牌堆。":"放入每位玩家的弃牌堆。"),
                {} e=>$"对每位玩家施加{e.Layers}层{e.DebuffName}。",
                _ when Strength>0=>$"敌人获得{Strength}点力量。",
                _=>$"敌人获得{Artifact}层人工制品。"
            };
            return $"{Name}　"+(Prepare?"":"攻击后，")+effect;
        }
    }
    internal IEnumerable<AbstractIntent> Icons() =>
        Effect?.Intents(Name) ?? [new BuffIntent()];

    internal async Task Apply(FinaleBoss boss,EngineSession session)
    {
        var self=boss.Creature;
        var ctx=new ThrowingPlayerChoiceContext();
        if(Effect!=null)
        {
            var heroes=boss.CombatState.Players.Where(p=>p.Creature.IsAlive && !session.IsCompanion(p))
                .Select(p=>p.Creature).ToArray();
            await Effect.Apply(self,heroes);
        }
        else if(Strength>0)await PowerCmd.Apply<StrengthPower>(ctx,self,Strength,self,null);
        else if(Artifact>0)await PowerCmd.Apply<ArtifactPower>(ctx,self,Artifact,self,null);
    }
}

internal static class FinaleTactics
{
    private static FinaleTactic Steady(int slot,string name,int amount=1,bool prepare=false) =>
        new(slot,name,Artifact:amount,Prepare:prepare);
    private static FinaleTactic Grow(int slot,string name,int amount=1) =>
        new(slot,name,Strength:amount);
    private static FinaleTactic Weaken(int slot,string name,string id,int count=1) =>
        new(slot,name,new(Debuff:id,Layers:count));
    private static FinaleTactic Jam(int slot,string name,string card,bool draw=false) =>
        new(slot,name,new(Card:card,Shuffle:draw));

    // One six-round cycle per opponent. Scripted cancellations, rescues and
    // non-attacking phases always take precedence over these follow-ups.
    private static readonly FinaleTactic[][] Rows=[
        [Weaken(1,"缠足根须","frail"), Jam(4,"林径消隐","lost",true), Steady(5,"树脂封角")],
        [Weaken(2,"回流","wet",2), Jam(3,"灌舱","drowning",true), Grow(5,"吞潮",2)],
        [Jam(2,"瘟疫游行","pod"), Grow(3,"拾骨",2), Weaken(6,"送葬钟声","weak")],
        [Jam(2,"星屑坠落","drift"), Steady(3,"重启屏障",2,true), Weaken(5,"眩光","blind",2)],
        [Weaken(2,"蚀甲虫液","frail"), Grow(4,"蜕壳"), Jam(6,"群蛀","gnaw",true)],
        [Jam(1,"镜砂","splinter"), Weaken(3,"日盲","blind",2), Grow(5,"聚焦",2)],
        [Jam(2,"短路","overload",true), Steady(4,"检修外壳",2,true), Weaken(6,"冷却剂泄漏","frost",2)],
        [Jam(1,"借来的阴影","eclipse"), Steady(3,"逢凶化吉"), Weaken(5,"厄运转赠","weak")],
        [Weaken(1,"钩索缠身","weak"), Grow(3,"猎手磨箭"), Jam(5,"兽径迷踪","lost",true)],
        [Jam(2,"幽灵水手","drowning"), Weaken(4,"咸潮","wet",2), Grow(6,"吞灯",2)],
        [Weaken(1,"丧钟","frail"), Jam(3,"棺中余毒","spill"), Grow(5,"怨魂附体",2)],
        [Jam(1,"求救频道中断","farewell",true), Steady(3,"装甲闭合"), Weaken(5,"导航失明","blind",2)],
        [Steady(1,"琥珀护衣"), Weaken(3,"王丝束缚","weak"), Jam(5,"旧壳蛀蚀","gnaw")],
        [Jam(2,"残阳","glare"), Grow(3,"淬刃",2), Weaken(5,"裂甲","frail")],
        [Steady(1,"机体镀层"), Jam(3,"驳回验收","writ",true), Weaken(5,"低温泄压","frost",2)],
        [Jam(2,"烧尽的余烬","searing"), Weaken(4,"影子缠身","blind",2), Steady(6,"倒影护符")],
        // Architect, writing hand, and the separate revision clock.
        [Jam(2,"划去初稿","rejected",true), Weaken(4,"封笔","weak"), Grow(6,"加固笔锋",2)],
        [Weaken(1,"墨迹遮眼","blind",2), Jam(3,"涂销","rejected",true), Grow(5,"落款",2)],
        [Steady(1,"封存旧律",2,true), Jam(4,"退回重写","rejected",true), Weaken(6,"删去护甲","frail")]
    ];

    internal static int Select(int form,int turn)
    {
        int slot=(turn-1)%6+1;
        var moves=Rows[form];
        for(int i=0;i<moves.Length;i++)
            if(moves[i].Slot==slot)return form*3+i;
        return -1;
    }
    internal static FinaleTactic? Lookup(int key) =>
        key>=0 && key<Rows.Length*3 ? Rows[key/3][key%3] : null;
}
