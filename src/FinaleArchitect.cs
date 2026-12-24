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

public sealed class SfArchitect : FinaleBoss
{
    protected override int Index => 8;
    public override int MinInitialHp => 14076;
    private const int MouthHp=423, MortarHp=304, HatchSegment=110, HatchHp=3*HatchSegment;
    private const int ReturnShot=101, WallBreak=258, GiantBreak=515, FlagHit=386, RigHit=423;
    protected override int TacticForm => _hand ? 17 : Editing ? 18 : 16;
    protected override int TacticTurn => _hand ? 1+System.Numerics.BitOperations.PopCount((uint)_erased)
        : Editing ? Turn-_editStart+1 : Turn;
    private const int HandHp=4968;
    public override int[] Scenery() => _hand ? EngineSession.Current?.GateOrder??[] : Editing && _mortar>0 ? [_mortar,MortarHp] : !Drafting ? [] : Turn==1 ? [_mouth,MouthHp]
        : DrawingTurn ? [_left,_right,PageHp] : [_hatch,HatchHp];
    protected override int Visual => _hand ? 17 : 16;
    private static bool Host => EngineSession.Current is {IsReplica:false,IsArchitect:true};
    private static bool Adventurer(Player player) => EngineSession.Current?.IsCompanion(player)==false;
    private IEnumerable<Player> Party => CombatState.Players.Where(p=>p.Creature.IsAlive && Adventurer(p));
    private bool _hand,_crossing;
    private int _rising;
    private int _overkill;
    private int _editStart;
    private bool Editing => !_hand && _editStart>0 && Turn>=_editStart;
    private bool Drafting => !_hand && _editStart==0;
    private bool Boundary => Creature.CurrentHp*100<=Creature.MaxHp*65;
    private static PlayerChoiceContext Context() => new ThrowingPlayerChoiceContext();
    private Task Buff<T>(Creature target,int n) where T:PowerModel =>
        PowerCmd.Apply<T>(Context(),target,n,Creature,null);
    private static async Task Block(Creature target,int amount)
    {
        if (amount>0 && target.IsAlive) await CreatureCmd.GainBlock(target,amount,ValueProp.Unpowered,null);
    }

    // No permanent card or run state is touched. One ledger per actual player,
    // including late reinforcements. Only a new full player turn arms counters.
    private sealed class Ledger
    {
        internal int ReadyTurn,Played,WallTurn,CopyTurn,ProtectedTurn;
        internal CardModel? Last;
        internal List<CardModel>? Bricked;
        internal bool Rekindled;
    }
    private Dictionary<Player,Ledger>? _ledgers;
    private Ledger Book(Player p)
    {
        _ledgers??=new();
        if (!_ledgers.TryGetValue(p,out var data)) _ledgers[p]=data=new();
        return data;
    }
    private Ledger? Read(Player p) => _ledgers?.GetValueOrDefault(p);
    private bool Ready(Player p) => Read(p)?.ReadyTurn==Turn;

    public override FinalePlan BasePlan() => _hand ? Erasure() : Editing ? Revision() : Drawing();

    protected override async Task Resolve()
    {
        if (!Host || !Creature.IsAlive || _crossing) return;
        if (_hand) await EraseDoor();
        else if (Editing) await Enforce();
        else
        {
            await Construct();
            if (!_hand && Creature.IsAlive && Boundary)
            {
                _editStart=Turn+1;
                _mouth=_hatch=_turret=0;
                _spring=false;
                await ClearLag();
                Announce("建筑师开始校订，每条新规则会提前一轮公布。");
            }
        }
    }

