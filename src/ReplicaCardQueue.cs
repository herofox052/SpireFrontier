using System.Text.Json;
using Godot;
using MegaCrit.Sts2.Core.Entities.Actions;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.GameActions;
using MegaCrit.Sts2.Core.Helpers;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;

namespace SpireFrontier;

internal sealed partial class EngineSession
{
    // Capture only public card plays, never anyone else's hand. GameAction.Id can
    // change when a selection resumes, so a visual ticket lives for the whole play.
    private sealed record PublicPlay(int Ticket,PlayCardAction Action,JsonElement Face);
    private readonly List<PublicPlay> _publicPlays=[];
    private int _nextTicket;

    internal void ObservePlay(PlayCardAction play)
    {
        if(_leaving || play.Player.Creature.CombatId==null || play.NetCombatCard.ToCardModelOrNull() is not {} card)return;
        try
        {
            var face=JsonSerializer.SerializeToElement(SnapshotCard(card));
            _publicPlays.Add(new(++_nextTicket,play,face));
            _overlay.Call("combat_visual_dirty");
            if(play.Player!=Player && NCombatRoom.Instance is {} room)
                ShowPartnerCard(room,play,card);
        }
        catch(Exception e){GD.PrintErr($"[SpireFrontier] Queue preview: {e.Message}");}
    }

    private object PublicPlays()
    {
        _publicPlays.RemoveAll(p=>p.Action.State is GameActionState.Finished or GameActionState.Canceled);
        return _publicPlays.Select(p=>new {
            ticket=p.Ticket,owner=p.Action.Player.Creature.CombatId,face=p.Face,target=p.Action.TargetId,
            waiting=p.Action.State==GameActionState.WaitingForExecution
        }).ToArray();
    }

    // This native entry point reuses the queue's positioning, tweens and
    // cancellation handling without requiring a multiplayer cursor. The action
    // passed by a replica is only a visual handle and is never enqueued.
    private static void ShowPartnerCard(NCombatRoom room,PlayCardAction play,CardModel card)
    {
        if(room.Ui.PlayQueue.GetCardNode(card)!=null || room.GetCreatureNode(play.Player.Creature) is not {} actor ||
            NCard.Create(card) is not {} node)return;
        room.Ui.PlayContainer.AddChild(node);
        node.GlobalPosition=actor.VfxSpawnPosition;
        node.Scale=Vector2.One*.25f;
        node.UpdateVisuals(PileType.Play,CardPreviewMode.Normal);
        node.SetPreviewTarget(play.Target);
        room.Ui.PlayQueue.ReAddCardAfterPlayerChoice(node,play);
    }

    // Keep the wire protocol's one outstanding order per seat, but allow the
    // player to queue multiple DIFFERENT cards without waiting for a round trip.
    private sealed record PlannedPlay(PlayCardAction Action,CardModel Card,int Id,int Target,int Turn)
    {
        internal int Ack;
    }
    private readonly List<PlannedPlay> _plannedCards=[];
    private int? _endAfterCards;
    private bool OrderInFlight => _overlay.Get("net").AsGodotObject().Get("last_order").AsInt32()!=_lastAppliedAck;

    // A quick click on End Turn belongs behind all cards already in the
    // local queue. Never apply that click to a later turn or a choice prompt.
    private void FlushEndTurn()
    {
        if(_endAfterCards is not int turn)return;
        if(Player?.PlayerCombatState?.TurnNumber!=turn || !_activeReplica)
        {
            _endAfterCards=null;
            return;
        }
        if(_plannedCards.Count>0 || OrderInFlight)return;
        if(_overlay.Call("replica_order","end",-1,-1).AsBool())_endAfterCards=null;
    }
    private readonly Dictionary<int,CardModel> _partnerCards=[];
    private bool IsPlanned(CardModel model)=>_plannedCards.Any(p=>p.Card==model);

    private void PlanCard(PlayCardAction play,CardModel model,int id,int target)
    {
        if(_endAfterCards!=null || IsPlanned(model) || model.Owner!=Player || Player?.PlayerCombatState is not {} pc ||
            model.Pile!=pc.Hand || NPlayerHand.Instance?.GetCardHolder(model) is not {CardNode:not null} holder ||
            NCardPlayQueue.Instance is not {} queue)return;
        queue.OnLocalCardPlayed(play,holder,model);
        _plannedCards.Add(new(play,model,id,target,pc.TurnNumber));
#if FRONTIER_TEST
        GD.Print($"SF_TEST QUEUED card={id} count={_plannedCards.Count} native={queue.GetCardNode(model)!=null}");
#endif
        DispatchNextCard();
    }

