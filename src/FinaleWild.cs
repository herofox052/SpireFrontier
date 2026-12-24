using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// One native target. Attacking it also damages the part selected at the time
// of each hit, including damage dealt to block. Changing aim is never retroactive.
public abstract class SfHidden : FinaleBoss
{
    public override int MinInitialHp => Index switch
    {
        // The doe can be interrupted and the city can be permanently exposed.
        // The foundry gets a second chassis and the last boss can revive.
        0 => 3330, 1 => 3297, 2 => 3586, 3 => 3915,
        4 => 3381, 5 => 3784, 6 => 2920, _ => 3969
    };

    // The prototype is cloned by the game. Never allocate mutable state on it.
    private int[]? _wear;
    private int Wear(int part) => _wear?[part] ?? 0;
    private int Left(int part,int hp) => Math.Max(0,hp-Wear(part));
    private bool Broken(int part,int hp) => Wear(part)>=hp;
    protected override bool CanRestore(int part)=>Index!=3 || !Has(_sealed,part);
    protected override void RestorePart(int part)
    {
        if(_wear==null)return;
        if(Index==2 && part>=3) _wear[0]=Math.Max(0,_wear[0]-Bones);
        else _wear[part]=0;
        if(Index==6)_missing&=~(1<<part);
        if(Index==4 && Turn>=3)_consumed|=1<<part;
    }
    private int _openTurn;
    private int Step(int length) => (Turn-1)%length;
    private int Cycle(int length) => (Turn-1)/length;
    private static bool Has(int mask,int part) => (mask & (1<<part))!=0;
    private static string Part(string name,int left) => left>0 ? $"攻击{name}" : name+"已被击破";
    private static int PartCount(int mask) => System.Numerics.BitOperations.PopCount((uint)mask);

    public override bool Exposed => (_openTurn!=0 && Turn==_openTurn) ||
        (Index==3 && _sealed==7) || (Index==6 && _successor && _missing==15);

    public override async Task AfterAddedToRoom()
    {
        await base.AfterAddedToRoom();
        if (EngineSession.Current is {IsReplica:false} && Index is 3 or 6)
            await Constructs.Grant(Creature);
    }

    // All of these values describe committed game state. The client only
    // animates transitions and local hover, never recalculates a choice.
    public override int[] Scenery() => Index switch
    {
        0=>[Left(0,Branch),Left(1,Sac),Exposed?1:0,Step(3)],
        1=>[_saved],
        2=>[Left(0,Bones*3),Left(1,Boat),Left(2,Furnace),_aboard,_plagued,Fuel,Step(4)],
        3=>[Left(0,AreaHp(0)),Left(1,AreaHp(1)),Left(2,AreaHp(2)),_sealed,Step(3),
            Left(0,AreaHp(0)+Calibration),Left(1,AreaHp(1)+Calibration),Left(2,AreaHp(2)+Calibration)],
        4=>[Left(0,Cocoon),Left(1,Cocoon),Left(2,Cocoon),_consumed,NextOrgan(),Exposed?1:0],
        5=>[Left(0,Mirror),Left(1,Mirror),Left(2,Glass),Solid,Exposed?1:0,Flipped?1:0],
        6=>[Left(0,LineHp),Left(1,LineHp),Left(2,LineHp),Left(3,LineHp),_missing,_successor?1:0],
        _=>[_pairs,_returned,Spread?1:0,Final?Beat+1:0,_revived?1:0,_eyes]
    };

    public override FinalePlan BasePlan() => CurrentPlan();
    private FinalePlan CurrentPlan() => Index switch
    {
        0 => Doe(), 1 => Eye(), 2 => Corpse(), 3 => City(),
        4 => Hive(), 5 => Noon(), 6 => Foundry(), _ => Fortune()
    };

    protected override Task Resolve() => Index switch
    {
        0 => Bow(), 1 => Pull(), 2 => Ferry(), 3 => Restore(),
        4 => Hatch(), 5 => Invert(), 6 => Assemble(), _ => ReturnGifts()
    };

    private Task AttackPlan(FinalePlan plan) => plan.Damage>0
        ? Strike(plan.Damage,plan.Hits,plan.Element) : Task.CompletedTask;

    private Task Power<T>(Creature target,int n) where T:PowerModel =>
        PowerCmd.Apply<T>(new ThrowingPlayerChoiceContext(),target,n,Creature,null);

    private Task Interfere<T>() where T:CardModel =>
        CardPileCmd.AddToCombatAndPreview<T>([Hero.Creature],PileType.Discard,1,null);

    public override decimal ModifyDamageMultiplicative(Creature? target,decimal amount,ValueProp props,
        Creature? dealer,CardModel? cardSource,CardPlay? cardPlay)
    {
        if (dealer?.Player!=null && target==Creature && props.HasFlag(ValueProp.Move))
        {
            if (Exposed) return Index==0 ? 1.50m : 1.25m;
            if (Index==7 && cardSource!=null && _sighted==cardSource && (Final || _pairs==0 && Choice==0)) return 1.5m;
        }
        return 1m;
    }

