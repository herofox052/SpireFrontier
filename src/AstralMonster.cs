using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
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

public abstract class AstralAffliction(string art,string title,string text) : EssencePower("",title,text)
{
    public override PowerType Type => PowerType.Debuff;
    public override string CustomPackedIconPath => ForestMonster.ArtRoot+"art/astral/"+art+".tres";
    // The player callback runs after energy refresh and is specific to the owner.
    public override Task AfterPlayerTurnStart(PlayerChoiceContext ctx,Player player) =>
        Owner.Player==player ? Resolve(ctx) : Task.CompletedTask;
    public override Task AfterSideTurnStart(CombatSide side,IReadOnlyList<Creature> participants,ICombatState state) =>
        Owner.Player==null && participants.Contains(Owner) ? Resolve(new ThrowingPlayerChoiceContext()) : Task.CompletedTask;
    protected abstract Task Resolve(PlayerChoiceContext ctx);
    protected async Task Tick(PlayerChoiceContext ctx,int n)
    {
        // Unpowered damage is blockable. Never create another elemental attack.
        await CreatureCmd.Damage(ctx,Owner,n,ValueProp.Unpowered,null,null,null);
    }
}

public sealed class SfOverflow() : AstralAffliction("overflow","光能量溢出",
    "回合开始时，每层受到2点伤害。获得1点能量和1点力量，随后清空层数。")
{
    protected override async Task Resolve(PlayerChoiceContext ctx)
    {
        var target=Owner;
        if(!target.IsAlive || Amount<=0)return;
        await Tick(ctx,2*Amount);
        if(!target.IsAlive)return;
        if(target.Player is {} player)await PlayerCmd.GainEnergy(1,player);
        await PowerCmd.Apply<StrengthPower>(ctx,target,1,target,null);
        if(target.GetPower<SfOverflow>()==this)await PowerCmd.Remove(this);
    }
}

public sealed class SfStarDust() : AstralAffliction("attached","星尘附着",
    "回合开始时，受到{Amount}点伤害，获得1点蓝星，随后减少1层。")
{
    protected override async Task Resolve(PlayerChoiceContext ctx)
    {
        var target=Owner;
        if(!target.IsAlive || Amount<=0)return;
        await Tick(ctx,Amount);
        if(!target.IsAlive)return;
        if(target.Player is {} player)await PlayerCmd.GainStars(1,player);
        if(target.GetPower<SfStarDust>()==this)await PowerCmd.Decrement(this);
    }
}

[HarmonyPatch]
internal static class Constructs
{
    // Hooks run for initial spawns and replacements. PunchConstruct already
    // applies its own Artifact in the base game. Never refill spent charges.
    internal static bool Built(string key) => key is
        "scrap_imp" or "scrap_press" or "cold_bot" or "permafrost" or "arm_bot" or "tri_forge" or
        "mother_seven" or "rod_forge" or "saw_bug" or "shield_car" or "slaughter" or "copy_dummy" or
        "door_ward" or "flame_armor" or "fizz" or "fume" or "alch_forge" or "small_stone" or
        "gale_sentinel" or "cyclone_engine" or "vortex_engine" or
        "night_machine" or "charge_module" or "slay_module" or "ward_module" or
        "black_golem" or "dark_beacon" or "building_golem" or
        "old_turret" or "light_lamp" or "light_golem" or "repair_bee" or "loose_gun" or
        "frigate_bow" or "frigate_deck" or "frigate_stern" or "hull_bee" or "homesick" or
        "smith_bee" or "forge_core" or "lighthouse" or "terraform" or "kiln_guard" or "back_dial" or "mask_golem" or "mask_idol" or "stone_guard";

    [HarmonyPostfix,HarmonyPatch(typeof(Hook),nameof(Hook.BeforeCombatStart))]
    private static void Start(ICombatState? combatState,ref Task __result)
    {
        if(EngineSession.Current is {IsReplica:false} s && combatState!=null && combatState.RunState==s.State)
            __result=StartNative(__result,combatState);
    }
    private static async Task StartNative(Task before,ICombatState state)
    {
        await before;
        foreach(var c in state.Enemies.Where(c=>c.Monster is BygoneEffigy or WaterfallGiant or Chomper or InfestedPrism or Aeonglass or SoulNexus or LivingShield || (EngineSession.Current?.Region=="factory" && FoundryRoster.IsMachine(c))).ToArray())
            await Grant(c);
    }
    internal static async Task Grant(Creature c)
    {
        if(c.IsAlive && !c.HasPower<ArtifactPower>())
            await PowerCmd.Apply<ArtifactPower>(new ThrowingPlayerChoiceContext(),c,1,c,null);
    }
}

