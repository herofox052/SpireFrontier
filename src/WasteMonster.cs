using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Commands.Builders;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

public sealed class SfDarkSurge() : EssencePower("surge","暗能量涌动","每层使造成的暗属性伤害提高 10%。")
{
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/waste/surge.tres";
}
public sealed class SfImmuneWeakness() : EssencePower("immune","免疫虚弱","每层使受到的毒属性伤害提高 20%。")
{
    public override PowerType Type => PowerType.Debuff;
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/waste/immune.tres";
}
public sealed class SfAssembly() : EssencePower("building","构筑中","免疫伤害与减益。还需 {Amount} 回合。")
{
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/waste/building.tres";
}
public sealed class SfHeartWard() : EssencePower("ward","共生","头骨和双手全部倒下前免疫伤害，仍可受到减益。")
{
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/waste/heart_tissue.tres";
}
public sealed class SfMalleable() : EssencePower("malleable","柔韧","每段未被完全格挡的攻击伤害都会触发一次柔韧。整次攻击结束后，依次获得基础值为 {Amount} 的格挡。每次触发后基础值增加 1，自身回合开始时重置为 3。")
{
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/waste/malleable.tres";

    public override Task AfterAttack(PlayerChoiceContext ctx,AttackCommand command)
    {
        // Count only this target's unblocked hits in the finished command.
        // No shared state is needed for random targets or separate attacks.
        if(command.Attacker==Owner || command.Attacker==null)return Task.CompletedTask;
        int hits=command.Results.Sum(strike=>strike.Count(r=>r.Receiver==Owner &&
            r.UnblockedDamage>0 && ForestDamage.Read(r).IsAttack));
        return RewardHits(ctx,hits);
    }

    internal async Task RewardHits(PlayerChoiceContext ctx,int hits)
    {
        if(EngineSession.Current is not {IsReplica:false})return;
        for(int i=0;i<hits && Owner.IsAlive && Owner.CanReceivePowers && Owner.HasPower<SfMalleable>();i++)
        {
            await CreatureCmd.GainBlock(Owner,Amount,ValueProp.Unpowered,null);
            if(!Owner.IsAlive || !Owner.HasPower<SfMalleable>())break;
            await PowerCmd.Apply<SfMalleable>(ctx,Owner,1,Owner,null);
        }
    }

    public override async Task BeforeSideTurnStart(PlayerChoiceContext ctx,CombatSide side,IReadOnlyList<Creature> participants,ICombatState combatState)
    {
        if(Amount>3 && Owner.IsAlive && participants.Contains(Owner) && EngineSession.Current is {IsReplica:false})
            await PowerCmd.Apply<SfMalleable>(ctx,Owner,3-Amount,Owner,null,true);
    }
}

public abstract class WasteMonster(string key) : ForestMonster(key)
{
    private int _turn, _draw, _last=-1, _streak, _attacks;
    private bool _second, _summoned;
    private MoveState[] _rotation=[];
    private IEnumerable<Creature> Live => CombatState?.Enemies.Where(c=>c.IsAlive) ?? [];
    private IEnumerable<Creature> Allies => Live.Where(c=>c!=Creature);
    private Creature[] Heroes => CombatState!.Players.Select(p=>p.Creature).Where(c=>c.IsAlive).ToArray();
    private int Count<T>() where T:MonsterModel => Live.Count(c=>c.Monster is T);
    internal bool Building => Key=="building_golem" && _turn<4;
    internal bool Protected => EngineSession.Current is {IsReplica:true}
        ? Creature.HasPower<SfAssembly>() || Creature.HasPower<SfHeartWard>()
        : Building || (Key=="giant_heart" && (!_summoned || Allies.Any()));