    private void DispatchNextCard()
    {
        if(!_activeReplica || _leaving || Player?.PlayerCombatState is not {} pc ||
            _plannedCards.Any(p=>p.Ack>_lastAppliedAck) || OrderInFlight)return;
        while(_plannedCards.FirstOrDefault(p=>p.Ack==0) is {} p)
        {
            if(p.Turn==pc.TurnNumber && p.Card.Pile==pc.Hand && _available.GetValueOrDefault(p.Card) &&
                (p.Target<0 || _actors.GetValueOrDefault(p.Target) is {IsAlive:true}) &&
                _overlay.Call("replica_order","play",p.Id,p.Target).AsBool())
            {
                p.Ack=_lastAppliedAck+1;
                return;
            }
            _plannedCards.Remove(p);
            NCardPlayQueue.Instance?.RemoveCardFromQueueForCancellation(p.Action);
        }
    }

#if FRONTIER_TEST
    internal int ExecutedPreviews { get; private set; }
#endif
    private void DisplayExecution(NCombatRoom room,CardModel card)
    {
        var queue=room.Ui.PlayQueue;
        if(queue.GetCardNode(card) is not {} node)return;
        queue.RemoveCardFromQueueForExecution(card);
        node.Reparent(room.Ui.PlayContainer);
        node.AnimCardToPlayPile();
        // Replica piles are reconciled directly instead of running CardPileCmd.
        // We therefore also own the visual exit from the play container.
        var tween=node.CreateTween();
        tween.TweenInterval(.28);
        tween.TweenProperty(node,"modulate:a",0f,.16);
        tween.TweenCallback(Callable.From(()=>node.QueueFreeSafely()));
#if FRONTIER_TEST
        ExecutedPreviews++;
        GD.Print($"SF_TEST QUEUE EXECUTE card={card.Id.Entry} owner={card.Owner.NetId}");
#endif
    }

    private void SyncCardQueue(JsonElement frame,NCombatRoom room)
    {
        var hand=frame.GetProperty("hand").EnumerateArray().Select(c=>c.GetProperty("id").GetInt32()).ToHashSet();
        int turn=frame.GetProperty("turn").GetInt32();
        bool stop=frame.GetProperty("enemy").GetBoolean() || frame.GetProperty("done").GetBoolean() ||
                  frame.GetProperty("pick").GetArrayLength()>0;
        var own=new HashSet<int>();
        var tickets=new HashSet<int>();
        if(frame.TryGetProperty("plays",out var plays) && plays.ValueKind==JsonValueKind.Array)
        foreach(var row in plays.EnumerateArray().Take(64))
        {
            try
            {
                var owner=_actors.GetValueOrDefault(row.GetProperty("owner").GetInt32())?.Player;
                if(owner==null)continue;
                var face=row.GetProperty("face");
                if(owner==Player)
                {
                    own.Add(face.GetProperty("id").GetInt32());
                    continue;
                }
                int ticket=row.GetProperty("ticket").GetInt32();
                if(!tickets.Add(ticket))continue;
                if(!_partnerCards.TryGetValue(ticket,out var card))
                {
                    string model=face.GetProperty("model").GetString()!;
                    if(!_catalog!.TryGetValue(model,out var template))continue;
                    card=template.ToMutable();
                    card.Owner=owner;
                    _partnerCards[ticket]=card;
                    RestoreFace(face,card,true);
                    uint? target=row.GetProperty("target") is {ValueKind:JsonValueKind.Number} id
                        ?_actors.GetValueOrDefault(id.GetInt32())?.CombatId:null;
                    ShowPartnerCard(room,new PlayCardAction(owner,default,card.Id,target),card);
                }
                if(!row.GetProperty("waiting").GetBoolean())DisplayExecution(room,card);
            }
            catch(Exception e){GD.PrintErr($"[SpireFrontier] Partner card preview: {e.Message}");}
        }
        foreach(var ticket in _partnerCards.Keys.Except(tickets).ToArray())
        {
            var card=_partnerCards[ticket];
            if(room.Ui.PlayQueue.GetCardNode(card) is {} node)room.Ui.PlayQueue.RemoveCardFromQueueForCancellation(node);
            Cards.Remove(card);
            _partnerCards.Remove(ticket);
        }
        foreach(var p in _plannedCards.ToArray())
        {
            bool held=hand.Contains(p.Id);
            if(p.Turn==turn && held && !stop && (p.Ack==0 || p.Ack>_lastAppliedAck || own.Contains(p.Id)))continue;
            _plannedCards.Remove(p);
            if(!held && p.Ack>0 && p.Ack<=_lastAppliedAck)DisplayExecution(room,p.Card);
            else room.Ui.PlayQueue.RemoveCardFromQueueForCancellation(p.Action);
        }
    }
}
