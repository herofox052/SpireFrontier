using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// These six-turn schedules are data shared by the host and late arrivals.
// Never resolve effects on a client, nor roll them during tooltip refresh.
internal sealed record FinaleTactic(string Name,Disruption[] Effects,string Buff="",int Amount=0,
    int Armor=0,bool Prepare=false)
{
    private IEnumerable<string> Describe()
    {
        if(Armor>0)yield return $"敌人获得{Armor}点格挡";
        if(Amount>0)yield return $"敌人获得{Amount}层{Buff}";
        foreach(var effect in Effects)
        {
            if(effect.Card.Length>0)yield return $"每人{(effect.Shuffle?"抽":"弃")}牌堆加入{effect.Count}张「{effect.CardName}」";
            else yield return $"每人获得{effect.Layers}层{effect.DebuffName}";
        }
    }
    internal string Text=>$"{Name}　{(Prepare?"":"攻击后，")}"+string.Join("，",Describe())+"。";
    internal IEnumerable<AbstractIntent> Icons()
    {
        if(Armor>0)yield return new DefendIntent();
        if(Amount>0)yield return new BuffIntent();
        foreach(var effect in Effects)
            foreach(var icon in effect.Intents(Name))yield return icon;
    }
    internal async Task Apply(FinaleBoss boss,EngineSession session)
    {
        var self=boss.Creature;
        var ctx=new ThrowingPlayerChoiceContext();
        if(Armor>0)await CreatureCmd.GainBlock(self,Armor,ValueProp.Unpowered,null);
        async Task Gain<T>() where T:PowerModel =>
            await PowerCmd.Apply<T>(ctx,self,Amount,self,null);
        if(Amount>0 && self.IsAlive)
        {
            await (Buff switch
            {
                "力量"=>Gain<StrengthPower>(), "人工制品"=>Gain<ArtifactPower>(),
                "凝岩"=>Gain<SfBedrock>(), "风鸣"=>Gain<SfChimePower>(),
                "浓缩毒液"=>Gain<SfConcentrate>(), "暗能量涌动"=>Gain<SfDarkSurge>(),
                "燃烧增幅"=>Gain<SfHeat>(), "冰霜充能球"=>Gain<SfIceSphere>(),
                "闪电充能球"=>Gain<SfVoltSphere>(), "荆棘"=>Gain<ThornsPower>(),
                "多层护甲"=>Gain<PlatingPower>(), _=>throw new InvalidOperationException(Buff)
            });
        }
        if(Effects.Length==0 || !self.IsAlive)return;
        var heroes=boss.CombatState.Players.Where(p=>p.Creature.IsAlive && !session.IsCompanion(p))
            .Select(p=>p.Creature).ToArray();
        foreach(var effect in Effects)
            if(self.IsAlive)await effect.Apply(self,heroes);
    }
}

internal static class FinaleTactics
{
    private static Disruption D(string type,int layers=2)=>new(Debuff:type,Layers:layers);
    private static Disruption C(string type,int copies=2,bool draw=false)=>new(Card:type,Shuffle:draw,Count:copies);
    private static FinaleTactic Hex(string name,params Disruption[] curses)=>new(name,curses);
    private static FinaleTactic Grow(string name,string buff,int n,params Disruption[] effects)=>new(name,effects,buff,n);
    private static FinaleTactic Guard(string name,int n,params Disruption[] effects)=>new(name,effects,Armor:n);
    private static FinaleTactic Rest(string name,string buff,int n,int armor,params Disruption[] effects)=>new(name,effects,buff,n,armor,true);