    // I. Aiming at a drawing deals half damage to the architect and applies
    // the full value to the drawing. Once one page tears, the other is pinned.
    private static readonly (string Left,string Right)[] Paper=[
        ("密林","暗港"),("腐败荒原","巢穴"),("星界坟场","构装体工厂"),("灼热沙漠","先古遗迹")];
    private const int PageHp=377;
    private int _mouth=MouthHp,_left=PageHp,_right=PageHp,_hatch,_turret;
    private bool _spring;
    private int Pair => Math.Max(0,(Turn-2)/2)%4;
    private bool DrawingTurn => Turn>=2 && Turn%2==0;
    private bool Both => _left>0 && _right>0;
    private bool Aiming => Drafting && Choice>0 && (Turn==1 ? _mouth>0 : DrawingTurn ?
        Both : Pair==1 && _hatch>0);
    private FinalePlan Drawing()
    {
        if (Turn==1)
            return _mouth>0
                ? new("起稿 · 会攻击的墙","攻击墙上的嘴时，建筑师只受到一半伤害。打破嘴可以阻止啃咬。",["攻击建筑师","攻击墙上的嘴"],13,3,"earth")
                : new("墙上的嘴被打破了","墙无法再啃咬玩家。建筑师改用笔攻击。",["攻击建筑师"],24);
        var (left,right)=Paper[Pair];
        if (DrawingTurn)
        {
            string tell=Pair switch
            {
                0=>Both?$"下轮巨浪造成{AttackValue(74)}点伤害。":_left>0?$"下轮改为{AttackValue(47)}点风属性伤害。":$"下轮改为{AttackValue(47)}点水属性伤害。",
                1=>Both?"下轮会孵化3只追兵。":"下轮不会孵化追兵。",
                2=>Both?"未挡住的攻击会造炮，最多3门。":_right>0?"下轮架设1门炮。":"下轮不会架设炮台。",
                _=>Both?"下轮首张牌推迟一轮生效两次。":_left>0?"下轮首张牌推迟一轮生效。":"下轮首张牌生效两次。"
            };
            string[] options=Both ? ["攻击建筑师",$"撕毁{left}图纸",$"撕毁{right}图纸"] : ["攻击建筑师"];
            string detail=Both ? "只能撕毁一张图纸。" : (_left>0?left:right)+"图纸已固定，无法撕毁。";
            return Pair switch
            {
                0=>new("风暴图纸",detail+tell,options,8,5,Both?"water+wind":_left>0?"wind":"water"),
                1=>new("尸茧图纸",detail+tell,options,19,2,_left>0?"doom":"poison"),
                2=>new("炮台图纸",detail+tell,options,10,4,_left>0?"light+dust":"volt"),
                _=>new("倒影图纸",detail+tell,options,37,1,_left>0?"earth":"dark")
            };
        }
        return Pair switch
        {
            0=>new("施工 · 巨浪",Both ? "两张图纸同时生效，巨浪造成额外伤害。" : "你撕毁了一张图纸，巨浪的伤害降低。",
                ["攻击建筑师"],Both?74:47,1,_right>0?"water":"wind"),
            1=>new("施工 · 孵化",_hatch>0?$"对虫茧每造成{HatchSegment}点伤害，就会少孵化1只追兵。":"没有追兵孵化。",
                _hatch>0?["攻击建筑师","攻击虫茧"]:["攻击建筑师"],12,3+(_hatch+HatchSegment-1)/HatchSegment,_left>0?"doom":"poison"),
            2=>new("施工 · 装配臂",_turret==0?"没有可用的炮台。":RedirectCannon ?
                $"消耗1颗蓝星，炮台对建筑师造成{_turret*ReturnShot}点伤害。" : $"炮台额外攻击{_turret}次。可以消耗1颗蓝星让炮台反击建筑师。",
                _turret>0?["攻击建筑师","消耗1颗蓝星反转炮台"]:["攻击建筑师"],13,3+(RedirectCannon?0:_turret),"light+dust"),
            _=>new("施工 · 倒悬泉眼",Both ? "本轮手动打出的第一张牌立即支付费用，下轮生效两次。":
                _left>0 ? "本轮手动打出的第一张牌立即支付费用，下轮生效。" : "本轮打出的第一张牌生效两次。",
                ["攻击建筑师"],44,1,"earth+dark")
        };
    }

    private bool RedirectCannon => Choice==1 && _turret>0 && Hero.PlayerCombatState?.Stars>0;
    private int _pierces;
    private async Task Construct()
    {
        var plan=Drawing();
        _pierces=0;
        if (Turn==1)
        {
            if (_mouth>0) await Guard(34);
            await Hit(plan);
            return;
        }
        if (DrawingTurn)
        {
            await Hit(plan);
            if (_hand || !Creature.IsAlive || Boundary) return;
            if (Pair==1) _hatch=Both?HatchHp:0;
            if (Pair==2 && _right>0) _turret=_left>0?Math.Min(3,_pierces):1;
            if (Pair==3)
            {
                _spring=_right>0;
                if (_left>0)
                    foreach (var p in Party.ToArray())
                    {
                        await Buff<SfLag>(p.Creature,1);
                        (_lagOwners??=[]).Add(p);
                    }
            }
        }
        else
        {
            if (Pair==2 && RedirectCannon)
            {
                await PlayerCmd.LoseStars(1,Hero);
                await Hurt(_turret*ReturnShot);
            }
            if (!_hand && Creature.IsAlive) await Hit(plan);
            if (Pair==3)
            {
                // A paid, delayed card is still owed its replay next turn.
                if (_spring && _left>0)
                {
                    _echoPending=Turn+1;
                    _reflections=[];
                    foreach (var p in Party)
                        if (p.Creature.GetPower<SfPending>()?.Queue.FirstOrDefault().Card is {} card)
                            _reflections.Add(card);
                }
                _spring=false;
                await ClearLag();
            }
            _hatch=_turret=0;
            _left=_right=PageHp;
        }
    }

    private int _echoPending;
    private HashSet<Player>? _lagOwners;
    private async Task ClearLag()
    {
        if (_lagOwners==null) return;
        foreach (var p in _lagOwners)
            if (p.Creature.IsAlive && p.Creature.GetPower<SfLag>() is {} lag) await PowerCmd.Decrement(lag);
        _lagOwners.Clear();
    }
    private Task Hit(FinalePlan plan) => Strike(plan.Damage,plan.Hits,plan.Element);

