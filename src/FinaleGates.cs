using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// One mutable monster per door. Card previews may call Plan many times, including
// between hits. Only actual card, damage and turn callbacks advance the fight.
public abstract class SfGate : FinaleBoss
{
    private static readonly (int Original,int Tuned)[] GateHealth=[
        (1160,7540), (1250,8000), (1270,8128), (1330,9044),
        (1260,8064), (1380,8694), (1450,9860), (1440,8640)
    ];
    public override int MinInitialHp => GateHealth[Index].Tuned;

    // Breakable parts and scripted reprisals retain their share of the boss's
    // base health. Ordinary defenses, healing and hit counters are independent.
    private int GateValue(int raw)
    {
        var (original,tuned)=GateHealth[Index];
        return (raw*tuned+original/2)/original;
    }

    private bool Half => Creature.CurrentHp*2<=Creature.MaxHp;
    private int _openTurn=-1;
    private bool Live => EngineSession.Current is {IsReplica:false} && Creature.IsAlive;
    private IEnumerable<Player> Players => CombatState.Players.Where(p=>p.Creature.IsAlive);
    private static PlayerChoiceContext Context() => new ThrowingPlayerChoiceContext();

    public override bool Exposed => _openTurn==Turn || Index==4 && QueenBare;

    // A late reinforcement receives the full mechanism, including permanent
    // removals and the last committed action. No input is replayed client-side.
    private int _lastChoice=-1;
    public override int[] Scenery() => Index switch
    {
        0=>[_lost,Mark,Bow,_scent,HunterAim,Volley?1:0,_lastChoice],
        1=>[_guns,_water,_wreck?1:0,_below?1:0,_lastChoice],
        2=>[Stop,_nails?[0]??0,_nails?[1]??0,_nails?[2]??0,_ghosts,_exchanged?1:0,MaySwap?1:0,_lastChoice],
        3=>[_orders,Order,_rivet,RivetHp,Locked?1:0,Restored?1:0,Stars,StarCost,_lastChoice],
        4=>[Layers,_cut,Shown?1:0,QueenBare?1:0,_lastChoice],
        5=>[_cuts,_wrist,_reverse?1:0,_heldTurn==Turn?1:0,_set?2:Half?1:0,DuskBlades,DuskReturn,_lastChoice],
        6=>[_scrap,Module,Volley?1:0,_impact,_cracked?1:0,Fail?1:0,Creature.Block,_lastChoice,CoolingBlock,RepairLimit],
        _=>[EchoType(0),EchoType(1),EchoType(2),_erased?1:0,_gift==Turn?1:0,_lastChoice]
    };
    private int EchoType(int n) => _ready?.ElementAtOrDefault(n) is {} echo
        ? echo.Power?3:echo.Hit>0?1:2 : 0;

    public override FinalePlan BasePlan() => Index switch
    {
        0=>Hunter(), 1=>Harbor(), 2=>Funeral(), 3=>Ark(),
        4=>Queen(), 5=>Duel(), 6=>Inspection(), _=>Reflection()
    };

    // These describe the option under the pointer, independently of Choice.
    // Reading an alternative must never spend a resource or commit an order.
    public override string Explain(int option) => Index switch
    {
        0=>HuntHint(option), 1=>ShipHint(option), 2=>NailHint(option), 3=>OrderHint(option),
        4=>ShellHint(option), 5=>BladeHint(option), 6=>TestHint(option), _=>EchoHint(option)
    };

    private string HuntHint(int i)
    {
        if(_scent>=HunterAim)return Half
            ? $"箭雨已转向树心，改选也不会改变目标。猎人将受到 {Backfire} 点伤害，下一回合受到的攻击伤害提高 25%。"
            : $"箭雨已转向{HeadName(Mark)}的首级，改选也不会改变目标。猎人将受到 {TrophyDamage} 点伤害，之后无法再使用这颗首级。";
        if(i==0)return $"直接攻击{(Half?"树身":"猎人")}，命中次数不计入猎旗。若没有及时击中猎旗，猎人会向我方射出箭雨。";
        return Half
            ? $"用攻击牌再击中猎旗 {2-_scent} 次，完全格挡也算命中。箭雨会转向树心，猎人受到 {Backfire} 点伤害，下一回合受到的攻击伤害提高 25%。"
            : $"用攻击牌击中猎旗一次，完全格挡也算命中。箭雨将射毁{HeadName(Mark)}的首级，猎人受到 {TrophyDamage} 点伤害，此后无法再使用这颗首级。";
    }

    private string ShipHint(int i)
    {
        if(!_below)return i==0
            ? $"引导幽灵船靠岸，最先进入战斗的玩家恢复 18 点生命，灯母获得 45 点格挡。下一回合灯母造成 {AttackValue(52)} 点水属性伤害。这艘船不提供舰炮。"
            : $"引导幽灵船撞击灯母，造成 {ShipDamage} 点伤害。进入灯母腹中后多一门舰炮。下一回合亡魂攻击我方 6 次，每次造成 {AttackValue(8,6)} 点暗属性伤害。";
        int next=Math.Min(3,_water+1);
        string tide=$"攻击后水位达到 {next} 级。"+(next==3?"全队额外获得 2 层潮湿。":"");
        return i switch
        {
            0=>$"保留现有的 {_guns} 门舰炮，让水位继续上升。"+tide+"水位达到 3 级后可以敲响倒钟。",
            1 when _guns>0=>$"使用一门舰炮，在灯母攻击前对她造成 {CannonDamage} 点伤害。此后敲响倒钟时少造成 {TideBurst-BellDamage(_guns-1)} 点伤害。"+tide,
            1=>"没有可用的舰炮，无法发射。选择此项会继续等待涨潮。"+tide,
            2=>$"在灯母攻击前将水位降至 {Math.Max(0,_water-2)} 级。本次攻击造成 {AttackValue(32+Math.Max(0,_water-2)*7)} 点水属性伤害。随后水位上升 1 级，不消耗舰炮。",
            3 when _water==3=>$"放空海水，用掉全部 {_guns} 门舰炮，对灯母造成 {TideBurst} 点伤害。灯母本次造成 {AttackValue(32)} 点水属性伤害。下一回合灯母受到的攻击伤害提高 25%。",
            _=>$"当前水位为 {_water} 级。达到 3 级才能敲响倒钟。现在选择此项会继续等待涨潮。"+tide
        };
    }