    // Extra wind-ups replace one ordinary attack. Special cancellations have priority.
    private static readonly FinaleTactic[][] Rows=[
        [Hex("缠足根须",D("frail"),D("sway",4)), Grow("角上毒素","浓缩毒液",3),
         Guard("树脂护甲",44,C("pod")), Hex("林间迷路",C("lost",2,true),D("weak")),
         Grow("树皮硬化","人工制品",3,D("frail")), Hex("风暴来袭",D("sway",4),C("pod"))],
        [Grow("吞灯","暗能量涌动",3), Hex("回流",D("wet",3),D("blind",4)),
         Hex("灌舱",C("drowning",2,true),D("frail")), Rest("封港","凝岩",3,70,D("weak")),
         Grow("吞潮","力量",5,D("wet",3)), Hex("深海水压",D("blind",4),C("eclipse",3))],
        [Grow("腐肉护体","暗能量涌动",3), Hex("瘟疫游行",C("pod",3),D("weak")),
         Grow("拾骨","力量",4,D("frail")), Hex("尸毒",D("blind",4),D("wet",2)),
         Rest("回收尸骸","浓缩毒液",4,65,C("spill",2,true)), Hex("送葬钟声",D("weak"),D("vulnerable"))],
        [Guard("舰壳屏障",48,D("blind",4)), Hex("星屑坠落",C("drift",3),D("dust",3)),
         Rest("重启屏障","人工制品",3,80,D("weak")), Grow("星核加压","力量",4),
         Hex("眩光",D("blind",4),D("burnout",3)), Hex("断开通讯",C("farewell",2,true),D("dust",3))],
        [Grow("腹部毒腺","浓缩毒液",3), Hex("蚀甲虫液",D("frail"),D("wet",3)),
         Guard("蜕壳",58,D("blind",4)), Grow("羽化","力量",5,D("weak")),
         Rest("重生硬壳","凝岩",3,75,D("burden",2)), Hex("群蛀",C("gnaw",3,true),D("frail"))],
        [Hex("镜砂",C("splinter",3),D("blind",3)), Grow("淬火","燃烧增幅",3),
         Hex("日盲",D("blind",5),D("wet",3)), Rest("逆转沙漏","凝岩",3,70,D("burden")),
         Grow("聚焦","力量",5,D("scorch",4)), Hex("沙尘暴",C("grit",3),D("frail"))],
        [Guard("冰封管道",54,D("shock",3)), Hex("短路",C("overload",2,true),D("frost",4)),
         Grow("过载供电","力量",4), Rest("检修外壳","人工制品",3,80,D("weak")),
         Grow("冷却循环","冰霜充能球",5,D("shock",3)), Hex("冷却剂泄漏",D("frost",4),D("frail"))],
        [Hex("借来的阴影",C("eclipse",2),D("blind",3)), Grow("胶质护身","多层护甲",10),
         Grow("逢凶化吉","人工制品",3,D("scorch",3)), Hex("厄运转赠",D("frail"),D("weak")),
         Rest("乞求赐福","力量",5,72,C("lost",2,true)), Hex("抽走好运",D("vulnerable"),D("blind",4))],
        [Hex("钩索缠身",D("weak"),D("frail")), Grow("蘸毒","浓缩毒液",3),
         Grow("猎手磨箭","力量",4), Hex("林间陷阱",D("sway",3),D("blind",3)),
         Guard("兽径迷踪",50,C("lost",2,true)), Hex("绊索",D("frail"),C("pod",3))],
        [Grow("亡魂护航","暗能量涌动",3), Hex("幽灵水手",C("drowning",3),D("blind",3)),
         Guard("海雾",62,D("weak")), Hex("咸潮",D("wet",3),D("frail")),
         Hex("海底回声",C("eclipse",2,true),D("blind",3)), Grow("吞灯","力量",5,D("wet",3))],
        [Hex("丧钟",D("frail"),D("blind",4)), Grow("集结亡魂","暗能量涌动",3),
         Hex("棺中余毒",C("spill",2),D("weak")), Grow("毒烟","浓缩毒液",3),
         Grow("怨魂附体","力量",5), Guard("合棺",64,C("pod",3))],
        [Hex("求救频道中断",C("farewell",2,true),D("blind",3)), Grow("重力牵引","凝岩",3),
         Grow("装甲闭合","人工制品",3,D("dust",3)), Guard("光尘屏障",65,D("burnout",3)),
         Hex("导航失明",D("blind",5),D("frail")), Grow("增压推进","力量",5,C("drift",3))],
        [Grow("琥珀护衣","人工制品",3), Hex("虫群包围",D("blind",3),C("gnaw",2)),
         Hex("王丝束缚",D("weak"),D("frail")), Grow("地脉硬化","凝岩",3),
         Guard("旧壳蛀蚀",54,C("gnaw",3)), Grow("破茧","力量",5,D("wet",3))],
        [Grow("刀背生火","燃烧增幅",3), Hex("残阳",C("glare",3),D("blind",4)),
         Grow("淬刃","力量",4), Guard("回刀格挡",70,D("scorch",4)),
         Hex("裂甲",D("frail"),D("vulnerable")), Hex("日蚀",D("blind",5),C("searing",2,true))],
        [Grow("机体镀层","人工制品",3), Hex("放电故障",D("shock",3),D("frail")),
         Hex("驳回验收",C("writ",2,true),D("weak")), Grow("应急电容","闪电充能球",3),
         Hex("低温泄压",D("frost",4),D("blind",4)), Grow("强化底座","力量",5)],
        [Hex("割断藤索",D("frail",2),C("lost")), Guard("涨潮",50,D("wet",3)),
         Grow("吞食腐肉","力量",4,D("weak")), Hex("星屑遮眼",D("dust",3),D("blind",4)),
         Grow("借用甲壳","凝岩",3,C("gnaw",3)), Grow("倒影护符","人工制品",3,D("frail"))],
        [Guard("砌筑高墙",60,D("burden")), Hex("划去初稿",C("rejected",2,true),D("wet",3)),
         Grow("墨水浸透","力量",5), Hex("封笔",D("weak",3),D("blind",4)),
         Guard("装甲图纸",88,D("frail",3)), Grow("加固笔锋","力量",6,C("rejected",3))],
        [Hex("墨迹遮眼",D("blind",5),D("wet",3)), Grow("催促施工","力量",6),
         Hex("涂销",C("rejected",3,true),D("frail",3)), Guard("封死出口",100,D("weak",3)),
         Grow("落款","力量",7,D("shock",4)), Hex("判决生效",C("rejected",4),D("vulnerable"),D("blind",4))],
        [Rest("封存旧律","人工制品",4,100,D("weak",3)), Grow("修改界限","力量",5),
         Hex("删去余地",D("wet",3),D("blind",5)), Hex("退回重写",C("rejected",3,true),D("weak")),
         Guard("加固高墙",96,D("shock",4)), Grow("删去护甲","力量",5,D("frail",3),D("vulnerable"))]
    ];

    // A replica receives the chosen ID, not local copies of the host's
    // phase, selected ship or broken shells. Preserve the original 6-slot IDs.
    private static readonly FinaleTactic[] Alternatives=[
        Grow("成虫硬壳","凝岩",3),
        Grow("潮水护航","多层护甲",8),
        Grow("百喉胸甲","多层护甲",8)
    ];
    internal static int Select(int form,int turn,string element="",int choice=0)
    {
        int slot=(turn-1)%6;
        int variant=(form,slot) switch
        {
            (4,0) when turn>3=>0, // adult form no longer attacks with poison
            (9,0) when turn>=5 || choice!=1=>1, // dark damage requires a wreck
            (12,3) when element=="water"=>2,
            _=>-1
        };
        return variant<0?form*6+slot:Rows.Length*6+variant;
    }
    internal static FinaleTactic? Lookup(int key)
    {
        if(key<0)return null;
        int extra=key-Rows.Length*6;
        return extra<0?Rows[key/6][key%6]:Alternatives.ElementAtOrDefault(extra);
    }
}