    public override decimal ModifyDamageMultiplicative(Creature? target,decimal amount,ValueProp props,
        Creature? dealer,CardModel? card,CardPlay? play) =>
        Host && target==Creature && Aiming && dealer?.Player!=null && props.HasFlag(ValueProp.Move) ? 0.5m : 1m;

    public override async Task AfterDamageGiven(PlayerChoiceContext ctx,Creature? dealer,DamageResult result,
        ValueProp props,Creature target,CardModel? card)
    {
        if (!Host || _crossing) return;
        if (dealer==Creature && result.UnblockedDamage>0 && target.Player!=null && props.HasFlag(ValueProp.Move))
            _pierces++;
        if (target!=Creature) return;
        if (result.WasTargetKilled) _overkill=Math.Max(_overkill,result.OverkillDamage);
        if (!Creature.IsAlive || dealer?.Player==null || !props.HasFlag(ValueProp.Move)) return;
        int dealt=result.UnblockedDamage+result.BlockedDamage;
        if (dealt<=0) return;
        if (Aiming)
        {
            int n=2*dealt;
            if (Turn==1) _mouth=Math.Max(0,_mouth-n);
            else if (!DrawingTurn) _hatch=Math.Max(0,_hatch-n);
            else if (Choice==1) _left=Math.Max(0,_left-n);
            else _right=Math.Max(0,_right-n);
            if(Turn==1 && _mouth==0)FracturePart(0,"墙上的嘴");
            else if(Turn>1 && !DrawingTurn && _hatch==0)FracturePart(1,"虫茧");
            else if(DrawingTurn && !Both)FracturePart(2+Pair,
                (_left==0?Paper[Pair].Left:Paper[Pair].Right)+"图纸");
        }
        if (Law(1) && _mortar>0)
        {
            _mortar=Math.Max(0,_mortar-dealt);
            if (_mortar==0) { FracturePart(6,"封牌墙"); await FreeWall(WallBreak,false); }
        }
        Refresh();
    }

    // II. One forecast round followed by two rounds under the same rule.
    // The key belongs to the whole party, and stays inserted until expiry.
    private static readonly string[] Clauses=["提前交工","砌墙","复写","改道"];
    private static readonly string[] Forecast=[
        "任一玩家打出第3张牌后，建筑师立即攻击。",
        "每人的第一张牌会被封入墙内。打破墙可取回。",
        "双方每轮的第一次攻击会重复一次。",
        "双方有一半格挡推迟到下轮获得。"];
    private static readonly string[] Keys=[
        "逆生鹿角","零号机的停机栓","巨人的最后一搏","尚未孵化的王印",
        "正午的影子","空白判印","倒鸣钟舌","先子星的归航坐标"];
    private int Window => (Turn-_editStart)/3;
    private int Clause => Window%4;
    private int Age => (Turn-_editStart)%3;
    private bool Law(int i) => Editing && Age>0 && Clause==i;
    private int _spent,_keySlot=-1,_keyWindow=-1,_wallKey=-1;
    private int Key => _keyWindow==Window?_keySlot:-1;
    private bool Used(int i) => (_spent & (1<<i))!=0;
    private int[] Available => Key>=0 ? [] :
        Enumerable.Range(2*Clause,2).Where(i=>!Used(i)).ToArray();
    private int _earlyShot,_mortar,_echo,_echoTurn;
    private int EarlyLimit => Key==0?6:3;
    private Task? _interaction;
    private string[] KeyOptions()
    {
        if (Key>=0) return ["已使用"+Keys[Key]];
        return ["保留门钥",..Available.Select(i=>"使用"+Keys[i])];
    }