    private string NailHint(int i)
    {
        if(i==2)return $"把巨人的心瓣放进棺材，诡城将连续两次攻击自己，分别造成 {HeartDamage} 点和 {RitualDamage} 点伤害。之后一回合内，诡城受到的攻击伤害提高 25%。";
        if(i==1)
        {
            int n=_nails?.Max()??0;
            if(n==0)return "目前没有记录伤害的丧钉，无法拔除，也不会放出怨魂。新钉要等诡城攻击后才会记录伤害。";
            int hits=MarchHits;
            int damage=AttackValue((MarchTotal+(_ghosts+1)*4)/hits,hits);
            string attack=hits>1?$"本轮诡城攻击我方 {hits} 次，每次造成 {damage} 点伤害。":$"本轮诡城对我方造成 {damage} 点伤害。";
            return $"拔出记录伤害最高的丧钉，消去 {n} 点记录。放出的怨魂会增强攻击，直到仪式结束。"+attack;
        }
        if(Stop==6)return MaySwap
            ? "这次不放入巨人的心瓣，诡城会照常攻击。下一回合，丧钉记录的伤害和怨魂都会增强渡口的仪式。"
            : "目前记录为零的丧钉不足两枚，不能放入心瓣。保留全部丧钉，记录的伤害和怨魂都会增强下一回合的仪式。";
        return Stop%2==0
            ? $"不拔钉，也不放出怨魂。第 {Stop/2+1} 枚丧钉会记录这次攻击造成的实际生命损失。到渡口时至少有两枚记录为零，就能放入心瓣。"
            : $"保留丧钉不会放出怨魂。到渡口时至少有两枚记录为零，就能放入心瓣。否则丧钉和怨魂会使仪式额外造成最多 {AttackValue(32+33)-AttackValue(32)} 点伤害。";
    }

    private string OrderHint(int i)
    {
        if(i==3)return "三条救援指令都已恢复。结束本回合后，巨兽将拆毁胸前的门框。我方立即获胜，奖励与击败巨兽相同。";
        if(!Accessible)return $"封舱前没有恢复「{Orders[Order]}」。本回合不能用蓝星或攻击铆钉来阻止巨兽，只能攻击巨兽本身。";
        string aid=Order switch {0=>"下一回合巨兽受到的攻击伤害提高 25%",1=>$"巨兽受到 {RescueDamage} 点伤害",_=>"全队各恢复 24 点生命"};
        if(_rivet>=RivetHp)return $"铆钉已断，不再消耗蓝星。巨兽本回合停止攻击。{aid}。封舱后只能重复使用已恢复的指令。";
        if(i==0)return "直接攻击巨兽，造成的伤害不计入铆钉。巨兽生命降至一半时会封舱。此前若已恢复全部三条救援指令，就可以拆毁门框获胜。";
        if(i==1)return Stars>=StarCost
            ? $"回合结束时，全队共支付 {StarCost} 颗蓝星，恢复「{Orders[Order]}」，取消巨兽本次攻击。{aid}。"
            : $"全队还缺 {StarCost-Stars} 颗蓝星。回合结束时若凑足，会自动支付并取消巨兽的攻击。{aid}。若不足则不扣蓝星，巨兽照常攻击。";
        return $"选中后，本回合再使巨兽失去 {RivetHp-_rivet} 点生命即可取消这次攻击。{aid}。未完成的进度在回合结束时清空，封舱后无法恢复新指令。";
    }

    private string ShellHint(int i)
    {
        if(i==2)return $"立即免费打出王蛹，无法撤回。还有 {Active} 具旧壳，每打出一张攻击牌就击落一具。全部击落后，白蛾本回合受到的攻击伤害提高 25%。";
        if(Layers==3)
        {
            if(i==1 && Active>0)return $"女王行动前剪断{Robes[_cut]}的牵线，这具旧壳将永久停止攻击。因为没有打出王蛹，每人的弃牌堆都会加入一张蛀页。";
            return (i==1?"没有可剪断牵线的旧壳。":"")+"本回合保留王蛹和所有旧壳，每人的弃牌堆都会加入一张蛀页。下一回合仍可免费打出王蛹。";
        }
        if(i==0)return "直接攻击女王，造成完整伤害。女王的生命降到 75%、50%、25% 时，各脱下一具旧壳。旧壳会继续攻击我方。";
        return Active==0
            ? "还没有脱落的旧壳。选中期间对女王造成的伤害减半。如果本回合有旧壳脱落，女王行动前会自动剪断它的牵线。"
            : $"选中期间对女王造成的伤害减半。女王行动前会剪断{Robes[_cut]}的牵线，使它永久停止攻击。提前改选则不会剪断。";
    }

    private string BladeHint(int i) => i switch
    {
        0 when _wrist>=3=>"已经抹去三道刀痕，下一回合只剩两次斩击。继续攻击手腕不会再减少斩击次数。现在可以改为击打刀背或拨动沙漏。",
        0=>$"攻击牌每击中手腕一次，下一回合就少一次斩击。完全格挡也算命中。本回合还可以减少 {3-_wrist} 次斩击。",
        1 when _reverse=>$"已使一次斩击转向斩日者，造成 {BladeDamage} 点伤害。本回合不能再次改变方向。若在最近三回合内迎来日落，还会对他造成 {DuskDamage} 点伤害。",
        1=>$"用攻击牌击中刀背后，本回合少受一次斩击，斩日者受到 {BladeDamage} 点伤害。每回合限一次。日落时，最近三回合每次改变方向还会对他造成 {DuskDamage} 点伤害。",
        _ when _heldTurn==Turn=>"本回合已经用过沙漏。锁定的攻击牌会在下一回合开始时自动打出，造成 2.7 倍伤害。若原目标死亡则失效。现在可以改选其他部位。",
        _=>"下一张手动打出的攻击牌立即支付费用并锁定目标，下一回合开始时自动打出，造成 2.7 倍伤害。若原目标死亡则失效。每回合限一次。"
    };