    public override Task AfterDamageGiven(PlayerChoiceContext ctx,Creature? dealer,DamageResult result,
        ValueProp props,Creature target,CardModel? source)
    {
        if (EngineSession.Current is not {IsReplica:false}) return Task.CompletedTask;
        if (Index==7 && dealer==Creature && target.Player!=null && result.UnblockedDamage>0 &&
            !Final && _pairs==3 && props.HasFlag(ValueProp.Move)) _pierced++;
        if (target==Creature && result.WasTargetKilled) _excess=result.OverkillDamage;
        if (target!=Creature || dealer?.Player==null || !props.HasFlag(ValueProp.Move))
            return Task.CompletedTask;
        int hit=(int)(result.BlockedDamage+result.UnblockedDamage);
        if (hit<=0) return Task.CompletedTask;
        if (Index==7)
        {
            _salvage=Math.Min(28,_salvage+(int)result.BlockedDamage);
            _gel=Math.Min(8,_gel+1);
            if (Creature.IsAlive)
            {
                if (!_offered && Spread)
                {
                    _offered=true;
                    Announce("敌人的生命已降至一半。请选择要归还的赐福。");
                }
                Refresh();
            }
            return Task.CompletedTask;
        }
        int part=Choice;
        // The original hit has already damaged the boss. Only an active
        // target can accumulate additional wear, including on a new turn
        // where the default index may refer to a retired part.
        bool active=Index switch
        {
            0 => !Exposed && (part==0 && Tree || part==1 && Venom),
            2 => part switch { 0=>Step(4)==0 && Skeletons>0, 1=>Step(4)!=3 && Beacon, 2=>Firing, _=>false },
            3 => part is >=0 and <3 && !Has(_sealed,part),
            4 => Turn<=3 && part is >=0 and <3 && !Eaten(part) && !Broken(part,Cocoon),
            5 => !Flipped && (part is 0 or 1 && !Broken(part,Mirror) || part==2 && !Exposed && !Broken(2,Glass)),
            6 => !_successor && part is >=0 and <4 && Line(part),
            _ => false
        };
        if (!active) return Task.CompletedTask;
        _wear??=new int[4];
        int oldBones=Skeletons;
        _wear[part]+=hit;
        if(Index==2 && part==0)
        {
            _wear[0]=Math.Min(3*Bones,Wear(0));
            for(int i=Skeletons;i<oldBones;i++)FracturePart(3+i,"第"+(i+1)+"具骷髅",3);
        }
        else
        {
            string? broken=Index switch
            {
                0 when Broken(part,part==0?Branch:Sac)=>part==0?"左角":"右角",
                2 when Broken(part,part==1?Boat:Furnace)=>part==1?"渡船":"暗炉",
                3 when Broken(part,AreaHp(part))=>Districts[part],
                4 when Broken(part,Cocoon)=>part switch {0=>"千足",1=>"喉囊",_=>"地脉甲"},
                5 when Broken(part,part==2?Glass:Mirror)=>part switch {0=>"关城",1=>"绿洲",_=>"沙漏"},
                6 when Broken(part,LineHp)=>part switch {0=>"冷却管",1=>"供电塔",2=>"机炮",_=>"培养罐"},
                _=>null
            };
            if(Index==5 && part==2 && broken!=null)_hammer=Turn;
            if(broken!=null)FracturePart(part,broken,Index is 4 or 6 ? 4:Index==2 && part==2?3:2);
        }
        if (Index==3 && part<3 && Broken(part,AreaHp(part)+Calibration))
            _sealed|=1<<part;
        if (Index==6 && Broken(part,LineHp))
            _missing|=1<<part;
        if (Creature.IsAlive) Refresh();
        return Task.CompletedTask;
    }

    // 密林 · 万枝鹿母。Both antlers have to be down at the same time.
    private const int Branch=243, Sac=216;
    private bool Tree => !Broken(0,Branch);
    private bool Venom => !Broken(1,Sac);

    private FinalePlan Doe()
    {
        if (Exposed)
            return new("鹿首低垂","鹿母本轮不攻击，受到的攻击伤害提高50%。鹿母获得26点格挡。",["攻击鹿母的头部"]);
        string[] options=[Part("左角",Left(0,Branch)),Part("右角",Left(1,Sac))];
        if (!Tree && !Venom)
            return new("双角尽折","鹿母本轮无法行动。下一轮攻击鹿母造成的伤害提高50%。",["攻击鹿母"]);
        string detail="折断两只鹿角可阻止本次行动。";
        return Step(3) switch
        {
            0 => new("风矢穿林",detail+(Tree?"树人多射2箭。":"")+(Venom?"箭上有毒。":""),
                options,6,Tree ? 6 : 4,Venom ? "poison+wind" : "wind"),
            1 => new("骨角冲撞",detail+(Venom?"你会得到一张孢囊。":""),
                options,Tree ? 48 : 38),
            _ => new("墨影生枝",detail+"鹿母获得6点力量和50点格挡。",options)
        };
    }

    private async Task Bow()
    {
        if (Exposed) { await Guard(26); return; }
        if (!Tree && !Venom) { _openTurn=Turn+1; return; }
        if (Step(3)==2)
        {
            await Guard(50);
            await Power<StrengthPower>(Creature,6);
            return;
        }
        if (Step(3)==1 && Venom) await Interfere<SfSporePod>();
        await AttackPlan(Doe());
    }

    // 暗港 · 吞灯的海眼。The last rescue determines the current attack;
    // the current choice can only affect the following one.
    private const int ShipCrash=134;
    private int _saved=-1;
    private FinalePlan Eye()
    {
        string title=_saved switch
        {
            0 => "沉船与骨珊瑚", 1 => "港口闸门与骨珊瑚", 2 => "港口闸门与沉船", _ => "泉眼倒灌"
        };
        string detail=Choice switch
        {
            1 => $"沉船撞击海眼，造成{ShipCrash}点伤害。下轮海眼使用水土攻击。",
            2 => "骨珊瑚为你回复6点生命。下轮海眼使用水暗攻击。",
            _ => "港口闸门给你10点格挡。下轮海眼使用土暗攻击。"
        };
        string[] options=["保住港口闸门","让沉船撞向海眼","保护骨珊瑚"];
        return _saved switch
        {
            0 => new(title,detail,options,10,4,"earth+dark"),
            1 => new(title,detail,options,44,1,"water+earth"),
            2 => new(title,detail,options,18,2,"water+dark"),
            _ => new(title,detail,options,15,2,"water")
        };
    }

    private async Task Pull()
    {
        var attack=Eye();
        _saved=Choice;
        switch (_saved)
        {
            case 1: await Hurt(ShipCrash); break;
            case 2: await HealHero(6); break;
            default: await Shield(10); break;
        }
        if (Creature.IsAlive) await AttackPlan(attack);
    }

