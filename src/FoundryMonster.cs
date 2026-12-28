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


public abstract partial class FoundryMonster(string id):ForestMonster(id)
{
    private MoveState[] _moves=[];
    private int _turn,_stock,_phase,_penalty,_milk;
    private bool _stalled,_broken,_swapped,_first=true;
    private IEnumerable<Creature> Live=>CombatState.Enemies.Where(c=>c.IsAlive);
    private int Slot=>Creature.SlotName is {Length:>4} slot && int.TryParse(slot[4..],out int n)?n:0;
    internal bool King=>FoundryRoster.Kings.Any(c=>c.Id==Id);
    internal bool Twin=>Key is "twin_red" or "twin_green";
    internal bool Growing=>Twin && (_turn+Slot)%2==1;
    private IEnumerable<Creature> Children=>Live.Where(c=>c.Monster is FoundryMonster unit && unit._summoner==this);
    private FoundryMonster? _summoner;
    private bool Child<T>() where T:MonsterModel=>Children.Any(c=>c.Monster is T);
    // Only the host selects targets and rolls effects. A replica needs the
    // announced values, never a second execution of a recorded player action.
    private bool? _exposed;
    private string? _element;
    private string? _shown;
    internal int[]? Forecast()
    {
        if(Key=="whale_echo" && !_first)return _previous.Select(e=>e.Hit>0?e.Hit:
            e.Shield>0?-1:e.Heal>0?-2:e.Debuff?-3:-4).ToArray();
        if(Key is "shield_car" or "copy_dummy" && Announced is {} move)
        {
            var v=Effective(move);
            return [v.Damage,v.Block];
        }
        return null;
    }
    internal void Display(System.Text.Json.JsonElement row)
    {
        // The same move ID can roll a different element. On a replica the
        // snapshot arrives after SetMoveImmediate has already drawn the icon.
        string? tag=row.GetProperty("element").GetString();
        if(_element!=tag)
        {
            _element=tag;
            if(Announced?.Effect is "random" or "tri" or "guardhit")SetMoveImmediate(NextMove,true);
        }
        if(Key=="mobius")
        {
            _exposed=row.GetProperty("valid").GetBoolean();
            Shade();
        }
        if(!row.TryGetProperty("forecast",out var data) || data.ValueKind!=System.Text.Json.JsonValueKind.Array)return;
        var signature=NextMove.Id+data.GetRawText();
        if(_shown==signature)return;
        _shown=signature;
        var v=data.EnumerateArray().Select(x=>x.GetInt32()).ToArray();
        if(Key=="whale_echo")
        {
            _first=false;
            _previous=v.Select(x=>new Echo(Hit:Math.Max(0,x),Shield:x==-1?1:0,Heal:x==-2?1:0,Debuff:x==-3)).ToArray();
            UpdateForecast();
        }
        else if(v.Length==2 && Announced is {} move)
        {
            var intents=(move with {Damage=v[0],Block=v[1]}).Intents();
            IntentsProperty.SetValue(NextMove,intents.Length>0?intents:[new UnknownIntent()]);
            SetMoveImmediate(NextMove,true);
        }
    }
    private void Shade()
    {
        if(Key=="mobius" && Creature.GetCreatureNode()?.Visuals.Body is {} body)
            body.Modulate=Active?Godot.Colors.White:new Godot.Color(.45f,.42f,.70f,.50f);
    }
    private int Cycle=>Math.Max(0,CombatState.RoundNumber-1);
    internal bool Active
    {
        get
        {
            if(Key!="mobius")return true;
            if(_exposed.HasValue)return _exposed.Value;
            var all=Live.Where(c=>c.Monster is SfMobius).OrderBy(c=>(((FoundryMonster)c.Monster!).Slot-Cycle%8+8)%8).ToArray();
            return all.Length<=2 || all[0]==Creature || all[all.Length/2]==Creature;
        }
    }
    public override bool ShouldAllowTargeting(Creature target)=>target!=Creature || Active;
    public override bool ShouldAllowHitting(Creature target)=>target!=Creature || Active;
    public override bool ShouldCreatureBeRemovedFromCombatAfterDeath(Creature target)=>target!=Creature || Key!="mobius" || !Live.Any();
    private int Choose()
    {
        switch(Key)
        {
            case "scrap_imp":return Live.Count()>1?(_turn+Slot)%2:(_stock==0?1:0);
            case "small_stone":return (_turn+Slot)%3;
            case "culture":return (_turn+Slot)%2;
            case "frost_king":case "wild_ice_king":
                return _turn%3==0?0:_turn%3==1?(Creature.CurrentHp*2<Creature.MaxHp?5:1):Children.Count() switch {0=>3,1=>4,_=>2};
            case "tri_forge":case "fae_guard":return _turn==0?0:1+(_turn-1)%3;
            case "mother_seven":return _stalled?2:Live.Any(c=>c.Monster is SfAssemblyRed or SfAssemblyBlue)?1:Live.Count()>=5?3:0;
            case "rod_forge":return _turn%2==0?0:1+Children.Count();
            case "spark_king":case "wild_spark_king":
                if(_turn%3==0)return 0;
                if(!Children.Any())return 3;
                if(_turn%3==1)return Child<SfVoltCoil>()||Child<SfSmallRod>()?1:4;
                return Child<SfBombCoil>()||Child<SfSmallGun>()?2:4;
            case "copy_dummy":return _recordedType==CardType.Attack?1:_recordedType==CardType.Skill?2:0;
            case "twin_red":case "twin_green":return Growing?(_broken?2:1):0;
            case "mobius":return !Active?3:_turn%3;
            case "balance":return _skills-_attacks>=2?1:0;
            case "bone_whale":return Math.Min(2,_turn);
            case "whale_echo":return Math.Min(1,_turn);
            case "echo_earth":return _turn==0?0:1+(_turn-1)%3;
            case "echo_fire":return !_swapped && Creature.CurrentHp*4<Creature.MaxHp?3:_turn%3;
            case "wild_dark_king":return _turn==0?0:1+(_turn-1)%3;
            default:return _turn%Spec.Moves.Length;
        }
    }
    internal MonsterMoveStateMachine Rotation(MoveState[] moves)
    {
        _moves=moves;
        var next=new ConditionalBranchState("FOUNDRY_NEXT");
        for(int i=0;i<moves.Length;i++)
        {
            int j=i;
            moves[j].FollowUpState=next;
            next.AddState(moves[j],()=>Choose()==j);
        }
        return new MonsterMoveStateMachine([..moves,next],next);
    }
    internal WildMove Effective(WildMove move)
    {
        if(Key=="copy_dummy" && _recordedType!=null)
            return move with { Damage=_recordedType==CardType.Attack?_recorded:0,Block=_recordedType==CardType.Skill?_recorded:0 };
        if(move.Effect=="ram")return move with {Damage=move.Damage+(_stock>0?_stock:Creature.Block)};
        if(move.Effect is not ("random" or "tri" or "guardhit"))return move;
        if(_element!=null)return move with {Element=_element};
        int[] order=FoundryRoster.Order();
        string tag=move.Effect switch {
            "tri"=>string.Join("+",order.Take(3).Select(i=>FoundryRoster.Elements[i])),
            "guardhit"=>FoundryRoster.Elements[order[0]],
            _=>FoundryRoster.Elements[order[(_turn+_turn/4)%7]]
        };
        return move with {Element=tag};
    }
    internal void Refresh()
    {
        if(_moves.Length==0 || !Creature.IsAlive || IsPerformingMove || NextMove.Id=="STUNNED" || EngineSession.Current is not {IsReplica:false})return;
        var next=_moves[Choose()];
        if(next!=NextMove)SetMoveImmediate(next,true);
        Shade();
        UpdateForecast();
    }
    internal void Loss(Creature lost)
    {
        if(Key=="mother_seven" && lost.Monster is SfAssemblyRed or SfAssemblyBlue)_stalled=true;
        if(Key=="scrap_imp" && lost.Monster is SfScrapImp)_stock=0;
        Refresh();
    }
    public override async Task AfterSideTurnStart(CombatSide side,IReadOnlyList<Creature> participants,ICombatState state)
    {
        if(EngineSession.Current is not {IsReplica:false} || !Creature.IsAlive)return;
        if(side==CombatSide.Player)
        {
            if(Key=="shield_car")_stock=0;
            Refresh();
        }
        await Task.CompletedTask;
    }
    private async Task<Creature> Spawn(MonsterModel model,int slot,bool minion=true)
    {
        if(King)
            slot=Enumerable.Range(3,13).First(n=>Live.All(c=>c.SlotName!="Seat"+n));
        var c=await CreatureCmd.Add(model.ToMutable(),CombatState,CombatSide.Enemy,"Seat"+slot);
        if(c.Monster is FoundryMonster child)child._summoner=this;
        if(minion)await PowerCmd.Apply<MinionPower>(new ThrowingPlayerChoiceContext(),c,1,Creature,null);
        return c;
    }
    internal async Task Resolve(WildMove move,IReadOnlyList<Creature> targets)
    {
        var ctx=new ThrowingPlayerChoiceContext();
        if(Key!="mobius" || move.Effect!="idle")_turn++;
        _first=false;
        if(Key=="scrap_imp")_stock=move.Damage>0?1:0;
        if(Twin)_broken=false;
        switch(move.Effect)
        {
            case "pillars":
                for(int i=1;i<=2;i++)
                {
                    var pillar=await Spawn(King?ModelDb.Monster<SfSmallIcicle>():ModelDb.Monster<SfIcicle>(),i);
                    if(Creature.CurrentHp*2<Creature.MaxHp)
                    {
                        pillar.SetMaxHpInternal(Math.Max(1,pillar.MaxHp/2));pillar.SetCurrentHpInternal(pillar.MaxHp);
                    }
                }
                break;
            case "shatter":
                foreach(var c in Children.ToArray())await CreatureCmd.Escape(c);
                break;
            case "three":case "escort":
                int k=1;
                foreach(int e in FoundryRoster.Order().Take(move.Effect=="three"?3:1))
                    await Spawn(FoundryRoster.Masses[e],k++);
                break;
            case "belt":
                var slot=Enumerable.Range(1,4).First(n=>Live.All(c=>c.SlotName!="Seat"+n));
                await Spawn(_phase++%2==0?ModelDb.Monster<SfAssemblyRed>():ModelDb.Monster<SfAssemblyBlue>(),slot);
                break;
            case "finish":
                foreach(var part in Live.Where(c=>c.Monster is SfAssemblyRed or SfAssemblyBlue).ToArray())
                {
                    int n=((FoundryMonster)part.Monster!).Slot;
                    int type=(part.Monster is SfAssemblyRed?0:2)+(_phase-1)/2%2;
                    await CreatureCmd.Escape(part);
                    await Spawn(FoundryRoster.Bots[type],n);
                }
                break;
            case "idle" when Key=="mother_seven":_stalled=false;break;
            case "rods":
                for(int j=1;j<=4;j++)await Spawn(ModelDb.Monster<SfRod>(),j);
                break;
            case "strike":
                foreach(var rod in Children.ToArray())
                {
                    await CreatureCmd.Escape(rod);
                    await PowerCmd.Apply<SfVoltSphere>(ctx,Creature,1,Creature,null);
                }
                break;
            case "coils":
                if(!Child<SfVoltCoil>()&&!Child<SfSmallRod>())await Spawn(King?ModelDb.Monster<SfSmallRod>():ModelDb.Monster<SfVoltCoil>(),1);
                else if(!Child<SfBombCoil>()&&!Child<SfSmallGun>())await Spawn(King?ModelDb.Monster<SfSmallGun>():ModelDb.Monster<SfBombCoil>(),2);
                if(_turn==1)await Spawn(King?ModelDb.Monster<SfSmallGun>():ModelDb.Monster<SfBombCoil>(),2);
                break;
            case "charge":await PowerCmd.Apply<SfVoltSphere>(ctx,Creature,move.Hits,Creature,null);break;
            case "waveheal":case "heal":await CreatureCmd.Heal(Creature,move.Effect=="heal"?6:4);break;
            case "stele":
                foreach(var c in Live.ToArray())await CreatureCmd.GainBlock(c,5,ValueProp.Move,null);
                break;
            case "leave":
                EngineSession.Current?._seen.Add("song_escaped");
                await CreatureCmd.Escape(Creature);break;
            case "reflect":await Reflect(ctx,targets);break;
            case "clay":
                for(int j=0;j<2;j++)await Spawn(ModelDb.Monster<SfSmallStone>(),1+j);
                break;
            case "flames":
                _swapped=true;
                for(int j=0;j<4;j++)await Spawn(ModelDb.Monster<SfSmallFlame>(),1+j);
                break;
            case "court":
                await Spawn(ModelDb.Monster<SfSmallShadow>(),1);
                await Spawn(ModelDb.Monster<SfSmallShade>(),2);break;
        }
        if(Key=="court_clerk" && _penalty>0)
        {
            await PowerCmd.Apply<StrengthPower>(ctx,Creature,-_penalty,Creature,null);
            _penalty=0;
        }
        if(Key=="balance")
        {
            if(_attacks-_skills>=2)await CreatureCmd.GainBlock(Creature,14,ValueProp.Move,null);
            _attacks=_skills=0;
        }
        if(Key=="whale_echo"){_previous=Song.ToArray();Song.Clear();}
        if(Key=="copy_dummy")
        {
            _recordedType=_samplingType;
            _recorded=_sampling;
            _samplingType=null;
            _sampling=0;
            _sample=null;
        }
    }
}