    // The engine owns the current move. Resolve a single branch per roll so a
    // preview cannot reroll the flower's attack or advance a summon wave.
    internal MonsterMoveStateMachine Rotation(MoveState[] moves)
    {
        _rotation=moves;
        var step=new ConditionalBranchState("WASTE_NEXT");
        for(int n=0;n<moves.Length;n++)
        {
            int i=n;
            moves[i].FollowUpState=step;
            step.AddState(moves[i],()=>Choice()==i);
        }
        return new MonsterMoveStateMachine([..moves,step],step);
    }
    private int Choice()
    {
        int slot=CycleSlot();
        var moves=Spec.Moves;
        if (_turn>=moves.Length || moves[slot].First==null)return slot;
        return moves.Length+moves.Take(slot).Count(m=>m.First!=null);
    }
    private int CycleSlot() => Key switch
    {
        "chaos_caller"=>_turn%4,
        "night_watch"=>_turn<3?0:_turn==3?1:2,
        "bone_king"=>Count<SfBoneSentry>()>0?0:1+_attacks%3,
        "dusk_king"=>_turn==0?0:1+(_turn-1)%3,
        "night_machine"=>_turn%3==2?1:0,
        "schism_bloom"=>_draw,
        "plague_bishop"=>_second?5:Creature.CurrentHp*4<Creature.MaxHp?4:AtLimit()?3:_turn%3,
        "giant_heart"=>_turn==0?0:_turn%6==0?4:1+(_turn-1)%3,
        "death_envoy"=>Allies.Count()<4?0:1+_attacks%2,
        "dark_beacon"=>_turn%3==0?0:1,
        "building_golem"=>Building?0:1+(_turn-4)%3,
        _=>_turn%Spec.Moves.Length
    };
    private bool AtLimit() => (_turn%3) switch
    {
        0=>Count<SfWalker>()>=4, 1=>Count<SfPlagueToad>()>=1, _=>Count<SfSickPitcher>()>=1
    };
    internal void React()
    {
        if (!Creature.IsAlive || _rotation.Length==0 || IsPerformingMove || CombatState==null || NextMove.Id=="STUNNED")return;
        if(Key is not ("bone_king" or "plague_bishop" or "death_envoy"))return;
        var move=_rotation[Choice()];
        if (NextMove!=move) SetMoveImmediate(move,true);
    }