    private string TestHint(int i)
    {
        if(_scrap==7)return i==1
            ? "三个部件均已拆除。结束回合后，我方踩着残骸穿过大门。终检官将判定整座尖塔不合格，我方直接获胜。"
            : $"继续攻击塔心。如果本回合未能摧毁它，我方将受到 {AttackValue(63)} 点雷属性伤害。下一回合仍可以踩着残骸穿过大门。";
        if(Module==0)return i==0
            ? $"保留雷炮的电量。雷炮将攻击我方 6 次，每次造成 {AttackValue(9,6)} 点雷属性伤害。机械腿不会踩踏，但雷炮通过验收，仍可继续使用。"
            : $"将剩余电量转给机械腿。我方先受到 {AttackValue(8)} 点土属性伤害，再受到 6 次各 {AttackValue(9,6)} 点的雷属性伤害。雷炮因缺电被拆除，下回合尖塔受到的攻击伤害提高 25%。";
        if(Module==1)return i==0
            ? $"直接攻击塔身，伤害不变。击破所有格挡仍可拆除制冷层。否则尖塔通过验收，对我方造成 {AttackValue(51)} 点冰属性伤害。"
            : $"瞄准制冷层时，攻击伤害提高 25%。击破剩余 {Creature.Block} 点格挡后，尖塔本次只造成 {AttackValue(28)} 点冰属性伤害，制冷层被拆除。";
        if(_impact>=RepairLimit)return $"维修已经中断，改选也不会恢复。尖塔无法恢复 65 点生命，本轮只造成 {AttackValue(26)} 点伤害。零号实验体被拆除，下一回合尖塔受到的攻击伤害提高 25%。";
        return i==0
            ? $"选中期间的伤害不会打断维修。如果维修成功，尖塔将恢复 65 点生命，再对我方造成 {AttackValue(41)} 点伤害。零号实验体将通过验收。"
            : $"本回合再使尖塔失去 {RepairLimit-_impact} 点生命，可阻止它恢复 65 点生命并将攻击降至 {AttackValue(26)} 点。零号实验体被拆除后，下一回合尖塔受到的攻击伤害提高 25%。";
    }

    private string EchoHint(int i)
    {
        if(i==1)return "本回合倒影额外获得 20 点格挡。下一回合每人获得一张带归火的临时防御牌，费用为 1。打出后消耗，未打出则在回合结束时消耗。";
        string text=_erased?"本回合已抹去第一招，不能重复抹去。":Echoes.Any()?
            "本回合首次打出归火牌可以抹去倒影的第一招。":"本回合没有可以抹去的招式。";
        return "保留余烬，倒影不会获得额外格挡。"+text+"下一回合它会模仿本场最常用的三种非归火牌。";
    }

    protected override async Task Resolve()
    {
        if(!Live)return;
        _lastChoice=Choice;
        switch(Index)
        {
            case 0: await Hunt(); break;
            case 1: await Sail(); break;
            case 2: await March(); break;
            case 3: await Rescue(); break;
            case 4: await Molt(); break;
            case 5: await Sunset(); break;
            case 6: await Inspect(); break;
            case 7: await Replay(); break;
        }
    }

    private Task Attack(FinalePlan p) => p.Damage>0 && p.Hits>0 && Live
        ? Strike(p.Damage,p.Hits,p.Element) : Task.CompletedTask;

    // 01. A neck and a bow share one six-bit rack. Refill an empty socket only
    // from surviving trophies. Redirecting the volley is decided on a real hit.
    private static readonly string[] Trophy=["风精灵王","王蝎","墨影幻灵","仪式兽","同族神官","丛林守护者"];
    private int _lost,_scent,_dogs;
    private int[] Heads => Enumerable.Range(0,6).Where(i=>(_lost&(1<<i))==0).ToArray();
    private int Mark => Heads.Length==0 ? -1 : Heads[((Turn-1)/2*2)%Heads.Length];
    private int Bow => Heads.Length<2 ? -1 : Heads[((Turn-1)/2*2+1)%Heads.Length];
    private int HunterAim => Half ? 2 : 1;
    private bool Volley => Turn%2==0;
    private int TrophyDamage => GateValue(60);
    private int Backfire => GateValue(54+Heads.Length*19);
    private string HunterElement(int id)=>id switch
    {
        0=>"wind",1=>"poison",2=>"dark",3=>"dark",4=>"earth",5=>"wind",_=>""
    };
    private static string HeadName(int id) => id<0 ? "猎人" : Trophy[id];
    private FinalePlan Hunter()
    {
        int face=Mark, arrow=Bow;
        if(Half)
        {
            if(!Volley)
                return new("第七只钩",$"树根获得 40 点格挡，下回合用剩下的 {Heads.Length} 颗首级齐射。",[],35,1,"earth");
            bool diverted=_scent>=HunterAim;
            return new("猎场醒来",diverted ? $"箭雨将击中树心，对猎人造成 {Backfire} 点伤害。下一回合猎人受到的攻击伤害提高 25%。":
                $"再击中猎旗 {2-_scent} 次，树心将受到 {Backfire} 点伤害。",
                ["攻击树身","瞄准猎旗"],diverted?0:8,2+Heads.Length,"poison+wind");
        }
        int source=Volley?arrow:face;
        if(source<0)source=face;
        string pair=face<0?"猎人亲自攻击":$"使用{HeadName(Volley && arrow>=0?arrow:face)}的首级";
        if(Volley && _scent>0)
            return new(pair,$"箭雨将射毁{HeadName(face)}的首级，猎人受到 {TrophyDamage} 点伤害。",["攻击猎人","瞄准猎旗"]);
        int hits=source switch { 0=>6, 2=>3, 3=>2, 4=>3, _=>1 };
        int dmg=source switch { 0=>6, 1=>48, 2=>11, 3=>22, 4=>11, 5=>38, _=>36 };
        if(Volley && face==2){hits++; dmg=17;}
        if(_dogs>0) {hits++; dmg=Math.Min(dmg,25);}
        string detail=Volley && face>=0 ? $"射中猎旗一次，可将箭雨转向{HeadName(face)}。":
            source switch {4=>"猎犬加入，下一次攻击多一段。",5=>"猎人长出树墙，获得 60 点格挡。",2=>"幻影会让下回合的箭雨多攻击一次。",
                -1=>"首级已全部射毁，猎人亲自出手。",_=>"下回合可以瞄准猎旗，让箭雨转向。"};
        return new(pair,detail,Volley && face>=0?["攻击猎人","瞄准猎旗"]:[],dmg,hits,HunterElement(source));
    }
    private async Task Hunt()
    {
        var move=Hunter();
        bool roots=Half;
        int marked=Mark;
        int source=Volley && Bow>=0?Bow:marked;
        bool divert=Volley && _scent>=HunterAim;
        _scent=0;
        _dogs=0;
        if(divert && roots)
        {
            _openTurn=Turn+1;
            await Hurt(Backfire);
            return;
        }
        if(divert && marked>=0)
        {
            _lost|=1<<marked;
            await Hurt(TrophyDamage);
            return;
        }
        await Attack(move);
        if(!Live)return;
        if(roots && !Volley)await Guard(40);
        if(!roots && source==4)_dogs=1;
        if(!roots && source==5)await Guard(60);
    }