public abstract partial class FoundryMonster
{
    private int _skills,_attacks,_recorded,_sampling;
    private CardType? _samplingType;
    private CardType? _recordedType;
    private CardModel? _sample;
    private sealed record Echo(int Hit=0,int Shield=0,PowerModel? Power=null,decimal Count=0,bool Debuff=false,int Heal=0);
    private List<Echo>? _song;
    private Echo[] _previous=[];
    private List<Echo> Song=>_song??=[];
    private bool Listening=>Key=="whale_echo" && CombatState.CurrentSide==CombatSide.Player &&
        EngineSession.Current is {IsReplica:false} && Creature.IsAlive;
    private static readonly System.Reflection.PropertyInfo IntentsProperty=typeof(MoveState).GetProperty("Intents")!;
    private void UpdateForecast()
    {
        if(Announced is not {} announced || Key is not ("whale_echo" or "shield_car" or "copy_dummy"))return;
        AbstractIntent[] intents;
        if(Key=="whale_echo")
        {
            if(_first)return;
            intents=_previous.Select(e=> e.Hit>0?(AbstractIntent)new SingleAttackIntent(e.Hit):
                e.Shield>0?new DefendIntent():e.Heal>0?new HealIntent():e.Debuff?new DebuffIntent():new BuffIntent()).ToArray();
            intents=ChampionTactics.Augment(NextMove,intents);
        }
        else intents=Effective(announced).Intents();
        IntentsProperty.SetValue(NextMove,intents.Length>0?intents:[new UnknownIntent()]);
        SetMoveImmediate(NextMove,true);
    }
    public override Task BeforeCardPlayed(CardPlay play)
    {
        if(EngineSession.Current is not {IsReplica:false} || !Creature.IsAlive)return Task.CompletedTask;
        if(Key=="copy_dummy" && _samplingType==null && play.Card.Type is CardType.Attack or CardType.Skill)
        {
            _sample=play.Card;
            _samplingType=_sample.Type;
            _sampling=0;
        }
        return Task.CompletedTask;
    }
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if(EngineSession.Current is not {IsReplica:false} || !Creature.IsAlive)return;
        var type=play.Card.Type;
        if(Key=="court_clerk" && type==(_turn%2==0?CardType.Attack:CardType.Skill))
        {
            await CardPileCmd.AddToCombatAndPreview<Dazed>([play.Player.Creature],PileType.Draw,1,null,CardPilePosition.Random);
            const int penalty=2;
            await PowerCmd.Apply<StrengthPower>(ctx,Creature,penalty,Creature,null);
            _penalty+=penalty;
        }
        if(Key=="balance")
        {
            if(type==CardType.Attack)_attacks++;
            if(type==CardType.Skill)_skills++;
        }
        if(_sample==play.Card)_sample=null;
        if(Key=="balance")Refresh();
    }
    public override Task AfterDamageGiven(PlayerChoiceContext ctx,Creature? dealer,DamageResult result,ValueProp props,Creature target,CardModel? card)
    {
        if(dealer?.Player!=null && target.IsEnemy && EngineSession.Current is {IsReplica:false})
        {
            int n=(int)(result.BlockedDamage+result.UnblockedDamage);
            if(_sample!=null && _sample==card && _samplingType==CardType.Attack)_sampling+=n;
            if(Listening && n>0)Song.Add(new(Hit:n));
        }
        return Task.CompletedTask;
    }
    public override Task AfterBlockGained(Creature creature,decimal amount,ValueProp props,CardModel? card)
    {
        if(creature.Player!=null && amount>0 && EngineSession.Current is {IsReplica:false})
        {
            if(card==_sample && _sample!=null && _samplingType==CardType.Skill)_sampling+=(int)amount;
            if(Listening)Song.Add(new(Shield:(int)amount));
        }
        return Task.CompletedTask;
    }
    public override Task AfterPowerAmountChanged(PlayerChoiceContext ctx,PowerModel power,decimal amount,Creature? applier,CardModel? source)
    {
        if(!Listening || amount<=0 || applier?.Player==null && power.Owner?.Player==null)return Task.CompletedTask;
        bool negative=power.Owner==Creature && power.Type==PowerType.Debuff;
        if((negative || power.Owner?.Player!=null && power.Type==PowerType.Buff) && (source==null || source.Type==CardType.Power))
        {
            var original=typeof(PowerModel).GetProperty("CanonicalInstance",System.Reflection.BindingFlags.NonPublic|System.Reflection.BindingFlags.Instance)?.GetValue(power) as PowerModel;
            if(original!=null && FoundryEffects.Compatible(power))Song.Add(new(Power:original,Count:amount,Debuff:negative));
        }
        return Task.CompletedTask;
    }
    public override Task AfterCurrentHpChanged(Creature target,decimal change)
    {
        if(Listening && target.Player!=null && change>0)Song.Add(new(Heal:(int)change));
        return Task.CompletedTask;
    }
    public override async Task AfterDamageReceived(PlayerChoiceContext ctx,Creature target,DamageResult result,ValueProp props,Creature? dealer,CardModel? source)
    {
        if(target!=Creature || !Creature.IsAlive || EngineSession.Current is not {IsReplica:false})return;
        if(Key=="shield_car")Refresh();
        if(Twin)
        {
            var other=Live.FirstOrDefault(c=>c!=Creature);
            if(other!=null)other.SetCurrentHpInternal(Creature.CurrentHp);
            if(Growing && props.HasFlag(ValueProp.Move))_broken=true;
            Refresh();
        }
        if(Key=="potion_table")
        {
            while(_milk<3 && Creature.CurrentHp*4<=Creature.MaxHp*(3-_milk))
            {
                _milk++;
                await CreatureCmd.GainBlock(Creature,16,ValueProp.Unpowered,null);
                if(_milk==2)await PowerCmd.Apply<StrengthPower>(ctx,Creature,3,Creature,null);
            }
        }
        if(Key is "frost_king" or "wild_ice_king" or "echo_fire")Refresh();
    }
    public override Task BeforeSideTurnEnd(PlayerChoiceContext ctx,CombatSide side,IEnumerable<Creature> participants)
    {
        if(side==CombatSide.Player && Key=="shield_car")_stock=Creature.Block;
        return Task.CompletedTask;
    }
    private async Task Reflect(PlayerChoiceContext ctx,IReadOnlyList<Creature> targets)
    {
        foreach(var e in _previous)
        {
            if(!Creature.IsAlive)break;
            if(e.Hit>0)
            {
                foreach(var hero in targets.Where(c=>c.IsAlive))
                    await CreatureCmd.Damage(ctx,hero,e.Hit,ValueProp.Move,Creature,null,null);
            }
            else if(e.Shield>0)await CreatureCmd.GainBlock(Creature,e.Shield,ValueProp.Move,null);
            else if(e.Heal>0)await CreatureCmd.Heal(Creature,e.Heal);
            else if(e.Power!=null)
            {
                foreach(var c in (e.Debuff?targets:[Creature]).Where(c=>c.IsAlive))
                    await PowerCmd.Apply(ctx,e.Power.ToMutable(),c,e.Count,Creature,null);
            }
        }
    }
}

internal static class FoundryEffects
{
    // Powers whose native implementation requires a hand, draw pile or player
    // controller have no legal recipient on the monster side. A replay has
    // no intrinsic element, so it cannot use fire or earth multipliers.
    internal static bool Compatible(PowerModel p)=>p is StrengthPower or DexterityPower or ArtifactPower or
        PlatingPower or WeakPower or VulnerablePower or FrailPower or PoisonPower or VigorPower or
        SfBarrierPower or ElementImbuePower or SfMasteryPower or SfWet or SfBlind or SfShock or SfRime ||
        p.GetType().Name is "ThornsPower" or "MetallicizePower" or "BarricadePower" or "RitualPower" or
        "IntangiblePower" or "RegenPower" or "DemonFormPower" or "BufferPower" or "StrengthDownPower" or
        "TemporaryStrengthPower" or "TemporaryDexterityPower" or "DoomPower";
}