    // 腐败荒原 · 抬城的巨尸。The skiff and the dark furnace compete
    // for the remains. Breaking either interrupts that route for this cycle.
    private const int Bones=92, Boat=202, Furnace=251;
    private int _aboard,_plagued;
    private int Skeletons => 3-Math.Min(3,Wear(0)/Bones);
    private bool Beacon => !Broken(1,Boat);
    private bool Firing => !Broken(2,Furnace);
    private int Fuel => Firing ? _aboard+_plagued : 0;

    private FinalePlan Corpse()
    {
        string[] options=[Part("骷髅",Left(0,Bones*3)),Part("渡船",Left(1,Boat)),Part("暗炉",Left(2,Furnace))];
        return Step(4) switch
        {
            0 => new("诡城出殡","每消灭一具骷髅，巨尸就少攻击一次。渡船将载走骸骨。",
                options,7,2+Skeletons,"dark"),
            1 => new("修道院送疫",$"船上有{_aboard}具骸骨。击沉渡船可阻止信标召回骷髅。",
                options,14,2,"poison+dark"),
            2 => new("黑森林信标",Beacon && _aboard>0
                ? $"信标召回{_aboard}具骷髅，每具额外攻击一次。击沉渡船可阻止召回。"
                : "没有可召回的骷髅。巨尸获得20点格挡。",options,8,Beacon ? 2+_aboard : 2,"poison"),
            _ => new("灾厄重拳",Firing
                ? $"暗炉有{Fuel}份尸火，重拳额外造成{AttackValue(33+Fuel*4)-AttackValue(33)}点伤害。击碎暗炉可取消加成。"
                : "暗炉已熄灭。下轮巨尸受到的攻击伤害提高25%。",
                options,33+Fuel*4,1,"doom")
        };
    }

    private async Task Ferry()
    {
        var plan=Corpse();
        if (Step(4)==0) _aboard=3-Skeletons;
        if (Step(4)==1 && !Beacon) _aboard=0;
        if (Step(4)==2)
        {
            if (!Beacon) _aboard=0;
            _plagued=_aboard;
            if (_plagued>0) await Interfere<SfSporePod>();
            else await Guard(20);
        }
        await AttackPlan(plan);
        if (Step(4)==3)
        {
            if (!Firing) _openTurn=Turn+1;
            _aboard=_plagued=0;
        }
    }

    // 星界坟场 · 先子星。Overkill is also calibration damage. Spending
    // stars requires an explicit end-of-turn selection, never the default aim.
    private int _sealed;
    private const int Calibration=108;
    private static int AreaHp(int part) => part switch {0=>234, 1=>270, _=>207};
    private bool Online(int part) => !Has(_sealed,part) && !Broken(part,AreaHp(part));
    private int[] Ruins() => Hero.PlayerCombatState?.Stars>0 ?
        Enumerable.Range(0,3).Where(i=>!Has(_sealed,i) && !Online(i)).ToArray() : [];
    private static readonly string[] Districts=["城墙","炮台","蜂巢"];

    private string Area(int part,string name)
    {
        if (Has(_sealed,part)) return name+"无法再重建";
        if (Online(part)) return Part(name,Left(part,AreaHp(part)));
        return $"继续攻击{name}";
    }

    private FinalePlan City()
    {
        if (_sealed==7)
            return new("星核裸露","三处建筑都无法重建。星核受到的攻击伤害提高25%。",
                ["攻击星核"],35,1,"light+dust");
        var ruins=Ruins();
        string[] options=[Area(0,"城墙"),Area(1,"炮台"),Area(2,"蜂巢"),
            ..ruins.Select(i=>"用1颗蓝星校准"+Districts[i])];
        string detail=Choice>=3 && Choice-3<ruins.Length ?
            $"回合结束时消耗1颗蓝星校准{Districts[ruins[Choice-3]]}。" :
            "摧毁后继续攻击或用蓝星阻止重建。";
        return Step(3) switch
        {
            0 => new("舰队投影",detail+(Online(0)?"城墙提供42点格挡。":"城墙已毁。"),
                options,14,2,"dust"),
            1 => new("神眼齐射",detail+(Online(1)?"炮台额外攻击2次。":"炮台已毁。"),
                options,9,Online(1)?5:3,"light+dust"),
            _ => new("第七千次复原",detail+(Online(2)?"维修蜂提供36点格挡。":"蜂巢已毁，维修蜂不再提供格挡。"),
                options,34,1,"light")
        };
    }

    private async Task Restore()
    {
        var plan=City();
        var ruins=Ruins();
        if (Choice>=3 && Choice-3<ruins.Length)
        {
            int part=ruins[Choice-3];
            await PlayerCmd.LoseStars(1,Hero);
            _sealed|=1<<part;
            Announce(Districts[part]+"已校准，不会再重建。");
        }
        if (Step(3)==0 && Online(0)) await Guard(42);
        if (Step(3)==2)
        {
            if (Online(2)) await Guard(36);
        }
        await AttackPlan(plan);
    }

    // 巢穴 · 万巢一身。An intact organ is eaten once. Shattering all
    // the cocoons before the larva can feed exposes the adult on emergence.
    private int _consumed;
    private const int Cocoon=189, WallCrash=109;
    private bool Eaten(int part) => Has(_consumed,part);
    private string Organ(int part,string name) => Eaten(part) ? name+"已被吞下" : Part(name,Left(part,Cocoon));
    private int NextOrgan()
    {
        for (int i=0;i<3;i++)
            if (!Eaten(i) && !Broken(i,Cocoon)) return i;
        return -1;
    }