    // 02. The third bell swaps the field in this combat, without a second roll
    // of the deck or a new monster. Empty turns take the same transition.
    private bool _below,_wreck,_swallowing;
    private int _guns,_water;
    private int ShipDamage => GateValue(75);
    private int CannonDamage => GateValue(95);
    private int BellDamage(int guns) => GateValue(172+guns*67);
    private int TideBurst => BellDamage(_guns);
    private FinalePlan Harbor()
    {
        if(!_below)
        {
            if(Turn>=5)return new("灯母将吞下整个码头",$"打出一张牌后立即进入灯母腹中，可用舰炮有 {_guns} 门。若直接结束回合，灯母会吞下码头，但不会攻击。",[]);
            if(!Volley)
                return new($"引导第 {(Turn+1)/2} 艘幽灵船",Choice==1?
                    $"幽灵船先对灯母造成 {ShipDamage} 点伤害，并留下一门舰炮。":
                    "最先参战的玩家恢复 18 点生命，灯母获得 45 点格挡。",
                    ["引导幽灵船靠岸","让幽灵船撞击灯母"],26,1,"water");
            string next=Turn==2?"下回合引导第二艘船。":"下回合灯母将吞下码头。";
            return _wreck ? new("沉船上的亡魂",$"现有 {_guns} 门舰炮。"+next,[],8,6,"dark")
                : new("巨浪拍岸",$"现有 {_guns} 门舰炮。"+next,[],52,1,"water");
        }
        int level=Choice==2?Math.Max(0,_water-2):Choice==3 && _water==3?0:_water;
        string action=Choice switch {
            1 when _guns>0=>$"舰炮先对灯母造成 {CannonDamage} 点伤害。",1=>"没有可用的舰炮。",2=>$"放水后水位降至 {level} 级。",
            3 when _water==3=>$"倒钟先对灯母造成 {TideBurst} 点伤害。",3=>"水位未达 3 级，无法敲钟。",_=>"涨至 3 级时全队增加 2 层潮湿。"};
        return new("灯母腹中的水压",$"水位 {_water} 级，舰炮 {_guns} 门。{action}",
            ["等待涨潮","发射一门舰炮","打开鳃缝放水","敲响倒钟"],32+level*7,1,"water");
    }
    private async Task Submerge()
    {
        if(_below || _swallowing)return;
        _swallowing=true;
        try
        {
            await Swallow();
            _below=true;
        }
        finally {_swallowing=false;}
    }
    private async Task Sail()
    {
        var plan=Harbor();
        if(!_below)
        {
            if(Turn>=5){await Submerge();return;}
            if(!Volley)
            {
                _wreck=Choice==1;
                if(_wreck){_guns++;await Hurt(ShipDamage);}
                else {await HealHero(18);await Guard(45);}
            }
            await Attack(plan);
            return;
        }
        if(Choice==1 && _guns>0){_guns--; await Hurt(CannonDamage);}
        else if(Choice==2)_water=Math.Max(0,_water-2);
        else if(Choice==3 && _water>=3)
        {
            int n=TideBurst;
            _guns=_water=0;
            _openTurn=Turn+1;
            await Hurt(n);
        }
        await Attack(plan);
        _water=Math.Min(3,_water+1);
        if(_water==3 && Live)
            foreach(var player in Players.ToArray())await PowerCmd.Apply<SfWet>(Context(),player.Creature,2,Creature,null);
    }