    public override async Task AfterAddedToRoom()
    {
        await base.AfterAddedToRoom();
        if(EngineSession.Current is not {IsReplica:false})return;
        if(Key=="schism_bloom")
        {
            _draw=RunRng.MonsterAi.NextInt(100)<65?0:1;
            await Buff<SfMalleable>(Creature,3);
        }
        if(Key=="plague_bishop")Creature.CurrentHpChanged+=Threshold;
    }
    private void Threshold(int oldHp,int hp)
    {
        if (hp>0 && hp*4<Creature.MaxHp && !_second)React();
    }
    public override void BeforeRemovedFromRoom()
    {
        if(Key=="plague_bishop")Creature.CurrentHpChanged-=Threshold;
        base.BeforeRemovedFromRoom();
    }
    internal async Task Setup()
    {
        if(Key=="giant_heart")await Buff<SfHeartWard>(Creature,1);
        if(Key=="building_golem")await Buff<SfAssembly>(Creature,4);
        if(Key is "chaos_caller" or "bone_king" or "night_machine" or "ghost_skiff" or "dark_beacon")
            foreach(var ally in Allies.ToArray())await Buff<MinionPower>(ally,1);
        if(Key=="ghost_skiff")
            foreach(var hero in Heroes)
            {
                await Buff<WeakPower>(hero,2);
                await Buff<FrailPower>(hero,3);
            }
    }
    private async Task Buff<T>(Creature target,int amount) where T:PowerModel
    {
        if(target.IsAlive)await PowerCmd.Apply<T>(new ThrowingPlayerChoiceContext(),target,amount,Creature,null);
    }
    private async Task Fill<T>(int limit,bool minion=true,int batch=4) where T:MonsterModel
    {
        int needed=Math.Min(batch,limit-Count<T>());
        for(int i=0;i<needed && Creature.IsAlive;i++)
        {
            int cap=Key switch {"plague_bishop"=>8,"dark_beacon" or "chaos_caller"=>6,"death_envoy"=>5,"dusk_king"=>3,_=>4};
            string? slot=Enumerable.Range(1,cap-1).Select(n=>"Seat"+n).FirstOrDefault(s=>Live.All(c=>c.SlotName!=s));
            if(slot==null)return;
            var unit=await CreatureCmd.Add<T>(CombatState!,slot);
            if(minion)await Buff<MinionPower>(unit,1);
        }
    }
    internal async Task Resolve(WildMove move)
    {
        var all=Live.ToArray();
        var friends=all.Where(c=>c!=Creature).ToArray();
        switch(move.Effect)
        {
            case "call":
                switch((_turn/4)%3)
                {
                    case 0:await Fill<SfBoneWarrior>(5,true,1);break;
                    case 1:await Fill<SfBoneLancer>(5,true,1);break;
                    case 2:await Fill<SfBoneArcher>(5,true,1);break;
                }
                break;
            case "curse":foreach(var hero in Heroes)await Buff<DoomPower>(hero,6);break;
            case "watch":await Fill<SfBoneWarrior>(2,false);await Fill<SfBoneArcher>(1,false);break;
            case "cover" or "royal" or "rib" or "bless":
                // Losing the escort should weaken the support move without
                // making a surviving monster take an empty turn forever.
                if(move.Effect=="bless" && !friends.Any(c=>c.Monster is SfSchismBloom))
                {
                    await Buff<DexterityPower>(Creature,1);
                    await CreatureCmd.GainBlock(Creature,7,ValueProp.Move,null);
                    break;
                }
                if(friends.Length==0 && move.Effect is "cover" or "rib")
                    await CreatureCmd.GainBlock(Creature,5,ValueProp.Move,null);
                foreach(var c in friends)
                {
                    if(move.Effect=="bless" && c.Monster is not SfSchismBloom)continue;
                    if(move.Effect=="royal")
                    {
                        await Buff<StrengthPower>(c,2);
                        await Buff<DexterityPower>(c,2);
                    }
                    if(move.Effect=="bless")await Buff<SfConcentrate>(c,2);
                    await CreatureCmd.GainBlock(c,move.Effect=="bless"?14:7,ValueProp.Move,null);
                }
                break;
            case "court":await Fill<SfDarkFae>(1,false);await Fill<SfWasteElemental>(1,false);break;
            case "pulse" when friends.Length==0:
                if(Creature.CurrentHp<Creature.MaxHp)await CreatureCmd.Heal(Creature,6);
                break;
            case "mend" or "pulse":
                foreach(var c in move.Effect=="pulse"?friends:all)
                    if(c.CurrentHp<c.MaxHp)await CreatureCmd.Heal(c,move.Effect=="pulse"?12:8);
                break;
            case "armor":foreach(var c in all)await CreatureCmd.GainBlock(c,6,ValueProp.Move,null);break;
            case "agility":foreach(var c in all)await Buff<DexterityPower>(c,2);break;
            case "surge":
                var blades=friends.Where(c=>c.Monster is SfSlayModule).ToArray();
                foreach(var c in blades)await Buff<SfDarkSurge>(c,2);
                if(blades.Length==0)await Buff<PlatingPower>(all.FirstOrDefault(c=>c.Monster is SfNightMachine)??Creature,2);
                break;
            case "infection":
                foreach(var hero in Heroes)
                {
                    await Buff<WeakPower>(hero,2);await Buff<FrailPower>(hero,3);
                    await Buff<PoisonPower>(hero,5);await Buff<SfImmuneWeakness>(hero,2);
                }
                break;
            case "walkers":await Fill<SfWalker>(4,true,2);break;
            case "toad":await Fill<SfPlagueToad>(1);break;
            case "plant":await Fill<SfSickPitcher>(1);break;
            case "empower":
                foreach(var c in friends.Where(c=>(_turn%3) switch {0=>c.Monster is SfWalker,1=>c.Monster is SfPlagueToad,_=>c.Monster is SfSickPitcher}))
                    await Buff<StrengthPower>(c,2); // ForestDamage adds one Concentrate.
                break;
            case "serpent":_second=true;await Fill<SfSchismBloom>(1);break;
            case "bones":
                await Fill<SfGiantSkull>(1);await Fill<SfGiantHand>(2);_summoned=true;break;
            case "ferry":
                await Fill<SfUnderSoldier>(1);await Fill<SfGiantShade>(1);await Fill<SfBoatWisp>(2);break;
            case "beasts":
                switch((_turn/3)%3)
                {
                    case 0:await Fill<SfMutantHare>(2);break;
                    case 1:await Fill<SfShadeWolf>(1);break;
                    case 2:await Fill<SfTaintedBear>(1);break;
                }
                break;
            case "build":
                if(Creature.GetPower<SfAssembly>() is {} building)await PowerCmd.Decrement(building);
                if(_turn==3)Creature.GetCreatureNode()?.Visuals.Body.Call("complete_golem");
                break;
        }
        if(Key=="schism_bloom")
        {
            _streak=_last==_draw?_streak+1:1;_last=_draw;
            _draw=_last==1?0:_streak>=2?1:RunRng.MonsterAi.NextInt(100)<65?0:1;
        }
        if((Key=="bone_king" && move.Effect!="royal") || (Key=="death_envoy" && move.Damage>0))_attacks++;
        _turn++;
    }
}