    private FinalePlan Revision()
    {
        string tail=_echoTurn==Turn ? $"另有{AttackValue(_echo)}点追击伤害。" : "";
        if (Age==0)
            return new("下轮 · "+Clauses[Clause],Forecast[Clause]+"持续两轮。"+tail,["查看下轮规则"],42,1,"earth");
        string[] choices=KeyOptions();
        string title=$"{Clauses[Clause]} · 第 {Age} 轮";
        if (Clause==0)
        {
            if (_earlyShot==Turn) return new(title,"建筑师已提前攻击，本轮不会再次出手。",["继续出牌"]);
            int n=Party.Select(p=>Ready(p)?Read(p)!.Played:0).DefaultIfEmpty().Max();
            string detail=Key switch
            {
                0=>"有人打满6张牌时提前攻击，否则正常出手。",
                1=>"有人打满3张牌，攻击就会反弹给建筑师。",
                _=>"有人打满3张牌时提前攻击，否则正常出手。"
            };
            return new(title,$"最多已打出{n}张牌。"+detail,
                choices,Age==1?46:68,1,"earth");
        }
        if (Clause==1)
        {
            string state=IsBroken(6)?"封牌墙已被摧毁，修复前不能封牌。":_mortar>0?$"墙还剩{_mortar}点生命。":"每人的第一张牌将封入墙中。";
            string effect=Key switch
            {
                2 or 3 when _wallKey==Window=>"门钥已用过，之后要自己打破墙。",
                2=>$"拆墙将对建筑师造成{GiantBreak}点伤害。",
                3=>"下一堵墙里的牌将生成两张免费副本。",
                _=>$"打破墙可取回卡牌并造成{WallBreak}点伤害。"
            };
            return new(title,state+effect,
                choices,Age==1?21:15,Age==1?2:3,"earth");
        }
        if (Clause==2)
            return new(title,(Key switch
            {
                4=>"第一张攻击牌生效两次，敌人的第二击推迟到下轮。",
                5=>"第一张攻击牌生效两次，敌人的第二击已取消。",
                _=>"双方的第一次攻击都会生效两次。"
            })+tail,
                choices,Age==1?30:35,Key is 4 or 5?1:2,"light");
        string block=Key switch
        {
            6=>"双方立即获得全部格挡。建筑师获得58点格挡。",
            7=>$"你下轮获得{Owed(Hero.Creature)}点格挡，另从建筑师处得到29点。",
            _=>$"你有{Owed(Hero.Creature)}点格挡推迟到下轮。建筑师先获得29点。"
        };
        return new(title,block+tail,
            choices,Age==1?43:69,1,"dark");
    }

    protected override void OnChosen(int i)
    {
        if (!Host || !Editing || Age==0 || i<=0 || Key>=0 || _earlyShot==Turn) return;
        var available=Available;
        if (i>available.Length) return;
        _keyWindow=Window;
        _keySlot=available[i-1];
        _spent|=1<<_keySlot;
        Announce("已使用"+Keys[_keySlot]);
        if (Key is 2 or 3 && _mortar>0) _interaction=ApplyWallKey();
        if (Key==6) _interaction=ReturnBlock(null,true);
    }

    private async Task Enforce()
    {
        if (_interaction!=null) { await _interaction; _interaction=null; }
        if (_hand || !Creature.IsAlive) return;
        var plan=Revision();
        if (_echoTurn==Turn)
        {
            _echoTurn=0;
            await Strike(_echo,1,"light");
            if (_hand || !Creature.IsAlive) return;
        }
        if (Age==0) { await Guard(42); await Hit(plan); return; }
        if (Law(0) && _earlyShot==Turn) return;
        if (Law(3)) await Guard(58);
        if (Law(2) && Key==4)
        {
            _echo=plan.Damage;
            _echoTurn=Turn+1;
        }
        await Hit(plan);
        if (Law(1) && Age==2) await FreeWall(0,false);
    }

    public override int ModifyCardPlayCount(CardModel card,Creature? target,int playCount)
    {
        if (!Host || !Creature.IsAlive || _hand) return playCount;
        if (_echoPending==Turn && _reflections?.Contains(card)==true) return playCount+1;
        if (!Ready(card.Owner) || Read(card.Owner)!.CopyTurn==Turn) return playCount;
        if (Law(2) && card.Type==CardType.Attack || Drafting && _spring && _left==0) return playCount+1;
        return playCount;
    }