    // 03. Only the announced blows write the coffin ledger. In particular HP
    // loss from poison, a player's relic, or a different enemy is not a nail.
    private int[]? _nails;
    private int Stop => (Turn-1)%8;
    private int MarchTotal => Stop switch {0=>32,1=>36,2=>36,3=>39,4=>42,5=>30,_=>38};
    private int MarchHits => Stop is 1 or 3?3:1;
    private int _blood,_ghosts;
    private bool _recording,_exchanged;
    private int Pull => Choice==1 && Stop<7 && _nails?.Max()>0 ?
        Array.IndexOf(_nails,_nails.Max()) : -1;
    private bool MaySwap => Stop==6 && (_nails?.Count(n=>n>0)??0)<=1;
    private int Buried => _nails?.Sum()??0;
    // The nails already recorded the party's actual loss. Only the fixed
    // damage of the exchange scales with the city's health.
    private int HeartDamage => GateValue(118)+Buried;
    private int RitualDamage => GateValue(145);
    private FinalePlan Funeral()
    {
        string station=Stop switch {<2=>"骷髅抬棺出城",<4=>"修道院注入疫毒",<6=>"信标唤醒抬棺者",_=>"抵达幽魂渡口"};
        string ledger=$"丧钉共记录 {Buried} 点伤害。";
        if(Stop==7)
            return _exchanged ? new("送葬仪式反转",$"诡城将对自己造成 {RitualDamage} 点伤害。下一回合，诡城受到的攻击伤害提高 25%。",[]) :
                new("船夫举行送葬仪式",ledger+"本次攻击已计入丧钉和怨魂，随后清空。",[],32+Math.Min(33,Buried+_ghosts*4),1,"dark");
        bool swap=MaySwap && Choice==2;
        if(swap)return new("放入巨人的心瓣",$"诡城本回合对自己造成 {HeartDamage} 点伤害，下一回合再对自己造成 {RitualDamage} 点伤害。",["保留全部丧钉","拔出伤害最高的丧钉","放入巨人的心瓣"]);
        int ghosts=_ghosts+(Pull>=0?1:0);
        string action=Pull>=0?$"拔钉会消去 {_nails![Pull]} 点记录，放出一只怨魂。":Choice==1?"没有记录伤害的丧钉可拔。":
            Stop==6?(MaySwap?"可以放入巨人的心瓣。":"拔钉可削弱下一回合的仪式。"):
            Stop%2==0?$"第 {Stop/2+1} 枚钉将记录实际生命损失。":Stop==5?"诡城获得 65 点格挡。":"拔钉会放出一只怨魂。";
        int total=MarchTotal;
        int hits=MarchHits;
        return new(station,ledger+action,MaySwap?["保留全部丧钉","拔出伤害最高的丧钉","放入巨人的心瓣"]:["保留全部丧钉","拔出伤害最高的丧钉"],
            (total+ghosts*4)/hits,hits,Stop is 2 or 3?"poison":"dark");
    }
    private async Task March()
    {
        var plan=Funeral();
        _nails??=new int[3];
        int pull=Pull;
        if(pull>=0){_nails[pull]=0; _ghosts++;}
        if(Stop==7)
        {
            if(_exchanged){_openTurn=Turn+1;await Hurt(RitualDamage);}
            else await Attack(plan);
            Array.Clear(_nails);
            _exchanged=false;
            _ghosts=0;
            return;
        }
        if(MaySwap && Choice==2)
        {
            _exchanged=true;
            await Hurt(HeartDamage);
            return;
        }
        _recording=Stop is 0 or 2 or 4;
        _blood=0;
        try
        {
            await Attack(plan);
            if(_recording)_nails[Stop/2]=_blood;
        }
        finally {_recording=false;}
        if(Stop==5 && Live)await Guard(65);
    }

    // 04. Each actuator retains its original instruction. Destroying the door
    // controller is a combat victory, using the native kill path for rewards.
    private static readonly string[] Orders=["照亮航道","牵引失事舰船","维持生命"];
    private static readonly string[] Hijacked=["光尘聚焦炮","牵引陨星","维修守门装甲"];
    private int RescueDamage => GateValue(105);
    private string Rescued => Order switch
    {
        0=>"巨兽标出弱点，下一回合受到的攻击伤害提高 25%。",
        1=>$"巨兽撕裂门框，受到 {RescueDamage} 点伤害。",
        _=>"全队各恢复 24 点生命。"
    };
    private int Order => (Turn-1)%3;
    private int _orders,_rivet;
    private bool _sealed;
    private bool Locked => _sealed || Half;
    private bool Accessible => !Locked || (_orders&(1<<Order))!=0;
    private int StarCost => Order+3;
    private int RivetHp => GateValue(112+Order*25);
    private int Stars => Players.Sum(p=>p.PlayerCombatState?.Stars??0);
    private bool Restored => Accessible && (Choice==1 && Stars>=StarCost || _rivet>=RivetHp);
    private FinalePlan Ark()
    {
        string title=Orders[Order]+"被改成"+Hijacked[Order];
        string pay=$"支付 {StarCost} 颗蓝星";
        string[] choices=!Accessible?["攻击巨兽"]:_orders==7 && Locked?["攻击巨兽",pay,"攻击门框的铆钉","让巨兽拆毁门框"]:["攻击巨兽",pay,"攻击门框的铆钉"];
        if(Locked && _orders==7 && Choice==3)
            return new("检测到望乡号的生还者","巨兽将亲手拆毁门框，让望乡号的幸存者撤离。结束本回合即可获胜。",choices);
        int count=System.Numerics.BitOperations.PopCount((uint)_orders);
        string link=$"已恢复 {count} 条救援指令。";
        if(Restored)return new("恢复救援指令「"+Orders[Order]+"」",link+Rescued,choices);
        string text=!Accessible?"已封舱，无法恢复该指令。":Choice==2?$"铆钉还差 {RivetHp-_rivet} 点伤害。":
            Choice==1?$"全队有 {Stars} 颗蓝星。":link;
        return new(title,text+(Order==2?"巨兽恢复 42 点生命，获得 88 点格挡。":""),
            choices,Order switch {0=>10,1=>54,_=>30},Order==0?4:1,Order==0?"light+dust":Order==1?"earth+dust":"light");
    }
    private async Task Rescue()
    {
        var plan=Ark();
        _sealed|=Half;
        if(_sealed && _orders==7 && Choice==3){await CreatureCmd.Kill(Creature,force:true);return;}
        bool restore=Restored;
        if(restore && _rivet<RivetHp)
        {
            int left=StarCost;
            foreach(var p in Players.ToArray())
            {
                int n=Math.Min(left,p.PlayerCombatState?.Stars??0);
                if(n>0)await PlayerCmd.LoseStars(n,p);
                left-=n;
                if(left==0)break;
            }
        }
        _rivet=0;
        if(restore)
        {
            _orders|=1<<Order;
            if(Order==0)_openTurn=Turn+1;
            else if(Order==1)await Hurt(RescueDamage);
            else foreach(var p in Players.ToArray())await CreatureCmd.Heal(p.Creature,24);
            return;
        }
        if(Order==2){await Guard(88);await Mend(42);}
        await Attack(plan);
    }