    private FinalePlan Hive()
    {
        if (Turn<=3)
        {
            string organ=NextOrgan() switch
            {
                0 => "千足，成虫每轮回复23点生命",
                1 => "喉囊，成虫额外攻击一次并附带水属性",
                2 => "地脉甲，成虫每轮获得26点格挡",
                _ => "空茧，成虫不会再获得能力"
            };
            return new("王卵吞茧",$"王卵将吞下{organ}。",
                [Organ(0,"千足"),Organ(1,"喉囊"),Organ(2,"地脉甲")],9+Turn,3,"poison");
        }
        string detail=Eaten(0) && Eaten(2) ? "敌人回复23点生命并获得26点格挡。" :
            Eaten(0) ? "敌人回复23点生命。" : Eaten(2) ? "敌人获得26点格挡。" : "";
        if (_consumed==0) detail=Exposed ? "本轮敌人受到的攻击伤害提高25%。" : "成虫没有吞下器官。";
        int strikes=Eaten(1)?4:3;
        string element=Eaten(1)?"water+earth":"earth";
        return Choice==1
            ? new("钻地捕食",detail+$"撞击使敌人失去{WallCrash}点生命。",["避开口器","引诱成虫撞向岩壁"],12,strikes,element)
            : new("成虫振翅",detail+"你获得6点格挡。",["避开口器","引诱成虫撞向岩壁"],10,strikes,element);
    }

    private async Task Hatch()
    {
        var plan=Hive();
        if (Turn<=3)
        {
            int organ=NextOrgan();
            if (organ>=0) _consumed|=1<<organ;
            if (Turn==3 && _consumed==0) _openTurn=Turn+1;
        }
        else
        {
            if (Eaten(0)) await Mend(23);
            if (Eaten(2)) await Guard(26);
            if (Choice==1) await Hurt(WallCrash);
            else await Shield(6);
        }
        if (Creature.IsAlive) await AttackPlan(plan);
    }

    // 灼热沙漠 · 行走的正午。The hourglass swaps the real and
    // reflected gun posts every second round; direct hits can force a switch.
    private bool _inverted;
    private const int Mirror=176, Glass=238;
    private bool Oasis => ((Cycle(2)&1)!=0)^_inverted;
    private int Solid => Oasis ? 1 : 0;
    private bool Flipped => _hammer==Turn;
    private int _hammer;
    private bool Cracked => Broken(Solid,Mirror);
    private FinalePlan Noon()
    {
        string[] options=[Part("关城",Left(0,Mirror)),Part("绿洲",Left(1,Mirror)),Exposed?"沙漏正在冷却":Part("沙漏",Left(2,Glass))];
        if (Flipped)
            return new("沙漏倒悬","沙漏破碎，实体与倒影互换。下轮敌人受到的攻击伤害提高25%。",options,24,1,"earth");
        string detail=Oasis ? "绿洲是实体。" : "关城是实体。";
        detail+=Step(2)==1 ? "本轮结束后互换。" : "下轮结束后互换。";
        detail+=Exposed ? "敌人受到的攻击伤害提高25%。" : "打破沙漏可让敌人改用土属性攻击，随后互换。";
        if (Oasis) return new("绿洲折光",detail,options,Cracked ? 25 : 39,1,"water+dark");
        return new("琉璃镜炮",detail,options,Step(2)==0 ? 9 : 11,Cracked ? 3 : 4,"fire+earth");
    }

    private async Task Invert()
    {
        var plan=Noon();
        if (Flipped)
        {
            // On a scheduled swap the two answers coincide; do not swap twice.
            if (Step(2)==0) _inverted=!_inverted;
            _openTurn=Turn+1;
        }
        else if (!Cracked)
        {
            if (Oasis) await Mend(28);
            else await Guard(32);
            if (Step(2)==1) await Interfere<SfGrit>();
        }
        await AttackPlan(plan);
    }

    // 构装体工厂 · 自造母机。Record destroyed lines even on the
    // lethal hit, before the native death prevention hook assembles the heir.
    private const int LineHp=364, OverloadDamage=128;
    private bool _successor;
    private int _missing;
    private bool Line(int part) => !Has(_missing,part);
    private int SuccessorHits => Line(2)?5:3;
    private int SuccessorDamage(bool overload) => 8+(Line(1)?2:0)+(overload?2:0);
    private int ChassisHp(int lines) => Creature.MaxHp*(50+5*lines)/100;
    private FinalePlan Foundry()
    {
        string[] parts=[Part("冷却管",Left(0,LineHp)),Part("供电塔",Left(1,LineHp)),
            Part("机炮",Left(2,LineHp)),Part("培养罐",Left(3,LineHp))];
        if (!_successor)
        {
            int lines=4-PartCount(_missing);
            string detail=$"新机体将继承{lines}条生产线，获得{ChassisHp(lines)}点生命。溢出伤害会从中扣除。";
            return Step(3) switch
            {
                0 => new("装配冷却塔",detail,parts,15,2,Line(0)?"ice":""),
                1 => new("高压点焊",detail,parts,10,Line(2)?4:3,Line(1)?"volt":""),
                _ => new("组织移植",detail,parts,31,1,"poison")
            };
        }
        string status=Line(0) && Line(3) ? "母机回复20点生命并获得30点格挡。" :
            Line(0) ? "母机获得30点格挡。" : Line(3) ? "母机回复20点生命。" : "";
        if (_missing==15) status="敌人受到的攻击伤害提高25%。";
        if (Choice==1) status+=$"过载使母机失去{OverloadDamage}点生命。";
        else status+="你获得8点格挡。";
        return new("母机更换机体",status,["绝缘防护","引发过载"],SuccessorDamage(Choice==1),SuccessorHits,
            Line(1)?(Line(0)?"ice+volt":"volt"):(Line(0)?"ice":""));
    }

    private async Task Assemble()
    {
        var plan=Foundry();
        if (Line(0) && (_successor || Step(3)==0)) await Guard(30);
        if (Line(3) && (_successor || Step(3)==2)) await Mend(20);
        if (_successor)
        {
            if (Choice==1) await Hurt(OverloadDamage);
            else await Shield(8);
        }
        if (Creature.IsAlive) await AttackPlan(plan);
    }

