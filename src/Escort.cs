using Godot;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Unlocks;

namespace SpireFrontier;

internal sealed partial class EngineSession
{
    internal Player? Escort { get; private set; }
    private int _escortTurn = -1;

    // Reserve seat 2 for human reinforcements. This seat is transient and
    // has no expedition inventory, progress, drops or persistence of its own.
    private static Player CreateEscort()
    {
        var p = Player.CreateForNewRun<Ironclad>(UnlockState.all,3UL);
        p.Deck.Clear(silent:true);
        foreach (var r in p.Relics.ToArray()) p.RemoveRelicInternal(r,silent:true);
        foreach (var c in new CardModel[] {ModelDb.Card<DefendIronclad>(),ModelDb.Card<DefendIronclad>(),ModelDb.Card<Breakthrough>()})
        {
            var copy = c.ToMutable();
            copy.FloorAddedToDeck = 1;
            p.Deck.AddInternal(copy,silent:true);
        }
        return p;
    }

    private void DriveEscort()
    {
        var cm = CombatManager.Instance;
        if (_leaving || Escort is not {PlayerCombatState: {} pc} p || !cm.IsInProgress || cm.IsPaused ||
            !p.Creature.IsAlive || pc.TurnNumber == _escortTurn || cm.IsPlayerReadyToEndTurn(p) ||
            cm.DebugOnlyGetState() is not {} combat || combat.CurrentSide != CombatSide.Player ||
            !ReferenceEquals(combat.RunState,State)) return;
        var queue = RunManager.Instance.ActionQueueSynchronizer;
        if (queue.CombatState.ToString() != "PlayPhase") return;
        _escortTurn = pc.TurnNumber;
        try
        {
            foreach (var card in pc.Hand.Cards.OrderBy(c=>c is Breakthrough).ToArray())
                if ((card is DefendIronclad or Breakthrough) && card.CanPlayTargeting(null))
                    queue.RequestEnqueue(new PlayCardAction(card,null));
        }
        catch (Exception ex) { GD.PrintErr($"[SpireFrontier] Escort action: {ex}"); }
        finally { queue.RequestEnqueue(new EndPlayerTurnAction(p,pc.TurnNumber)); }
    }
}