    // 05. Detached shells are ordered (skirt, breastplate, crown). They persist
    // beyond the next threshold until cut loose or sacrificed for the moth.
    private int _cut,_cocoonTurn,_crowned;
    private int Layers => Creature.CurrentHp*4<=Creature.MaxHp?3:
        Creature.CurrentHp*2<=Creature.MaxHp?2:Creature.CurrentHp*4<=Creature.MaxHp*3?1:0;
    private int Active => Math.Max(0,Layers-_cut);
    private bool Shown => _cocoonTurn==Turn;
    private bool QueenBare => Layers==3 && Active==0 && Shown;
    private int Scissors => Choice==1 && Active>0 && !Shown?1:0;
    private static readonly string[] Robes=["千足裙摆","百喉胸甲","琥珀王冠","白蛾入茧"];
    private FinalePlan Queen()
    {
        int shell=Layers;
        int saved=_cut+Scissors;
        int units=Active-Scissors+(shell<3?1:0);
        string effect=shell==3?Shown?(Active==0?"本回合白蛾受到的攻击伤害提高 25%。":"每打出一张攻击牌，就击落一具旧壳。"):
            "保留王蛹，每人获得一张蛀页。":shell switch {0=>"女王获得 44 点格挡。",1=>"百喉胸甲发动水属性攻击。",_=>"下回合抽到的第一张牌会被弃掉。"};
        if(Choice==1 && Scissors>0)effect=Robes[_cut]+"将停止攻击。"+effect;
        else if(shell<3 && Choice==1)effect="攻击伤害减半。"+effect;
        string[] options=Shown?[]:shell==3?["保留王蛹","剪断旧壳的牵线","免费打出王蛹"]:["直接攻击女王","剪断旧壳的牵线"];
        return new(Robes[shell]+$"（剩余 {Active} 具旧壳）",effect,options,
            units==0?0:units==1?34:units==2?23:20,Math.Max(1,units),
            saved<=1 && shell>=1?"water":"earth");
    }
    protected override void OnChosen(int i)
    {
        if(Index==4 && i==2 && Layers==3)_cocoonTurn=Turn;
    }
    private async Task Molt()
    {
        var plan=Queen();
        _cut+=Scissors;
        if(_cut==0)await Guard(44);
        if(Layers==3 && !Shown)
            await CardPileCmd.AddToCombatAndPreview<SfGnaw>(Players.Select(p=>p.Creature).ToArray(),PileType.Discard,1,null);
        await Attack(plan);
    }

    // 06. The three silhouettes share HP. Each blade lives in a three-entry
    // history until sunset. The hourglass uses the desert's actual deferred
    // queue, so it pays once, retains target and never re-rolls a dead target.
    private int _cuts=4,_wrist,_heldTurn;
    private bool _reverse,_set;
    private Queue<(int Cuts,bool Turned)>? _history;
    private CardModel? _future;
    private int DuskBlades => (_history?.Sum(x=>x.Cuts-(x.Turned?1:0))??0)+_cuts-(_reverse?1:0);
    private int DuskReturn => (_history?.Count(x=>x.Turned)??0)+(_reverse?1:0);
    private int BladeDamage => GateValue(42);
    private int DuskDamage => GateValue(58);
    private FinalePlan Duel()
    {
        if(Half && !_set)
        {
            int n=DuskBlades;
            string returned=DuskReturn==0?"没有斩击被反弹。":$"反弹的 {DuskReturn} 刀对斩日者造成 {DuskReturn*DuskDamage} 点伤害。";
            return new("日落时三道身影合一",returned,[],n>0?Math.Max(4,67/n):0,Math.Max(1,n),"fire");
        }
        if(_set)
            return new("日落后的斩击",Volley?"每次击穿格挡都会施加 1 层灼烧。":"斩日者先获得 48 点格挡。",[],Volley?9:53,Volley?5:1,"fire");
        string time=Turn==_heldTurn?"已延迟一张攻击牌。":Choice==2?"下一张攻击牌将被延迟。":"本回合仍可使用沙漏。";
        string line=$"下回合斩击 {5-_wrist} 次。"+(_reverse?$"斩日者受到 {BladeDamage} 点伤害。":time);
        return new("斩日者的三道身影",line,["攻击斩日者的手腕","击打刀背反弹斩击","拨动沙漏延迟出牌"],9,_cuts-(_reverse?1:0),"fire");
    }
    internal bool HoldNext(CardModel card)
    {
        if(Index!=5 || !Live || _set || Half || Choice!=2 || _heldTurn==Turn || card.Type!=CardType.Attack)return false;
        _future=card;
        _heldTurn=Turn;
        Refresh();
        return true;
    }
    private async Task Sunset()
    {
        var plan=Duel();
        if(Half && !_set)
        {
            _set=true;
            int n=DuskReturn;
            if(n>0)await Hurt(n*DuskDamage);
            _openTurn=Turn+1;
        }
        else if(!_set)
        {
            _history??=[];
            _history.Enqueue((_cuts,_reverse));
            while(_history.Count>2)_history.Dequeue();
            _cuts=5-_wrist;
            _wrist=0;
            if(_reverse)await Hurt(BladeDamage);
            _reverse=false;
        }
        else if(!Volley)await Guard(48);
        await Attack(plan);
    }