    // 先古遗迹 · 最幸运的人。A set bit means the FIRST blessing was
    // returned. Four independent bits give all sixteen final forms.
    private const int StatueDamage=92;
    private int _returned,_pairs,_finalTurn;
    private bool _revived,_offered,_foresaw;
    private int _pierced,_hearth,_eyes=1,_inkTurn,_salvage,_gel;
    private CardModel? _sighted;
    private bool _counter;
    private int _bottles;
    private bool Final => _finalTurn>0;
    private int Beat => (Turn-_finalTurn)%3;
    private bool FirstGone(int pair) => Has(_returned,pair);
    private bool Neow => FirstGone(3);
    private bool Spread => !Final && _pairs>0 && (_offered || Creature.CurrentHp*2<=Creature.MaxHp);
    private static string Gift(int pair,bool first) => (pair,first) switch
    {
        (0,true)=> "达弗", (0,false)=> "欧洛巴斯",
        (1,true)=> "诺奴佩普", (1,false)=> "佩尔",
        (2,true)=> "坦克斯", (2,false)=> "特兹塔卡拉",
        (3,true)=> "瓦库", _=> "涅奥"
    };
    private string Survives(int pair) => Gift(pair,!FirstGone(pair));
    private static string Sign(int pair,bool first) => (pair,first) switch
    {
        (1,true)=> "鱼尾", (1,false)=> "胶质",
        (2,true)=> "蛇尾", (2,false)=> "炉火",
        (3,true)=> "诅咒", _=> "三眼"
    };

    // A full player's turn at <= half HP, never a string of free turns.
    // At most three decisions remain after a normal first round. The
    // combination index is the authoritative shared choice on all clients.
    private string[] Bundle()
    {
        int from=_pairs;
        var options=new string[1<<(4-from)];
        for (int choice=0;choice<options.Length;choice++)
            options[choice]="归还"+string.Join("·",Enumerable.Range(from,4-from)
                .Select(i=>Sign(i,Has(choice,i-from))));
        return options;
    }

    private FinalePlan Fortune()
    {
        if (Final) return FortuneFinal();
        if (Spread)
            return new("归还剩余的赐福","请选择要归还的赐福。敌人本轮不会攻击，下轮将使用你留下的赐福。",Bundle());

        string[] options=["归还"+Gift(_pairs,true)+"的赐福","归还"+Gift(_pairs,false)+"的赐福"];
        return _pairs switch
        {
            0 => new("前程似锦",_counter ? "归还达弗的赐福可让被预知的攻击牌多造成50%伤害。"
                : "归还达弗的赐福可让被预知的牌额外提供14点格挡。",options,31),
            1 => new("取之不尽",$"归还佩尔的赐福，你获得{_salvage}点格挡。否则敌人获得格挡和荆棘。",options,16,2,"water"),
            2 => new("百战百胜","每次未挡住的攻击，会让敌人回复生命或提高下轮伤害。",options,7,5,"fire"),
            _ => new("长命百岁",$"归还涅奥的赐福可阻止复生。否则敌人会复生一次。",
                options,41+_hearth,1,"dark")
        };
    }

    private FinalePlan FortuneFinal(int? preview=null)
    {
        string[] options=["掩护自己","撞击石像"];
        bool statue=(preview??Choice)==1;
        string detail=statue ? $"敌人失去{StatueDamage}点生命。" : "你获得7点格挡。";
        int inc=statue ? 3 : 0;
        string fate=Neow ? (_revived?"敌人已经复生过了。":"敌人还能复生一次。") : "抽到状态或诅咒牌会强化敌人。";
        return Beat switch
        {
            0 => new(Survives(0)+" · "+Survives(1),detail+
                (FirstGone(0)?"敌人会预知卡牌。":"敌人取出工具。")+(FirstGone(1)?"敌人获得格挡。":"敌人喝药回血。"),
                options,16+inc,2,"water"),
            1 => new(Survives(2)+" · "+Survives(3),detail+
                (FirstGone(2)?"敌人吃下食物。":"蛇尾连续攻击。")+fate,options,FirstGone(2)?32+inc:7+inc,
                FirstGone(2)?1:5,Neow?"fire":"dark"),
            _ => new("振翅扑击",detail+fate,options,(FirstGone(2)?39:48)+inc,1,"wind")
        };
    }

    private void Decide(int pair,bool first)
    {
        if (first) _returned|=1<<pair;
        _pairs++;
    }

    private void Wake()
    {
        _finalTurn=Turn+1;
        _sighted=null;
        _gel=0;
        _eyes=Neow ? 1 : 0;
        Announce($"留下了{Survives(0)}、{Survives(1)}、{Survives(2)}、{Survives(3)}");
    }

