using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// The reflection has no Player seat. Snapshot the physical deck, including
// duplicate cards, printed upgrades and tier values. It must never run a
// Player-owned OnPlay against the real party or enqueue a player choice.
public abstract partial class SfGate
{
    private sealed class Copy(CardModel card,CardSpec? spec)
    {
        internal readonly string Name=card.Title;
        internal readonly string Id=card.GetType().Name;
        internal readonly string Art=card.PortraitPath;
        internal readonly CardType Type=card.Type;
        internal readonly bool All=card.TargetType==TargetType.AllEnemies;
        internal readonly bool Unplayable=card.Keywords.Contains(CardKeyword.Unplayable);
        internal readonly bool Exhaust=card.Keywords.Contains(CardKeyword.Exhaust) || card.Type==CardType.Power;
        internal readonly bool Ethereal=card.Keywords.Contains(CardKeyword.Ethereal);
        internal readonly bool X=card.EnergyCost.CostsX;
        internal readonly bool Plus=card.IsUpgraded;
        internal readonly int Tier=spec?.Tier??0;
        internal readonly int[] Stats=spec==null?[]:card.IsUpgraded?spec.Up:spec.Base;
        internal readonly int Cost=Math.Max(0,card.EnergyCost.GetWithModifiers((CostModifiers)0));
        internal readonly int Star=Math.Max(0,card.BaseStarCost);
        internal readonly EssenceSpec? Element=card is ElementCard ? EssenceSpec.Get(card.GetType().Name):null;
        internal readonly PowerModel? Imbuement=(card as ElementCard)?.Imbuement;
        private readonly Dictionary<string,int> _values=card.DynamicVars.ToDictionary(k=>k.Key,k=>(int)k.Value.BaseValue);
        internal int Get(string key)=>_values.GetValueOrDefault(key);
        // Lesson columns 12–14 can mean different things on every card.
        // Native variables are authoritative. The CSV is a fallback for
        // constants which the game normally keeps inside OnPlay.
        internal int Csv(int i)=>Stats.Length>i && !MentorStats.Known(Id)?Stats[i]:0;
        internal int Extra=>Csv(14);
        internal int Magic=>Get("MagicNumber");
        internal int Bonus;
        internal Copy Duplicate()=> (Copy)MemberwiseClone();
        internal int Damage=>Math.Max(Get("Damage"),Csv(1))+Bonus;
        internal int Hits=>Id switch
        {
            "WatcherFlyingSleeves"=>2,
            "WatcherRagnarok" or "WatcherTantrum"=>Math.Max(1,Magic),
            "Refract"=>Math.Max(1,Get("HitCount")),
            _=>Math.Max(1,Element?.Hits??Math.Max(Csv(2),Math.Max(Get("HitCount"),Get("Repeat"))))
        };
        internal int Block=>Get("Block");
        internal int Draw=>Id switch
        {
            "SfStep" or "SfDust" or "WatcherCutThroughFate"=>1,
            "WatcherEmptyMind" or "WatcherWheelKick"=>Magic,
            "Predator" or "HiddenDaggers" or "PactsEnd" or "ShadowStep" or "Vicious" or "DarkEmbrace"
                or "ToolsOfTheTrade" or "MachineLearning" or "Demesne"=>0,
            "BladeDance" or "CloakAndDagger" or "BladeOfInk" or "BladeSymphony" or "UpMySleeve"=>0,
            _=>Get("Cards")
        };
        internal int Daggers=>Id is "BladeDance" or "CloakAndDagger" or "BladeOfInk" or "BladeSymphony" or "UpMySleeve"
            ? Math.Max(Get("Cards"),Get("Shivs")) : Get("Shivs");
        internal string Reason(int energy,int stars)
        {
            if(Unplayable || Type is not (CardType.Attack or CardType.Skill or CardType.Power))return "无法打出";
            if(Star>stars)return "蓝星不足";
            if(Cost>energy || X && energy<1)return "能量不足";
            if(X && Id is not ("Whirlwind" or "Skewer" or "Tempest" or "Malaise" or "Cascade" or "Eradicate" or "Dirge" or "Brace" or "RepeatShot" or "HeavenlyDrill"))return "缺少职业资源";
            if(Id is "Blaze" or "Fade" or "Tank" or "Flanking" or "Concoct" or "DemonicShield" or "Sneaky")return "没有队友";
            if(Id=="Scavenge")return "没有可消耗的充能球";
            if(Id is "Friendship" or "RightHandHand" or "BoneShards" or "Spur")return "没有奥斯蒂";
            if(Get("OstyDamage")>0 || Get("Summon")>0)return "没有奥斯蒂";
            if(Get("Forge")>0)return "没有君王之剑";
            if(Id is "Monologue" or "Charge" or "ForegoneConclusion" or "Quasar" or "DecisionsDecisions" or "Reboot" or "Transfigure"
                or "Seance" or "CallOfTheVoid" or "Optimism" or "Convergence" or "Cacophony")return "需要职业专属牌堆";
            if(Get("AimPower")>0 || Get("VigorPower")>0 || Get("StrengthLoss")>0 || Get("StarsPerTurn")>0)return "";
            if(Id is "Malaise" or "PiercingWail" or "Uppercut" or "Expose" or "Mirage" or "StormOfSteel" or "Havoc"
                or "Accuracy" or "Afterimage" or "CalculatedGamble" or "DodgeAndRoll" or "ShadowStep" or "BulletTime"
                or "InfiniteBlades" or "Rage" or "Corruption" or "FeelNoPain" or "DarkEmbrace" or "WellLaidPlans"
                or "Shadowmeld" or "Nightmare" or "Cascade" or "Burst" or "OneTwoPunch" or "Aggression"
                or "Zap" or "Chill" or "DoubleEnergy" or "Chaos" or "Buffer" or "WatcherSpiritShield"
                or "WatcherScrawl_P" or "WatcherPressurePoints" or "WatcherWreathOfFlame")return "";
            if(Id is "SfGale" or "SfSac" or "BodySlam" or "DemonForm" or "Tempest" or "NoxiousFumes"
                or "ToolsOfTheTrade" or "MachineLearning" or "DeathMarch")return "";
            if(Element!=null || Damage>0 || Block>0 || Draw>0 || Daggers>0 || Get("Heal")>0 ||
               Get("Energy")>0 || Get("Stars")>0 || Get("StrengthPower")>0 || Get("DexterityPower")>0 ||
               Get("PoisonPower")>0 || Get("WeakPower")>0 || Get("VulnerablePower")>0 ||
               Get("ThornsPower")>0 || Get("PlatingPower")>0 || Get("DoomPower")>0)return "";
            return "倒影无法使用这项职业能力";
        }
    }
    private sealed class Mirror
    {
        internal readonly HashSet<Player> Contributors=[];
        internal readonly List<Copy> Draw=[],Discard=[],Hand=[],Exhaust=[],Next=[];
        internal readonly Stack<Copy> Top=new();
        internal readonly HashSet<Copy> Free=[],ForceExhaust=[],Replay=[];
        internal int Strikes,DrawCountAtStart,Trade;
        internal int Attacks,Skills,Drawn,NextEnergy,NextDraw,NextBlock,NextStars,StarsPerTurn,DrawPerTurn,EnergyPerTurn;
        internal int Aim,Vigor,DaggersPerTurn,DaggerDamage,BlockOnPlay,BlockOnExhaust,DrawOnExhaust,Rage;
        internal int Aggression,DoubleAttacks,DoubleSkills,Pressure;
        internal bool NoDraw,FreeAttack,FreeSkill,Retain,Corruption,DoubleBlock,NextDouble,DoubleDamage;
        internal int Price(Copy c)=>Free.Contains(c) || (c.Type==CardType.Skill && (FreeSkill || Corruption)) ||
            (c.Type==CardType.Attack && FreeAttack)?0:c.X?Energy:c.Id switch
            {
                "Stomp"=>Math.Max(0,c.Cost-Attacks),
                "Pinpoint"=>Math.Max(0,c.Cost-Skills),
                "Midnight"=>Math.Max(0,c.Cost-Exhaust.Count),
                _=>c.Cost
            };
        internal string Reason(Copy c)
        {
            if(Price(c)>Energy)return "能量不足";
            if(c.Id=="GrandFinale" && Draw.Count+Top.Count>0)return "抽牌堆未空";
            if(c.Id=="PactsEnd" && Exhaust.Count<c.Extra)return "消耗牌不足";
            if(c.Id=="ForgottenRitual" && Exhaust.Count==0)return "没有消耗牌";
            if(c.Id is "Nightmare" or "FiendFire" && Hand.Count<2)return "没有其他手牌";
            return c.Reason(c.X?Energy:Math.Max(c.Cost,Energy),Stars);
        }
        internal int Round,Energy,Stars,StrengthPerTurn,SwayPerTurn,PoisonPerTurn;
        internal int Played,Spent;
        internal string Summary="";
    }
#if FRONTIER_TEST
    internal static string MirrorAudit(CardModel model,CardSpec spec)
    {
        var card=model.ToMutable();
        Loadout.Configure(card,spec,false,false,false);
        return new Copy(card,spec).Reason(999,999);
    }
#endif
    private Mirror? _mirror;
    private static readonly (string Name,int Damage,int Hits,string Element)[] Passages=[
        ("密林 · 毒风",7,4,"poison+wind"),("暗港 · 暗潮",14,2,"water+dark"),
        ("腐败荒原 · 招魂",34,1,"dark+doom"),("星界坟场 · 舰炮",8,4,"light+dust"),
        ("巢穴 · 虫潮",11,3,"poison+earth"),("灼热沙漠 · 流火",35,1,"fire+earth"),
        ("构装体工厂 · 急冻放电",10,3,"ice+volt"),("先古遗迹 · 七元素",12,3,"")
    ];
    private static readonly string[] Spirits=["wind","fire","earth","water","ice","volt","dark"];
    private void MirrorDraw(int n,bool reshuffle)
    {
        var deck=_mirror!;
        while(n-->0 && !deck.NoDraw && deck.Hand.Count<10)
        {
            if(deck.Top.TryPop(out var next))
            {
                deck.Hand.Add(next);
                deck.Drawn++;
                continue;
            }
            if(deck.Draw.Count==0 && reshuffle)
            {
                deck.Draw.AddRange(deck.Discard);
                deck.Discard.Clear();
            }
            if(deck.Draw.Count==0)break;
            int i=RunRng.MonsterAi.NextInt(deck.Draw.Count);
            deck.Hand.Add(deck.Draw[i]);
            deck.Drawn++;
            deck.Draw.RemoveAt(i);
        }
    }
    private void PrepareMirror()
    {
        if(EngineSession.Current is not {IsReplica:false} session)return;
        var deck=_mirror??=new();
        foreach(var p in Players.Where(p=>!session.IsCompanion(p)))
        {
            if(!deck.Contributors.Add(p))continue;
            foreach(var card in p.Deck.Cards)
                if(!IsHearth(card))
                {
                    var copy=new Copy(card,session.Cards.GetValueOrDefault(card));
                    deck.Draw.Add(copy);
                    if(copy.Name.Contains("打击"))deck.Strikes++;
                }
        }
        if(deck.Round==Turn)return;
        deck.Round=Turn;
        deck.Energy=5+deck.NextEnergy+deck.EnergyPerTurn;
        deck.Stars+=deck.NextStars+deck.StarsPerTurn;
        deck.Played=deck.Spent=deck.Attacks=deck.Skills=deck.DoubleAttacks=deck.DoubleSkills=deck.Rage=0;
        deck.Free.Clear();
        deck.NoDraw=deck.FreeAttack=deck.FreeSkill=deck.DoubleBlock=false;
        deck.DoubleDamage=deck.NextDouble;
        deck.NextDouble=false;
        deck.Hand.AddRange(deck.Next.Take(Math.Max(0,10-deck.Hand.Count)));
        deck.Next.Clear();
        foreach(var card in deck.Discard.Where(c=>c.Type==CardType.Attack).Take(Math.Min(deck.Aggression,10-deck.Hand.Count)).ToArray())
        {
            deck.Discard.Remove(card);
            deck.Hand.Add(card);
        }
        MirrorDraw(5+deck.DrawPerTurn+deck.NextDraw+deck.Trade,true);
        deck.DrawCountAtStart=deck.Drawn;
        deck.NextDraw=deck.NextEnergy=deck.NextStars=0;
    }
    private int[] MirrorState()
    {
        var data=new int[8];
        if(_mirror is not {} deck)return data;
        for(int i=0;i<Math.Min(5,deck.Hand.Count);i++)
            data[i]=deck.Hand[i].Type switch {CardType.Attack=>1,CardType.Skill=>2,_=>3};
        data[5]=deck.Energy;
        data[6]=deck.Stars;
        data[7]=deck.Draw.Count+deck.Top.Count+deck.Discard.Count+deck.Hand.Count;
        return data;
    }
    protected override string[] ReflectedCards()=>_mirror?.Hand.Take(5).Select(c=>c.Art).ToArray()??[];
    private string EchoHint(int option)=>_mirror?.Summary is {Length:>0} history?history:
        "敌人只复制没有归火的牌。先攻击，再抽取并使用副本。每轮5点能量，优先打出能支付的牌。消耗牌和能力牌打出后移出牌库。";
    private FinalePlan Reflection()
    {
        var (name,damage,hits,element)=Passages[(Turn-1)%8];
        if(element=="")element=Spirits[((Turn-1)/8)%7];
        var hand=_mirror?.Hand;
        var cards=hand is {Count:>0}?string.Join("、",hand.Take(5).Select(c=>c.Name)):"没有可复制的牌";
        return new(name,$"随后用{_mirror?.Energy??5}点能量打出副本。手中有{hand?.Count??0}张，{cards}。",["查看倒影出牌记录"],damage,hits,element);
    }
    private async Task Replay()
    {
        PrepareMirror();
        var deck=_mirror!;
        var ctx=Context();
        var self=Creature;
        Creature[] Targets()=>Players.Where(p=>EngineSession.Current?.IsCompanion(p)==false).Select(p=>p.Creature).ToArray();
        async Task Buff<T>(int n) where T:PowerModel
        {
            if(n>0 && Live)await PowerCmd.Apply<T>(ctx,self,n,self,null);
        }
        async Task Curse<T>(Creature[] targets,int n) where T:PowerModel
        {
            if(n>0 && Live)await PowerCmd.Apply<T>(ctx,targets.Where(t=>t.IsAlive).ToArray(),n,self,null);
        }
        await Buff<StrengthPower>(deck.StrengthPerTurn);
        await Curse<SfSway>(Targets(),deck.SwayPerTurn);
        await Curse<PoisonPower>(Targets(),deck.PoisonPerTurn);
        await Guard(deck.NextBlock);
        deck.NextBlock=0;
        await Attack(Reflection());
        if(deck.DaggersPerTurn>0 && Targets().Length>0)await Fire(4+deck.DaggerDamage,deck.DaggersPerTurn,"",Targets()[0]);
        if(!Live)return;
        List<string> log=[];
        bool lostHp=false;
        CardType? previous=null;
        // Played cards wait outside the discard pile until resolution. A zero
        // cost cantrip must never redraw itself in this same enemy action.
        List<Copy> spent=[];
        // Discard or exhaust unusable cards first. No player prompts or
        // transactions on the real deck, even when the original asks a choice.
        Copy? Least()=>deck.Hand.OrderByDescending(x=>deck.Reason(x)!="")
            .ThenByDescending(deck.Price).FirstOrDefault();
        async Task RemoveFromHand(int count,bool exhaust)
        {
            int n=0;
            while(n<count && Least() is {} selected)
            {
                deck.Hand.Remove(selected);
                if(exhaust)deck.Exhaust.Add(selected);
                else
                {
                    spent.Add(selected);
                    if(selected.Id=="Reflex")MirrorDraw(selected.Draw,true);
                    if(selected.Id=="Tactician")deck.Energy+=selected.Get("Energy");
                }
                n++;
            }
            if(exhaust)
            {
                await Guard(n*deck.BlockOnExhaust);
                MirrorDraw(n*deck.DrawOnExhaust,true);
            }
        }
        if(deck.Trade>0)await RemoveFromHand(deck.Trade,false);
        while(deck.Hand.Count>0 && Live && Targets().Length>0)
        {
            var c=deck.Hand.FirstOrDefault(x=>deck.Reason(x)=="");
            if(c==null)break;
            int cost=deck.Price(c);
            deck.Hand.Remove(c);
            if(c.Type==CardType.Attack)deck.FreeAttack=false;
            if(c.Type==CardType.Skill)deck.FreeSkill=false;
            if(!deck.Replay.Contains(c) && (c.Type==CardType.Attack && deck.DoubleAttacks>0 || c.Type==CardType.Skill && deck.DoubleSkills>0))
            {
                if(c.Type==CardType.Attack)deck.DoubleAttacks--;else deck.DoubleSkills--;
                var second=c.Duplicate();
                deck.Hand.Insert(0,second);
                deck.Replay.Add(second);
                deck.Free.Add(second);
            }
            deck.Energy-=cost;
            deck.Stars-=c.Star;
            deck.Played++;
            deck.Spent+=cost;
            log.Add(c.Name);
            Announce($"倒影打出「{c.Name}」，消耗{cost}点能量，剩余{deck.Energy}点。");
            var all=Targets();
            var aim=all[(Turn-1)%all.Length];
            Creature[] targets=c.All?all:[aim];
            int amount=c.Get("Essence");
            var effect=c.Element?.Effect;
            bool marked=effect switch
            {
                "wet"=>aim.HasPower<SfWet>(),"dust"=>aim.HasPower<SfStarDust>(),
                "scorch"=>aim.HasPower<SfScorch>(),"plague"=>aim.HasPower<PoisonPower>(),_=>false
            };
            if(c.Id is "SfGust" or "SfDust")await Curse<SfSway>(targets,amount);
            await Guard(deck.BlockOnPlay+(c.Type==CardType.Attack?deck.Rage:0));
            int vulnerability=aim.GetPowerAmount<VulnerablePower>();
            int hit=c.Damage+(c.Id switch
            {
                "BodySlam"=>self.Block,"AshenStrike"=>c.Extra*deck.Exhaust.Count,
                "PerfectedStrike"=>c.Extra*deck.Strikes,"Bully"=>c.Extra*vulnerability,
                "PreciseCut"=>-c.Extra*deck.Hand.Count,"Murder"=>c.Extra*deck.Drawn,
                "DeathMarch"=>c.Get("CalculationBase")+c.Get("ExtraDamage")*(deck.Drawn-deck.DrawCountAtStart),
                _=>0
            });
            int hits=c.Id switch
            {
                "Dismantle" when vulnerability==0=>1,
                "Spite" when !lostHp=>1,
                "HeavenlyDrill"=>cost>=c.Get("Energy")?2*cost:cost,
                "Finisher"=>deck.Attacks,"Flechettes"=>deck.Hand.Count(h=>h.Type==CardType.Skill),
                "FiendFire"=>deck.Hand.Count,"WatcherBowlingBash"=>all.Length,
                _=>c.X?cost:c.Hits
            };
            if(c.Id is "Brand" or "BurningPact" or "Cinder" or "TrueGrit")await RemoveFromHand(1,true);
            if(c.Id=="FiendFire")await RemoveFromHand(hits,true);
            if(c.Id=="HiddenDaggers")await RemoveFromHand(c.Extra,false);
            if(c.Type==CardType.Attack)
            {
                deck.Attacks++;
                if(c.Id.Contains("Shot") && deck.Aim>0){hit+=deck.Aim*Math.Max(1,c.Get("AimMultiplier"));deck.Aim=0;}
                hit+=deck.Vigor;
                deck.Vigor=0;
                if(deck.DoubleDamage)hit*=2;
            }
            if(c.Type==CardType.Skill)deck.Skills++;
            int before=aim.CurrentHp;
            if(hit>0 && hits>0)await Fire(hit,hits,c.Element?.Element??"",c.All?null:aim);
            if(c.Daggers>0 && c.Id!="InfiniteBlades")
            {
                await Fire(4+deck.DaggerDamage,c.Daggers,"",aim);
                if(c.Id=="BladeOfInk")await Curse<WeakPower>(targets,c.Daggers);
            }
            if(!Live)return;
            int block=c.Id switch
            {
                "Mirage"=>all.Sum(p=>p.GetPowerAmount<PoisonPower>()),
                "WatcherWallop"=>Math.Max(0,before-aim.CurrentHp),
                "WatcherSpiritShield"=>deck.Hand.Count*c.Magic,
                "EvilEye" when deck.Exhaust.Count>0=>c.Block*2,
                _=>c.Block
            };
            if(block>0)await Guard(Math.Max(0,block+self.GetPowerAmount<DexterityPower>())*(deck.DoubleBlock?2:1));
            if(c.Get("HpLoss")>0){await Hurt(c.Get("HpLoss"));lostHp=true;}
            if(!Live)return;
            if(c.Get("Heal")>0)await Mend(c.Get("Heal"));
            if(c.Id=="DemonForm")deck.StrengthPerTurn+=Math.Max(c.Get("DemonFormPower"),c.Plus?3:2);
            else if(c.Id=="SetupStrike")await Buff<SetupStrikePower>(c.Get("StrengthPower"));
            else await Buff<StrengthPower>(c.Get("StrengthPower"));
            if(c.Id=="Anticipate")await Buff<AnticipatePower>(c.Get("DexterityPower"));
            else await Buff<DexterityPower>(c.Get("DexterityPower"));
            await Buff<ThornsPower>(c.Get("ThornsPower"));
            await Buff<PlatingPower>(c.Get("PlatingPower"));
            int poison=c.Get("PoisonPower");
            if(c.Id=="NoxiousFumes")deck.PoisonPerTurn+=c.Get("PoisonPerTurn");
            else if(c.Id!="BubbleBubble" || aim.HasPower<PoisonPower>())
                await Curse<PoisonPower>(targets,poison*(c.Id=="BouncingFlask"?c.Hits:1));
            int malaise=c.Id=="Malaise"?cost+(c.Plus?1:0):0;
            int weaken=c.Id=="Uppercut"?c.Csv(8):c.Get("WeakPower");
            int expose=c.Id is "Uppercut" or "Expose"?c.Csv(9):c.Get("VulnerablePower");
            if(c.Id=="Expose" && aim.IsAlive)
            {
                if(aim.Block>0)await CreatureCmd.LoseBlock(ctx,aim,aim.Block,self);
                if(aim.HasPower<ArtifactPower>())await PowerCmd.Remove<ArtifactPower>(aim);
            }
            await Curse<WeakPower>(targets,weaken+malaise);
            await Curse<VulnerablePower>(targets,c.Id=="MoltenFist"?vulnerability:expose);
            await Curse<DoomPower>(targets,c.Get("DoomPower"));
            int loss=c.Get("StrengthLoss")+malaise;
            if(c.Id=="PiercingWail")await Curse<PiercingWailPower>(targets,loss);
            else if(c.Id=="Mangle")await Curse<ManglePower>(targets,loss);
            else if(loss>0)await PowerCmd.Apply<StrengthPower>(ctx,targets.Where(p=>p.IsAlive).ToArray(),-loss,self,null);
            deck.Aim+=c.Get("AimPower")*(c.Id=="Brace"?cost:1);
            deck.Vigor+=c.Get("VigorPower");
            int energy=c.Get("Energy");
            if(c.Id is "ChargeBattery" or "Sidestep" or "Delay")deck.NextEnergy+=energy;
            else if(c.Id is "Pyre" or "Demesne")deck.EnergyPerTurn+=energy;
            else if(c.Id is not ("HeavenlyDrill" or "ExpectAFight" or "Sunder" or "DemonicShield" or "DrumOfBattle" or "BansheesCry" or "Melancholy"))deck.Energy+=energy;
            deck.Stars+=c.Get("Stars");
            deck.StarsPerTurn+=c.Get("StarsPerTurn");
            deck.NextStars+=c.Get("StarNextTurnPower");
            deck.NextBlock+=c.Get("BlockNextTurn");
            MirrorDraw(c.Draw,true);
            if(c.Get("PutBack")>0)
                for(int i=0;i<c.Get("PutBack") && Least() is {} card;i++)
                {
                    deck.Hand.Remove(card);
                    deck.Top.Push(card);
                }
            if(c.Imbuement is {} imbue && amount>0 && Live)await PowerCmd.Apply(ctx,imbue.ToMutable(),self,amount,self,null);
            switch(c.Id)
            {
                case "SfSac":deck.PoisonPerTurn+=amount;break;
                case "SfGale":deck.SwayPerTurn+=amount;break;
                case "SfChime":await Buff<SfChimePower>(amount);break;
                case "SfBarrier":await Buff<SfBarrierPower>(1);break;
                case "SfMastery":await Buff<SfMasteryPower>(amount);break;
                case "SfCoat" or "SfCloud":await Curse<PoisonPower>(targets,amount);break;
                case "Tempest":await Buff<SfVoltSphere>(LessonActions.Channels(true,c.Tier,cost,c.Plus));break;
                case "BallLightning":await Buff<SfVoltSphere>(1);break;
                case "Zap":await Buff<SfVoltSphere>(1+c.Tier);break;
                case "Chill":await Buff<SfIceSphere>(all.Length*Math.Max(1,c.Tier));break;
                case "Glacier":await Buff<SfIceSphere>(2);break;
                case "ColdSnap" or "Coolheaded":await Buff<SfIceSphere>(1);break;
                case "Chaos":
                    for(int j=0;j<c.Hits;j++)
                        if(RunRng.MonsterAi.NextInt(2)==0)await Buff<SfIceSphere>(1);else await Buff<SfVoltSphere>(1);
                    break;
                case "DoubleEnergy":deck.Energy*=Math.Max(2,1+c.Tier);break;
                case "Buffer":await Buff<BufferPower>(c.Get("BufferPower"));break;
                case "WatcherPressurePoints":
                    deck.Pressure+=c.Magic;
                    if(aim.IsAlive)await CreatureCmd.Damage(ctx,aim,deck.Pressure,ValueProp.Unpowered|ValueProp.Unblockable,self,null,null);
                    break;
                case "WatcherScrawl_P":MirrorDraw(10,true);break;
                case "WatcherWreathOfFlame":deck.Vigor+=c.Magic;break;
                case "WatcherSashWhip" when previous==CardType.Attack:await Curse<WeakPower>(targets,c.Magic);break;
                case "WatcherSanctity" when previous==CardType.Skill:MirrorDraw(c.Magic,true);break;
                case "ToolsOfTheTrade":deck.Trade++;break;
                case "MachineLearning" or "Demesne":deck.DrawPerTurn+=c.Get("Cards");break;
                case "Predator":deck.NextDraw+=c.Get("Cards");break;
                case "DodgeAndRoll":deck.NextBlock+=block;break;
                case "Aggression":deck.Aggression+=Math.Max(1,c.Extra);break;
                case "Burst":deck.DoubleSkills+=Math.Max(1,c.Extra);break;
                case "OneTwoPunch":deck.DoubleAttacks+=Math.Max(1,c.Extra);break;
                case "Unrelenting":deck.FreeAttack=true;break;
                case "Pounce":deck.FreeSkill=true;break;
                case "Accuracy":deck.DaggerDamage+=c.Extra;break;
                case "Afterimage":deck.BlockOnPlay+=c.Extra;break;
                case "FeelNoPain":deck.BlockOnExhaust+=c.Extra;break;
                case "DarkEmbrace":deck.DrawOnExhaust+=Math.Max(1,c.Get("Cards"));break;
                case "Corruption":deck.Corruption=true;break;
                case "WellLaidPlans":deck.Retain=true;break;
                case "Rage":deck.Rage+=c.Extra;break;
                case "Shadowmeld":deck.DoubleBlock=true;break;
                case "InfiniteBlades":deck.DaggersPerTurn+=Math.Max(1,c.Daggers);break;
                case "Claw":
                    foreach(var other in deck.Hand.Concat(deck.Draw).Concat(deck.Discard).Concat(spent).Where(x=>x.Id==c.Id))
                        other.Bonus+=c.Get("Increase");
                    c.Bonus+=c.Get("Increase");
                    break;
                case "Rampage":c.Bonus+=c.Extra;break;
                case "Anger":spent.Add(c.Duplicate());break;
                case "Headbutt" or "Hologram":
                    if(deck.Discard.OrderByDescending(x=>x.Damage+x.Block).FirstOrDefault() is {} back)
                    {
                        deck.Discard.Remove(back);
                        if(c.Id=="Hologram" && deck.Hand.Count<10)deck.Hand.Add(back);
                        else deck.Top.Push(back);
                    }
                    break;
                case "Prepared":await RemoveFromHand(c.Draw,false);break;
                case "Acrobatics" or "DaggerThrow" or "Survivor":await RemoveFromHand(1,false);break;
                case "BulletTime":
                    deck.NoDraw=true;
                    deck.Free.UnionWith(deck.Hand);break;
                case "BattleTrance":deck.NoDraw=true;break;
                case "Nightmare":
                    if(deck.Hand.OrderByDescending(h=>h.Damage+h.Block).FirstOrDefault() is {} chosen)
                        for(int i=0;i<Math.Min(10,Math.Max(1,c.Extra));i++)deck.Next.Add(chosen.Duplicate());
                    break;
                case "Havoc" or "Cascade":
                    int prior=deck.Hand.Count;
                    MirrorDraw(c.Id=="Havoc"?Math.Max(1,c.Extra):cost,true);
                    foreach(var top in deck.Hand.Skip(prior)){deck.Free.Add(top);if(c.Id=="Havoc")deck.ForceExhaust.Add(top);}
                    break;
                case "CalculatedGamble" or "StormOfSteel" or "ShadowStep":
                    int count=deck.Hand.Count;
                    await RemoveFromHand(count,false);
                    if(c.Id=="ShadowStep")deck.NextDouble=true;
                    else if(c.Id=="StormOfSteel")await Fire((c.Plus?6:4)+deck.DaggerDamage,count,"",aim);
                    else MirrorDraw(count,true);
                    break;
            }
            switch(effect)
            {
                case "frost":await Buff<SfIceSphere>(amount);break;
                case "exchange":MirrorDraw(amount,true);deck.Energy++;break;
                case "plague" or "scorch" when marked:await Guard(amount);break;
                case "wet" when marked:deck.Energy+=amount;break;
                case "dust" when marked:MirrorDraw(amount,true);break;
                case "draw":MirrorDraw(amount,true);break;
                case "energy":deck.Energy+=amount;break;
                case "weak":await Curse<WeakPower>(all,amount);break;
                case "expose":await Curse<VulnerablePower>(all,amount);break;
                case "venom":await Curse<PoisonPower>(all,amount);break;
                case "thorns":await Buff<ThornsPower>(amount);break;
                case "plate":await Buff<PlatingPower>(amount);break;
                case "artifact":await Buff<ArtifactPower>(amount);break;
                case "surge":await Buff<SfDarkSurge>(amount);break;
                case "heat":await Buff<SfHeat>(amount);break;
                case "stone":await Buff<SfBedrock>(amount);break;
                case "dex":await Buff<DexterityPower>(amount);break;
                case "str":await Buff<StrengthPower>(amount);break;
            }
            previous=c.Type;
            if(!deck.Replay.Remove(c))
            {
                if(c.Exhaust || deck.ForceExhaust.Remove(c) || c.Type==CardType.Skill && deck.Corruption)
                {
                    if(c.Type!=CardType.Power)
                    {
                        deck.Exhaust.Add(c);
                        await Guard(deck.BlockOnExhaust);
                        MirrorDraw(deck.DrawOnExhaust,true);
                    }
                }
                else spent.Add(c);
            }
            if(hit==0)await Pause(.22);
        }
        var skip=deck.Hand.GroupBy(deck.Reason)
            .Select(g=>string.Join("、",g.Select(c=>c.Name))+"因"+g.Key+"跳过").ToArray();
        string actions=log.Count>0?"打出"+string.Join("、",log):"未出牌";
        deck.Summary=$"第{Turn}轮花费{deck.Spent}点能量，{actions}。"+string.Join("。",skip);
        if(skip.Length>0)Announce(string.Join("。",skip));
        deck.Discard.AddRange(spent);
        deck.Exhaust.AddRange(deck.Hand.Where(c=>c.Ethereal));
        deck.Hand.RemoveAll(c=>c.Ethereal);
        if(!deck.Retain)
        {
            deck.Discard.AddRange(deck.Hand);
            deck.Hand.Clear();
        }
        deck.Replay.Clear();
        deck.ForceExhaust.Clear();
    }
}