    // 07. A certificate remains visible for the preparation and the test. A
    // failed unit never re-enters the schedule and also loses its passive.
    private static readonly string[] Units=["雷炮","制冷层","零号实验体"];
    private int _scrap,_impact,_testing;
    private bool _cracked;
    private int CoolingBlock => GateValue(94);
    private int RepairLimit => GateValue(118);
    private bool Disarmed(int i) => (_scrap&(1<<i))!=0;
    private int Module => Enumerable.Range(0,3).Select(n=>(_testing+n)%3).FirstOrDefault(n=>!Disarmed(n));
    private bool Fail => Module switch {0=>Choice==1,1=>_cracked, _=>_impact>=RepairLimit};
    private FinalePlan Inspection()
    {
        if(_scrap==7)
            return new("最终验收 · 禁止任何生物通行",Choice==1?"我方踩着残骸穿过大门，终检官将判定整座尖塔不合格。我方直接获胜。":"可以继续攻击塔心，或踩着残骸穿过大门。",
                ["继续攻击塔心","踩着残骸穿过大门"],Choice==1?0:63,1,"volt");
        int i=Module;
        string label=Units[i]+(Volley?"接受验收":"开始试运行");
        string[] options=!Volley?[]:i switch
        {
            0=>["继续给雷炮供电","把电量转给机械腿"],
            1 when !Fail=>["直接攻击塔身","攻击制冷层"],
            2 when !Fail=>["直接攻击塔身","攻击实验体打断维修"],
            _=>[]
        };
        string check=i switch {0=>"雷炮齐射后必须留有余电。",1=>$"尖塔获得 {CoolingBlock} 点格挡。击破格挡可拆除制冷层。",_=>$"验收时对零号实验体造成 {RepairLimit} 点生命损失可打断维修。"};
        if(!Volley)return new(label,check+"下回合验收。",options,Disarmed(0)?28:34,1,i==0?"volt":i==1?"ice":"");
        string text=Fail?(i==0?$"机械腿先造成 {AttackValue(8)} 点土属性伤害。雷炮不合格，将被拆除。":Units[i]+"不合格，将被拆除。"):
            i switch {0=>"把余电转给机械腿可以让雷炮无法通过验收。",1=>"击破格挡就能拆除制冷层。",_=>$"再使尖塔失去 {RepairLimit-_impact} 点生命可阻止它恢复 65 点生命。"};
        int dmg=i switch {0=>9,1=>Fail?28:51,_=>Fail?26:41};
        return new(label,text,options,dmg,i==0?6:1,i==0?"volt":i==1?"ice":"");
    }
    private async Task Inspect()
    {
        var plan=Inspection();
        if(_scrap==7)
        {
            if(Choice==1)await CreatureCmd.Kill(Creature,force:true);
            else await Attack(plan);
            return;
        }
        int i=Module;
        if(!Volley)
        {
            _cracked=false;
            _impact=0;
            if(!Disarmed(1))await Guard(i==1?CoolingBlock:30);
            if(!Disarmed(2) && i!=2)await Mend(18);
            await Attack(plan);
            return;
        }
        bool failed=Fail;
        if(failed)
        {
            _scrap|=1<<i;
            Announce(Units[i]+"未通过验收，已被拆除。");
            if(i==0)await Strike(8,1,"earth");
            _openTurn=Turn+1;
        }
        else if(i==2)await Mend(65);
        _testing=(i+1)%3;
        await Attack(plan);
    }

    // 08. Rank only cards actually played. Keep a snapshot of the three plans
    // announced before the draw, even if their ranking changes mid-turn.
    private sealed record Echo(string Name,int Count,int Hit,int Block,bool Power);
    private Dictionary<string,Echo>? _book;
    private Dictionary<CardModel,(int Hit,int Block)>? _sample;
    private Echo[]? _ready;
    private int _gift;
    private bool _erased;
    private IEnumerable<Echo> Echoes => (_ready??[]).Skip(_erased?1:0);
    private int BorrowedBlock => Math.Min(85,Echoes.Sum(e=>e.Block));
    private int BorrowedPower => Echoes.Count(e=>e.Power);
    private FinalePlan Reflection()
    {
        string names=string.Join("、",Echoes.Select(e=>e.Name));
        if(names.Length>13)names=names[..12]+"…";
        string title=names!=""?"模仿"+names:_erased?"归火抹去了倒影的招式":"倒影正在观察你的招式";
        string fire=Choice==1?"下回合获得归火防御。":_erased?"已抹去第一招。":"归火可抹去第一招。";
        int extra=Echoes.Sum(e=>e.Hit);
        int block=BorrowedBlock+(Choice==1?20:0);
        string gain=(block>0?$"倒影获得 {block} 点格挡。":"")+(BorrowedPower>0?$"倒影获得 {BorrowedPower} 点力量。":"");
        return new(title,gain+fire,["保留营火的余烬","用余烬换取归火防御"],
            29+Math.Min(34,extra),1,"");
    }
    private void Learn(CardModel card)
    {
        var (hit,block)=_sample?.GetValueOrDefault(card)??default;
        _sample?.Remove(card);
        if(IsHearth(card)){_erased=true;return;}
        if(card.Type is not (CardType.Attack or CardType.Skill or CardType.Power))return;
        _book??=[];
        string id=card.Id.Entry;
        int count=_book.GetValueOrDefault(id)?.Count??0;
        int blade=hit>0?Math.Clamp(hit/2,8,25):card.Type==CardType.Attack?9:0;
        int armor=block>0?Math.Clamp(block,8,55):card.Type==CardType.Skill?10:0;
        _book[id]=new(card.Title,count+1,blade,armor,card.Type==CardType.Power);
    }
    private async Task Replay()
    {
        var plan=Reflection();
        int armor=BorrowedBlock;
        int power=BorrowedPower;
        if(Choice==1){_gift=Turn+1;armor+=20;}
        await Guard(armor);
        await Attack(plan);
        if(power>0 && Live)await PowerCmd.Apply<StrengthPower>(Context(),Creature,power,Creature,null);
        _ready=_book?.OrderByDescending(p=>p.Value.Count).ThenBy(p=>p.Key,StringComparer.Ordinal)
            .Take(3).Select(p=>p.Value).ToArray();
        _erased=false;
    }