    private HashSet<CardModel>? _reflections;
    public override Task BeforeCardPlayed(CardPlay play)
    {
        if (!Host || !Ready(play.Player) || !play.IsFirstInSeries) return Task.CompletedTask;
        if (Law(2) && play.Card.Type==CardType.Attack || Drafting && _spring && _left==0)
            Book(play.Player).CopyTurn=Turn;
        _reflections?.Remove(play.Card);
        return Task.CompletedTask;
    }

    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if (!Host || !Adventurer(play.Player) || !play.IsLastInSeries) return;
        var p=play.Player;
        var book=Book(p);
        book.Last=play.Card;
        if (!Ready(p) || !Editing || !Creature.IsAlive || _crossing || play.IsAutoPlay) return;
        book.Played++;
        if (Law(0) && _earlyShot!=Turn && book.Played>=EarlyLimit)
        {
            var plan=Revision();
            _earlyShot=Turn;
            if (Key==1)
            {
                Announce("停机栓把攻击反弹给了建筑师。");
                await Hurt((plan.Damage*46+5)/10);
            }
            else
            {
                Announce("建筑师提前攻击！");
                await Hit(plan);
            }
        }
        if (Law(1) && !IsBroken(6) && book.WallTurn!=Turn && play.Card.Pile?.Type==PileType.Play)
        {
            book.WallTurn=Turn;
            (book.Bricked??=[]).Add(play.Card);
            await CardPileCmd.Add(play.Card,PileType.Exhaust);
            _mortar=Math.Max(_mortar,MortarHp);
            Announce(play.Card.Title+"已封入墙内");
            if (Key is 2 or 3 && _wallKey!=Window) await ApplyWallKey();
        }
        Refresh();
    }

    private static async Task ReturnCard(CardModel card)
    {
        if (card.Owner.Creature.IsAlive && card.Pile?.Type==PileType.Exhaust)
            await CardPileCmd.Add(card,PileType.Hand);
    }

    private static async Task GiftCopy(CardModel card,bool free)
    {
        if (!card.Owner.Creature.IsAlive || card.CombatState==null) return;
        var copy=card.CreateClone();
        if (free)
        {
            copy.SetToFreeThisTurn();
            if (!copy.Keywords.Contains(CardKeyword.Ethereal)) copy.AddKeyword(CardKeyword.Ethereal);
            if (!copy.Keywords.Contains(CardKeyword.Exhaust)) copy.AddKeyword(CardKeyword.Exhaust);
        }
        await CardPileCmd.AddGeneratedCardToCombat(copy,PileType.Hand,card.Owner);
    }

    private Task ApplyWallKey()
    {
        _wallKey=Window;
        return FreeWall(Key==2?GiantBreak:0,Key==3);
    }

    private async Task FreeWall(int rebound,bool hatch)
    {
        _mortar=0;
        if (_ledgers==null) return;
        foreach (var book in _ledgers.Values.ToArray())
        {
            if (book.Bricked is not {} cards) continue;
            book.Bricked=null;
            foreach (var card in cards)
            {
                await ReturnCard(card);
                if (hatch)
                {
                    await GiftCopy(card,true);
                    await GiftCopy(card,true);
                }
            }
        }
        if (rebound>0 && !_hand && !_crossing && Creature.IsAlive)
        {
            Announce($"墙被打破，建筑师受到{rebound}点伤害。");
            await Hurt(rebound);
        }
    }

    // The engine also invokes its arithmetic hooks for previews. Only the
    // committed block event accrues debt. Repayment is not split a second time.
    private Dictionary<(Creature Target,int Due),int>? _credit;
    private int _paying;
    private int Owed(Creature owner) => _credit?.Where(pair=>pair.Key.Target==owner).Sum(pair=>pair.Value)??0;
    private bool Deferring(Creature target) => Host && Law(3) && Key!=6 && _paying==0 &&
        (target==Creature || target.Player!=null && Adventurer(target.Player));

    public override decimal ModifyBlockMultiplicative(Creature target,decimal block,ValueProp props,
        CardModel? card,CardPlay? play) => Deferring(target)?0.5m:1m;

    public override Task AfterBlockGained(Creature target,decimal amount,ValueProp props,CardModel? card)
    {
        if (Deferring(target) && amount>0)
        {
            var receiver=target==Creature && Key==7?Hero.Creature:target;
            _credit??=new();
            var when=(receiver,Turn+1);
            _credit[when]=_credit.GetValueOrDefault(when)+(int)(amount*2)-(int)amount;
        }
        return Task.CompletedTask;
    }

    private async Task ReturnBlock(CombatSide? side,bool immediate=false)
    {
        if (_credit==null || _credit.Count==0) return;
        _paying++;
        try
        {
            foreach (var (when,amount) in _credit.ToArray())
            {
                if (!immediate && (when.Due>Turn || when.Target.Side!=side)) continue;
                _credit.Remove(when);
                await Block(when.Target,amount);
            }
        }
        finally { _paying--; }
    }

    public override async Task AfterSideTurnStart(CombatSide side,IReadOnlyList<Creature> participants,ICombatState state)
    {
        if (Host && Creature.IsAlive) await ReturnBlock(side);
    }
    public override Task BeforeSideTurnStart(PlayerChoiceContext ctx,CombatSide side,
        IReadOnlyList<Creature> participants,ICombatState state)
    {
        if (Host && side==CombatSide.Player)
            foreach (var p in Party)
            {
                var book=Book(p);
                book.ReadyTurn=Turn;
                book.Played=0;
            }
        return Task.CompletedTask;
    }

    // III. The recorded gate order is also the default if no door is chosen.
    // Erasing a door automatically uses its single-round weapon. These are
    // intentionally independent of keys already spent during the revisions.
    private static readonly string[] Doors=["密林","暗港","腐败荒原","星界坟场","巢穴","灼热沙漠","构装体工厂","先古遗迹"];
    private int _erased;
    private bool Closing => _erased==255;
    private int[] Remaining()
    {
        var order=EngineSession.Current?.GateOrder??[];
        return order.Concat(Enumerable.Range(0,8)).Distinct()
            .Where(i=>i is >=0 and <8 && (_erased & (1<<i))==0).ToArray();
    }
    private int SelectedDoor
    {
        get
        {
            var order=Remaining();
            return order.Length==0 ? -1 : order[Choice>=0 && Choice<order.Length?Choice:0];
        }
    }
    private FinalePlan Erasure()
    {
        var options=Remaining().Select(i=>"抹去"+Doors[i]+"之门").ToArray();
        string count=$"剩余{options.Length}扇门。";
        return SelectedDoor switch
        {
            0=>new("拆除 · 万箭齐发",count+$"沾血猎旗让全部风矢转向执笔之手，造成{FlagHit}点伤害。",options),
            1=>new("拆除 · 海潮吞灯",count+"船锚先给每名玩家26点格挡。",options,23,3,"water+dark"),
            2=>new("拆除 · 送葬",count+"遗骨渡船先为每名玩家回复22点生命。",options,64,1,"doom"),
            3=>new("拆除 · 救生舱",count+"救生舱替所有玩家挡下本轮齐射。",options),
            4=>new("拆除 · 千代王衣",count+"琥珀王衣先给每名玩家34点格挡。",options,13,5,"poison+earth"),
            5=>new("拆除 · 正午坠落",count+$"沙漏将原本{AttackValue(78)}点的伤害减半。",options,39,1,"fire+earth"),
            6=>new("拆除 · 尖塔倾覆",count+$"装配臂先对执笔之手造成{RigHit}点伤害。",options,19,3,"volt"),
            7=>new("拆除 · 门内人",count+"每人先回复12点生命并获得18点格挡。",options,20,3,"dark"),
            _=>new("封顶","这是最后一轮。回合结束时所有玩家都会阵亡，格挡与归火均无效。",["击败执笔之手"])
        };
    }


    public override string Explain(int option)
    {
        if (option<0) return "";
        if (_hand) return EraseChoice(option);
        if (Editing) return ClauseChoice(option);
        if (Turn==1)
        {
            if (_mouth<=0) return "墙上的嘴已被打破，无法再啃咬。建筑师不会获得34点格挡，改用笔对每位玩家发动一次攻击。";
            return option==0
                ? "对建筑师造成全部伤害，墙上的嘴不会受伤。若这张嘴没有被打破，建筑师先获得34点格挡，再对每位玩家攻击3次。"
                : $"攻击时建筑师只受到一半伤害。再对墙上的嘴造成{_mouth}点伤害，就能阻止建筑师获得34点格挡，并将啃咬改为一次{AttackValue(24)}点的攻击。";
        }
        if (DrawingTurn)
        {
            if (!Both) return $"{(_left>0?Paper[Pair].Left:Paper[Pair].Right)}图纸已经固定，不能再撕毁。你的攻击对建筑师造成全部伤害。";
            if (option==0) return Pair switch
            {
                0=>$"对建筑师造成全部伤害。保留两张图纸会让本轮攻击同时降低你的敏捷和下一次格挡。下轮巨浪对每位玩家造成{AttackValue(74)}点水属性伤害。",
                1=>"对建筑师造成全部伤害。保留两张图纸会让3只追兵在下轮孵化，各攻击一次。下轮打破虫茧可以阻止孵化。",
                2=>$"对建筑师造成全部伤害。保留两张图纸时，本轮每次未挡住的攻击都会造出一门炮，最多3门。下轮每门炮额外造成{AttackValue(13)}点伤害。",
                _=>"对建筑师造成全部伤害。保留两张图纸会推迟下轮手动打出的第一张牌。该牌立即支付费用，再下一轮生效两次。目标死亡则失效。"
            };
            string cost=$"选择后，建筑师只受到一半伤害。再造成{(option==1?_left:_right)}点伤害可撕毁这张图纸，另一张不能再撕毁。";
            return cost+((Pair,option) switch
            {
                (0,1)=>$"移除风属性，下轮巨浪的水属性伤害从{AttackValue(74)}点降至{AttackValue(47)}点。",
                (0,_)=>$"移除水属性，下轮对每位玩家造成{AttackValue(47)}点风属性伤害。",
                (1,1)=>"取消追兵和虫茧。这两轮的攻击都只造成毒属性伤害。",
                (1,_)=>$"取消追兵和虫茧。下轮攻击每位玩家3次，每次造成{AttackValue(12)}点灾厄伤害。",
                (2,1)=>"本轮改为雷属性攻击，下轮只剩一门炮，可以消耗蓝星使其转向。",
                (2,_)=>"本轮保留光与星尘属性攻击，下轮不再有炮台追加攻击。",
                (3,1)=>"取消延迟效果。下轮打出的第一张牌立即生效两次。",
                _=>"取消重复效果。下轮手动打出的第一张牌照常付费，推迟一轮生效。"
            });
        }
        return Pair switch
        {
            0=>"巨浪已形成，无法再削弱。攻击建筑师可造成全部伤害。结束回合前记得获得足够的格挡。",
            1 when option==1=>$"攻击虫茧时，建筑师只受到一半伤害。再造成{(_hatch-1)%HatchSegment+1}点伤害可阻止一只追兵孵化，减少一次攻击。全部击破后仍有3次攻击。",
            1 when _hatch>0=>$"对建筑师造成全部伤害，虫茧不会受损。每只孵化的追兵会对每位玩家额外造成{AttackValue(12)}点伤害。",
            1=>"没有追兵孵化，你可以全力攻击建筑师。建筑师仍会对每位玩家发动3次攻击。",
            2 when option==1 && Hero.PlayerCombatState?.Stars>0=>$"结束回合时消耗1颗蓝星，取消{_turret}次炮击，并对建筑师造成{_turret*ReturnShot}点伤害。届时蓝星不足，炮台仍会攻击玩家。",
            2 when option==1=>"现在没有蓝星。结束回合时若有蓝星，自动消耗1颗让炮台攻击建筑师。否则炮台仍会攻击玩家。",
            2 when _turret>0=>$"你可以攻击建筑师并保留蓝星。炮台会对每位玩家额外攻击{_turret}次，每次造成{AttackValue(13)}点伤害。",
            2=>"炮台没有建成，无需消耗蓝星。你可以攻击建筑师，建筑师仍会对每位玩家发动3次攻击。",
            _ when Both=>"你本轮手动打出的第一张牌立即支付费用并锁定目标，下轮生效两次。原目标死亡则这张牌失效。",
            _ when _left>0=>"你本轮手动打出的第一张牌立即支付费用，下轮生效。原目标死亡则这张牌失效。其他牌不受影响。",
            _=>"你本轮打出的第一张牌生效两次，只需支付一次费用。后续卡牌照常生效。"
        };
    }

    private string ClauseChoice(int option)
    {
        if (Age==0) return "这是提前预告，本轮仍按正常规则出牌。"+Forecast[Clause]+"下一轮开始生效，持续两轮，届时可消耗门钥改写。";
        if (Law(0) && _earlyShot==Turn) return "建筑师已经提前攻击，本轮不会再攻击。你可以继续出牌。";
        if (option==0 && Key<0)
            return Clause switch
            {
                0=>"每位玩家单独计数。一旦有人手动打出第3张牌，建筑师立即攻击所有玩家。若无人打满3张，建筑师在敌方回合正常攻击。",
                1=>$"每位玩家的第一张牌生效后会封入墙内。攻击建筑师也会损伤墙体。打破墙可以取回卡牌并对建筑师造成{WallBreak}点伤害，规则结束后也会归还卡牌。",
                2=>"每位玩家本轮的第一张攻击牌生效两次，建筑师也会重复攻击。先打出伤害最高的攻击牌可以获得更高收益。",
                _=>"双方每次只能立即获得一半格挡，剩余的一半在下一个己方回合开始时获得。"
            };
        int key=Key;
        if (key<0)
        {
            var list=Available;
            if (option<1 || option>list.Length) return "";
            key=list[option-1];
        }
        string cost=Key<0?"点选立刻消耗全队门钥，本场限一次。":"全队已使用这枚门钥，不能改选。";
        return cost+(key switch
        {
            0=>"本次规则生效期间，建筑师改为有人手动打完第6张牌后提前攻击。无人打满6张则正常攻击。",
            1=>"本次规则生效期间，提前攻击会反弹给建筑师。无人打满3张牌，则建筑师仍会正常攻击所有玩家。",
            2 when _wallKey==Window=>$"墙已拆除，建筑师受到{GiantBreak}点伤害。下一堵墙需要你自己打破。",
            2=>$"立即拆墙并取回卡牌，对建筑师造成{GiantBreak}点伤害。若还没有墙，则对下一堵墙生效一次。",
            3 when _wallKey==Window=>"你已经取回卡牌并获得了免费副本。下一堵墙需要你自己打破。",
            3=>"取回墙中每张牌，每张额外获得两张本轮免费副本。若还没有墙，则对下一堵墙生效一次。",
            4=>"每位玩家的第一张攻击牌仍会生效两次。建筑师的第二次攻击推迟一轮，与下轮攻击一起结算。",
            5=>"本次规则生效期间，每位玩家的第一张攻击牌仍会生效两次，建筑师则不会重复攻击。",
            6=>"双方立即获得被推迟的格挡。本次规则生效期间，双方之后获得的格挡也不再推迟。",
            _=>"本次规则生效期间，建筑师被推迟的格挡改为下一轮给你。你自己的格挡仍会推迟一半。"
        });
    }

    private string EraseChoice(int option)
    {
        if (Closing) return "这是最后一轮。必须在结束回合前击败执笔之手，否则所有玩家都会阵亡，无法格挡或归火。";
        var order=Remaining();
        if (option>=order.Length) return "";
        string price=order.Length==1 ? "抹去最后一扇门后，你还有一轮时间。" : "结束回合时抹去这扇门。";
        return price+(order[option] switch
        {
            0=>$"沾血猎旗将全部风矢引向执笔之手，造成{FlagHit}点伤害。所有玩家都不会受到这次攻击。",
            1=>$"船锚先给每人26点格挡。随后每人受到3次攻击，每次造成{AttackValue(23)}点水与暗属性伤害。完全挡住攻击可以避免潮湿和视野受限。",
            2=>$"渡船先给每人回复22点生命。随后每人受到{AttackValue(64)}点灾厄伤害。回复后的生命不会超过上限。",
            3=>"救生舱替每位玩家挡住整轮齐射。执笔之手不会受到反弹伤害，你可以趁机全力攻击。",
            4=>$"王衣先给每人34点格挡。随后每人受到5次攻击，每次造成{AttackValue(13)}点毒与土属性伤害。每次未完全挡住的攻击都会附加负面效果。",
            5=>$"沙漏将原本{AttackValue(78)}点的伤害减半。每人只会受到{AttackValue(39)}点火与土属性伤害，无法获得额外格挡。",
            6=>$"装配臂先对执笔之手造成{RigHit}点伤害。若它仍存活，每人会受到3次攻击，每次造成{AttackValue(19)}点雷属性伤害。",
            _=>$"泉水先为每人回复12点生命并给予18点格挡。随后每人受到3次攻击，每次造成{AttackValue(20)}点暗属性伤害。"
        });
    }

    private async Task EraseDoor()
    {
        if (Closing)
        {
            Announce("封顶。");
            await Pause(.65);
            if (!Host || !Creature.IsAlive) return;
            foreach (var p in Party.ToArray())
                if (p.Creature.IsAlive) await CreatureCmd.Kill(p.Creature,force:true);
            return;
        }
        int door=SelectedDoor;
        var plan=Erasure();
        if (door==3)
        {
            var session=EngineSession.Current;
            Announce("救援单位「已检测到生还者。」");
            await Pause(2.6);
            if (!Host || !Creature.IsAlive || EngineSession.Current!=session) return;
        }
        Announce(Doors[door]+" · "+plan.Detail);
        if (door==0) await Hurt(FlagHit);
        if (door==6) await Hurt(RigHit);
        if (!Creature.IsAlive) return;
        foreach (var p in Party.ToArray())
        {
            if (door is 1 or 4 or 7) await Block(p.Creature,door==1?26:door==4?34:18);
            if (door is 2 or 7) await CreatureCmd.Heal(p.Creature,door==2?22:12);
        }
        if (plan.Damage>0) await Hit(plan);
        // The final door's own attack still permits a hearthward resurrection.
        _erased|=1<<door;
        if (Closing) Announce("最后一扇门已消失。下一轮将发动封顶，届时无法归火。");
    }

    private bool CanRise(Creature target) => _hand && !Closing && target.Player is {} player
        && Adventurer(player) && Read(player)?.Rekindled!=true;

    public override bool ShouldDie(Creature target) =>
        !Host || (target==Creature ? _hand || _overkill>=HandHp : !CanRise(target));
    public override bool ShouldStopCombatFromEnding() => Host &&
        (_crossing || _rising>0 || !_hand && _overkill<HandHp && Creature.IsDead || _hand && !Closing &&
         CombatState.Players.Any(p=>p.Creature.IsDead && CanRise(p.Creature)));

    public override async Task AfterPreventingDeath(Creature target)
    {
        if (!Host) return;
        if (target==Creature && !_hand && !_crossing && _overkill<HandHp)
        {
            _crossing=true;
            try
            {
                // Keep the same room and creature, but retire the entire first
                // health bar. Only overkill wounds the hand on its first frame.
                Announce("胜　利");
                await Pause(.9);
                if (!Host) return;
                Announce("胜利　　作废。");
                await Pause(.85);
                if (!Host) return;
                await FreeWall(0,false);
                await ClearLag();
                await ReturnBlock(null,true);
                if (Creature.Block>0) Creature.LoseBlockInternal(Creature.Block);
                await CreatureCmd.SetMaxHp(Creature,HandHp);
                int life=HandHp-_overkill;
                await CreatureCmd.Heal(Creature,life);
                _hand=true;
                _echoTurn=0;
                Refresh();
                Announce(_overkill>0?$"执笔之手 · 裂伤 {HandHp-life}":"执笔之手 · 选择要抹去的门");
            }
            finally { _crossing=false; }
            return;
        }
        if (!CanRise(target) || target.Player is not {} player) return;
        var book=Book(player);
        book.Rekindled=true;
        book.ProtectedTurn=Turn;
        _rising++;
        try
        {
            Announce("涅奥「上次是我把你捞回来的。」");
            await Pause(.85);
            if (!Host) return;
            await CreatureCmd.Heal(target,Math.Min(34,target.MaxHp));
        }
        finally { _rising--; }
        Announce("「这次，你自己认得路了。」");
        if (book.Last is {} last)
        {
            if (last.Pile?.Type is PileType.Exhaust or PileType.Discard or PileType.Draw)
                await CardPileCmd.Add(last,PileType.Hand);
            else if (last.Pile?.Type!=PileType.Hand) await GiftCopy(last,false);
        }
    }

    // Waking in the middle of a volley should never cost the same player
    // their new life before they regain control.
    public override decimal ModifyDamageMultiplicativeLate(Creature? target,decimal amount,ValueProp props,
        Creature? dealer,CardModel? card,CardPlay? play) =>
        Host && _hand && dealer==Creature && target?.Player is {} p && Read(p)?.ProtectedTurn==Turn ? 0m : 1m;
}