    private async Task ReturnGifts()
    {
        var plan=Fortune();
        if (Final)
        {
            if (Choice==1) await Hurt(StatueDamage);
            else await Shield(7);
            if (!Creature.IsAlive) return;
            if (Beat==0)
            {
                if (!FirstGone(0))
                {
                    switch (((Turn-_finalTurn)/3)%3)
                    {
                        case 0: await Guard(36); break;
                        case 1: await Power<FrailPower>(Hero.Creature,2); break;
                        default: await Power<StrengthPower>(Creature,3); break;
                    }
                }
                if (FirstGone(1)) await Guard(5*_gel);
                else if (_bottles>0) { _bottles--; await Mend(34); }
                else await Mend(12);
                _gel=0;
            }
            if (Beat==1)
            {
                if (FirstGone(2))
                {
                    if (Creature.CurrentHp*3<=Creature.MaxHp) await Mend(32);
                    else await Power<StrengthPower>(Creature,2);
                }
                if (!Neow) await Interfere<SfEclipse>();
            }
            await AttackPlan(plan);
            return;
        }
        if (Spread)
        {
            int from=_pairs;
            for (int i=from;i<4;i++) Decide(i,Has(Choice,i-from));
            Wake();
            return;
        }
        int pair=_pairs;
        Decide(pair,Choice==0);
        switch (pair)
        {
            case 0:
                if (!FirstGone(0)) _sighted=null;
                break;
            case 1:
                if (FirstGone(1))
                {
                    await Guard(12+_salvage);
                    await Power<ThornsPower>(Creature,2);
                }
                else await Shield(_salvage);
                break;
            case 2:
                _pierced=0;
                break;
            case 3:
                await Interfere<SfEclipse>();
                break;
        }
        await AttackPlan(plan);
        if (pair==2)
        {
            // Removing either linked part severs the full combo. The surviving
            // stove cooks a weaker meal; a surviving tail still sets up a dive.
            if (FirstGone(2)) await Mend(4*_pierced);
            else _hearth=Math.Min(10,2*_pierced);
        }
        if (_pairs==4) Wake();
    }