[HarmonyPatch]
internal static class WasteHooks
{
    [HarmonyPostfix,HarmonyPatch(typeof(NCombatRoom),nameof(NCombatRoom.SetUpBackground))]
    private static void Background(NCombatRoom __instance)
    {
        if (EngineSession.Current is not {IsFinale:false,IsLamp:false,IsPrologue:false} run)return;
        var art=run.BiomeBackdrop();
        if (art is null)
        {
            // Native Overgrowth / Underdocks scenery outside named biomes.
            if (run.Region is not ("wastes" or "astral" or "hive" or "dune" or "factory" or "ruins"))return;
            string field=run.IsWastes?"waste":run.Region;
            art=new TextureRect {Name="RegionSky",Texture=ResourceLoader.Load<Texture2D>(ForestMonster.ArtRoot+$"art/{field}_field.png"),
                MouseFilter=Control.MouseFilterEnum.Ignore,ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize,
                StretchMode=TextureRect.StretchModeEnum.KeepAspectCovered};
        }
        __instance.GetNode<Control>("%BgContainer").AddChild(art);
        FitBackdrop();
    }
    // The native container is centred and moves once more on entry.
    internal static void FitBackdrop()
    {
        if(NCombatRoom.Instance?.GetNodeOrNull<TextureRect>("%BgContainer/RegionSky") is not {} art)return;
        art.Size=art.GetViewportRect().Size/art.GetGlobalTransformWithCanvas().Scale.Abs();
        art.GlobalPosition=Vector2.Zero;
    }

    [HarmonyPostfix,HarmonyPatch(typeof(Hook),nameof(Hook.BeforeCombatStart))]
    private static void Start(ICombatState? combatState,ref Task __result)
    {
        if(EngineSession.Current is {IsWastes:true,IsReplica:false} && combatState!=null)
            __result=Setup(__result,combatState);
    }
    private static async Task Setup(Task before,ICombatState state)
    {
        await before;
        foreach(var m in state.Enemies.Select(c=>c.Monster).OfType<WasteMonster>().ToArray())await m.Setup();
    }

    // Accumulate Doom normally, but postpone its execution until the ward falls.
    [HarmonyPostfix,HarmonyPatch(typeof(DoomPower),"IsOwnerDoomed")]
    private static void Postpone(DoomPower __instance,ref bool __result)
    {
        if(__result && __instance.Owner.Monster is SfGiantHeart {Protected:true})__result=false;
    }
    [HarmonyPostfix,HarmonyPatch(typeof(Hook),nameof(Hook.ModifyHpLost))]
    private static void Shield(Creature target,ref decimal __result)
    {
        if(target.Monster is WasteMonster {Protected:true})__result=0;
    }
    [HarmonyPostfix,HarmonyPatch(typeof(Hook),nameof(Hook.ModifyPowerAmountReceived))]
    private static void Assembly(Creature target,PowerModel canonicalPower,ref decimal __result)
    {
        if(target.Monster is WasteMonster {Building:true} && (canonicalPower.Type==PowerType.Debuff ||
            __result<0 && canonicalPower is StrengthPower or DexterityPower))__result=0;
    }
    [HarmonyPostfix,HarmonyPatch(typeof(Hook),nameof(Hook.AfterDeath))]
    private static void Loss(ICombatState? combatState,Creature creature,bool wasRemovalPrevented,ref Task __result)
    {
        if(EngineSession.Current is {IsWastes:true,IsReplica:false} && !wasRemovalPrevented &&
            combatState!=null && creature.Monster is WasteMonster)__result=React(__result,combatState,creature);
    }
    private static async Task React(Task previous,ICombatState state,Creature lost)
    {
        await previous;
        foreach(var unit in state.Enemies.Where(c=>c.IsAlive).ToArray())
        {
            if(unit.Monster is not WasteMonster m)continue;
            if(lost.Monster is SfGunCaptain && m is SfBoneGunner)
                await PowerCmd.Apply<StrengthPower>(new ThrowingPlayerChoiceContext(),unit,4,unit,null);
            if(m is SfGiantHeart && !m.Protected && unit.GetPower<SfHeartWard>() is {} ward)await PowerCmd.Remove(ward);
            m.React();
        }
    }
}
