using System.Text.Json;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Hooks;

namespace SpireFrontier;

// The expedition owner runs this for each seat, including late arrivals.
// Crew bonuses use the player's own turns. A meal, a pact or an equipped
// Lantern/Bag of Preparation still grants its original opening effect.
internal sealed partial class EngineSession
{
    private sealed class TravelerTurns(int energy,int draw)
    {
        private int? _last;
        private int _turns;
        internal int ExtraDraw => _turns==2 ? draw : 0;
        internal int Start(int turn)
        {
            if(_last==turn)return 0;
            _last=turn;
            return ++_turns<=2 ? energy : 0;
        }
    }

    private readonly Dictionary<Player,TravelerTurns> _travelers=new();
    private void RegisterTravelerTurns(Player player,JsonElement crew)
    {
        int Read(string name)=>crew.TryGetProperty(name,out var n) ? n.GetInt32() : 0;
        var energy=Read("前2回合每回合能量");
        var draw=Read("第2回合抽牌");
        if(energy>0 || draw>0)_travelers[player]=new TravelerTurns(energy,draw);
    }

    private static TravelerTurns? ForTurn(ICombatState state,Player player) =>
        Current is {IsReplica:false} battle && ReferenceEquals(state.RunState,battle.State)
            ? battle._travelers.GetValueOrDefault(player) : null;

    [HarmonyPatch(typeof(Hook),nameof(Hook.AfterEnergyReset))]
    private static class TravelerEnergy
    {
        private static void Postfix(ICombatState combatState,Player player,ref Task __result)
        {
            if(ForTurn(combatState,player) is {} turns && player.PlayerCombatState is {} pc &&
                turns.Start(pc.TurnNumber) is > 0 and var amount)
                __result=Grant(__result,player,amount);
        }

        private static async Task Grant(Task previous,Player player,int amount)
        {
            await previous;
            if(player.Creature.IsAlive)await PlayerCmd.GainEnergy(amount,player);
        }
    }

    [HarmonyPatch(typeof(Hook),nameof(Hook.ModifyHandDraw))]
    private static class TravelerDraw
    {
        private static void Prefix(ICombatState combatState,Player player,ref decimal originalCardCount)
        {
            originalCardCount+=ForTurn(combatState,player)?.ExtraDraw ?? 0;
        }
    }
}