    public override async Task AfterCardDrawn(PlayerChoiceContext ctx,CardModel card,bool fromHandDraw)
    {
        if (EngineSession.Current is not {IsReplica:false} || Index!=7 || !Creature.IsAlive ||
            card.Owner!=Hero) return;
        if (card.Type is CardType.Curse or CardType.Status && _inkTurn!=Turn)
        {
            _inkTurn=Turn;
            if (Final && !Neow) await Power<StrengthPower>(Creature,2);
            if (!Final) _eyes=Math.Min(3,_eyes+1);
        }
        if (_sighted==null && fromHandDraw && !_foresaw && (_pairs==0 || Final && Beat==0 && FirstGone(0))) _sighted=card;
        if (card!=_sighted || _foresaw) return;
        _foresaw=true;
        if (!Final && _pairs==0)
        {
            _counter=card.Type==CardType.Attack;
            if (_counter) await Guard(30);
            else await Power<FrailPower>(Hero.Creature,1);
            Refresh();
        }
    }

    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if (EngineSession.Current is not {IsReplica:false} || Index!=7 || !Creature.IsAlive ||
            _sighted!=play.Card) return;
        _sighted=null;
        if (!Final && (_pairs!=0 || Choice!=0)) return;
        if (play.Card.Type!=CardType.Attack) await Shield(14);
        if (Final) await Guard(14);
    }

    public override Task AfterPotionUsed(PotionModel potion,Creature? target)
    {
        if (Index==7 && EngineSession.Current is {IsReplica:false}) _bottles++;
        return Task.CompletedTask;
    }

    public override Task BeforeHandDrawLate(Player player,PlayerChoiceContext ctx,ICombatState state)
    {
        if (EngineSession.Current is {IsReplica:false} && Index==7 && Creature.IsAlive && player==Hero)
        {
            _foresaw=false;
            _sighted=(_pairs==0 || Final && Beat==0 && FirstGone(0)) ?
                Hero.PlayerCombatState?.DrawPile.Cards.FirstOrDefault() : null;
        }
        return Task.CompletedTask;
    }


    public override string Explain(int option)
    {
        if (option<0) return "";
        return Index switch
        {
            0=>DoeChoice(option),
            1=>option switch
            {
                0=>$"本轮攻击前，港口闸门给你10点格挡。下轮沉船与骨珊瑚会攻击每位玩家4次，每次造成{AttackValue(10,4)}点土与暗属性伤害。",
                1=>$"本轮攻击前，沉船会撞击海眼，造成{ShipCrash}点伤害。下轮港口闸门与骨珊瑚会对每位玩家造成{AttackValue(44)}点水与土属性伤害。",
                _=>$"本轮攻击前，骨珊瑚为你回复6点生命。下轮港口闸门与沉船会攻击每位玩家2次，每次造成{AttackValue(18,2)}点水与暗属性伤害。"
            },
            2=>CorpseChoice(option),
            3=>CityChoice(option),
            4=>HiveChoice(option),
            5=>NoonChoice(option),
            6=>FoundryChoice(option),
            _=>FortuneChoice(option)
        };
    }

    private string DoeChoice(int option)
    {
        if (Exposed) return "本轮攻击鹿母的头部可以多造成50%伤害。鹿母不攻击，行动时获得26点格挡。";
        if (!Tree && !Venom) return "两只鹿角都已折断，鹿母本轮无法行动。你仍可以攻击鹿母，下轮对她造成的攻击伤害提高50%。";
        if (option==0 && !Tree || option==1 && !Venom)
            return "这只鹿角已经折断。继续攻击只会伤到鹿母。改选另一只鹿角并将它也折断，就能阻止鹿母本轮的行动。";
        return option==0
            ? $"攻击鹿母时会同时伤害左角。再造成{Left(0,Branch)}点伤害即可折断。折断后风矢少射2箭，冲撞少造成{AttackValue(48)-AttackValue(38)}点伤害。两只角都折断可阻止本轮行动。"
            : $"攻击鹿母时会同时伤害右角。再造成{Left(1,Sac)}点伤害即可折断。折断后风矢不带毒，冲撞不再给你孢囊。两只角都折断可阻止本轮行动。";
    }

    private string CorpseChoice(int option)
    {
        if (option==0)
        {
            if (Step(4)!=0 || Skeletons==0) return "骷髅本轮不会再攻击，继续攻击只会伤到巨尸。可以改为攻击渡船或暗炉，削弱巨尸之后的招式。";
            return $"攻击巨尸时会同时伤害骷髅。再造成{Bones-Wear(0)%Bones}点伤害可消灭一具，减少一次攻击。渡船会带走骸骨，为之后的灾厄重拳提供能量。";
        }
        if (option==1)
        {
            if (!Beacon || Step(4)==3) return "渡船不会再运送骷髅。继续攻击只会伤到巨尸，改为攻击暗炉可以削弱灾厄重拳。";
            return $"攻击巨尸时会同时伤害渡船。再造成{Left(1,Boat)}点伤害即可击沉。这样可以阻止召回、孢囊和暗炉强化，但信标会给巨尸20点格挡。";
        }
        if (!Firing) return "暗炉已被击碎，重拳失去了额外伤害。巨尸使用重拳后的下一轮，受到的攻击伤害提高25%。";
        return $"攻击巨尸时会同时伤害暗炉。再造成{Left(2,Furnace)}点伤害即可击碎，取消重拳的额外伤害。重拳后的下一轮，巨尸受到的攻击伤害提高25%。";
    }

    private string CityChoice(int option)
    {
        if (_sealed==7) return "三处建筑都已永久损毁。攻击星核造成的伤害提高25%。星核仍会使用光与星尘属性攻击。";
        if (option>=3)
        {
            var areas=Ruins();
            if (option-3>=areas.Length) return "";
            return $"结束回合时消耗1颗蓝星，永久阻止{Districts[areas[option-3]]}重建。你的攻击只会伤到星核。结束前改选普通攻击目标即可保留蓝星。";
        }
        string name=Districts[option];
        if (Has(_sealed,option)) return name+"已被永久关闭。继续攻击只会伤到星核。改选其他建筑可以阻止它们重建。";
        if (!Online(option)) return $"{name}已经被摧毁。再对它造成{Left(option,AreaHp(option)+Calibration)}点伤害即可免费校准，永久阻止重建。未校准的建筑会逐座重建。";
        string effect=option switch {0=>"取消城墙提供的42点格挡",1=>"取消神眼的两次追加攻击",_=>"取消维修蜂提供的36点格挡"};
        return $"攻击星核时会同时伤害{name}。再造成{Left(option,AreaHp(option))}点伤害即可摧毁它，{effect}。之后再造成{Calibration}点伤害可免费校准，永久阻止重建。";
    }

    private string HiveChoice(int option)
    {
        if (Turn>3)
        {
            int hits=Eaten(1)?4:3;
            return option==0
                ? $"本轮攻击前，你获得6点格挡。成虫攻击{hits}次，每次造成{AttackValue(10,hits)}点伤害。成虫不会受到撞击伤害。"
                : $"本轮攻击前，成虫撞上岩壁，失去{WallCrash}点生命。你放弃6点格挡，成虫攻击{hits}次，每次造成{AttackValue(12,hits)}点伤害。";
        }
        if (Eaten(option)) return "这个器官已经被吞下，成虫会继承它的能力。继续攻击只会伤到王卵，可以改选其他完好的茧。";
        if (Broken(option,Cocoon)) return "这枚茧已破，继续攻击只会伤到王卵。王卵会改吞下一枚完好的茧。三枚都被击破时，成虫破壳后第一轮受到的攻击伤害提高25%。";
        string effect=option switch {0=>"每轮回复23点生命",1=>"额外攻击一次并附带水属性伤害",_=>"每轮获得26点格挡"};
        return $"攻击王卵时会同时伤害这枚茧。再造成{Left(option,Cocoon)}点伤害可将它打破，阻止成虫{effect}。王卵会改吞下一枚完好的茧。";
    }

    private string NoonChoice(int option)
    {
        if (Flipped) return $"沙漏已经破碎。敌人本轮改用{AttackValue(24)}点土属性攻击，随后实体和倒影互换。下轮敌人受到的攻击伤害提高25%。";
        if (option==2) return Exposed
            ? "沙漏本轮无法使用。选择此项只会攻击敌人本体，造成的攻击伤害提高25%。也可以改为攻击实体镜面。"
            : $"攻击敌人时会同时伤害沙漏。再造成{Left(2,Glass)}点伤害可打碎沙漏。敌人改用{AttackValue(24)}点土属性攻击，随后实体与倒影互换。下轮敌人受到的攻击伤害提高25%。";
        if (Solid!=option) return "这里是倒影，打破它无法削弱敌人的本轮行动。改为攻击实体或沙漏可以阻止敌人强化。";
        if (Cracked) return "实体镜面已破，本轮敌人的攻击已经减弱。继续攻击只会伤到敌人本体。";
        return Oasis
            ? $"攻击敌人时会同时伤害绿洲。再造成{Left(1,Mirror)}点伤害即可打碎镜面，阻止敌人回复28点生命。水与暗属性伤害从{AttackValue(39)}点降到{AttackValue(25)}点。"
            : $"攻击敌人时会同时伤害关城。再造成{Left(0,Mirror)}点伤害即可打碎镜面，阻止敌人获得32点格挡。镜炮从4次攻击减为3次。";
    }

    private string FoundryChoice(int option)
    {
        if (_successor)
        {
            int hits=SuccessorHits;
            int normal=AttackValue(SuccessorDamage(false),hits);
            int overload=AttackValue(SuccessorDamage(true),hits);
            return option==0 ? $"本轮攻击前，你获得8点格挡。母机攻击{hits}次，每次造成{normal}点伤害。母机不会受到过载伤害。"
                : $"本轮攻击前，母机失去{OverloadDamage}点生命。你放弃8点格挡，母机攻击{hits}次，每次伤害从{normal}点提高到{overload}点。";
        }
        if (!Line(option)) return "生产线修好之前，新机体无法继承它。继续攻击只会伤到母机，改选其他生产线可以进一步削弱新机体。";
        string effect=option switch
        {
            0=>"移除冰属性和30点格挡",
            1=>$"移除雷属性，让新机体普通攻击每次少造成{AttackValue(10,SuccessorHits)-AttackValue(8,SuccessorHits)}点伤害",
            2=>"让高压点焊少攻击一次，新机体每轮少攻击两次",
            _=>"阻止母机和新机体回复20点生命"
        };
        int lines=4-PartCount(_missing);
        return $"攻击母机时会同时破坏生产线。再造成{Left(option,LineHp)}点伤害即可拆除。这样可{effect}。新机体的生命从{ChassisHp(lines)}点降至{ChassisHp(lines-1)}点。";
    }

    private string FortuneChoice(int option)
    {
        if (Final)
        {
            var p=FortuneFinal(option);
            int hit=AttackValue(p.Damage,p.Hits);
            return option==0
                ? $"本轮敌人出手前，你获得7点格挡。敌人攻击{p.Hits}次，每次造成{hit}点伤害。石像不会对敌人造成伤害。"
                : $"石像先对敌人造成{StatueDamage}点伤害。你放弃7点格挡，敌人攻击{p.Hits}次，每次伤害提高到{hit}点。";
        }
        if (Spread)
        {
            string gone="",kept="";
            for (int i=_pairs;i<4;i++)
            {
                bool first=Has(option,i-_pairs);
                gone+=(i>_pairs?"、":"")+Gift(i,first)+"的赐福";
                kept+=(i>_pairs?"、":"")+((i,first) switch
                {
                    (1,true)=>"佩尔提供格挡",
                    (1,false)=>"诺奴佩普回收药剂并治疗",
                    (2,true)=>"特兹塔卡拉提供治疗或力量",
                    (2,false)=>"坦克斯追加攻击",
                    (3,true)=>"涅奥让敌人复生一次",
                    _=>"瓦库用状态牌和诅咒牌增加力量"
                });
            }
            return $"归还{gone}。本轮敌人不攻击。下轮起，{kept}。";
        }
        return (_pairs,option) switch
        {
            (0,0)=>"归还达弗的赐福，保留欧洛巴斯的预知能力。打出被预知的牌时，攻击牌多造成50%伤害，其他牌额外给你14点格挡。",
            (0,_)=>"归还欧洛巴斯的赐福，预知的牌不再获得加成。最终形态下，达弗每3轮依次为敌人提供格挡、对你施加脆弱、为敌人增加力量。",
            (1,0)=>$"归还诺奴佩普的赐福。佩尔给敌人{12+_salvage}点格挡和2层荆棘。最终形态下，每3轮按敌人受击次数提供最多40点格挡。",
            (1,_)=>$"归还佩尔的赐福，你获得{_salvage}点格挡。最终形态下，诺奴佩普每3轮回收一瓶用过的药，为敌人回复34点生命，无药时回复12点。",
            (2,0)=>"归还坦克斯的赐福。本轮每次未挡住的攻击会让敌人回复4点生命。最终形态下，敌人每3轮获得2点力量，生命不足三分之一时改为回复32点生命。",
            (2,_)=>$"归还特兹塔卡拉的赐福。本轮攻击每次打穿格挡都会提高下轮伤害，从{AttackValue(41)}点最多提高到{AttackValue(51)}点。最终形态保留蛇尾的五连击和强化扑击。",
            (3,0)=>"归还瓦库的赐福。你会得到一张噬光。最终形态第一次被击败时，涅奥让敌人回复10%生命。超过这些生命的伤害仍然能直接击败敌人。",
            _=>"归还涅奥的赐福。你会得到一张噬光。敌人无法复生，但最终形态下，你每轮首次抽到诅咒或状态牌时，敌人获得2点力量。"
        };
    }

    // Only an actual replacement body can keep the room open. Damage
    // beyond its full health goes straight through both lives in one blow.
    private int _excess;
    private int ReserveHp => Index switch
    {
        6 when !_successor => ChassisHp(4-PartCount(_missing)),
        7 when Final && Neow && !_revived => Creature.MaxHp*_eyes/10,
        _=>0
    };
    private bool DefersDeath => ReserveHp>_excess;
    public override bool ShouldDie(Creature creature) => creature!=Creature || !DefersDeath;
    public override bool ShouldStopCombatFromEnding() => DefersDeath && Creature.IsDead;
    public override async Task AfterPreventingDeath(Creature creature)
    {
        if (creature!=Creature || !DefersDeath || EngineSession.Current is not {IsReplica:false}) return;
        int life=ReserveHp-_excess;
        if (Index==6) Announce($"母机换上新机体，继承了{4-PartCount(_missing)}条生产线，剩余{life}点生命。");
        else Announce("涅奥睁开了最后一只眼。");
        await CreatureCmd.Heal(creature,life);
        if (Index==6) _successor=true;
        else _revived=true;
        _excess=0;
        Refresh();
    }
}
internal static class FinaleBrief
{
    internal static FinalePlan Describe(FinalePlan plan)
    {
        if (plan.Damage<=0) return plan;
        string type=plan.Element switch
        {
            "earth"=>"土","fire"=>"火","wind"=>"风","water"=>"水","poison"=>"毒","dark"=>"暗",
            "doom"=>"灾厄","light"=>"光","dust"=>"星尘","volt"=>"雷","ice"=>"冰",
            "ice+volt"=>"冰与雷","poison+wind"=>"风与毒","fire+earth"=>"火与土",
            "earth+dust"=>"土与星尘","dark+water"=>"暗与水","earth+dark"=>"土与暗","water+dark"=>"水与暗","water+earth"=>"水与土",
            "water+wind"=>"水与风","poison+dark"=>"毒与暗","poison+earth"=>"毒与土","light+dust"=>"光与星尘",
            "dark+doom"=>"暗与灾厄","wind+doom"=>"风与灾厄","wind+doom+dark"=>"风、灾厄与暗",
            _=>""
        };
        string damage=type=="" ? "伤害" : type+"属性伤害";
        int perHit=plan.Damage;
        string attack=plan.Hits>1 ? $"攻击每位玩家{plan.Hits}次，每次造成{perHit}点{damage}。" :
            $"对每位玩家造成{perHit}点{damage}。";
        return plan with {Detail=attack+plan.Detail};
    }
}