    public override async Task AfterAddedToRoom()
    {
        await base.AfterAddedToRoom();
        if(Index==6 && Live)await Constructs.Grant(Creature);
    }
    public override decimal ModifyDamageMultiplicative(Creature? target,decimal amount,ValueProp props,
        Creature? dealer,CardModel? cardSource,CardPlay? cardPlay)
    {
        if(target!=Creature || dealer?.Player==null || !Live)return 1m;
        if(Index==5 && cardSource!=null && _future==cardSource && Turn>_heldTurn)return 2.7m;
        if(Index==4 && Layers<3 && Choice==1)return .5m;
        if(Index==6 && Volley && Module==1 && Choice==1 && !_cracked && props.HasFlag(ValueProp.Move))return 1.25m;
        if(Exposed && props.HasFlag(ValueProp.Move))return 1.25m;
        return 1m;
    }

    public override Task AfterDamageReceived(PlayerChoiceContext ctx,Creature target,DamageResult result,
        ValueProp props,Creature? dealer,CardModel? source)
    {
        if(!Live)return Task.CompletedTask;
        if(_recording && dealer==Creature && target.Player!=null && props.HasFlag(ValueProp.Move))
            _blood+=result.UnblockedDamage;
        if(target!=Creature || dealer?.Player==null)return Task.CompletedTask;
        int n=result.UnblockedDamage;
        bool strike=source?.Type==CardType.Attack && props.HasFlag(ValueProp.Move) && n+result.BlockedDamage>0;
        switch(Index)
        {
            case 0 when Volley && Choice==1 && strike:_scent=Math.Min(2,_scent+1);break;
            case 3 when Choice==2 && (!_sealed || Accessible):_rivet+=n;break;
            case 5 when strike && !_set && !Half:
                if(Choice==0)_wrist=Math.Min(3,_wrist+1);
                if(Choice==1)_reverse=true;
                break;
            case 6 when Volley && Module==2 && Choice==1:_impact+=n;break;
        }
        Refresh();
        return Task.CompletedTask;
    }
    public override Task AfterDamageGiven(PlayerChoiceContext ctx,Creature? dealer,DamageResult result,
        ValueProp props,Creature target,CardModel? card)
    {
        if(Index==7 && card!=null && target==Creature && dealer?.Player!=null && Live)
        {
            _sample??=[];
            var old=_sample.GetValueOrDefault(card);
            _sample[card]=(old.Hit+result.BlockedDamage+result.UnblockedDamage,old.Block);
        }
        return Task.CompletedTask;
    }
    public override Task AfterBlockGained(Creature creature,decimal amount,ValueProp props,CardModel? card)
    {
        if(Index==7 && card!=null && creature.Player!=null && Live)
        {
            _sample??=[];
            var old=_sample.GetValueOrDefault(card);
            _sample[card]=(old.Hit,old.Block+(int)amount);
        }
        return Task.CompletedTask;
    }
    public override Task AfterBlockBroken(PlayerChoiceContext ctx,Creature target,Creature? breaker)
    {
        if(Index==6 && target==Creature && Volley && Module==1 && breaker!=null && Live)
        {
            _cracked=true;
            Refresh();
        }
        return Task.CompletedTask;
    }
    public override async Task AfterCardDrawn(PlayerChoiceContext ctx,CardModel card,bool fromHandDraw)
    {
        if(Index!=4 || !fromHandDraw || Layers<2 || _cut>=3 || _crowned==Turn || !Live)return;
        _crowned=Turn;
        Announce("琥珀王冠将「"+card.Title+"」放入弃牌堆。");
        await CardPileCmd.Add(card,PileType.Discard);
    }
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if(!Live)return;
        if(Index==1 && Turn>=5 && !_below)await Submerge();
        if(Index==4 && Shown && Active>0 && play.Card.Type==CardType.Attack)
        {
            Announce(Robes[_cut]+"已被击碎。");
            _cut++;
        }
        if(Index==5 && _future==play.Card)_future=null;
        if(Index==7)Learn(play.Card);
        Refresh();
    }
    public override async Task AfterPlayerTurnStart(PlayerChoiceContext ctx,Player player)
    {
        if(Index!=7 || !Live || _gift!=Turn || !player.Creature.IsAlive)return;
        var card=CombatState.CreateCard(ModelDb.Card<WanderDefend>(),player);
        card.AddKeyword(ExpeditionKeywords.Hearthward);
        card.AddKeyword(CardKeyword.Ethereal);
        card.AddKeyword(CardKeyword.Exhaust);
        await CardPileCmd.AddGeneratedCardToCombat(card,PileType.Hand,player);
    }
}

[HarmonyPatch]
internal static class GateHourglass
{
    [HarmonyPrefix,HarmonyPriority(Priority.First),HarmonyPatch(typeof(CardModel),nameof(CardModel.OnPlayWrapper))]
    private static bool Delay(CardModel __instance,PlayerChoiceContext choiceContext,Creature? target,
        bool isAutoPlay,ResourceInfo resources,ref Task __result)
    {
        if(isAutoPlay || EngineSession.Current is not {IsFinale:true,IsReplica:false} ||
            __instance.Owner.Creature.GetPower<SfLag>()!=null ||
            __instance.CombatState?.Enemies.Select(c=>c.Monster).OfType<SfGate>().FirstOrDefault() is not {} gate ||
            !gate.HoldNext(__instance))return true;
        __result=Hold(__instance,choiceContext,target,resources);
        return false;
    }
    private static async Task Hold(CardModel card,PlayerChoiceContext ctx,Creature? target,ResourceInfo resources)
    {
        var owner=card.Owner.Creature;
        await CardPileCmd.AddDuringManualCardPlay(card);
        await PowerCmd.Apply<SfPending>(ctx,owner,1,owner,null);
        owner.GetPower<SfPending>()!.Queue.Add((card,target,resources));
    }
}
