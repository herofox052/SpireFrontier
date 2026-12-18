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
    private sealed class StoryActor(Action<Player> play)
    {
        internal int LastTurn=-1;
        internal readonly Action<Player> Play=play;
    }
    private readonly Dictionary<Player,StoryActor> _companions=[];
    private readonly List<Player> _arriving=[];
    internal int CompanionCount=>_companions.Count;
    internal bool IsCompanion(Player p)=>_companions.ContainsKey(p);
    internal void RegisterEscort()=>RegisterStoryActor(CreateEscort,PlayIronclad);

    // Seats are independent of Steam peers. Reserve places for the other
    // humans in the expedition even if they have not reached this node yet.
    internal bool RegisterStoryActor(Func<ulong,Player> create,Action<Player> play)
    {
        if(IsReplica || _leaving || _companions.Count+Math.Max(_seats.Count,PartySize-1)>=MaxReinforcements)return false;
        var actor=create((ulong)(10+_companions.Count));
        _companions.Add(actor,new StoryActor(play));
        Escort??=actor;
        if(State!=null)_arriving.Add(actor);
        return true;
    }

    private void AdmitStoryActors(CombatManager cm)
    {
        if(_leaving || IsReplica || _arriving.Count==0 || !cm.IsInProgress || cm.PlayersTakingExtraTurn.Count!=0 ||
            cm.DebugOnlyGetState() is not {} combat || combat.CurrentSide!=CombatSide.Player ||
            combat.RoundNumber<2 || !ReferenceEquals(combat.RunState,State))return;
        foreach(var actor in _arriving.ToArray())
        {
            if(State!.Players.Count>MaxReinforcements)break;
            _arriving.Remove(actor);
            AttachActor(actor,cm,combat);
            _=cm.AfterCreatureAdded(actor.Creature);
        }
    }

    private static Player CreateEscort(ulong number)
    {
        var p = Player.CreateForNewRun<Ironclad>(UnlockState.all,number);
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
        if (_leaving || IsReplica || _companions.Count==0 || !cm.IsInProgress || cm.IsPaused ||
            cm.DebugOnlyGetState() is not {} combat || combat.CurrentSide != CombatSide.Player ||
            !ReferenceEquals(combat.RunState,State)) return;
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        if(queue.CombatState.ToString()!="PlayPhase")return;
        foreach(var (p,actor) in _companions)
        {
            if(p.PlayerCombatState is not {} pc || !p.Creature.IsAlive || actor.LastTurn==pc.TurnNumber ||
                cm.IsPlayerReadyToEndTurn(p) || _arriving.Contains(p))continue;
            actor.LastTurn=pc.TurnNumber;
            try { actor.Play(p); }
            catch(Exception ex) { GD.PrintErr($"[SpireFrontier] Escort action: {ex}"); }
            finally { queue.RequestEnqueue(new EndPlayerTurnAction(p,pc.TurnNumber)); }
        }
    }
    private static void PlayIronclad(Player p)
    {
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        foreach(var card in p.PlayerCombatState!.Hand.Cards.OrderBy(c=>c is Breakthrough).ToArray())
            if((card is DefendIronclad or Breakthrough) && card.CanPlayTargeting(null))
                queue.RequestEnqueue(new PlayCardAction(card,null));
    }
}
