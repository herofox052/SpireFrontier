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

namespace SpireFrontier;

// Choice only reads the last resolved action and live board. Every branch has
// its own move id so the replica displays the same hit count and elements.
public abstract class BurrowMonster(string key) : ForestMonster(key)
{
    private MoveState[] _moves=[];
    private int _turn,_sacs,_edges,_brokenMasks,_captured,_flag;
    private bool _cracked,_cocoon,_pupating,_deadRat,_fed,_last,_called;
    private CardModel? _hitCard;
    private Dictionary<Creature,int>? _bound;
    private Creature? _gun;
    private IEnumerable<Creature> Live=>CombatState.Enemies.Where(c=>c.IsAlive);
    private Creature? Find<T>() where T:MonsterModel=>Live.FirstOrDefault(c=>c.Monster is T);
    private int Count<T>() where T:MonsterModel=>Live.Count(c=>c.Monster is T);
    private int Slot=>Creature.SlotName is {Length:5} slot ? slot[4]-'0' : 0;
    private int Stagger(int cycle)=>(_turn+Slot)%cycle;
    private int Mirrors=>Count<SfMirrorLeft>()+Count<SfMirrorRight>();
    private int Breath=>2+Mirrors+3*((Count<SfMirrorFire>()>0?1:0)+(Count<SfMirrorEarth>()>0?2:0));
    private int Form=>_turn/2%3;
    private int Idol()
    {
        if(_brokenMasks==7)return 6;
        if(_turn%2==0)return 2*Form;
        return (_brokenMasks&(1<<Form))==0 ? 2*Form+1 : 7+Form;
    }
    private int Choice()
    {
        switch(Key)
        {
            case "drum_tad": case "toxin_bird":case "stone_guard":return Stagger(3);
            case "drum_toad":return _turn%3==0 ? Count<SfDrumTad>() switch {2=>0,1=>3,_=>4} : _turn%3;
            case "choir_newt":return _turn%3==1 ? (_sacs==0?1:2+_sacs) : _turn%3;
            case "threadling":
                var spiders=Live.Where(c=>c.Monster is SfThreadling).OrderBy(c=>c.SlotName).ToArray();
                return spiders.Length==0 || spiders[_turn%spiders.Length]==Creature?0:1;
            case "shroud_moth":return _pupating?3:!_cocoon && Creature.CurrentHp*2<=Creature.MaxHp?2:_turn%2;
            case "coffin_weaver":return _turn%2==0?0:_bound?.Any(p=>p.Key.IsAlive && p.Value<2)==true?1:2;
            case "mutant_grub":return Stagger(3);
            case "clay_king":return _turn==0?0:1+(_turn-1)%3;
            case "sand_rat":return Count<SfSandRat>()<=1?1:Stagger(2);
            case "sun_vulture":return _turn%2==1 && _deadRat && !_fed?2:_turn%2;
            case "dune_snake":return Count<SfSandRat>()>0?1:0;
            case "back_dial":return _turn%3==1 && _cracked?2:_turn%3;
            case "yesterday":return _turn==0?0:1+(_turn-1)%3;
            case "mask_golem":return _turn%2==0 && _cracked?2:_turn%2;
            case "mask_soul":return Count<SfMaskGolem>()==0?1:_turn%2;
            case "mask_idol":return Idol();
            case "cannon_lizard":return _turn%2==0?0:_cracked?2:1;
            case "standard_bearer":return Find<TurretOperator>()==null?2:_turn%3;
            case "dew_frog":case "glass_spider":return Stagger(2);
            case "glass_moth":return _cocoon?3:Creature.CurrentHp*2<Creature.MaxHp?2:_turn%2;
            case "crystal_mantis":case "mirage_blade":return _turn%2==0?0:3-_edges;
            case "prism_drake":return _turn%2==1?Breath:_turn==0?0:1;
            case "kiln_guard":return _turn==0?0:1+(_turn-1)%3;
            case "flame_king":return !_called && Creature.CurrentHp*4<Creature.MaxHp?3:_turn%3;
            case "blaze_mass":return Stagger(3);
            default:return _turn%Spec.Moves.Length;
        }
    }
    internal MonsterMoveStateMachine Rotation(MoveState[] moves)
    {
        _moves=moves;
        var branch=new ConditionalBranchState("BURROW_NEXT");
        for(int n=0;n<moves.Length;n++)
        {
            int i=n;
            moves[i].FollowUpState=branch;
            branch.AddState(moves[i],()=>Choice()==i);
        }
        return new MonsterMoveStateMachine([..moves,branch],branch);
    }
    private void Refresh()
    {
        if(_moves.Length==0 || !Creature.IsAlive || IsPerformingMove || NextMove.Id=="STUNNED" ||
            EngineSession.Current is not {IsReplica:false})return;
        var next=_moves[Choice()];
        if(NextMove!=next)SetMoveImmediate(next,true);
    }
    public override async Task AfterAddedToRoom()
    {
        await base.AfterAddedToRoom();
        if(EngineSession.Current is not {IsReplica:false})return;

        if(Key=="drum_tad" && Find<SfDrumToad>()!=null)
            await PowerCmd.Apply<MinionPower>(new ThrowingPlayerChoiceContext(),Creature,1,Find<SfDrumToad>(),null);
    }
    public override Task BeforeCardPlayed(CardPlay cardPlay)
    {
        if(cardPlay.Card==_hitCard)_hitCard=null;
        return Task.CompletedTask;
    }
    public override Task AfterDamageReceived(PlayerChoiceContext ctx,Creature target,DamageResult result,ValueProp props,Creature? dealer,CardModel? cardSource)
    {
        if(EngineSession.Current is not {IsReplica:false})return Task.CompletedTask;
        if(Key=="mask_idol" && IsPerformingMove && dealer==Creature && target.Player!=null)
            _captured+=result.UnblockedDamage;
        if(target!=Creature || result.UnblockedDamage<=0 || !Creature.IsAlive)return Task.CompletedTask;
        if(cardSource is {Type:CardType.Attack} && cardSource!=_hitCard && dealer?.Player!=null && props.HasFlag(ValueProp.Move))
        {
            _hitCard=cardSource;
            if(_sacs>0)_sacs--;
            if(_edges>0)_edges--;
        }
        if(Key is "choir_newt" or "crystal_mantis" or "mirage_blade" or "shroud_moth" or "glass_moth" or "flame_king")Refresh();
        return Task.CompletedTask;
    }
    public override async Task AfterBlockBroken(PlayerChoiceContext ctx,Creature target,Creature? breaker)
    {
        if(target!=Creature || breaker==null || !Creature.IsAlive || EngineSession.Current is not {IsReplica:false})return;
        switch(Key)
        {
            case "back_dial" when _turn%3==1:
            case "cannon_lizard" when _turn%2==1:
            case "mask_golem" when _turn%2==0:
            case "shroud_moth" when _pupating:_cracked=true;break;
            case "mask_idol" when _turn%2==1:_brokenMasks|=1<<Form;break;
            case "glass_spider":await PowerCmd.Apply<VulnerablePower>(ctx,Creature,1,breaker,null);break;
        }
        Refresh();
    }
    internal void Release(Creature hero)
    {
        if(_bound!=null)_bound[hero]=2;
        Refresh();
    }
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        if(_bound==null || play.Card.Type!=CardType.Attack || EngineSession.Current is not {IsReplica:false})return;
        var hero=play.Player.Creature;
        if(!_bound.TryGetValue(hero,out int n) || n>=2)return;
        if(++_bound[hero]<2)return;
        var web=play.Player.PlayerCombatState?.Hand.Cards.OfType<SfSilken>().FirstOrDefault();
        if(web!=null)await CardCmd.Exhaust(ctx,web);
        Refresh();
    }
    public override async Task AfterDeath(PlayerChoiceContext ctx,Creature creature,CardModel? source,bool wasRemovalPrevented,float time)
    {
        await base.AfterDeath(ctx,creature,source,wasRemovalPrevented,time);
        if(wasRemovalPrevented || EngineSession.Current is not {IsReplica:false})return;
        if(creature==Creature)
        {
            if(_flag>0 && _gun is {IsAlive:true})await PowerCmd.Apply<StrengthPower>(ctx,_gun,-_flag,Creature,null);
            return;
        }
        if(!Creature.IsAlive)return;
        if(creature.Monster is SfSandRat)_deadRat=true;
        if(Key=="yesterday" && creature.Monster is SfTomorrow)_last=true;
        if(Key=="mask_soul" && creature.Monster is SfMaskGolem)
        {
            Creature.LoseBlockInternal(Creature.Block);
            await PowerCmd.Apply<VulnerablePower>(ctx,Creature,1,null,null);
        }
        Refresh();
    }
    private async Task<Creature> Add<T>(int slot,bool minion=true) where T:MonsterModel
    {
        var ally=await CreatureCmd.Add<T>(CombatState,"Seat"+slot);
        if(minion)await PowerCmd.Apply<MinionPower>(new ThrowingPlayerChoiceContext(),ally,1,Creature,null);
        return ally;
    }
    private async Task Rebuild(int count,bool buff)
    {
        for(int i=1;i<=4 && count>0;i++)
        {
            if(Live.Any(c=>c.SlotName=="Seat"+i))continue;
            switch(i)
            {
                case 1:await Add<SfMirrorLeft>(1);break;
                case 2:await Add<SfMirrorRight>(2);break;
                case 3:await Add<SfMirrorFire>(3);break;
                case 4:await Add<SfMirrorEarth>(4);break;
            }
            count--;
            if(!buff)continue;
            var ctx=new ThrowingPlayerChoiceContext();
            if(i<=2)await PowerCmd.Apply<StrengthPower>(ctx,Creature,2,Creature,null);
            if(i==3)await PowerCmd.Apply<SfHeat>(ctx,Creature,2,Creature,null);
            if(i==4)await PowerCmd.Apply<SfBedrock>(ctx,Creature,2,Creature,null);
        }
    }
    internal async Task Resolve(WildMove move,IReadOnlyList<Creature> targets)
    {
        var ctx=new ThrowingPlayerChoiceContext();
        if(Key=="back_dial" && _turn%3==1 && _cracked)_turn++;
        if(Key=="mask_idol" && move.Effect!="drain")_captured=0;
        _turn++;
        if(Key=="mask_golem" || Key=="back_dial" || Key=="cannon_lizard")_cracked=false;
        switch(move.Effect)
        {
            case "open":_sacs=3;break;
            case "hone":_edges=2;break;
            case "pupa":_pupating=_cocoon=true;_cracked=false;break;
            case "hatch":
                if(!_cracked)await CreatureCmd.Heal(Creature,12);
                _pupating=false;break;
            case "silk":
                _bound=targets.Where(t=>t.IsAlive && t.Player!=null).Distinct().ToDictionary(t=>t,_=>0);
                await CardPileCmd.AddToCombatAndPreview<SfSilken>(_bound.Keys,PileType.Hand,1,null);break;
            case "weave":
                if(Find<SfWhitePod>()==null)await Add<SfWhitePod>(1);
                if(Find<SfPurplePod>()==null)await Add<SfPurplePod>(2);
                break;
            case "spawn":
                if(Find<SfWhitePod>() is {} white)
                {
                    await CreatureCmd.Escape(white);
                    if(Count<SfWhiteWisp>()<2)await Add<SfWhiteWisp>(Live.Any(c=>c.SlotName=="Seat3")?4:3);
                }
                if(Find<SfPurplePod>() is {} purple)
                {
                    await CreatureCmd.Escape(purple);
                    await PowerCmd.Apply<StrengthPower>(ctx,Creature,3,Creature,null);
                }
                break;
            case "clay":await Add<SfStoneGuard>(1,false);await Add<SfStoneGuard>(2,false);break;
            case "feed":_fed=true;await CreatureCmd.Heal(Creature,13);break;
            case "hunt":
                if(Find<SfSandRat>() is {} rat)
                    await CreatureCmd.Damage(ctx,rat,rat.MaxHp,ValueProp.Unpowered,Creature,null,null);
                break;
            case "mask":
                if(Find<SfMaskGolem>() is {} statue)
                    await CreatureCmd.GainBlock(statue,9,ValueProp.Move,null);
                break;
            case "drain":
                if(_captured>0)await CreatureCmd.Heal(Creature,_captured);
                _captured=0;break;
            case "guard":
                if(Find<TurretOperator>() is {} cannon)await CreatureCmd.GainBlock(cannon,11,ValueProp.Move,null);
                break;
            case "flag":
                if(Find<TurretOperator>() is {} gun)
                {
                    _gun=gun;
                    var before=gun.GetPowerAmount<StrengthPower>();
                    await PowerCmd.Apply<StrengthPower>(ctx,gun,3,Creature,null);
                    _flag+=gun.GetPowerAmount<StrengthPower>()-before;
                }
                break;
            case "dew":
                if(Live.FirstOrDefault(c=>c!=Creature && c.Monster is SfDewFrog) is {} mate)
                    await CreatureCmd.Heal(mate,5);
                break;
            case "glass":
                _cocoon=true;
                await PowerCmd.Apply<DexterityPower>(ctx,Creature,7,Creature,null);
                Creature.GetCreatureNode()?.Visuals.Body.Call("change_shell");
                break;
            case "shine":await Rebuild(4,false);break;
            case "restore":await Rebuild(2,true);break;
            case "torch":await Add<SfTorchChild>(1);await Add<SfTorchChild>(2);break;
            case "stoke":
                if(Find<SfKilnGuard>() is {} kiln)
                {
                    // Both attendants stoke the kiln. The first favours strength and the second fire.
                    bool force=Creature.SlotName=="Seat1";
                    await PowerCmd.Apply<StrengthPower>(ctx,kiln,force?2:1,Creature,null);
                    if(EngineSession.Current?.Mirage==true)
                        await PowerCmd.Apply<SfChimePower>(ctx,kiln,force?1:2,Creature,null);
                    else await PowerCmd.Apply<SfHeat>(ctx,kiln,force?1:2,Creature,null);
                }
                break;
            case "flames":
                _called=true;
                for(int i=1;i<=4;i++)await Add<SfBlazeMass>(i);
                break;
        }
        if(Key=="yesterday" && _last)await CreatureCmd.Escape(Creature);
    }
}