public abstract class AstralMonster(string key) : ForestMonster(key)
{
    private int _turn;
    private IEnumerable<Creature> Live => CombatState!.Enemies.Where(c=>c.IsAlive);
    private Creature[] Hull => Live.Where(c=>c.Monster is SfFrigateDeck or SfFrigateBow or SfFrigateStern).ToArray();
    private int Count<T>() where T:MonsterModel => Live.Count(c=>c.Monster is T);
    internal MonsterMoveStateMachine Rotation(MoveState[] moves)
    {
        var next=new ConditionalBranchState("STELLAR_NEXT");
        for(int n=0;n<moves.Length;n++)
        {
            int i=n;
            moves[i].FollowUpState=next;
            next.AddState(moves[i],()=>Choice()==i);
        }
        return new MonsterMoveStateMachine([..moves,next],next);
    }
    private int Choice() => Key switch
    {
        "light_lamp"=>_turn%2==0 && Count<SfSpiritShard>()<5?0:1,
        "awakened_spirit"=>_turn==0?0:1+(_turn-1)%4,
        "frigate_bow"=>_turn%2==1 && Count<SfHullBee>()<4?1:0,
        _=>_turn%Spec.Moves.Length
    };
    private async Task Fill<T>(int limit,int capacity,bool minion=true,int wave=8,int firstSlot=1) where T:MonsterModel
    {
        int count=Math.Min(wave,limit-Count<T>());
        for(int i=0;i<count && Creature.IsAlive;i++)
        {
            string? slot=Enumerable.Range(firstSlot,capacity-firstSlot).Select(i=>"Seat"+i).FirstOrDefault(s=>Live.All(c=>c.SlotName!=s));
            if(slot==null)return;
            var ally=await CreatureCmd.Add<T>(CombatState!,slot);
            if(minion)await PowerCmd.Apply<MinionPower>(new ThrowingPlayerChoiceContext(),ally,1,Creature,null);
        }
    }

    internal async Task Resolve(WildMove move)
    {
        _turn++;
        var ctx=new ThrowingPlayerChoiceContext();
        switch(move.Effect)
        {
            case "project":await Fill<SfSpiritShard>(5,6,wave:1);break;
            case "awaken":await Fill<SfLightElemental>(1,4,false);await Fill<SfLastWish>(2,4,false);break;
            case "rescue":await Fill<SfRepairBee>(3,5);await Fill<SfLooseGun>(1,5);break;
            case "repairs":await Fill<SfHullBee>(4,7,wave:2,firstSlot:3);break;
            case "patch":
                var hull=Hull.Where(c=>c.CurrentHp<c.MaxHp).MaxBy(c=>c.MaxHp-c.CurrentHp);
                if(hull!=null)await CreatureCmd.Heal(hull,5);
                break;
            case "charge":
                if(Hull.FirstOrDefault(c=>c.Monster is SfFrigateDeck) is {} deck)
                    await PowerCmd.Apply<StrengthPower>(ctx,deck,3,Creature,null);
                else await PowerCmd.Apply<PlatingPower>(ctx,Creature,2,Creature,null);
                break;
            case "reinforce":
                // Only the bow can generate a block action for the hull.
                if(Count<SfFrigateBow>()>0)await PowerCmd.Apply<DexterityPower>(ctx,Hull,2,Creature,null);
                else await PowerCmd.Apply<PlatingPower>(ctx,Creature,2,Creature,null);
                break;
            case "armor":
                foreach(var unit in Hull)await CreatureCmd.GainBlock(unit,7,ValueProp.Move,null);
                break;
        }
    }

    public override async Task AfterDeath(PlayerChoiceContext ctx,Creature creature,CardModel? source,bool wasRemovalPrevented,float deathAnimLength)
    {
        await base.AfterDeath(ctx,creature,source,wasRemovalPrevented,deathAnimLength);
        if(Key!="frigate_stern" || creature!=Creature || wasRemovalPrevented || EngineSession.Current is not {IsReplica:false})return;
        foreach(var target in Live.Where(c=>c.Monster is SfFrigateBow or SfFrigateDeck or SfHullBee).ToArray())
        {
            if(!target.IsAlive)continue;
            VfxCmd.PlayOnCreatureCenter(target,"vfx/vfx_attack_blunt");
            await CreatureCmd.Damage(ctx,target,30,ValueProp.Unpowered,null,null,null);
        }
    }
}
