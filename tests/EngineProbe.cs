// Opt-in integration driver. Excluded from release builds.
using System.Text.Json.Nodes;
using System.Net;
using System.Net.Sockets;
using Dict = Godot.Collections.Dictionary;
using NCard = MegaCrit.Sts2.Core.Nodes.Cards.NCard;
using Godot;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.Nodes.Vfx.Cards;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.ValueProps;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.GameActions;
using MegaCrit.Sts2.Core.Nodes.CommonUi;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Runs;

namespace SpireFrontier;

internal static class EngineProbe
{
    private static CanvasLayer View = null!;
    private static string Tag = "";
    private static (string Map,string Encounter,string[] Actors) AllyFixture=>Tag switch
    {
        "ally352pair"=>("overgrowth","wisp_bear",["铁甲战士"]),
        "ally352team"=>("wastes","raven_guard",["捏奥","铁匠·烬锤","静默猎手"]),
        "ally352m2"=>("underdocks","deep_kraken",["静默猎手"]),
        "ally352m3"=>("wastes","giant_skull",["捏奥"]),
        "ally352m4"=>("astral","lighthouse",["储君"]),
        "ally352m5"=>("hive","choir_newt",["愚者"]),
        "ally352m6"=>("dune","mask_idol",["佩尔"]),
        "ally352m7"=>("factory","rod_forge",["捏奥"]),
        "ally352m8"=>("ruins","alch_forge",["药师·芦苇"]),
        _=>("overgrowth","sylph_crown",["捏奥"])
    };
    internal static void PrepareStory(EngineSession s)
    {
        if(Tag.StartsWith("ally352"))
        {
            foreach(var actor in AllyFixture.Actors)s.RegisterCompanion(actor);
            return;
        }
        if(Tag.StartsWith("crew31"))
        {
            if(Tag=="crew31bar")HarmonyLib.AccessTools.Field(typeof(EngineSession),"_names").SetValue(s,new[]{"灰烬旅人","Lin","River","舟"});
            foreach(string n in Tag.EndsWith("B")? new[]{"观者","愚者","巡林人·萨因"} : new[]{"捏奥","铁匠·烬锤","静默猎手"})s.RegisterCompanion(n);
            return;
        }
        if(!Tag.Contains("sixseat"))return;
        string[] cast=["铁甲战士","捏奥","巡林人·萨因"];
        for(int i=s.CompanionCount;i<3;i++)s.RegisterCompanion(cast[i]);
        s.RegisterEscort();
        if(s.CompanionCount!=3)throw new Exception("six reinforcement limit");
    }
    private static int Round;
    private static string Key = "";
    private static bool Reverse => Tag.Contains("reverse");
    private static bool Host => Tag.StartsWith("host");
    private static bool Guest => Tag.StartsWith("guest");
    private static string Mate => Net.Get("ally").AsGodotDictionary().TryGetValue("stage",out var stage) ? stage.AsString() : "";
    private static bool Live => Net.Get("live").AsBool();
    private static async Task Send(string name, int arg, string expected)
    {
        await Until(() => Net.Get("pending").AsInt64()==0, "pending");
        Act(name,arg);
        await Until(() => Stage==expected && Net.Get("pending").AsInt64()==0, "sent " + name);
    }
    // Constrain a fixture's candidate list, leaving the real on-entry roll in place.
    private static void FixturePool(string encounter)
    {
        var region=G.Call("region").AsGodotDictionary();
        // Exercise tooth extraction deterministically. Distribution is tested separately.
        if(Tag.Contains("tooth"))
        {
            var chances=region["trophy_chances"].AsGodotArray();
            for(int i=0;i<chances.Count;i++)chances[i]=i==1?100:0;
        }
        region["pools"].AsGodotDictionary()["weak"]=new Godot.Collections.Array {encounter};
        var biomes=region["generator"].AsGodotDictionary()["biomes"].AsGodotArray();
        foreach(var area in biomes)
            area.AsGodotDictionary()["weak"]=new Godot.Collections.Array {encounter};
    }
    // Test-only adapter. Exercises the same friend buttons, handshake, frame parser and session lifecycle.
    private static readonly TcpListener?[] listeners=new TcpListener?[4];
    private static readonly TcpClient?[] sockets=new TcpClient?[4];
    private static int Peer=>Host?0:Tag.StartsWith("guestb")?2:Tag.StartsWith("guestc")?3:1;
    private static int Leader=>Tag.Contains("relay")?1:0;
    private static readonly Queue<(ulong Due,byte[] Payload)> Delayed=[];
    private static bool SlowPair=>Tag.EndsWith("queue371lag");
    private static Dict Bridge(string op,string arg,byte[] data)
    {
        int port=Host?(op.Contains('@')?op[^1]-'0':1):Peer;
        ref var listen=ref listeners[port];
        ref var client=ref sockets[port];
        op=op.Split('@')[0];
        switch(op)
        {
            case "friends":
                var people=new Godot.Collections.Array();
                people.Add(new Dict {["name"]="林间旅人",["playing"]=false,["id"]="test-offline"});
                people.Add(new Dict {["name"]="雨夜守灯人",["playing"]=true,["id"]="test"});
                return new Dict {["friends"]=people};
            case "invite":
                if(!arg.StartsWith("test"))throw new Exception("wrong friend");
                listen=new TcpListener(IPAddress.Loopback,(Tag.EndsWith("queue371worm")?38882:38872)+port);
                listen.Start();
                break;
            case "join":
                client=new TcpClient {NoDelay=true};
                client.Connect(IPAddress.Loopback,(Tag.EndsWith("queue371worm")?38882:38872)+port);
                break;
            case "poll":
                if(client==null)
                {
                    if(!listen!.Pending())return new Dict {["state"]="waiting"};
                    client=listen.AcceptTcpClient();
                    client.NoDelay=true;
                }
                var chunks=new Godot.Collections.Array();
                if(client.Available>0)
                {
                    var bytes=new byte[Math.Min(65536,client.Available)];
                    client.GetStream().ReadExactly(bytes);
                    if(SlowPair)Delayed.Enqueue((Time.GetTicksMsec()+110,bytes));
                    else chunks.Add(bytes);
                }
                else if(client.Client.Poll(0,SelectMode.SelectRead) && client.Available==0)return new Dict {["error"]="disconnected"};
                while(Delayed.TryPeek(out var next) && next.Due<=Time.GetTicksMsec())
                    chunks.Add(Delayed.Dequeue().Payload);
                return new Dict {["state"]="connected",["chunks"]=chunks};
            case "send":
                try { client!.GetStream().Write(data); }
                catch (System.IO.IOException) { return new Dict {["error"]="disconnected"}; }
                break;
            case "close":GD.Print($"SF_TEST CLOSE {port}");client?.Dispose();listen?.Stop();client=null;listen=null;break;
        }
        return new Dict {["name"]="雨夜守灯人"+port,["token"]="test-invitation"+port};
    }

    private static bool WornOnce(string key)
    {
        int tier = key.Split(':')[1][0]-'0';
        int[] remaining = [79,59,34,19];
        return key.Contains($"~{remaining[tier]}@");
    }
    private static async Task QuadStart()
    {
        Data["relics"]=new Godot.Collections.Array{"anchor:0","anchor:1"};
        if(Tag.Contains("gear"))Data["relics"].AsGodotArray().Add("bone_drum:0");
        Net.Set("transport",Callable.From<string,string,byte[],Dict>(Bridge));
        var deck=Data["deck"].AsGodotArray();
        Data["lv"]=6;
        for(int i=0;i<deck.Count;i++)deck[i]="SfGust:"+(i==0?Peer:0);
        if(G.Call("restriction").AsString()!="")throw new Exception(G.Call("restriction").AsString());
        if(Host)
        {
            for(int n=1;n<=3;n++)
                if(!Net.Call("connect_friend","test"+n).AsBool())throw new Exception("invite "+n);
            if(Net.Call("connect_friend","test4").AsBool())throw new Exception("fifth player");
            GD.Print("SF_TEST FOUR PORTS");
            await Until(()=>Net.Get("peer_ready").AsBool(),"four ready",1250);
            GD.Print($"SF_TEST ROSTER {Net.Get("roster")} {Net.Get("note")}");
            if(Net.Get("roster").AsGodotArray().Count!=4)throw new Exception("roster");
            if(Tag.Contains("img")){View.Call("go","net");await Capture("party20");View.Call("go","");}
            Act("launch");
            FixturePool("sylph_crown");
            if(Tag.Contains("wide"))
            {
                foreach(var member in Net.Call("members").AsGodotDictionary().Values)
                {
                    var equipped=member.AsGodotObject().Get("s").AsGodotDictionary()["relics"].AsGodotArray();
                    while(equipped.Count<34)equipped.Add("ink_mask:0");
                    equipped.Add("bone_drum:0");
                }
                Net.Call("publish");
            }
            if (Tag.Contains("fire"))
                foreach(var member in Net.Call("members").AsGodotDictionary().Values)
                {
                    var bag=member.AsGodotObject().Get("s").AsGodotDictionary()["bag"].AsGodotArray();
                    bag.Add("mat/stone/10");
                    bag.Add("vajra:1");
                }
        }
        else
        {
            Net.Call("connect_friend","");
            await Until(()=>Live,"joined",500);
            GD.Print($"SF_TEST CONNECTED {Peer}");
            Net.Call("prepare");
            GD.Print($"SF_TEST PREPARED {Net.Get("me")} {Net.Get("note")}");
        }
        await Until(()=>Stage=="map","launch four",950);
        if(Peer==Leader){await Send("move",1,"battle");return;}
        await Until(()=>Net.Call("has_battle",1).AsBool(),"battle marker",440);
        // Local test barrier. The fourth player moves only once the first two
        // arrivals are in play. No arbitrary delay tied to the speed of loading.
        if(Tag.Contains("latejoin") && Peer==3)
        {
            using var signal=new EventWaitHandle(false,EventResetMode.ManualReset,"SpireFrontierProbeThirdWave");
            await Until(()=>signal.WaitOne(0),"waiting for second round",1150);
        }
        await Send("move",1,"map");
        await Until(()=>Active && EngineSession.Current?.ReplicaReady==true,"four replica",1100);
        var me=EngineSession.Current!;
        int expected=Tag.Contains("sixseat")?7:4;
        if(Tag.Contains("latejoin") && Peer!=3)
        {
            if(Frame["round"].AsInt32()!=2 || me.State!.Players.Count!=expected-1)
                throw new Exception("first wave roster");
            RunManager.Instance.ActionQueueSynchronizer.RequestEnqueue(
                new EndPlayerTurnAction(me.Player!,me.Player!.PlayerCombatState!.TurnNumber));
        }
        await Until(()=>Frame["team"].AsGodotArray().Count==expected && me.State!.Players.Count==expected && Active,"party size",950);
        if(Tag.Contains("latejoin") && Frame["round"].AsInt32()!=3)throw new Exception("arrival round");
        await Delay(1.8);
        var pc=me.Player!.PlayerCombatState!;
        if(pc.Hand.Cards.Count!=5 || pc.AllPiles.SelectMany(p=>p.Cards).Max(card=>me.Cards[card].Tier)!=Peer)throw new Exception("wrong hand");
        GD.Print($"SF_TEST QUAD REPLICA slot={Peer} tier={Peer} team={expected}");
        await Capture("partyCombat20");
        if(Tag.Contains("gear"))
        {
            View.Call("battle_map");
            if(View.Get("battle_chart").VariantType==Variant.Type.Nil)throw new Exception("support map");
            View.Call("close_chart");
            int gearSlot=Tag.Contains("wide") ? 34 : 2;
            var casts=Peer==2 ? 1 : 2;
            for(int n=1;n<=casts;n++)
            {
                if(!me.ClickRelic(gearSlot))throw new Exception("replica charge "+n);
                await Until(()=>me.GearLeft(gearSlot)==2-n && me.Player!.Creature.GetPowerAmount<StrengthPower>()==n &&
                    Frame["ack"].AsInt32()==Net.Get("last_order").AsInt32(),"replica charge spent");
            }
            if(casts==2 && (me.ClickRelic(gearSlot) || !Frame["spentRelics"].AsGodotArray().Contains(gearSlot)))throw new Exception("replica charge reused");
            if(Tag.Contains("wide") && (me.GearLeft(2)!=2 || me.GearLocked(2)))throw new Exception("low slot shared state");
            GD.Print("SF_TEST QUAD RELIC PASS "+Peer+" slot="+gearSlot);
        }
        if(Peer==3 && Tag.Contains("gone"))
        {
            Net.Call("stop");
            await Until(()=>EngineSession.Current==null && Stage=="map","local disconnect",350);
            GD.Print("SF_TEST DROPPED PASS");
            View.GetTree().Quit();return;
        }
        var victim=CombatManager.Instance.DebugOnlyGetState()!.HittableEnemies.First();
        if(!pc.Hand.Cards[0].TryManualPlay(victim))throw new Exception("cannot play");
        await Until(()=>pc.Energy==2 && pc.Hand.Cards.Count==4,"individual action",400);
        GD.Print($"SF_TEST QUAD PLAY slot={Peer}");
        RunManager.Instance.ActionQueueSynchronizer.RequestEnqueue(new EndPlayerTurnAction(me.Player!,pc.TurnNumber));
        await Until(()=>Stage=="loot" && EngineSession.Current==null,"settle team",950);
        if(!Data["seen"].AsGodotArray().Any(k=>k.AsString()=="sylph_crown"))throw new Exception("missing ally sighting");
        if(Data["pos"].AsInt32()!=1 || Data["deck"].AsGodotArray().Any(k=>!WornOnce(k.AsString())))throw new Exception("wear");
        await Extract();
    }
    private static async Task QuadLeader(EngineSession s,CombatState state,MegaCrit.Sts2.Core.Entities.Players.Player player)
    {
        var q=RunManager.Instance.ActionQueueSynchronizer;
        var pc=player.PlayerCombatState!;
        bool late=Tag.Contains("latejoin");
        await Until(()=>Data.TryGetValue("reinforcement",out var r) && r.AsGodotDictionary().Count==(late?2:3),"first seats",850);
        await Delay(1);
        if(s.Support!=null)throw new Exception("early admission");
        q.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
        await Until(()=>pc.TurnNumber>1 && q.CombatState.ToString()=="PlayPhase","admission",640);
        int expected=Tag.Contains("sixseat")?7:4;
        if(late)
        {
            if(state.Players.Count!=expected-1)throw new Exception("early fourth player");
            using var signal=new EventWaitHandle(false,EventResetMode.ManualReset,"SpireFrontierProbeThirdWave");
            signal.Set();
            await Until(()=>Data["reinforcement"].AsGodotDictionary().Count==3,"last seat",550);
            await Delay(.5);
            q.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
            await Until(()=>pc.TurnNumber>2 && q.CombatState.ToString()=="PlayPhase","second wave",1500);
            GD.Print("SF_TEST LATE ARRIVAL "+state.Players.Count);
        }
        if(state.Players.Count!=expected)throw new Exception("wrong number of players");
        GD.Print("SF_TEST ADMITTED "+state.Players.Count);
        await Capture("partyOwner20");
        q.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
        await Until(()=>pc.TurnNumber>(late?3:2) && q.CombatState.ToString()=="PlayPhase","end all",1500);
        GD.Print("SF_TEST QUAD TURN PASS");
        await Delay(1.2);
        await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
        await CombatManager.Instance.CheckWinCondition();
    }

    private static async Task CueTour(EngineSession session,CombatState battle)
    {
        var room=NCombatRoom.Instance!;
        var source=session.Support!.Creature;
        var target=battle.HittableEnemies.First();
        var before=target.CurrentHp;
        var layer=room.CombatVfxContainer;
        VfxCmd.PlayFullScreenInCombat("vfx/vfx_adrenaline",source);
        await Delay(.6);
        layer.AddChild(NShivThrowVfx.Create(source,target,Colors.Green)!);
        await Delay(.4);
        layer.AddChild(NBigSlashVfx.Create(target)!);
        layer.AddChild(NBigSlashImpactVfx.Create(target)!);
        await Delay(.65);
        layer.AddChild(NDaggerSprayFlurryVfx.Create(source,Colors.Orange,true)!);
        layer.AddChild(NDaggerSprayImpactVfx.Create(target,Colors.Orange,true)!);
        await Delay(.52);
        room.BackCombatVfxContainer.AddChild(NFanOfKnivesVfx.Create(source)!);
        room.PlaySplashVfx(target,Colors.Cyan);
        layer.AddChild(NPoisonImpactVfx.Create(target)!);
        layer.AddChild(NGaseousImpactVfx.Create(CombatSide.Enemy,battle,Colors.LimeGreen)!);
        await Delay(.55);
        layer.AddChild(NFireBurningVfx.Create(target,1f,true)!);
        layer.AddChild(NFireBurstVfx.Create(target,1f)!);
        await Delay(.55);
        layer.AddChild(NHorizontalLinesVfx.Create(Colors.Aquamarine,.65,true)!);
        NRun.Instance!.GlobalUi.AddChild(NSmokyVignetteVfx.Create(Colors.Aquamarine,Colors.Cyan)!);
        VfxCmd.PlayOnSide(CombatSide.Enemy,"vfx/vfx_giant_horizontal_slash",battle);
        room.RadialBlur();
        await Delay(.6);
        NPowerUpVfx.CreateNormal(source);
        layer.AddChild(NLineBurstVfx.Create(source)!);
        await Delay(.56);
        layer.AddChild(NSweepingBeamVfx.Create(source,battle.HittableEnemies.ToList())!);
        await Delay(.6);
        layer.AddChild(NLargeMagicMissileVfx.Create(room.GetCreatureNode(target)!.GetBottomOfHitbox(),Colors.Cyan)!);
        await Delay(.6);
        layer.AddChild(NMinionDiveBombVfx.Create(source,target)!);
        await Delay(.65);
        if(before!=target.CurrentHp)throw new Exception("visual replay affected combat");
        GD.Print("SF_TEST CUE TOUR PASS");
    }

    // --sf-check=hostqueue371 / guestqueue371, in separate smoke sandboxes.
    // Hold the authority's action executor still so even a fast machine must
    // transmit all three queued visuals before starting the first animation.
    private static bool QueueFixture=>Tag.Contains("queue371");
    private static string QueueEncounter=>Tag.EndsWith("mawler") ? "mawler" :
        Tag.EndsWith("worm") ? "fuzzy_wurm_crawler" : "sylph_crown";
    private static async Task CheckAuthorityQueue(EngineSession session,CombatState state)
    {
        var room=NCombatRoom.Instance!;
        var queues=RunManager.Instance.ActionQueueSet;
        var own=session.Player!.PlayerCombatState!;
        var ally=session.Support!.PlayerCombatState!;
        var sent=new List<PlayCardAction>();
        void Observe(GameAction action){if(action is PlayCardAction play)sent.Add(play);}
        queues.ActionEnqueued+=Observe;
        try
        {
            queues.PauseAllPlayerQueues();
            try
            {
                await Until(()=>sent.Count>=2,"two support orders",700);
                var pair=sent.Select(p=>p.NetCombatCard.ToCardModel()).ToArray();
                if(pair.Length!=2 || pair[0]==pair[1] || pair.Any(c=>c.Owner!=session.Support ||
                    room.Ui.PlayQueue.GetCardNode(c)==null) || ally.Hand.Cards.Count!=5 || ally.Energy!=3)
                    throw new Exception("support queue wrong before execution");
                if(!own.Hand.Cards[0].TryManualPlay(state.HittableEnemies.First()) ||
                    room.Ui.PlayQueue.GetCardNode(own.Hand.Cards[0])==null)
                    throw new Exception("host queue missing");
                await Delay(1.5);
            }
            finally {queues.UnpauseAllPlayerQueues();}
            await Until(()=>sent.Count>=3 && sent.All(a=>a.CompletionTask.IsCompletedSuccessfully),"actions resolved",420);
            if(sent.Count!=3 || sent.Count(a=>a.Player==session.Support)!=2 ||
                ally.Energy!=1 || ally.Hand.Cards.Count!=3 || own.Energy!=2 ||
                room.Ui.PlayQueue.GetChildren().OfType<NCard>().Any())
                throw new Exception("wrong authority play count, cost or queue");
            GD.Print("SF_TEST QUEUE HOST PASS received=2 own=1 pending=0");
        }
        finally {queues.ActionEnqueued-=Observe;}
    }
    private static async Task CheckSupportQueue()
    {
        var room=NCombatRoom.Instance!;
        var seat=EngineSession.Current!.Player!;
        var pc=seat.PlayerCombatState!;
        var victim=CombatManager.Instance.DebugOnlyGetState()!.HittableEnemies.First();
        var pair=pc.Hand.Cards.Take(2).ToArray();
        var start=Frame["ack"].AsInt32();
        var authorized=RunManager.Instance.ActionQueueSet;
        var joined=EngineSession.Current!;
        int localPlays=0;
        void Observe(GameAction action){if(action is PlayCardAction)localPlays++;}
        authorized.ActionEnqueued+=Observe;
        try
        {
            // Both clicks happen in one frame, before the first ACK.
            foreach(var card in pair)
                if(!card.TryManualPlay(victim))throw new Exception("cannot submit consecutive cards");
            if(Net.Get("last_order").AsInt32()!=start+1 || pair.Any(c=>
                room.Ui.PlayQueue.GetCardNode(c)==null || room.Ui.Hand.GetCardHolder(c)!=null))
                throw new Exception("support did not stage two native cards under one ACK lock");
            if(SlowPair)
                RunManager.Instance.ActionQueueSynchronizer.RequestEnqueue(new EndPlayerTurnAction(seat,pc.TurnNumber));
            await Until(()=>Frame["ack"].AsInt32()==start+2 &&
                room.Ui.PlayQueue.GetChildren().OfType<NCard>().Any(n=>n.Model?.Owner!=seat),"partner queue",350);
            if(pair.Any(c=>room.Ui.PlayQueue.GetCardNode(c)==null) || pc.Hand.Cards.Count!=5 || pc.Energy!=3)
                throw new Exception("replica executed early");
            if(DisplayServer.GetName()!="headless")
            {
                using var shot=View.GetViewport().GetTexture().GetImage();
                shot.SavePng("user://queue371.png");
            }
            // With a buffered end-turn the authority can already be discarding
            // the remaining hand when the last partner animation finishes.
            var replica=EngineSession.Current!;
            await Until(()=>replica.ExecutedPreviews>=3 && Frame["plays"].AsGodotArray().Count==0 &&
                !room.Ui.PlayQueue.GetChildren().OfType<NCard>().Any() &&
                (SlowPair ? Frame["ack"].AsInt32()==start+3 : pc.Energy==1 && pc.Hand.Cards.Count==3),
                "replica drained three native visuals",450);
            if(replica.ExecutedPreviews!=3 || localPlays!=0 || Net.Get("last_order").AsInt32()!=start+(SlowPair?3:2) ||
                (!SlowPair && (pair.Any(c=>c.Pile!=pc.DiscardPile) || pc.Hand.Cards.Any(c=>room.Ui.Hand.GetCardHolder(c)==null))))
                throw new Exception("duplicate local execution, lost hand or wrong discard");
            GD.Print("SF_TEST QUEUE GUEST PASS sent=2 partner=1 localActions=0 pending=0");
        }
        finally {authorized.ActionEnqueued-=Observe;}
        if(!SlowPair)RunManager.Instance.ActionQueueSynchronizer.RequestEnqueue(new EndPlayerTurnAction(seat,pc.TurnNumber));
        await Until(()=>Stage=="loot" && EngineSession.Current==null && !View.Get("inside_engine").AsBool(),"queue battle exit",600);
        if(GodotObject.IsInstanceValid(room) && room.IsInsideTree())throw new Exception("old combat queue still mounted");
        if(!joined.ReplicaDeathCompleted)throw new Exception("death animation did not finish");
        GD.Print("SF_TEST QUEUE EXIT PASS");
        await Extract();
    }

    private static async Task PairedStart()
    {
        if(QueueFixture)
        {
            var cards=Data["deck"].AsGodotArray();
            for(int i=0;i<cards.Count;i++)cards[i]="SfGust:0";
        }
        if(Tag.Contains("factoryduo"))Data["map"]="factory";
        if(Guest && Tag.Contains("chron31"))
        {
            Data["quest"]="done";
            Data["crew"].AsGodotArray().Add("铁甲战士");
            Data["crew"].AsGodotArray().Add("储君");
            Data["tales"].AsGodotDictionary()["寻·故障机器人"]=8;
            Data["taking"].AsGodotArray().Add("寻·故障机器人");
        }
        if(Tag.Contains("kaleido"))Data["map"]="dune";
        if(Tag.Contains("stellar"))Data["map"]="astral";
        Net.Set("transport",Callable.From<string,string,byte[],Dict>(Bridge));
        if(Tag.Contains("outfit"))
        {
            Data["crew"].AsGodotArray().Add("铁甲战士");
            Data["quest"]="done";
            Data["rep"].AsGodotDictionary()["铁甲战士"]=Host?10:20;
            Data["bottles"]=new Godot.Collections.Array {Host?"poison_potion":"strength_potion"};
            Data["vault"]=new Godot.Collections.Array {Host?"blood_vial:1":"vajra:1"};
            View.Call("act","seek",Host?"静默猎手":"达弗");
        }
        if (Host)
        {
            if(Reverse)
            {
                var deck=Data["deck"].AsGodotArray();
                for(int i=0;i<deck.Count;i++)deck[i]="DaggerThrow:0";
            }
            if(Tag.Contains("img"))
            {
                View.Call("go","net");
                await Capture("steam19host");
                await Click(695,319);
                await Until(()=>Net.Get("hosting").AsBool(),"invite button");
            }
            else Net.Call("connect_friend","test");
            await Until(() => Net.Get("peer_ready").AsBool(), "ready",400);
            Act("launch");
            FixturePool(Tag.Contains("factoryduo")?"rod_forge":Tag.Contains("kaleido")?"prism_drake":Tag.Contains("stellar")?"homesick":Tag.Contains("wild") ? "sylph_crown" : "shrinker_beetle");
            if (Tag.Contains("tooth"))FixturePool("mawler");
            if (Tag.Contains("element"))FixturePool("wisp_bear");
            if(QueueFixture)FixturePool(QueueEncounter);
            if(Tag.Contains("raiders"))
            {
                var other=Net.Get("remote").AsGodotObject().Get("s").AsGodotDictionary();
                foreach(var account in new[]{Data,other})
                {
                    var layout=account["layout"].AsGodotDictionary();
                    layout["camp"]=new Godot.Collections.Array {1};
                    layout["nodes"].AsGodotArray()[1].AsGodotArray()[3]="normal";
                }
            }
            if(Reverse)
            {
                await Until(()=>Mate=="battle","guest leader");
                await AllyTest();
            }
            else Act("move",1);
        }
        else
        {
            var deck=Data["deck"].AsGodotArray();
            if(!Reverse && !QueueFixture) for(int i=0;i<deck.Count;i++) deck[i]=Tag.Contains("element")?"SfGust:0":"PommelStrike:0+";
            if(Tag.Contains("element")) Data["potions"]=new Godot.Collections.Array {"blood_potion","poison_potion:2"};
            if(Tag.Contains("img"))
            {
                View.Call("steam_invited","雨夜守灯人");
                await Capture("steam19guest");
                // Steam acceptance starts the connection automatically.
            }
            else Net.Call("connect_friend","");
            await Until(() => Live,"join");
            Net.Call("prepare");
            if(Reverse)
            {
                await Until(()=>Stage=="map","ready",220);
                await Send("move",1,"battle");
                return;
            }
            await Until(() => Stage=="map" && Mate=="battle","launch",220);
            if(QueueFixture || Tag.Contains("stellar") || Tag.Contains("kaleido") || Tag.Contains("factoryduo")){await AllyTest();return;}
            await Send("move",2,"map");
            await Send("search_cache",0,"loot");
            await Send("take",0,"loot");
            if (!Data["bag"].AsGodotArray()[2].AsString().StartsWith("mat/stone/") || G.Call("occupied").AsInt32()!=3) throw new Exception("material sync");
            if(Data["bag"].AsGodotArray().Count!=3 || Data.ContainsKey("slots")) throw new Exception("guest capacity");
            await Send("unpack",2,"loot");
            GD.Print("SF_TEST CAPACITY PASS");
            await Send("pass",0,"map");
            await Send("move",0,"map");
            await Send("move",14,"event");
            await Send("event",2,"map");
            GD.Print("SF_TEST EVENT PASS");
            await Send("field_store",0,"map");
            if(Data["deck"].AsGodotArray().Count!=21)throw new Exception("guest field store");
            await Send("field_add",2,"map");
            if(Data["deck"].AsGodotArray().Count!=22)throw new Exception("guest field add");
            GD.Print("SF_TEST FIELD CHANGE PASS");
            await Send("move",0,"map");
            await AllyTest();
        }
    }

    private static Godot.Collections.Dictionary Frame => Net.Get("frame").AsGodotDictionary();
    private static bool Active => Frame.TryGetValue("active",out var v) && v.AsBool();
    // PushInput injects events into a hidden viewport but GetMousePosition
    // still polls the desktop. Keep the drag fixture independent of the user.
    private static Vector2? dragPosition;
    [HarmonyLib.HarmonyPatch(typeof(Viewport),nameof(Viewport.GetMousePosition))]
    private static class DragPointer
    {
        private static void Postfix(Viewport __instance,ref Vector2 __result)
        {
            if(dragPosition is {} point && __instance==View.GetViewport())__result=point;
        }
    }
    private static async Task Click(float x,float y)
    {
        var pos=View.Get("book").As<Control>().GetGlobalTransformWithCanvas()*new Vector2(x,y);
        var viewport=View.GetViewport();
        viewport.PushInput(new InputEventMouseMotion { Position=pos,GlobalPosition=pos },true);
        await Delay(.15);
        foreach(var down in new[]{true,false})
            viewport.PushInput(new InputEventMouseButton { Position=pos,GlobalPosition=pos,ButtonIndex=MouseButton.Left,Pressed=down },true);
    }
    private static async Task AllyTest()
    {
        await Send("move",1,"map");
        if(!Data.ContainsKey("assist") || Data.ContainsKey("steps")) throw new Exception("reserve");
        GD.Print("SF_TEST QUEUED");
        if(Tag.Contains("early"))
        {
            await Until(()=>!Data.ContainsKey("assist"),"early end",400);
            if(Stage!="map" || Data.ContainsKey("steps") || Data["pos"].AsInt32()!=0 || Data["offers"].AsGodotArray().Count!=0)
                throw new Exception("early result");
            GD.Print("SF_TEST UNCHARGED PASS");
            await Send("exit",0,"report");
            await Send("camp",0,"camp");
            await Until(()=>!Net.Get("running").AsBool() && Live,"end");
            GD.Print("SF_TEST GUEST PASS");
            View.GetTree().Quit();
            return;
        }
        await Until(()=> Active,"reinforcement",550);
        if(!Tag.Contains("drop") || Tag.Contains("latedrop"))
        {
            await Until(()=>EngineSession.Current?.ReplicaReady==true,"native reinforcement",340);
            await Delay(.45);
            var pc=EngineSession.Current!.Player!.PlayerCombatState!;
            if(pc.Hand.Cards.Count!=Frame["hand"].AsGodotArray().Count || pc.Energy!=Frame["energy"].AsInt32() ||
                pc.DrawPile.Cards.Count!=Frame["draw"].AsInt32() || CombatManager.Instance.DebugOnlyGetState()!.RoundNumber!=2)
                throw new Exception("replicated piles or round");
            GD.Print($"SF_TEST REPLICA PASS hand={pc.Hand.Cards.Count} draw={pc.DrawPile.Cards.Count} round=2");
            await Delay(1.5);
            if(NCombatRoom.Instance!.Ui.DrawPile.Get("_currentCount").AsInt32()!=pc.DrawPile.Cards.Count)
                throw new Exception("HUD pile count");
            await Capture("native19mirror");
        }
        if(QueueFixture){await CheckSupportQueue();return;}
        if(Frame["turn"].AsInt32()!=1 || Frame["round"].AsInt32()!=2 || Frame["team"].AsGodotArray().Count!=(Tag.Contains("raiders")||Tag.Contains("chron31")?3:2))
            throw new Exception("wrong admission turn");
        if(Tag.Contains("drop"))
        {
            Net.Call("stop");
            if(Stage!="map" || Data.ContainsKey("steps") || Data.ContainsKey("assist"))throw new Exception("drop");
            await Until(()=>EngineSession.Current==null && !View.Get("inside_engine").AsBool(),"exit replica after disconnect",220);
            GD.Print("SF_TEST GUEST DROP PASS");
            await Delay(.5);
            View.GetTree().Quit();
            return;
        }
        var hand=Frame["hand"].AsGodotArray();
        var target=Frame["foes"].AsGodotArray()[0].AsGodotDictionary();
        if(Tag.Contains("factoryduo"))
        {
            if(Frame["foes"].AsGodotArray().Count!=5 || target["name"].AsString()!="rod_forge" ||
                target["element"].AsString()!="volt" || !target["intent"].AsString().Contains("雷攻") ||
                EngineSession.Current?.Region!="factory")throw new Exception("factory array frame "+Frame);
            if(Tag.Contains("chron31") && (EngineSession.Current.CompanionCount!=1 ||
               !Frame["team"].AsGodotArray().Any(x=>x.AsGodotDictionary()["story"].AsString()=="捏奥")))
                throw new Exception("guest quest ally");
            GD.Print("SF_TEST FACTORY SYNC PASS");
        }
        if(Tag.Contains("kaleido"))
        {
            if(Frame["foes"].AsGodotArray().Count!=5 || target["name"].AsString()!="prism_drake" ||
                target["element"].AsString()!="fire+earth" || !target["intent"].AsString().Contains("火＋土攻击") ||
                EngineSession.Current?.Region!="dune")throw new Exception("mirror array frame");
            GD.Print("SF_TEST KALEIDO SYNC PASS");
        }
        if(Tag.Contains("stellar"))
        {
            if(target["name"].AsString()!="homesick" || target["element"].AsString()!="light+dust" ||
                !target["intent"].AsString().Contains("光＋星尘攻击") || EngineSession.Current?.IsAstral!=true)
                throw new Exception("flagship frame");
            GD.Print("SF_TEST DUAL INTENT SYNC PASS");
        }
        if (Tag.Contains("wild"))
        {
            if (target["name"].AsString()!="sylph_crown" || target["element"].AsString()!="wind" ||
                !target["intent"].AsString().Contains("风攻") || target["seq"].AsInt32()<1) throw new Exception("wild frame");
            GD.Print("SF_TEST WILD FRAME PASS");
            if(Tag.Contains("img"))
            {
                await Delay(.77);
                GD.Print($"SF_TEST support {View.GetViewport().GetTexture().GetImage().SavePng("user://wild-support.png")}");
            }
        }
        var id=target["id"];
        var hp=target["hp"].AsInt32();
        GD.Print($"SF_TEST DRAW {hand.Count} hp={hp} {Frame["energy"]}");
        if(Tag.Contains("show")) {
            await Delay(.7);
            GD.Print($"SF_TEST ally {View.GetViewport().GetTexture().GetImage().SavePng("user://ally.png")}");
        }
        var seat=EngineSession.Current!.Player!;
        var fight=CombatManager.Instance.DebugOnlyGetState()!;
        var victim=fight.HittableEnemies.First();
        int spawnedNumbers=0;
        void TrackNumber(Node n){if(n is NDamageNumVfx)spawnedNumbers++;}
        if(Tag.Contains("img"))victim.GetVfxContainer()!.ChildEnteredTree+=TrackNumber;
        if(Tag.Contains("drag"))
        {
            var viewport=View.GetViewport();
            var holder=NCombatRoom.Instance!.Ui.Hand.GetCardHolder(seat.PlayerCombatState!.Hand.Cards[2])!;
            // Start on the visible face, above the bottom cancel strip.
            var src=holder.GetGlobalTransformWithCanvas()*new Vector2(0,-122);
            var dst=NCombatRoom.Instance.GetCreatureNode(victim)!.GetGlobalTransformWithCanvas()*new Vector2(0,-110);
            dragPosition=src;
            GD.Print($"SF_TEST DRAG {src} -> {dst}");
            viewport.PushInput(new InputEventMouseMotion {Position=src,GlobalPosition=src},true);
            await Delay(.3);
            viewport.PushInput(new InputEventMouseButton {Position=src,GlobalPosition=src,ButtonIndex=MouseButton.Left,Pressed=true},true);
            for(int i=1;i<=12;i++)
            {
                var pos=src.Lerp(dst,i/12f);
                dragPosition=pos;
                viewport.PushInput(new InputEventMouseMotion {Position=pos,GlobalPosition=pos,ButtonMask=MouseButtonMask.Left,Relative=(dst-src)/12},true);
                await Delay(.06);
            }
            await Delay(.28);
            GD.Print($"SF_TEST RELEASE target={dst} pointer={viewport.GetMousePosition()}");
            viewport.PushInput(new InputEventMouseButton {Position=dst,GlobalPosition=dst,ButtonIndex=MouseButton.Left,Pressed=false},true);
            await Delay(.12);
            dragPosition=null;
        }
        else if(!seat.PlayerCombatState!.Hand.Cards[0].TryManualPlay(victim))throw new Exception("replica cannot play");
        if(Reverse)
        {
            await Until(()=>Frame["pick"].AsGodotArray().Count>0,"discard options");
            if(Tag.Contains("img"))
            {
                await Capture("native19pick");
                var amount=Math.Min(7,Frame["pick"].AsGodotArray().Count);
                await Click(720-(amount-1)*91.5f,405);
            }
            else Net.Call("send_order","choose",0);
            await Until(()=>Frame["pick"].AsGodotArray().Count==0 && Frame["hand"].AsGodotArray().Count==4,"discard");
            GD.Print("SF_TEST DISCARD PASS");
        }
        else if (Tag.Contains("element"))
        {
            if(Frame["foes"].AsGodotArray().Count!=2)throw new Exception("mixed team size");
            await Until(()=>Frame["energy"].AsInt32()==2 && Frame["hand"].AsGodotArray().Count==4 &&
                Frame["foes"].AsGodotArray()[0].AsGodotDictionary()["hp"].AsInt32()<=hp-3,"three wind hits",220);
            await Until(()=>Frame["impacts"].AsGodotArray().Count>=3,"individual damage events");
            await Delay(.1);
            var impacts=Frame["impacts"].AsGodotArray().TakeLast(3).Select(h=>h.AsGodotDictionary()).ToArray();
            if(impacts.Any(h=>h["damage"].AsInt32()!=1 || h["blocked"].AsBool() || h["target"].AsInt32()!=id.AsInt32()))
                throw new Exception("expected 3 individual 1s");
            if(Tag.Contains("img"))
            {
                var layer=victim.GetVfxContainer()!;
                layer.ChildEnteredTree-=TrackNumber;
                int floating=spawnedNumbers;
                if(floating!=3)throw new Exception($"expected three native numbers, got {floating}");
                GD.Print($"SF_TEST DAMAGE NUMBERS {floating} {View.GetViewport().GetTexture().GetImage().SavePng("user://native19damage.png")}");
            }
            GD.Print("SF_TEST MIXED ALLY GUST PASS");
        }
        else await Until(()=>Frame["energy"].AsInt32()==2 && Frame["hand"].AsGodotArray().Count==6,"ally action");
        await Delay(.6);
        if(Frame["foes"].AsGodotArray()[0].AsGodotDictionary()["hp"].AsInt32()>=hp)throw new Exception("damage");
        GD.Print("SF_TEST ALLY CARD PASS");
        if(seat.PlayerCombatState!.Energy!=2 || seat.PlayerCombatState.Hand.Cards.Count!=Frame["hand"].AsGodotArray().Count ||
            victim.CurrentHp!=Frame["foes"].AsGodotArray()[0].AsGodotDictionary()["hp"].AsInt32())throw new Exception("replicated play");
        GD.Print("SF_TEST REPLICA PLAY PASS");
        RunManager.Instance.ActionQueueSynchronizer.RequestEnqueue(new UsePotionAction(seat.Potions.Last(),victim,true));
        await Until(()=>Frame["potions"].AsGodotArray().Count==1,"drink");
        await Delay(.6);
        if(Tag.Contains("element"))
        {
            await Until(()=>Frame["foes"].AsGodotArray()[0].AsGodotDictionary()["powers"].AsString().Contains("12"),"upgraded poison potion");
            GD.Print("SF_TEST ALLY ALCHEMY PASS");
        }
        GD.Print("SF_TEST POTION PASS");
        if(Tag.Contains("tourfx"))
        {
            foreach(var (kind,name) in new[]{("full","adrenaline20"),("NBigSlashVfx.","slash20"),("NDaggerSprayFlurryVfx.","daggers20"),("NFireBurningVfx.","fire20"),("NHorizontalLinesVfx.","wind20"),("NSweepingBeamVfx.","beam371"),("NLargeMagicMissileVfx.","missile371"),("NMinionDiveBombVfx.","dive371")})
            {
                await Until(()=>Frame["fx"].AsGodotArray().Any(v=>v.AsGodotDictionary()["kind"].AsString().StartsWith(kind)),"cue "+kind,170);
                if(Tag.Contains("img"))
                {
                    await Delay(.14);
                    GD.Print($"SF_TEST CAPTURE {name} {View.GetViewport().GetTexture().GetImage().SavePng("user://"+name+".png")}");
                }
            }
        }
        await Until(()=>Frame["team"].AsGodotArray()[0].AsGodotDictionary()["done"].AsBool(),"leader done",300);
        if(seat.Potions.Count()!=1)throw new Exception("replica potion count");
        await Capture("native19powers");
        if(Tag.Contains("img"))
        {
            var button=NCombatRoom.Instance!.Ui.EndTurnButton;
            var center=View.Get("book").As<Control>().GetGlobalTransformWithCanvas().AffineInverse()*
                (button.GetGlobalTransformWithCanvas()*(button.Size/2));
            GD.Print($"SF_TEST END CLICK {center}, state={button.Get("_state")}");
            await Click(center.X,center.Y);
        }
        else RunManager.Instance.ActionQueueSynchronizer.RequestEnqueue(new EndPlayerTurnAction(seat,seat.PlayerCombatState!.TurnNumber));
        await Until(()=>Active && Frame["turn"].AsInt32()==2,"shared turn",400);
        GD.Print("SF_TEST SHARED END PASS");
        if(Tag.Contains("stellar"))
        {
            await Until(()=>seat.PlayerCombatState!.Stars==1,"replica star");
            if(seat.PlayerCombatState!.Energy!=4 || seat.Creature.GetPowerAmount<StrengthPower>()!=1)
                throw new Exception("replica overflow");
            GD.Print("SF_TEST STARS SYNC PASS");
        }
        if(Tag.Contains("chain"))
        {
            await Until(()=>seat.PlayerCombatState!.TurnNumber==2 && fight.RoundNumber==3,"resync round three");
            await Delay(.5);
            if(seat.PlayerCombatState!.Energy!=Frame["energy"].AsInt32() ||
               seat.PlayerCombatState.DiscardPile.Cards.Count!=Frame["discard"].AsInt32() ||
               seat.Creature.CurrentHp!=Frame["team"].AsGodotArray()[1].AsGodotDictionary()["hp"].AsInt32())
                throw new Exception("round three diverged");
            if(Tag.Contains("guard"))
            {
                await Until(()=>Frame["impacts"].AsGodotArray().Count>=6,"blocked and partial impact",200);
                var results=Frame["impacts"].AsGodotArray().Select(h=>h.AsGodotDictionary()).ToArray();
                if(results[3]["damage"].AsInt32()!=12 || !results[4]["blocked"].AsBool() || results[4]["damage"].AsInt32()!=0 ||
                    results[5]["blocked"].AsBool() || results[5]["damage"].AsInt32()!=3)throw new Exception("blocked impact value");
                if(Tag.Contains("img"))
                {
                    await Delay(.12);
                    GD.Print($"SF_TEST GUARD {View.GetViewport().GetTexture().GetImage().SavePng("user://native19guard.png")}");
                }
                GD.Print("SF_TEST BLOCK PASS");
            }
            await Capture("native19third");
            var end=NCombatRoom.Instance!.Ui.EndTurnButton;
            if(end.Get("_state").AsInt32()!=0)throw new Exception("turn button disabled");
            if(Tag.Contains("img"))
            {
                var pos=View.Get("book").As<Control>().GetGlobalTransformWithCanvas().AffineInverse()*
                    (end.GetGlobalTransformWithCanvas()*(end.Size/2));
                await Click(pos.X,pos.Y);
            }
            else end.CallReleaseLogic();
            await Until(()=>Active && Frame["turn"].AsInt32()==3 && fight.RoundNumber==4,"second shared end",350);
            GD.Print("SF_TEST CHAIN PASS");
        }
        if(Tag.Contains("show"))
        {
            await Delay(.4);
            await Click(720,645);
            GD.Print("SF_TEST MOUSE FINISH");
        }
        await Until(()=>Stage=="loot" && EngineSession.Current==null && !View.Get("inside_engine").AsBool(),"ally loot",450);
        if(Data.ContainsKey("steps") || Data["pos"].AsInt32()!=1) throw new Exception("move");
        if(Data["deck"].AsGodotArray().Any(k=>!WornOnce(k.AsString())))throw new Exception("wear");
        if(Data["bag"].AsGodotArray().Count!=1)throw new Exception("potion count");
        if (Tag.Contains("tooth"))
        {
            if (Data["offers"].AsGodotArray().Count!=0 || Data["floor"].AsGodotArray()[0].AsString()!="mat/mawler_tooth/1")
                throw new Exception("multiplayer drop");
            await Send("take",0,"loot");
            GD.Print("SF_TEST ASSIST TOOTH PASS");
        }
        if(Data["offers"].AsGodotArray().Count>0) await Send("reward",1,"loot");
        await Extract();
    }
    private static async Task Extract()
    {
        if (Tag.Contains("raiders"))
        {
            await Send("pass",0,"rescue");
            await Send("recruit",0,"map");
            if(Data["quest"].AsString()!="return")throw new Exception("personal quest");
            GD.Print("SF_TEST TEAM QUEST PASS");
        }
        else await Send("pass",0,"map");
        await Send("move",0,"map");
        if(Tag.Contains("fire"))
        {
            await Send("move",4,"map");
            var bag=Data["bag"].AsGodotArray();
            await Send("field_wear",bag.IndexOf("vajra:1"),"map");
            if(!Data["relics"].AsGodotArray().Contains("vajra:1")) throw new Exception("field wear");
            await Send("field_stow",Data["relics"].AsGodotArray().IndexOf("vajra:1"),"map");
            if(Tag.Contains("quad") && (Data["relics"].AsGodotArray().Count!=(Tag.Contains("gear")?3:2) || G.Call("bonus","初始格挡").AsInt32()!=17)) throw new Exception("field anchors");
            View.Call("act","fire_repair","deck/0");
            await Until(()=>Net.Get("pending").AsInt64()==0 && Data["fire"].AsInt32()==1,"fire repair",350);
            if(G.Call("carried","stone").AsInt32()!=9-Peer*3 ||
                Data["deck"].AsGodotArray()[0].AsString()!=$"SfGust:{Peer}@0" ||
                !Data["bag"].AsGodotArray().Contains("vajra:1")) throw new Exception("field settlement");
            GD.Print($"SF_TEST CAMPFIRE PASS seat={Peer} cost={1+Peer*3}");
            await Send("move",0,"map");
        }
        await Send("exit",0,"report");
        await Send("camp",0,"camp");
        if(Tag.Contains("quad") && Tag.Contains("gear"))
        {
            var expected=Peer==Leader ? 5 : Peer==2 ? 3 : 1;
            string relic=Tag.Contains("wide")
                ? Data["vault"].AsGodotArray()[24].AsString() : Data["relics"].AsGodotArray()[2].AsString();
            if(relic!="bone_drum:0:"+expected)throw new Exception("individual charge receipt "+Peer+" "+relic);
            GD.Print($"SF_TEST BANK PASS {Peer} {relic}");
        }
        await Until(()=>!Net.Get("running").AsBool() && Live,"extract",300);
        if(Tag.Contains("outfit"))
        {
            if(Data["invite"].AsString()!=(Host?"静默猎手":"达弗") ||
                Data["bottles"].AsGodotArray()[0].AsString()!=(Host?"poison_potion":"strength_potion") ||
                Data["vault"].AsGodotArray()[0].AsString()!=(Host?"blood_vial:1":"vajra:1") ||
                Data["rep"].AsGodotDictionary()["铁甲战士"].AsInt32()!=(Host?10:20))throw new Exception("mixed camp state");
            GD.Print("SF_TEST PERSONAL OUTFIT PASS");
        }
        GD.Print("SF_TEST "+(Host?"HOST":"GUEST")+" PASS");
        await Delay(Host?1:.5);
        View.GetTree().Quit();
    }
    private static GodotObject G => View.Get("g").AsGodotObject();
    private static GodotObject Net => View.Get("net").AsGodotObject();
    private static Godot.Collections.Dictionary Data => G.Get("s").AsGodotDictionary();
    private static string Stage => Data["stage"].AsString();
    private static void Act(string op, int arg = 0) => View.Call("act", op, arg);
    private static async Task Delay(double sec) =>
        await View.ToSignal(View.GetTree().CreateTimer(sec, processAlways: true), SceneTreeTimer.SignalName.Timeout);
    private static async Task Until(Func<bool> check, string name, int attempts = 120)
    {
        for (int i = 0; i < attempts; ++i)
        {
            if (check()) return;
            await Delay(.1);
        }
        throw new Exception($"Timeout {name} / {Stage} / {Net.Get("note")}");
    }
    private static void Fail(Exception ex)
    {
        GD.PrintErr($"SF_TEST FAIL {ex}");
        View.GetTree().Quit(1);
    }
    private static async Task Capture(string name)
    {
        if (!Tag.Contains("img"))return;
        await Delay(.7);
        GD.Print($"SF_TEST screenshot {name} {View.GetViewport().GetTexture().GetImage().SavePng("user://"+name+".png")}");
    }

    private static readonly (string Key,string Card,bool Draw,string Power,int Count,bool Once,int Cards)[] Tactics =
    [
        ("punch_construct_normal","Slimed",false,"wet",1,false,1),
        ("haunted_ship_normal","",false,"blind",2,false,1),
        ("fossil_stalker_normal","Debris",false,"",0,false,1),
        ("tide_elemental","",false,"wet",2,false,1),
        ("ocean_spirit","Dazed",true,"weak",3,false,2),
        ("lure_fish","Dazed",true,"",0,false,2),
        ("deep_kraken","Void",false,"blind",3,false,1),
        ("cutlass_octopus","",false,"blind",3,false,1),
        ("vortex_engine","SfDrowning",true,"wet",2,false,1),
        ("bone_lancer","",false,"frail",2,false,1),
        ("gun_squad","Soot",false,"",0,true,2),
        ("raven_guard","",false,"blind",3,true,1),
        ("dusk_king","SfEclipse",true,"",0,true,2),
        ("sick_pitcher","SfSporePod",true,"toxin",2,false,1),
        ("giant_skull","Wither",false,"frail",2,true,1),
        ("ghost_skiff","Beckon",false,"",0,true,2),
        ("tainted_bear","SfLostTrail",true,"weak",2,true,1)
    ];
    // --sf-check=layoutimg0 (the number is the starting index). Use the
    // actual room / spawn slots and render again after the opening summons.
    private static readonly (string Map,string Id,int Steps)[] Gallery = [
        ("overgrowth","grove_warden",1), ("overgrowth","marsh_trio",0), ("overgrowth","scorpion_regent",0),
        ("underdocks","tide_sprite",0), ("underdocks","jiao_school",0), ("underdocks","abyss_crew",0),
        ("wastes","plague_bishop",1), ("wastes","dark_beacon",1), ("wastes","giant_heart",1), ("wastes","night_machine",0),
        ("astral","broken_frigate",0), ("astral","homesick",0), ("astral","guide_swarm",0),
        ("hive","loom_mother",1), ("hive","clay_wall",0), ("hive","widow",0),
        ("dune","gate_squad",0), ("dune","prism_drake",2), ("dune","hourglass",0),
        ("factory","mother_seven",2), ("factory","twins",0), ("factory","tri_forge",0),
        ("ruins","stele",0), ("ruins","infinity",0), ("ruins","fae_trial",1)
    ];
    private static void StartGallery()
    {
        G.Call("fresh");
        Data["map"]=Gallery[Round].Map;
        Act("launch");
        FixturePool(Gallery[Round].Id);
        Data["relics"]=new Godot.Collections.Array();
        Act("move",1);
    }

    private static async Task InspectRoom(EngineSession session,CombatState state)
    {
        var (map,id,steps)=Gallery[Round];
        var hero=session.Player!.Creature;
        var lead=state.Enemies.First();
        var actor=lead.Monster!;
        if(session.Scale!=G.Call("danger",Data["pos"]).AsInt32()/100m)
            throw new Exception("wrong room scale "+id);
        await Delay(1);
        for(int j=0;j<steps;j++)
        {
            if(j==0) await Capture("room-"+id+"-opening");
            await actor.PerformMove();
            if(lead.IsAlive && state.Enemies.Contains(lead) && actor.MoveStateMachine!=null)actor.RollMove([hero]);
            await Delay(1.5);
        }
        await Capture("room-"+id);
        if(id=="stele")
        {
            await CreatureCmd.Kill(state.Enemies.Single(c=>c.Monster is SfSteleMid),force:true);
            await Delay(1.6);
            await Capture("room-stele-recall");
        }
        GD.Print($"SF_TEST ROOM {Round} {map} {id} scale={session.Scale} "+string.Join(" ",state.Enemies.Select(c=>c.Monster?.GetType().Name+"="+c.MaxHp)));
        if(id=="grove_warden" && state.Enemies.Count!=5 || id=="giant_heart" && state.Enemies.Count!=4)
            throw new Exception("incomplete summons "+id);
        for(int wave=0;wave<12 && state.HittableEnemies.Count>0;wave++)
            await CreatureCmd.Kill(state.HittableEnemies.ToArray().Reverse().ToArray(),force:true);
        await CombatManager.Instance.CheckWinCondition();
    }

    // Check the models that the combat UI actually loads, including cards that
    // are never offered in drafts. Both versions of Reflux share one picture.
    private static bool ValidCardArt(CardModel card) =>
        card.Portrait is AtlasTexture { Atlas: { } page, FilterClip:true } art &&
        page.ResourcePath.StartsWith(ForestMonster.ArtRoot+"art/cards/") &&
        art.Region.Size==(card is SfFrozen or SfOverload or SfWrit or SfSpill ? new Vector2(736,492) : new Vector2(486,325)) &&
        new Rect2(Vector2.Zero,page.GetSize()).Encloses(art.Region);

    private static void CheckCardArt()
    {
        var pictures=new HashSet<(string,Rect2)>();
        foreach(var card in Loadout.Models().Values)
        {
            if(card is not (ElementCard or WanderStrike or WanderDefend or WayfarerElixir or CrushingSweep or FeralBite or ExpeditionStatus))continue;
            if(!ValidCardArt(card))throw new Exception($"invalid portrait {card.GetType().Name} {card.PortraitPath}");
            if(card is SfLastingReflux)continue;
            var art=(AtlasTexture)card.Portrait;
            if(!pictures.Add((art.Atlas.ResourcePath,art.Region)))
                throw new Exception($"duplicate portrait {card.GetType().Name} {card.PortraitPath}");
        }
        if(pictures.Count!=93)throw new Exception($"expected 93 portraits, found {pictures.Count}");
        GD.Print($"SF_TEST CARD ART PASS {pictures.Count} portraits");
    }

    private static int _resumeVisits;
    // Use an optional private snapshot only under the smoke profile, never the live save.
    private static void ExerciseResume()
    {
        var snapshot=OS.GetCmdlineArgs().FirstOrDefault(a=>a.StartsWith("--sf-snapshot="));
        if(snapshot!=null)
        {
            if(!G.Call("restore",File.ReadAllText(snapshot.Substring("--sf-snapshot=".Length))).AsBool() || Stage!="battle")
                throw new Exception("invalid interrupted battle");
        }
        else
        {
            G.Call("fresh");
            Data["map"]="wastes";
            if(!G.Call("act","launch").AsBool())throw new Exception("resume fixture");
            G.Call("fight","schism_bloom","elite");
        }
        var shield=View.GetNode<Control>("FrontierMenuShield");
        if(!shield.Visible || ResumeGuard.Prefix())throw new Exception("menu not locked");
        View.Call("render");
        var menu=NGame.Instance!.MainMenu!;
        View.Call("begin_native");
        var run=RunManager.Instance.DebugOnlyGetState();
        if(!shield.Visible || run==null || ResumeGuard.Prefix())throw new Exception("missing transition guard");
        // Deliver an already queued Released signal after SetUpNewSingleplayer.
        HarmonyLib.AccessTools.Method(menu.GetType(),"OnContinueButtonPressed").Invoke(menu,[null]);
        if(!ReferenceEquals(run,RunManager.Instance.DebugOnlyGetState()) || NModalContainer.Instance?.OpenModal!=null)
            throw new Exception("underlying menu consumed release");
        GD.Print("SF_TEST MENU GUARDED pass="+(_resumeVisits+1));
    }

    // --sf-check=imbue372. Use the real deck serializer, card queue and damage
    // hooks. The first two casts isolate poison ticks and multi-hit wind riders.
    private static readonly (string Id,ForestElement Element,int Tier)[] Imbues =
    [
        (nameof(SfPoisonImbue),ForestElement.Poison,0), (nameof(SfImbue),ForestElement.Wind,2),
        (nameof(SfWaterImbue),ForestElement.Water,3), (nameof(SfDarkImbue),ForestElement.Dark,0),
        (nameof(SfDoomImbue),ForestElement.Doom,1), (nameof(SfLightImbue),ForestElement.Light,0),
        (nameof(SfStardustImbue),ForestElement.Stardust,0), (nameof(SfEarthImbue),ForestElement.Earth,0),
        (nameof(SfFireImbue),ForestElement.Fire,0), (nameof(SfIceImbue),ForestElement.Ice,0),
        (nameof(SfVoltImbue),ForestElement.Volt,0)
    ];

    private static void StartImbues()
    {
        G.Call("fresh");
        Act("launch");
        if(Stage!="map")throw new Exception("imbue departure");
        var deck=new Godot.Collections.Array{"WanderStrike:0","SfGust:0"};
        var cards=G.Get("cards").AsGodotDictionary();
        foreach(var (id,_,tier) in Imbues)
        {
            for(int t=0;t<4;t++)
            {
                var row=cards[id+":"+t].AsGodotDictionary();
                var stats=row["v"].AsGodotArray()[0].AsInt32Array();
                if(stats[0]!=2 || stats[14]!=t+1)throw new Exception("imbue stats "+id+":"+t);
            }
            deck.Add(id+":"+tier);
        }
        Data["deck"]=deck;
        Data["relics"]=new Godot.Collections.Array();
        G.Call("fight","grove_warden","boss");
        View.Call("render");
    }

    private static async Task CheckImbues(EngineSession session,CombatState state)
    {
        var player=session.Player!;
        var hero=player.Creature;
        var pc=player.PlayerCombatState!;
        var foe=state.HittableEnemies.Single();
        var ctx=new ThrowingPlayerChoiceContext();
        void Check(bool ok,string what)
        {
            if(!ok)throw new Exception($"imbue {what} hp={foe.CurrentHp} block={foe.Block} "+
                string.Join(",",foe.Powers.Select(p=>p.Id.Entry+"="+p.Amount)));
        }
        async Task Play(string id,bool aim=false)
        {
            var card=pc.Hand.Cards.Concat(pc.DrawPile.Cards).Single(c=>c.GetType().Name==id);
            if(card.Pile!=pc.Hand)await CardPileCmd.Add(card,pc.Hand);
            pc.Energy=3;
            RunManager.Instance.ActionQueueSynchronizer.RequestEnqueue(new PlayCardAction(card,aim?foe:null));
            await Until(()=>!pc.Hand.Cards.Contains(card),"play "+id);
            await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
            if(aim)return;
            var (_,element,tier)=Imbues.Single(x=>x.Id==id);
            Check(pc.Energy==1 && card.Pile?.Type==PileType.Exhaust &&
                hero.Powers.OfType<ElementImbuePower>().Single(p=>p.Element==element).Amount==tier+1,id);
        }
        bool Wind(int n)=>foe.GetPowerAmount<DexterityPower>()==-n && foe.GetPowerAmount<SfWindRecovery>()==n;

        await Play(nameof(SfPoisonImbue));
        await PowerCmd.Apply<PoisonPower>(ctx,foe,4,hero,null);
        int hp=foe.CurrentHp;
        await foe.GetPower<PoisonPower>()!.Trigger();
        Check(hp-foe.CurrentHp==4 && foe.GetPowerAmount<PoisonPower>()==3,"poison tick must not sustain itself");

        await Play(nameof(SfImbue));
        await PowerCmd.Apply<SfChimePower>(ctx,hero,1,hero,null);
        int block=hero.Block;
        hp=foe.CurrentHp;
        await CreatureCmd.GainBlock(foe,6,ValueProp.Unpowered,null);
        await ForestDamage.RelicHit(ctx,hero,foe,2,ForestElement.Physical,hits:3);
        Check(hp==foe.CurrentHp && foe.Block==0 && Wind(0) && hero.Block==block &&
            foe.GetPowerAmount<PoisonPower>()==3,"fully blocked");
        await CreatureCmd.GainBlock(foe,3,ValueProp.Unpowered,null);
        await ForestDamage.RelicHit(ctx,hero,foe,2,ForestElement.Physical,hits:3);
        // The second and third hits penetrate. Each adds 3 wind and 1 poison.
        Check(hp-foe.CurrentHp==11 && Wind(2) && hero.Block==block+2 &&
            foe.GetPowerAmount<PoisonPower>()==5,"two penetrating hits");
        hp=foe.CurrentHp;
        await foe.GetPower<PoisonPower>()!.Trigger();
        Check(hp-foe.CurrentHp==8 && Wind(3) && foe.GetPowerAmount<PoisonPower>()==4,"wind on poison tick");
        GD.Print("SF_TEST IMBUE BLOCK AND POISON PASS");

        foreach(var entry in Imbues.Skip(2))await Play(entry.Id);
        // Seed Shock before the attack to make its once-per-turn bonus
        // independent of the order in which the eleven new hits are resolved.
        await PowerCmd.Apply<SfShock>(ctx,foe,1,hero,null);
        hp=foe.CurrentHp;
        await Play(nameof(WanderStrike),true);
        int expected=6+Imbues.Sum(x=>x.Tier+1)+2;
        Check(hp-foe.CurrentHp==expected,"one hit per element plus one shock pulse, expected "+expected);
        Check(Wind(4) && foe.GetPowerAmount<PoisonPower>()==5 && foe.GetPowerAmount<SfWet>()==1 &&
            foe.GetPowerAmount<SfBlind>()==1 && foe.GetPowerAmount<DoomPower>()==2 &&
            foe.GetPowerAmount<SfOverflow>()==1 && foe.GetPowerAmount<SfStarDust>()==1 &&
            foe.GetPowerAmount<SfBurden>()==1 && foe.GetPowerAmount<SfScorch>()==1 &&
            foe.GetPowerAmount<SfRime>()==1 && foe.GetPowerAmount<SfShock>()==2,"elemental on-hit effects");
        await foe.GetPower<SfWindRecovery>()!.AfterSideTurnEnd(ctx,CombatSide.Enemy,[foe]);
        Check(Wind(0),"temporary Dexterity returns");
        await Play(nameof(SfGust),true);
        Check(Wind(6),"three wind strikes and three imbued hits");
        await foe.GetPower<SfWindRecovery>()!.AfterSideTurnEnd(ctx,CombatSide.Enemy,[foe]);
        Check(Wind(0),"multi-hit Dexterity returns");
        GD.Print($"SF_TEST IMBUE372 PASS cards={Imbues.Length} tiers={Imbues.Length*4} damage={expected}");
        View.GetTree().Quit();
    }

    private static void StartSeals()
    {
        G.Call("fresh");
        var cards=new Godot.Collections.Array();
        var crew=Data["crew"].AsGodotArray();
        foreach(var (key,value) in G.Get("world").AsGodotDictionary()["bonds"].AsGodotDictionary())
        {
            var row=value.AsGodotDictionary();
            var owner=row["owner"].AsString();
            if(!crew.Contains(owner))crew.Add(owner);
            Data["rep"].AsGodotDictionary()[owner]=755;
            if(row["kind"].AsString()=="card")cards.Add("WanderDefend:0!seal_"+key.AsString()+"~i");
        }
        cards.Add("WanderStrike:0~i");
        Data["deck"]=cards;
        Data["quest"]="done";
        Data["relics"]=new Godot.Collections.Array{"anchor:0!seal_ForgeRune","grove_bow:1!seal_LegionRune"};
        foreach(string key in new[]{"CoreII","NonaI","LegionI"})
            if(!G.Call("act","keepsake",key).AsBool())throw new Exception("keepsake "+key);
        Data["map"]="underdocks";
        Act("launch");
        if(Stage!="map")throw new Exception("seal departure "+G.Get("reason").AsString());
        var fixedSites=G.Call("region").AsGodotDictionary()["fixed"].AsGodotDictionary();
        var vortex=fixedSites.First(pair=>pair.Value.AsString()=="vortex_engine");
        Data["pos"]=int.Parse(vortex.Key.AsString());
        G.Call("fight","vortex_engine","boss");
        if(!G.Call("engine_request").AsGodotDictionary().ContainsKey("biome"))throw new Exception("missing biome");
        View.Call("render");
    }

    private static async Task CheckSeals(EngineSession session)
    {
        var p=session.Player!;
        var pc=p.PlayerCombatState!;
        var hero=p.Creature;
        var marked=p.Deck.Cards.Select(c=>c.Enchantment).OfType<CampSeal>().ToArray();
        if(marked.Length!=54 || marked.Select(c=>c.Code).Distinct().Count()!=54)
            throw new Exception("missing native enchantments "+marked.Length);
        foreach(var seal in marked)
            if(seal.Icon==null || string.IsNullOrEmpty(seal.Title.GetFormattedText()) || string.IsNullOrEmpty(seal.DynamicDescription.GetFormattedText()))
                throw new Exception("bad enchantment "+seal.Code);
        if(hero.GetPowerAmount<PlatingPower>()<1 || hero.GetPowerAmount<VigorPower>()<2 ||
           hero.GetPowerAmount<ArtifactPower>()<4 || hero.GetPowerAmount<SfIceSphere>()<4 ||
           hero.GetPowerAmount<StrengthPower>()<8)throw new Exception("missing start effects "+string.Join(",",hero.Powers.Select(a=>a.Id.Entry+"="+a.Amount)));
        var card=pc.Hand.Cards.Concat(pc.DrawPile.Cards).Single(c=>c.Enchantment is SfSealLegionC);
        var replica=hero.CombatState!.CreateCard(ModelDb.Card<WanderDefend>(),p);
        var snapshot=HarmonyLib.AccessTools.Method(typeof(EngineSession),"SnapshotCard");
        void VerifyMirror(bool spent)
        {
            var frame=System.Text.Json.JsonSerializer.SerializeToElement(snapshot.Invoke(session,[card]));
            if(!frame.GetProperty("key").GetString()!.Contains("!seal_LegionC"))throw new Exception("missing support seal key");
            var mark=frame.GetProperty("seal");
            CampSeal.Mirror(replica,mark);
            CampSeal.Mirror(replica,mark);
            if(replica.Enchantment is not SfSealLegionC copy || copy.Spent!=spent)
                throw new Exception("incorrect mirrored seal or charge state");
        }
        VerifyMirror(false);
        if(card.Pile!=pc.Hand)await CardPileCmd.Add(card,pc.Hand);
        await Capture("seals");
        var n=hero.GetPowerAmount<StrengthPower>();
        var ctx=new ThrowingPlayerChoiceContext();
        await CardCmd.AutoPlay(ctx,card,hero);
        VerifyMirror(true);
        if(hero.GetPowerAmount<StrengthPower>()!=n+1)throw new Exception("seal first play");
        await CardPileCmd.Add(card,pc.Hand);
        await CardCmd.AutoPlay(ctx,card,hero);
        if(hero.GetPowerAmount<StrengthPower>()!=n+1)throw new Exception("seal second play");
        GD.Print("SF_TEST SEALS PASS native=54 charms=3 relics=2 mirror=ok");
        foreach(var foe in hero.CombatState!.HittableEnemies.ToArray())await CreatureCmd.Kill(foe,force:true);
        await CombatManager.Instance.CheckWinCondition();
    }

    private static void StartTactic()
    {
        G.Call("fresh");
        Data["map"]=Round<9?"underdocks":"wastes";
        Act("launch");
        FixturePool(Tactics[Round].Key);
        Data["relics"]=new Godot.Collections.Array();
        Act("move",1);
    }

    private static async Task CheckTactic(EngineSession session,CombatState state)
    {
        var spec=Tactics[Round];
        var player=session.Player!;
        var hero=player.Creature;
        var pc=player.PlayerCombatState!;
        var actor=state.Enemies.Select(c=>c.Monster!).Single(m=>m.MoveStateMachine!.States.Values
            .OfType<MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine.MoveState>()
            .Any(s=>s.Intents.Any(i=>i is Disruption.IDetail)));
        void Require(bool ok,string why)
        {
            if(!ok)throw new Exception(spec.Key+" / "+actor.NextMove.Id+" / "+why);
        }
        int Layers()=>spec.Power switch {
            "wet"=>hero.GetPowerAmount<SfWet>(), "blind"=>hero.GetPowerAmount<SfBlind>(),
            "weak"=>hero.GetPowerAmount<WeakPower>(), "frail"=>hero.GetPowerAmount<FrailPower>(),
            "toxin"=>hero.GetPowerAmount<SfImmuneWeakness>(), _=>0
        };
        async Task Advance()
        {
            await actor.PerformMove();
            actor.RollMove([hero]);
        }
        hero.GainBlockInternal(500);
        if(spec.Key=="fossil_stalker_normal")
            actor.SetMoveImmediate((MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine.MoveState)
                actor.MoveStateMachine!.States["LASH_MOVE"],true);
        for(int i=0;i<5 && !actor.NextMove.Intents.Any(v=>v is Disruption.IDetail);i++)await Advance();
        var move=actor.NextMove;
        Require(move.Intents.Any(i=>i is Disruption.IDetail) &&
            !move.Intents.Any(i=>i is MegaCrit.Sts2.Core.MonsterMoves.Intents.AttackIntent),"intent");
        foreach(var intent in move.Intents.Where(i=>i is Disruption.IDetail))
        {
            var detail=(Disruption.IDetail)intent;
            Require(intent.GetHoverTip([hero],actor.Creature).Description.Contains(detail.Label.Split(' ')[0]),"hover");
        }
        var pile=spec.Draw?pc.DrawPile:pc.DiscardPile;
        int original=pile.Cards.Count(c=>c.GetType().Name==spec.Card);
        int hp=hero.CurrentHp,block=hero.Block,layers=Layers(),deck=player.Deck.Cards.Count;
        await Advance();
        Require(hero.CurrentHp==hp && hero.Block==block,"damage leaked");
        Require(Layers()-layers==spec.Count,"debuff amount "+Layers());
        if(spec.Card!="")
            Require(pile.Cards.Count(c=>c.GetType().Name==spec.Card)==original+spec.Cards &&
                player.Deck.Cards.Count==deck && Loadout.Models().ContainsKey(spec.Card),"card destination");
        if(pile.Cards.FirstOrDefault(c=>c.GetType().Name==spec.Card) is ExpeditionStatus card)
        {
            var ctx=new ThrowingPlayerChoiceContext();
            Require(card.Type==CardType.Status && card.MaxUpgradeLevel==0 && card.Keywords.Contains(CardKeyword.Ethereal)
                && ValidCardArt(card) && card.Title.Length==2,"regional card art and keywords");
            Require(card.GetDescriptionForPile(PileType.Hand).Contains(card.Localization[1].Item2),"card text");
            int blind=hero.GetPowerAmount<SfBlind>();
            await CardPileCmd.Add(card,pc.DiscardPile);
            await CardPileCmd.Add(card,pc.DrawPile,CardPilePosition.Top);
            Require(await CardPileCmd.Draw(ctx,player)==card,"draw");
            async Task Resolve()
            {
                var method=HarmonyLib.AccessTools.Method(typeof(CombatManager),"ResolveTurnEndCardEffects");
                await (Task)method.Invoke(CombatManager.Instance,[card,ctx,Task.CompletedTask])!;
                Require(card.Pile?.Type==PileType.Exhaust,"end of turn exhaust");
            }
            if(card is SfDrowning or SfLostTrail)
            {
                var skill=pc.Hand.Cards.Concat(pc.DrawPile.Cards).First(c=>c is WanderDefend);
                if(skill.Pile!=pc.Hand)await CardPileCmd.Add(skill,pc.Hand);
                int before=pc.DrawPile.Cards.Count;
                int beforeBlock=hero.Block;
                int expectedBlock=skill.DynamicVars.Block.IntValue+2;
                await CardCmd.AutoPlay(ctx,skill,hero);
                Require(pc.DrawPile.Cards.Count==before,"status drew a card after defend");
                // The vortex has already applied Wet, reducing the base block from Defend.
                if(card is SfLostTrail)Require(hero.Block-beforeBlock==expectedBlock,$"defend expected {expectedBlock}, found {hero.Block-beforeBlock}");
                Require(skill.Pile?.Type==PileType.Discard,"defend did not resolve");
                Require(card.Pile?.Type==(card is SfLostTrail?PileType.Exhaust:PileType.Hand),"status pile after defend");
                GD.Print($"SF_TEST SKILL PASS {card.Title} draw=0 block=+{hero.Block-beforeBlock} pile={card.Pile?.Type}");
            }
            if(card is SfDrowning)
            {
                int wet=hero.GetPowerAmount<SfWet>();
                await card.OnTurnEndInHandWrapper(ctx);
                Require(hero.GetPowerAmount<SfWet>()==wet,"block counter");
                hero.LoseBlockInternal(hero.Block);
                await Resolve();
                Require(hero.GetPowerAmount<SfWet>()==wet+2,"drowning");
            }
            if(card is SfEclipse)
            {
                Require(hero.GetPowerAmount<SfBlind>()==blind+2,"eclipse draw");
                await CardPileCmd.Draw(ctx,player);
                Require(hero.GetPowerAmount<SfBlind>()==blind+2,"eclipse repeated");
            }
            if(card is SfSporePod)
            {
                int poison=hero.GetPowerAmount<PoisonPower>();
                Require(card.CanPlay() && card.Keywords.Contains(CardKeyword.Exhaust),"spores playable");
                await Resolve();
                Require(hero.GetPowerAmount<PoisonPower>()==poison+2,"poison dose");
                await CardPileCmd.Add(card,pc.Hand);
                await CardCmd.AutoPlay(ctx,card,null);
                Require(card.Pile?.Type==PileType.Exhaust && hero.GetPowerAmount<PoisonPower>()==poison+2,"spores defused");
            }
            GD.Print($"SF_TEST STATUS PASS {card.Title} {card.PortraitPath}");
        }
        if(spec.Once && actor is WasteMonster wild)
        {
            int length=wild.Spec.Moves.Length-(wild is SfDuskKing?1:0);
            for(int i=1;i<length;i++)await Advance();
            Require(wild.Announced?.Damage>0,"opening attack was not restored");
        }
        GD.Print($"SF_TEST TACTIC PASS {spec.Key} {spec.Card} {spec.Power} {spec.Count}");
        await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
        await CombatManager.Instance.CheckWinCondition();
    }

    private static readonly string[] Industry=("twins patrol box_team mother_seven tri_forge frost_king permafrost rod_forge spark_king slaughter "+
        "junk_pair scrap_press frost_fae frost_mass cold_bot arm_bot spark_fae spark_mass saw_bug shield_car "+
        "ice_three ice_pair ice_line fabricator globe_head volt_three axe_line mech_duel culture_pair test_subject "+
        "friend_one friend_two friend_three copy_dummy chimera "+
        "trial_court infinity stele fae_trial fae_guard "+
        "fae_pair fae_four court_clerk potion_table balance alch_forge whale_echo bone_whale knights queen "+
        "ink_trio stair_dog door_ward candle_page spring_shell river_otter finch_three imp_pair step_guard scroll_three "+
        "scroll_four owl echo_four forgotten_pair execution flame_guard failed_pair coat_pair").Split(' ');
    // Native combat rounds initial health, but truncates each hit and block gain.
    private static int ScaledHp(int hp,decimal factor) =>
        (int)Math.Round(hp*factor,MidpointRounding.AwayFromZero);
    private static int ScaledAmount(EngineSession session,int amount) => (int)(amount*session.Scale);

    private static void StartIndustry()
    {
        G.Call("fresh");
        Data["map"]=Round<35?"factory":"ruins";
        Act("launch");FixturePool(Industry[Round]);
        // Exercise the outer ring with summons and a copied attack.
        if(Industry[Round] is "tri_forge" or "copy_dummy")
            Data["layout"].AsGodotDictionary()["rings"].AsGodotArray()[1]=11;
        Data["relics"]=new Godot.Collections.Array();
        if(Round is 10 or 51)
        {
            var region=G.Call("region").AsGodotDictionary();
            Data["relics"]=new Godot.Collections.Array(region["relics"].AsGodotArray().Take(12).Select(id=>(Variant)(id.AsString()+":1")));
            Data["bag"]=region["potions"].AsGodotArray().Duplicate();
        }
        Act("move",1);
    }
    private static async Task CheckIndustry(EngineSession session,CombatState state)
    {
        var player=session.Player!;
        var hero=player.Creature;
        var ctx=new ThrowingPlayerChoiceContext();
        var lead=state.Enemies.First();
        var key=Industry[Round];
        GD.Print($"SF_TEST FOUNDRY START {Round} {key} "+string.Join(",",state.Enemies.Select(c=>c.Monster!.Id.Entry)));
        void Check(bool yes,string what)
        {
            if(!yes)throw new Exception(key+" "+what+" / "+string.Join(",",state.Enemies.Select(c=>c.Name+" "+c.CurrentHp+" "+c.Monster?.NextMove.Id)));
        }
        async Task Step()
        {
            var a=lead.Monster!;
            await a.PerformMove();
            if(lead.IsAlive && state.Enemies.Contains(lead) && a.MoveStateMachine!=null)a.RollMove([hero]);
        }
        Check(session.Scale==(key is "tri_forge" or "copy_dummy" ? 2.5m : 1.45m),"distance scale");
        if(key=="patrol")Check(state.Enemies.All(c=>c.HasPower<ArtifactPower>()),"initial artifacts");
        if(key=="twins")
        {
            var hp=lead.CurrentHp;
            await CreatureCmd.Damage(ctx,state.Enemies.ToArray(),8,ValueProp.Move,hero,null,null);
            Check(state.Enemies.All(c=>c.CurrentHp==hp-8),"shared hit");
            await CreatureCmd.Damage(ctx,state.Enemies[1],4,ValueProp.Move,hero,null,null);
            Check(state.Enemies.All(c=>c.CurrentHp==hp-12),"single");
            Check(((FoundryMonster)state.Enemies[1].Monster!).Announced?.Name=="破膜","burst");
        }
        if(key=="patrol")
        {
            Check(state.Enemies.Select(c=>c.Monster!.Id).Distinct().Count()==3,"patrol");
            foreach(var unit in state.Enemies.ToArray())await unit.Monster!.PerformMove();
        }
        if(key=="mother_seven")
        {
            await Step();Check(state.Enemies.Count==2,"belt");
            await Step();Check(state.Enemies.Any(c=>c.Monster?.Id.Entry=="ZAPBOT"),"made");
            await Step();await CreatureCmd.Kill(state.Enemies.Single(c=>c.Monster is SfAssemblyBlue),force:true);
            Check(((ForestMonster)lead.Monster!).Announced?.Name=="卡顿","jam");
        }
        if(key=="tri_forge")
        {
            await Step();Check(state.Enemies.Count==4 && ForestDamage.IntentElement(lead).Split('+').Distinct().Count()==3,"triple");
            Check(state.Enemies.All(c=>c.MaxHp==ScaledHp(c.Monster!.MinInitialHp,session.Scale)),"scaled summons");
        }
        if(key=="frost_king")
        {
            await Step();Check(state.Enemies.Count==3,"pillars");
            await Step();await CreatureCmd.Kill(state.Enemies.Skip(1).ToArray(),force:true);
            Check(((ForestMonster)lead.Monster!).Announced?.Name=="失衡","stagger");
        }
        if(key=="permafrost")
        {
            await Step();Check(hero.GetPowerAmount<SfRime>()==5,"ice stack");
            await FoundryElements.Stack(ctx,hero,lead,false,2);
            Check(lead.GetPowerAmount<SfIceSphere>()==2,"ice overflow");
            await Step();
        }
        if(key=="rod_forge")
        {
            await Step();Check(state.Enemies.Count==5,"rod");
            await CreatureCmd.Kill(state.Enemies[1],force:true);
            var forge=(ForestMonster)lead.Monster!;
            Check(forge.Announced==forge.Spec.Moves[4],"one rod destroyed");
            await Step();Check(lead.GetPowerAmount<SfVoltSphere>()==3 && hero.GetPowerAmount<SfShock>()==4,"arc");
        }
        if(key=="spark_king")
        {
            await Step();Check(state.Enemies.Count==3,"coils");
            await Step();Check(lead.GetPowerAmount<SfVoltSphere>()==3,"charged");
            await FoundryElements.Stack(ctx,hero,lead,true,3);
            Check(lead.GetPowerAmount<SfVoltSphere>()==5 && hero.GetPowerAmount<SfShock>()==4,"overflow");
            var hp=hero.CurrentHp;
            await CreatureCmd.Damage(ctx,hero,1,ValueProp.Move,lead,null,null);
            await CreatureCmd.Damage(ctx,hero,1,ValueProp.Move,lead,null,null);
            Check(hero.CurrentHp==hp-10 && hero.GetPowerAmount<SfShock>()==4,"shock once");
            await hero.GetPower<SfShock>()!.AfterSideTurnEnd(ctx,CombatSide.Player,[hero]);
            Check(hero.GetPowerAmount<SfShock>()==3,"shock decay");
        }
        if(key=="slaughter")
        {
            await Step();Check(hero.HasPower<SfWet>() && hero.HasPower<SfBurden>(),"axe");
            await Step();Check(hero.HasPower<PoisonPower>() && hero.HasPower<SfScorch>(),"gun");
        }
        if(key=="test_subject")
        {
            for(int life=0;life<2;life++)
            {
                await CreatureCmd.Kill(lead);
                Check(lead.Monster!.NextMove.Id=="RESPAWN_MOVE","respawn intent");
                await Step();
                Check(lead.IsAlive,"revived");
            }
            Check(!lead.HasPower<AdaptablePower>(),"last life");
        }
        if(key=="trial_court")
        {
            await CreatureCmd.Kill(state.Enemies.ToArray(),force:true);
            Check(state.Enemies.Count==2,"wave 2");
            await CreatureCmd.Kill(state.Enemies.ToArray(),force:true);
            Check(state.Enemies.Count==3 && state.Enemies.Any(c=>c.Monster is SfCourtClerk),"wave 3");
        }
        if(key=="infinity")
        {
            Check(state.Enemies.Count==8 && state.HittableEnemies.Count==2,"target window");
            await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
            Check(state.HittableEnemies.Count==2,"next pair");
        }
        if(key=="stele")
        {
            await CreatureCmd.Kill(lead,force:true);
            Check(state.Enemies.Count==4 && state.Enemies.Count(c=>c.HasPower<SfRecall>())==2,"recall");
        }
        if(key=="copy_dummy")
        {
            var dummy=(FoundryMonster)lead.Monster!;
            var sample=player.PlayerCombatState!.AllPiles.SelectMany(p=>p.Cards).First(c=>c.Type==CardType.Attack);
            var play=new CardPlay{Player=player,Card=sample,Target=lead,ResultPile=PileType.Discard,Resources=default!,IsAutoPlay=false,PlayIndex=0,PlayCount=1};
            await dummy.BeforeCardPlayed(play);
            const int sampleDamage=9;
            await CreatureCmd.Damage(ctx,lead,sampleDamage,ValueProp.Move,hero,sample,null);
            await dummy.AfterCardPlayed(ctx,play);
            int before=hero.CurrentHp;
            var practice=dummy.Spec.Moves[0];
            await Step();
            int afterPractice=before-ScaledAmount(session,practice.Damage);
            Check(hero.CurrentHp==afterPractice && lead.Block==ScaledAmount(session,practice.Block),"first round training");
            await Step();
            Check(hero.CurrentHp==afterPractice-ScaledAmount(session,sampleDamage),"copy previous attack");
        }
        if(key=="fae_trial")
        {
            var seen=new HashSet<string>();
            for(int i=0;i<5;i++)
            {
                var royal=state.Enemies.Where(c=>c.Monster is FoundryMonster {King:true}).ToList();
                Check(royal.Count==3,"trial size");
                foreach(var c in royal)seen.Add(c.Monster!.Id.Entry);
                await royal[0].Monster!.PerformMove();
                await CreatureCmd.Kill(royal[0],force:true);
            }
            Check(seen.Count==7,"seven kings");
        }
        if(key=="fae_guard"){await Step();Check(state.Enemies.Count==2,"escort");}
        if(key=="fae_pair" || key=="fae_four")Check(state.Enemies.Count==(key=="fae_pair"?2:4),"fae");
        if(key.StartsWith("fae_"))Check(session._seen.Count(c=>c.StartsWith("essence_"))==(key=="fae_trial"?7:key=="fae_guard"?1:2),"cores "+string.Join(",",session._seen));
        if(key=="potion_table")
        {
            await CreatureCmd.Damage(ctx,lead,lead.MaxHp-2,ValueProp.Unpowered,hero,null,null);
            Check(lead.Block==3*ScaledAmount(session,16) && lead.GetPowerAmount<StrengthPower>()==3,"thresholds");
        }
        if(key=="whale_echo")
        {
            const int shield=4, firstHit=5, secondHit=3;
            await CreatureCmd.GainBlock(hero,shield,ValueProp.Unpowered,null);
            await CreatureCmd.Damage(ctx,lead,firstHit,ValueProp.Move,hero,null,null);
            await CreatureCmd.Damage(ctx,lead,secondHit,ValueProp.Move,hero,null,null);
            int hp=hero.CurrentHp;
            await Step();Check(hero.CurrentHp==hp && lead.Block==0,"first round silent");
            await Step();
            int reflected=ScaledAmount(session,firstHit)+ScaledAmount(session,secondHit);
            Check(hero.CurrentHp==hp-reflected+shield && lead.Block==ScaledAmount(session,shield),"song");
        }
        if(Round is 10 or 51)Check(player.Relics.Count()>=12 && player.Potions.Count()==12,"gear");
        GD.Print($"SF_TEST FOUNDRY PASS {Round} {key}");
        for(int i=0;i<12 && state.HittableEnemies.Count>0;i++)
            await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
        await CombatManager.Instance.CheckWinCondition();
    }
    private static readonly string[] NewMaps=("time_mist back_dial lake_turtle prism_drake crystal_mantis flame_king kiln_guard mask_idol mirror_lizard glass_moth rat_pair vulture_rats dune_hunt two_times hourglass sculpt mask_pair soul_nexus gate_pair gun_pair flag_pair gate_shot gate_squad dew_pair bird_pair oasis_pair glass_pair mirror_pair flare_three flare_pair flare_torch sun_vulture dune_snake ant_lion mask_golem toxin_viper flame_fae flame_mass live_torch mirage_blade " +
        "choir_newt shroud_moth coffin_weaver loom_mother clay_fae clay_mass stone_guard clay_king terraform widow hopper exo_three exo_four spiny spiny_pack bowl_two bowl_three sleepy ovi bee_mage crab_duo burrower twin_myte louse_mother milli sand_maw grub_three bite_pair hunter_killer obscura prism codex drum_pair frog_knight slime_rage toad_nest silk_three widow_moth clay_three clay_pair clay_wall "+
        "mirage_blade mirage_blade mirage_blade mirage_blade mirage_blade").Split(' ');

    private static async Task CheckSandsea(EngineSession session,CombatState state)
    {
        var player=session.Player!;
        var pc=player.PlayerCombatState!;
        var hero=player.Creature;
        var boss=state.Enemies.Single();
        var actor=boss.Monster!;
        var ctx=new ThrowingPlayerChoiceContext();
        void Need(bool ok,string note){if(!ok)throw new Exception("hourglass "+note);}
        var sky=NCombatRoom.Instance!.GetNode<TextureRect>("%BgContainer/RegionSky");
        GD.Print($"SF_TEST SKY rect={sky.GetGlobalRect()} screen={sky.GetViewportRect()} transform={sky.GetGlobalTransformWithCanvas()}");
        Need(sky.GlobalPosition.IsZeroApprox() && (sky.Size*sky.GetGlobalTransformWithCanvas().Scale.Abs()).IsEqualApprox(sky.GetViewportRect().Size),"background");
        Need(boss.GetPowerAmount<SfRefluxTide>()==2 && !boss.Powers.OfType<WitheringPresencePower>().Any(),"passive");
        var pileSize=player.Deck.Cards.Count;
        async Task<SfReflux> Passive()
        {
            for(int i=0;i<6;i++)
            {
                var def=pc.AllCards.OfType<WanderDefend>().First();
                if(def.Pile!=pc.Hand)await CardPileCmd.Add(def,pc.Hand);
                await CardCmd.AutoPlay(ctx,def,null);
                Need(hero.GetPowerAmount<SfRefluxCount>()==(i+1)%6,"counter "+i);
            }
            var newCard=pc.Hand.Cards.OfType<SfReflux>().Single();
            Need(newCard.Keywords.Contains(CardKeyword.Ethereal) && newCard.Portrait is AtlasTexture,"temporary card");
            return newCard;
        }
        async Task End(SfRefluxBase card,int damage)
        {
            hero.LoseBlockInternal(hero.Block);
            int before=hero.CurrentHp, lag=hero.GetPowerAmount<SfLag>();
            var resolve=HarmonyLib.AccessTools.Method(typeof(CombatManager),"ResolveTurnEndCardEffects");
            GD.Print($"SF_TEST GLASS {card.Title} {card.GetDescriptionForPile(PileType.Hand)}");
            await (Task)resolve.Invoke(CombatManager.Instance,[card,ctx,Task.CompletedTask])!;
            Need(hero.CurrentHp==before-damage && hero.GetPowerAmount<SfLag>()==lag+1,"turn end "+damage+" hp="+hero.CurrentHp+" lag="+hero.GetPowerAmount<SfLag>());
            Need((card.Pile?.Type==PileType.Exhaust)==(card is SfReflux),"ethereal");
        }
        var first=await Passive();
        await End(first,2);
        await PowerCmd.Remove(hero.GetPower<SfLag>()!);
        var second=await Passive();
        foreach(int damage in new[]{4,6})
        {
            var move=(MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine.MoveState)actor.MoveStateMachine!.States["INCREASING_INTENSITY_MOVE"];
            actor.SetMoveImmediate(move,true);
            await actor.PerformMove();actor.RollMove([hero]);
            Need(boss.GetPowerAmount<SfRefluxTide>()==damage && pc.AllCards.OfType<SfRefluxBase>().All(c=>c.DynamicVars["Reflux"].IntValue==damage),"scaling "+damage);
        }
        var lasting=pc.AllCards.OfType<SfLastingReflux>().First();
        Need(!lasting.Keywords.Contains(CardKeyword.Ethereal) && !pc.AllCards.Any(c=>c.GetType().Name=="Wither"),"lasting");
        await CardPileCmd.Add(lasting,pc.Hand);
        await Delay(.6);
        using(var img=View.GetViewport().GetTexture().GetImage())img.SavePng("user://sandsea.png");
        await End(second,6);
        await End(lasting,6);
        Need(hero.GetPowerAmount<SfLag>()==2 && pileSize==player.Deck.Cards.Count,"stacks");
        GD.Print("SF_TEST GLASS PASS passive, intent, damage=2/4/6, lag=2");
        View.GetTree().Quit();
    }

    private static void StartBurrow()
    {
        G.Call("fresh");
        string map=Round is >=40 and <=80?"hive":"dune";
        Data["map"]=map;
        Act("launch");
        FixturePool(NewMaps[Round]);
        Data["relics"]=new Godot.Collections.Array();
        var region=G.Call("region").AsGodotDictionary();
        if(Round is 8 or 49)
        {
            Data["relics"]=new Godot.Collections.Array(region["relics"].AsGodotArray().Take(12).Select(id=>(Variant)(id.AsString()+":1")));
            Data["bag"]=region["potions"].AsGodotArray().Duplicate();
        }
        if(Round is 30 or 31 or 48 or 46)
        {
            var gear=new Godot.Collections.Array();
            foreach(var (id,spec) in G.Get("world").AsGodotDictionary()["active"].AsGodotDictionary())
            {
                var row=spec.AsGodotDictionary();
                if(row.TryGetValue("atlas",out var atlas) && atlas.AsString()==map && row["passive"].AsBool()==(Round is 31 or 46))
                    gear.Add(id.AsString()+":0");
            }
            Data["relics"]=gear;
        }
        Act("move",1);
        if(Round>=81)Data["battle_key"]=(Round-81).ToString("x8")+Data["battle_key"].AsString()[8..];
    }

    private static async Task CheckBurrow(EngineSession session,CombatState state)
    {
        var player=session.Player!;
        var hero=player.Creature;
        var pc=player.PlayerCombatState!;
        var ctx=new ThrowingPlayerChoiceContext();
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        var key=NewMaps[Round];
        var lead=state.Enemies[0];
        void Check(bool ok,string msg)
        {
            if(!ok)throw new Exception(key+" "+msg+" / "+string.Join(",",state.Enemies.Select(c=>c.Name+"="+c.CurrentHp+" "+c.Monster?.NextMove.Id)));
        }
        async Task Next()
        {
            int prev=pc.TurnNumber;
            queue.RequestEnqueue(new EndPlayerTurnAction(player,prev));
            await Until(()=>pc.TurnNumber>prev && queue.CombatState.ToString()=="PlayPhase",key+" turn",550);
        }
        async Task Step(MonsterModel actor)
        {
            await actor.PerformMove();
            if(actor.Creature.IsAlive && state.Enemies.Contains(actor.Creature) && actor.MoveStateMachine!=null)actor.RollMove([hero]);
        }
        async Task Strike()
        {
            var card=pc.Hand.Cards.FirstOrDefault(c=>c is WanderStrike);
            if(card==null)
            {
                card=pc.DrawPile.Cards.First(c=>c is WanderStrike);
                await CardPileCmd.Add(card,pc.Hand);
            }
            Check(card.TryManualPlay(lead),"attack");
            await Until(()=>!pc.Hand.Cards.Contains(card),"play card");
            await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
        }
        GD.Print($"SF_TEST BURROW START {Round} {key} "+string.Join(",",state.Enemies.Select(c=>c.Monster?.Id.Entry)));
        var a=lead.Monster!;
        Check(session.Scale==1.3m,"distance scale");
        if(Round==0)
        {
            int hp=lead.CurrentHp,energy=pc.Energy;
            await Step(a); Check(hero.HasPower<SfLag>(),"apply lag");
            await Strike();Check(lead.CurrentHp==hp && pc.Energy==energy-1 && hero.HasPower<SfPending>(),"paid, held");
            await Next();Check(lead.CurrentHp<hp && !hero.HasPower<SfPending>(),"deferred damage");
        }
        if(Round==1)
        {
            await Step(a);
            for(int i=0;i<3 && lead.Block>0;i++)await Strike();
            Check(((BurrowMonster)a).Announced?.Name=="黎明","skip noon");
        }
        if(Round==2)
        {
            var wave=((ForestMonster)a).Announced!;
            hero.GainBlockInternal(ScaledAmount(session,wave.Damage));await Step(a);
            Check(hero.GetPowerAmount<SfWet>()==wave.Hits-1 && hero.GetPowerAmount<SfBurden>()==wave.Hits-1,"dual hits");
            await Next();Check(!hero.HasPower<SfBurden>(),"weight clearing");
        }
        if(Round==3)
        {
            await Step(a);
            Check(state.Enemies.Count==5 && ((BurrowMonster)a).Announced is {Hits:5,Element:"fire+earth"},"full array");
            await CreatureCmd.Kill(state.Enemies.Single(c=>c.Monster is SfMirrorRight),force:true);
            await CreatureCmd.Kill(state.Enemies.Single(c=>c.Monster is SfMirrorFire),force:true);
            Check(((BurrowMonster)a).Announced is {Hits:3,Element:"earth"},"changed breath");
            await Step(a);await Step(a);
            Check(lead.HasPower<SfHeat>() && lead.HasPower<StrengthPower>(),"rebuilt");
        }
        if(Round is 4 or 40)
        {
            await Step(a);
            var hit=Round==4?3:4;
            await Strike();Check(((BurrowMonster)a).Announced?.Hits==hit-1,"first break");
            await Strike();Check(((BurrowMonster)a).Announced?.Hits==hit-2,"second break");
        }
        if(Round==5)
        {
            await CreatureCmd.Damage(ctx,lead,lead.MaxHp-10,ValueProp.Unpowered,hero,null,null);
            await Step(a);Check(state.Enemies.Count==5,"low hp fire king");
        }
        if(Round==6)
        {
            await Step(a);Check(state.Enemies.Count==3,"torch summon");
            await Step(state.Enemies.First(c=>c.Monster is SfTorchChild).Monster!);
            Check(lead.HasPower<SfHeat>() && lead.HasPower<StrengthPower>(),"torch");
        }
        if(Round is 8 or 49)Check(player.Potions.Count()==12 && player.Relics.Count()>=12,"original gear");
        if(Round==7)
        {
            for(int i=0;i<3;i++)
            {
                await Step(a);
                // We are stepping three enemy turns without a player end turn, so earth stacks persist.
                Check(lead.Block>0,"raised mask "+i);
                await CreatureCmd.Damage(ctx,lead,lead.Block+10,ValueProp.Move,hero,null,null);
                Check(lead.Block==0,"shield still up "+i);
                var idol=(ForestMonster)a;
                // The first two broken masks have a weakened response. Breaking
                // the last one permanently switches to the unmasked punch.
                Check(idol.Announced==idol.Spec.Moves[i==2?6:7+i],"mask break "+i);
                if(i<2)await Step(a);
            }
        }
        if(Round==10)Check(state.Enemies.Select(c=>c.Monster!.NextMove.Id).Distinct().Count()==2,"rat phases");
        if(Round==12)
        {
            await Step(state.Enemies.Single(c=>c.Monster is SfDuneSnake).Monster!);
            Check(!state.Enemies.Any(c=>c.Monster is SfSandRat && c.IsAlive),"rat hunt");
        }
        if(Round==11)
        {
            await PowerCmd.Apply<SfLag>(ctx,hero,1,lead,null);
            await Strike();
            Check(pc.Energy==2 && hero.HasPower<SfPending>(),"payment");
            await CreatureCmd.Kill(lead,force:true);
            await Next();
            Check(!hero.HasPower<SfPending>() && state.Enemies.Where(c=>c.IsAlive).All(c=>c.CurrentHp==c.MaxHp),"no retarget");
        }
        if(Round==13)
        {
            var old=state.Enemies.Single(c=>c.Monster is SfYesterday);
            await Step(a);await Step(old.Monster!);
            await CreatureCmd.Kill(lead,force:true);
            Check(((ForestMonster)old.Monster!).Announced?.Hits==2,"echo last");
            await Step(old.Monster!);
            Check(!state.HittableEnemies.Any(),"dissolve");
        }
        if(Round==16)
        {
            var spirit=state.Enemies.Single(c=>c.Monster is SfMaskSoul);
            await CreatureCmd.Kill(state.Enemies.Single(c=>c.Monster is SfMaskGolem),force:true);
            Check(spirit.HasPower<VulnerablePower>(),"unmasked");
        }
        if(Round==20)
        {
            var officer=state.Enemies.Single(c=>c.Monster is SfStandardBearer);
            var gun=state.Enemies.Single(c=>c!=officer);
            int baseStr=gun.GetPowerAmount<StrengthPower>();
            await Step(officer.Monster!);await Step(officer.Monster!);
            Check(gun.GetPowerAmount<StrengthPower>()==baseStr+3,"raised flag");
            await CreatureCmd.Kill(officer,force:true);
            Check(gun.GetPowerAmount<StrengthPower>()==baseStr,"flag removed");
        }
        if(Round==23)
        {
            var attack=state.Enemies.Single(c=>c.Monster!.IntendsToAttack);
            await Step(attack.Monster!);
            Check(hero.HasPower<PoisonPower>() && hero.HasPower<SfWet>(),"water poison");
        }
        if(Round==34)
        {
            int hp=hero.CurrentHp;
            await PowerCmd.Apply<SfScorch>(ctx,hero,3,lead,null);
            await hero.GetPower<SfScorch>()!.AfterSideTurnEnd(ctx,CombatSide.Player,[hero]);
            Check(hero.CurrentHp==hp-6 && hero.GetPowerAmount<SfScorch>()==1,"scorch decay");
            await hero.GetPower<SfScorch>()!.AfterSideTurnEnd(ctx,CombatSide.Player,[hero]);
            Check(hero.CurrentHp==hp-8 && !hero.HasPower<SfScorch>(),"no recursion");
        }
        if(Round is 30 or 48)
        {
            hero.GainBlockInternal(12);
            for(int i=0;i<6;i++)
            {
                Check(session.ClickRelic(i),"activate "+i);
                await Until(()=>session.GearLocked(i),"used");
                await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                if(!state.HittableEnemies.Any())break;
            }
        }
        if(Round==31){await Next();await Next();}
        if(Round==42)
        {
            await Step(a);Check(pc.Hand.Cards.Any(c=>c is SfSilken),"entangled");
            await Strike();await Strike();
            var weaver=(ForestMonster)a;
            Check(!pc.Hand.Cards.Any(c=>c is SfSilken) && weaver.Announced==weaver.Spec.Moves[2],"web");
        }
        if(Round==43)
        {
            await Step(a);await Step(a);await Step(a);
            Check(state.Enemies.Any(c=>c.Monster is SfWhiteWisp) && lead.HasPower<StrengthPower>(),"hatchling");
        }
        if(Round==47)
        {
            await Step(a);
            Check(state.Enemies.Where(c=>c.Monster is SfStoneGuard).Select(c=>c.Monster!.NextMove.Id).Distinct().Count()==2,"golem phases");
        }
        if(Round==54)
        {
            decimal factor=session.Scale*2m/3;
            Check(state.Enemies.Count==3 && state.Enemies.All(c=>
                c.MaxHp>=ScaledHp(c.Monster!.MinInitialHp,factor) && c.MaxHp<=ScaledHp(c.Monster!.MaxInitialHp,factor)) &&
                state.Enemies.Select(c=>c.Monster!.NextMove.Id).Distinct().Count()==3,"toad phases");
        }
        if(Round==58)
        {
            await Step(a);
            var egg=state.Enemies.Select(c=>c.Monster).OfType<MegaCrit.Sts2.Core.Models.Monsters.ToughEgg>().First();
            Check(!session._seen.Contains("hatchling"),"unhatched");
            await Step(egg);
            Check(egg.IsHatched && session._seen.Contains("hatchling"),"hatched drop");
        }
        if(Round==69)
        {
            await Step(a);
            Check(session._seen.Contains("parafright"),"illusion drop");
        }
        if(Round==75)
        {
            var boss=state.Enemies.Single(c=>c.Monster is SfDrumToad);
            await CreatureCmd.Kill(state.Enemies.First(c=>c.Monster is SfDrumTad),force:true);
            Check(((ForestMonster)boss.Monster!).Announced?.Hits==2,"host");
        }
        if(Round>=81)Check(session.Mirage && state.Enemies.All(c=>ForestDamage.IntentElement(c)=="water+wind"),"mirage");
        GD.Print($"SF_TEST BURROW PASS {Round} {key}");
        if(state.HittableEnemies.Any())await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
        await CombatManager.Instance.CheckWinCondition();
    }


    private static readonly string[] AstralPacks=["broken_frigate","homesick","light_lamp","awakened_spirit",
        "guide_swarm","plankton_swarm","last_wish","old_turret","star_eater","light_golem","reflection",
        "forge_core","lighthouse","repair_swarm","star_bloom","crew_ghost","smith_bee",
        "gale_sentinel","cyclone_engine","bygone_effigy","waterfall_giant_boss","punch_construct_normal",
        "vortex_engine","night_machine","dark_beacon","black_golem"];
    private static void StartAstral()
    {
        G.Call("fresh");
        if(Round<17)Data["map"]="astral";
        if(Round is >=20 and <=22)Data["map"]="underdocks";
        if(Round>=23)Data["map"]="wastes";
        Act("launch");
        FixturePool(AstralPacks[Round]);
        Data["relics"]=new Godot.Collections.Array();
        var region=G.Call("region").AsGodotDictionary();
        if(Round==8)
        {
            Data["relics"]=new Godot.Collections.Array(region["relics"].AsGodotArray().Take(12).Select(id=>(Variant)(id.AsString()+":0")));
            Data["bag"]=region["potions"].AsGodotArray().Duplicate();
        }
        if(Round is 10 or 11)
        {
            var active=G.Get("world").AsGodotDictionary()["active"].AsGodotDictionary();
            var gear=new Godot.Collections.Array();
            foreach(var (id,spec) in active)
            {
                var row=spec.AsGodotDictionary();
                if(row.ContainsKey("astral") && row["passive"].AsBool()==(Round==11))gear.Add(id.AsString()+":0");
            }
            Data["relics"]=gear;
        }
        Act("move",1);
    }

    private static async Task CheckAstral(EngineSession session,CombatState state)
    {
        var player=session.Player!;
        var hero=player.Creature;
        var pc=player.PlayerCombatState!;
        var ctx=new ThrowingPlayerChoiceContext();
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        var key=AstralPacks[Round];
        var lead=state.Enemies[0];
        void Check(bool ok,string msg)
        {
            if(!ok)throw new Exception(key+" "+msg+" / "+string.Join(",",state.Enemies.Select(c=>c.Name+"="+c.CurrentHp)));
        }
        async Task Next()
        {
            int prev=pc.TurnNumber;
            queue.RequestEnqueue(new EndPlayerTurnAction(player,prev));
            await Until(()=>pc.TurnNumber>prev && queue.CombatState.ToString()=="PlayPhase",key+" turn",400);
        }
        async Task Step(MonsterModel actor)
        {
            await actor.PerformMove();
            actor.RollMove([hero]);
        }
        GD.Print($"SF_TEST ASTRO START {Round} {key}");
        await Capture("astral-"+key);
        Check(session.IsAstral==(Round<17),"map");
        if(Round==0)
        {
            var models=G.Get("world").AsGodotDictionary()["native_encounters"].AsGodotDictionary();
            foreach(var id in G.Call("region").AsGodotDictionary()["trophies"].AsGodotDictionary().Keys)
                Check(ForestLineup.Resolve(models[id].AsString())!=null,id.AsString());
            Check(state.Enemies.Count==3 && state.Enemies.All(c=>c.GetPowerAmount<ArtifactPower>()==1),"artifact");
            Check(session.Scale==1.15m && state.Enemies.All(c=>c.MaxHp==ScaledHp(c.Monster!.MinInitialHp,session.Scale)),"hull scaling");
            var nose=state.Enemies.Single(c=>c.Monster is SfFrigateBow);
            var stern=state.Enemies.Single(c=>c.Monster is SfFrigateStern);
            await PowerCmd.Apply<WeakPower>(ctx,nose,1,hero,null);
            Check(!nose.HasPower<WeakPower>() && !nose.HasPower<ArtifactPower>(),"one charge");
            for(int i=0;i<5;i++)await Step(nose.Monster!);
            Check(state.Enemies.Count==7 && ((ForestMonster)nose.Monster!).Announced!.Effect=="armor","repair limit");
            var bees=state.Enemies.Where(c=>c.Monster is SfHullBee).ToArray();
            Check(bees.All(b=>b.HasPower<ArtifactPower>() && b.HasPower<MinionPower>()),"bee flags");
            Check(bees.All(b=>b.MaxHp==ScaledHp(b.Monster!.MinInitialHp,session.Scale)),"repair drone scaling");
            nose.LoseBlockInternal(nose.Block);
            const int dent=7, repair=5, blast=30;
            await CreatureCmd.Damage(ctx,nose,dent,ValueProp.Unpowered,hero,null,null);
            await Step(bees[0].Monster!);
            Check(nose.CurrentHp==nose.MaxHp-dent+repair,"repair");
            await Capture("astral-repair");
            int hp=hero.CurrentHp;
            await CreatureCmd.Kill(stern,force:true);
            Check(hero.CurrentHp==hp && nose.CurrentHp==nose.MaxHp-dent+repair-blast && bees.All(c=>!c.IsAlive),"explosion");
            for(int i=0;i<3;i++)await Step(nose.Monster!);
            var replacements=state.Enemies.Where(c=>c.IsAlive && c.Monster is SfHullBee).ToArray();
            Check(replacements.Length==2 && replacements.All(b=>b.SlotName is "Seat3" or "Seat4" or "Seat5" or "Seat6"),"reserve hull seats");
        }
        if(Round==1)
        {
            hero.GainBlockInternal(500);
            for(int i=0;i<3;i++)await Step(lead.Monster!);
            Check(state.Enemies.Count==5 && state.Enemies.Count(c=>c.HasPower<MinionPower>())==4,"distress");
            await Capture("astral-rescue");
            var drone=state.Enemies.First(c=>c.Monster is SfRepairBee);
            await CreatureCmd.Kill(drone,force:true);
            for(int i=0;i<6;i++)await Step(lead.Monster!);
            Check(state.Enemies.Count==5 && state.Enemies.All(c=>c.HasPower<ArtifactPower>()),"refill");
        }
        if(Round==2)
        {
            hero.GainBlockInternal(500);
            for(int i=0;i<11;i++)await Step(lead.Monster!);
            Check(state.Enemies.Count==6 && state.Enemies.Count(c=>c.HasPower<MinionPower>())==5,"projections");
        }
        if(Round==3)
        {
            await Next();
            Check(state.Enemies.Count==4 && state.Enemies.All(c=>!c.HasPower<MinionPower>()) &&
                state.Enemies.Count(c=>c.Monster is SfLastWish)==2,"wish");
        }
        if(Round is 4 or 5)
        {
            int hp=hero.CurrentHp,energy=pc.Energy,stars=pc.Stars;
            bool sun=Round==4;
            Check(state.Enemies.Count==(sun?8:6),"swarm");
            hero.GainBlockInternal(state.Enemies.Count-2);
            await Next();
            GD.Print($"SF_TEST turn hp={hp}->{hero.CurrentHp} energy={energy}->{pc.Energy} stars={stars}->{pc.Stars}");
            await Capture("astral-turn-"+key);
            Check(hero.CurrentHp==hp-(sun?6:4),"tick and partial block");
            if(sun)Check(!hero.HasPower<SfOverflow>() && pc.Energy==energy+1 && hero.GetPowerAmount<StrengthPower>()==1,"overflow");
            else Check(hero.GetPowerAmount<SfStarDust>()==1 && pc.Stars==stars+1,"stardust");
            await Next();
            Check(sun?hero.GetPowerAmount<StrengthPower>()==1 && pc.Energy==energy:!hero.HasPower<SfStarDust>() && pc.Stars==stars+2,"decay");
        }
        if(Round is 6 or 7)
        {
            if(Round==7)await Step(lead.Monster!);
            var guard=((ForestMonster)lead.Monster!).Announced!;
            await Step(lead.Monster!);
            GD.Print("SF_TEST split "+lead.Block);
            Check(guard.BlockHits>1 && lead.GetPowerAmount<StrengthPower>()==guard.Strength &&
                lead.GetPowerAmount<DexterityPower>()==guard.Dexterity &&
                lead.Block==(ScaledAmount(session,guard.Block)+guard.Dexterity)*guard.BlockHits,"split block");
        }
        if(Round==8)Check(player.Potions.Count()==12 && player.Relics.Count()==12,"inventory");
        if(Round==10)
        {
            for(int i=0;i<6;i++)
            {
                Check(session.ClickRelic(i),"activate "+i);
                await Until(()=>session.GearLocked(i),"spent");
                await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
            }
            Check(hero.Block>0 && lead.HasPower<VulnerablePower>() && lead.HasPower<SfOverflow>(),"relics");
        }
        if(Round==11)
        {
            Check(pc.Stars>=2 && hero.HasPower<ArtifactPower>() && hero.HasPower<PlatingPower>(),"passives");
            await Next();await Next();
            Check(pc.Stars>=3 && hero.HasPower<VigorPower>(),"rotating relics");
        }
        if(Round==12)
        {
            int start=hero.CurrentHp;
            Check(ForestDamage.IntentElement(lead)=="light+dust","dual intent");
            var beacon=(ForestMonster)lead.Monster!;
            var opener=beacon.Announced!;
            int hit=ScaledAmount(session,opener.Damage);
            hero.GainBlockInternal(hit);
            await Step(beacon);
            Check(opener.Hits==2 && hero.CurrentHp==start-hit && hero.GetPowerAmount<SfOverflow>()==1 &&
                hero.GetPowerAmount<SfStarDust>()==1,"dual attack block and single damage");
            // The second move is interference. Advance to the next double-element attack.
            await Step(lead.Monster!);
            int hp=hero.CurrentHp;
            var burst=beacon.Announced!;
            await Step(beacon);
            Check(burst.Hits>1 && hero.CurrentHp==hp-ScaledAmount(session,burst.Damage)*burst.Hits &&
                hero.GetPowerAmount<SfOverflow>()==1+burst.Hits &&
                hero.GetPowerAmount<SfStarDust>()==1+burst.Hits,"dual multi-hit");
        }
        if(Round==13)Check(state.Enemies.Count==6 && state.Enemies.All(c=>c.HasPower<ArtifactPower>()),"drones");
        if(Round is 9 or 14 or 15 or 16)
        {
            var monster=(AstralMonster)lead.Monster!;
            while(monster.Announced!.Disrupt==null)await Step(monster);
            await Step(monster);
            var card=pc.DrawPile.Cards.OfType<ExpeditionStatus>().Single();
            Check(card.Portrait is AtlasTexture && card.Keywords.Contains(CardKeyword.Ethereal) && Loadout.Models().ContainsKey(card.GetType().Name),"status");
            await CardPileCmd.Add(card,pc.DiscardPile);
            await CardPileCmd.Add(card,pc.DrawPile,CardPilePosition.Top);
            int hp=hero.CurrentHp,glow=hero.GetPowerAmount<SfOverflow>(),dust=hero.GetPowerAmount<SfStarDust>();
            await CardPileCmd.Draw(ctx,player);
            if(card.HasTurnEndInHandEffect)await card.OnTurnEndInHandWrapper(ctx);
            Check(card switch {
                SfGlare=>hero.GetPowerAmount<SfOverflow>()==glow+1,
                SfDrift=>hero.GetPowerAmount<SfStarDust>()==dust+1,
                SfFarewell=>hero.GetPowerAmount<SfBlind>()==1,
                SfSearing=>hero.CurrentHp==hp-3,
                _=>false
            },"regional status");
        }
        if(Round>=17)Check(state.Enemies.All(c=>c.GetPowerAmount<ArtifactPower>()==1),"legacy artifact");
        GD.Print($"SF_TEST ASTRO PASS {Round} {key}");
        if(Round is 1 or 2 or 23 or 24)await CreatureCmd.Kill(lead,force:true);
        else await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
        await CombatManager.Instance.CheckWinCondition();
    }

    private static readonly string[] WastePacks={"giant_heart","night_machine","plague_bishop","dark_beacon","death_envoy","bone_king",
        "gun_squad","ghost_skiff","chaos_caller","night_watch","schism_bloom","dusk_king","giant_shade","tainted_bear","black_golem","giant_skull"};
    private static void StartWaste()
    {
        G.Call("fresh");
        Data["map"]="wastes";
        Act("launch");
        FixturePool(WastePacks[Round]);
        if(Round==10 && Tag.Contains("far"))
            Data["layout"].AsGodotDictionary()["surges"].AsGodotArray()[1]=168; // 115 + 84, reproduces the reported encounter.
        Data["relics"]=new Godot.Collections.Array();
        var region=G.Call("region").AsGodotDictionary();
        if(Round==13)
        {
            Data["relics"]=new Godot.Collections.Array(region["relics"].AsGodotArray().Take(12).Select(id=>(Variant)(id.AsString()+":0")));
            Data["bag"]=region["potions"].AsGodotArray().Duplicate();
        }
        if(Round>=14)
        {
            var active=G.Get("world").AsGodotDictionary()["active"].AsGodotDictionary();
            var bag=new Godot.Collections.Array();
            foreach(var (id,spec) in active)
            {
                var row=spec.AsGodotDictionary();
                if(row.ContainsKey("waste") && row["passive"].AsBool()==(Round==15))bag.Add(id.AsString()+":0");
            }
            Data["relics"]=bag;
        }
        Act("move",1);
    }

    private static readonly string[] HarborPacks={"ocean_spirit","jade_jiao","jiao_school","abyss_crew","phantasmal_gardeners_elite","spinner_pair","deep_kraken","vortex_engine"};
    private static void StartHarbor()
    {
        G.Call("fresh");
        Data["map"]="underdocks";
        Act("launch");
        FixturePool(HarborPacks[Round]);
        if(Round==0)Data["relics"]=new Godot.Collections.Array {"jiao_charm:0","drowned_bell:0","rotor_heart:0"};
        if(Round==5)
        {
            Data["relics"]=new Godot.Collections.Array();
            Data["bag"]=new Godot.Collections.Array {"fortifier:2","ashwater:1","gamblers_brew:3"};
        }
        if(Round>=6)
        {
            var active=G.Get("world").AsGodotDictionary()["active"].AsGodotDictionary();
            var bag=new Godot.Collections.Array();
            foreach(var (id,spec) in active)
            {
                var row=spec.AsGodotDictionary();
                if(row.ContainsKey("harbor") && row["passive"].AsBool()==(Round==7))bag.Add(id.AsString()+":0");
            }
            Data["relics"]=bag;
        }
        if(Round==4)
        {
            var region=G.Call("region").AsGodotDictionary();
            var items=new Godot.Collections.Array();
            foreach(var id in region["relics"].AsGodotArray().Take(12))items.Add(id.AsString()+":0");
            Data["relics"]=items;
            Data["bag"]=region["potions"].AsGodotArray().Duplicate();
        }
        Act("move",1);
    }

    private static readonly string[] Packs={"grove_warden","marsh_trio","twin_air","wisp_oak","wisp_bear","mawler_pair","nibbit_pair","flyconid","gale_sentinel","cyclone_engine","snapping_jaxfruit"};
    private static void StartEssences()
    {
        G.Call("fresh");
        Data["potions"]=new Godot.Collections.Array {"block_potion:2","fire_potion:3","poison_potion:1"};
        Act("launch");
        FixturePool(Packs[Round]);
        var cards=Data["deck"].AsGodotArray();
        cards.Clear();
        var ids=Round switch {
            0=>new[]{"SfImbue:2","SfGust:3","SfBarrier:1","SfMastery:3","WanderStrike:1"},
            1=>new[]{"SfFangs:0","SfCoat:1","SfCloud:2","SfSac:3","SfStep:1"},
            _=>new[]{"SfSickle:3","SfTempest:2","SfDust:3","SfGale:1","SfChime:3"} };
        foreach(var key in ids) cards.Add(key);
        Act("move",1);
    }

    // --sf-check=finals runs all 17. A numeric suffix isolates a failing room.
    // The lantern result handler accepts the temporary receipt without writing
    // to a field expedition, even if a previous smoke profile contains one.
    private static bool GateProof => Tag.StartsWith("gateproof",StringComparison.Ordinal);
    private static bool FinalTour => GateProof || Tag.StartsWith("finals",StringComparison.Ordinal);
    private static readonly string[] FinalMaps=["overgrowth","underdocks","wastes","astral","hive","dune","factory","ruins"];
    private static readonly int[] FinalHealth=[
        3330,3297,3586,3915,3381,3784,2920,3969,
        4988,5250,5334,5985,5292,5934,6525,5760,14076
    ];
    private static string FinalName => Round<8?$"SfHidden{Round}Fight":Round<16?$"SfGate{Round-8}Fight":"SfArchitectFight";
    private static string FinalSave="";
    private static bool FinalHit;
    private static async Task StartFinal()
    {
        await Until(()=>!RunManager.Instance.IsInProgress && NGame.Instance?.MainMenu!=null &&
            EngineSession.Current==null && !View.Get("inside_engine").AsBool(),"finals menu "+Round,450);
        FinalHit=false;
        Key=$"fab{Round:x2}00123456789abcdef987";
        var request=G.Call("tide_request",Key).AsGodotDictionary();
        request["encounter"]=FinalName;
        request["map"]=FinalMaps[Math.Min(Round,15)%8];
        request["hp"]=request["max"]=450;
        request["gate_order"]=new Godot.Collections.Array{0,1,2,3,4,5,6,7};
        if(Tag=="finalstactics")
        {
            var deck=new Godot.Collections.Array();
            for(int n=0;n<3;n++){deck.Add("WanderStrike:3");deck.Add("WanderDefend:2");}
            request["deck"]=G.Call("engine_cards",deck);
            request["hp"]=request["max"]=3000;
        }
        if(GateProof || Tag=="finalsaim")
        {
            var card=request["deck"].AsGodotArray().Select(v=>v.AsGodotDictionary()).First(d=>d["id"].AsString()=="WanderStrike");
            card["hearth"]=false;
            var deck=new Godot.Collections.Array();
            for(int n=0;n<48;n++)
            {
                var entry=card.Duplicate(true);
                entry["hearth"]=Round==15 && n>=5;
                deck.Add(entry);
            }
            request["deck"]=deck;
            request["hp"]=request["max"]=2400;
        }
        var trial=View.Get("lantern").AsGodotObject();
        trial.Set("mode","duel");
        trial.Set("key",Key);
        View.Set("inside_engine",true);
        ((Control)View.Get("book").AsGodotObject()).Hide();
        GD.Print($"SF_TEST FINALS START {Round} {FinalName}");
        EngineSession.Start(View,Json.Stringify(request));
    }
    private static async Task CheckFinal(EngineSession session,CombatState state)
    {
        var player=session.Player!;
        var pc=player.PlayerCombatState!;
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        if(!session.IsFinale || session.IsReplica || pc.TurnNumber!=1 ||
           state.HittableEnemies.Single().Monster is not FinaleBoss boss || boss.Art!=Round ||
           boss.NextMove?.Id!="CHAPTER_MOVE" || boss.Snapshot()==null)
            throw new Exception("finals native entry or HUD "+FinalName);
        var plan=boss.Plan();
        if(boss.Creature.MaxHp!=FinalHealth[Round] || boss.Creature.CurrentHp!=FinalHealth[Round])
            throw new Exception($"finals opening health {Round} {boss.Creature.CurrentHp}/{boss.Creature.MaxHp} expected {FinalHealth[Round]}");
        if(Round==16 && boss.Scenery() is not [423,423])
            throw new Exception("architect mouth durability");
        if(string.IsNullOrWhiteSpace(plan.Title))throw new Exception("empty final intent "+Round);
        GD.Print($"SF_TEST FINALS ENTERED {Round} {boss.StoryTitle} {plan.Title} {plan.Damage}x{plan.Hits} {plan.Element}");
        if(plan.Damage!=FinaleBoss.AttackValue(boss.BasePlan().Damage,boss.BasePlan().Hits))
            throw new Exception("mismatched damage preview");
        if(Tag is "finalstactics" or "finalsprepare" or "finalsparts"){await CheckTactics(session,boss);return;}
        if(GateProof){await ProveGate(session,(SfGate)boss);return;}
        if(Tag=="finalsburst"){await BurstVictory(session,boss,35000);return;}
        await Delay(.65);
        string path=$"user://final{Round}.png";
        using(var shot=View.GetViewport().GetTexture().GetImage())
            if(shot==null || shot.IsEmpty() || shot.SavePng(path)!=Error.Ok)throw new Exception("screenshot failed "+path);
        GD.Print($"SF_TEST screenshot {path}");
        if(Tag=="finalsaim")await CheckFinalAim(session,boss);
        int opening=boss.Creature.CurrentHp;
        if(Round==9)
        {
            // Click the second actual HUD button, including Godot hit testing
            // and the GearState check, before committing the first order.
            await Until(()=>session.GearState()==1,"finals HUD ready");
            var hud=View.Get("field").As<Control>().GetChildren().OfType<Control>().Single(c=>c.HasMethod("init_boss"));
            var button=hud.Get("frame").As<Control>().FindChildren("*","Button",true,false).OfType<Button>().First(b=>b.Text.Contains("撞击灯母"));
            if(!button.IsVisibleInTree() || !button.Text.Contains("撞击灯母"))throw new Exception("missing ship choice");
            var center=button.GetGlobalTransformWithCanvas()*(button.Size/2);
            var pos=View.Get("book").As<Control>().GetGlobalTransformWithCanvas().AffineInverse()*center;
            dragPosition=center;
            try{await Click(pos.X,pos.Y);}
            finally{dragPosition=null;}
            await Until(()=>System.Text.Json.JsonSerializer.SerializeToElement(boss.Snapshot()).GetProperty("choice").GetInt32()==1,
                "finals HUD click",35);
            GD.Print("SF_TEST FINALS HUD PASS");
        }
        var body=NCombatRoom.Instance!.GetCreatureNode(boss.Creature)!.Visuals.Body;
        bool captured=false;
        bool take=OS.GetCmdlineArgs().Contains("--sf-take");
        ulong last=0, contact=0;
        // Submit an actual player action. Never call the monster's Resolve or
        // manually subtract HP. A non-attacking opener is allowed one follow-up.
        for(int i=0;i<2;i++)
        {
            int hp=player.Creature.CurrentHp,turn=pc.TurnNumber;
            queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
            var deadline=Time.GetTicksMsec()+45000;
            while(pc.TurnNumber<=turn || queue.CombatState.ToString()!="PlayPhase")
            {
                if(Time.GetTicksMsec()>deadline)throw new Exception("finals enemy action "+FinalName);
                await View.ToSignal(RenderingServer.Singleton,RenderingServer.SignalName.FramePostDraw);
                ulong now=Time.GetTicksMsec();
                if(take && now-last>=32 && (contact==0 || now-contact<1350))
                {
                    using var pose=View.GetViewport().GetTexture().GetImage();
                    if(pose.SaveJpg($"user://pose-{Round:d2}-{now:d9}.jpg",.94f)!=Error.Ok)
                        throw new Exception("failed to record finale");
                    last=now;
                }
                if(captured)continue;
                var artist=Round==9 ? body.Get("lamp").AsGodotObject() : body;
                if(Round==16)
                {
                    long left=body.Get("staff_lock").AsInt64()-(long)Time.GetTicksMsec();
                    if(body.Get("skeleton").AsGodotObject()==null || left>65 || left<0)continue;
                }
                else if(artist?.Get("motion").AsGodotObject() is not Sprite2D sprite ||
                        !sprite.Visible || sprite.Get("key").AsInt32()!=3)continue;
                using var frame=View.GetViewport().GetTexture().GetImage();
                captured=frame.SavePng($"user://final-contact-{Round}.png")==Error.Ok;
                contact=now;
                GD.Print($"SF_TEST CONTACT {Round} {captured} {now}");
            }
            await Delay(.2);
            int damage=hp-player.Creature.CurrentHp;
            GD.Print($"SF_TEST FINALS HIT {Round} turn={turn} hp={hp}->{player.Creature.CurrentHp} damage={damage}");
            if(!player.Creature.IsAlive || session!=EngineSession.Current || !boss.Creature.IsAlive)
                throw new Exception("early cleanup in "+FinalName);
            if(damage>0){FinalHit=true;break;}
            if(plan.Damage>0)break;
            plan=boss.Plan();
        }
        if(!FinalHit)throw new Exception("no real attack in "+FinalName);
        if(Round==16)await CheckArchitectTransition(boss,player.Creature);
        if(Round==9)
        {
            if(opening-boss.Creature.CurrentHp!=315 || boss.Plan().Element!="dark")
                throw new Exception($"ship redirect {opening}->{boss.Creature.CurrentHp}, {boss.Plan()}");
            await BurstVictory(session,boss,opening+100);
            return;
        }
        session.Complete(true);
    }
    // --sf-check=finalsaim. Do not call _pick or enqueue card actions in this
    // fixture. Only viewport input may select or deal damage to the right horn.
    private static async Task CheckTactics(EngineSession session,FinaleBoss boss)
    {
        var player=session.Player!;
        var pc=player.PlayerCombatState!;
        var hero=player.Creature;
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        void Verify(bool pass,string what)
        {
            if(!pass)throw new Exception($"finale tactics {Round} {what}");
        }
        async Task Next()
        {
            int t=pc.TurnNumber;
            queue.RequestEnqueue(new EndPlayerTurnAction(player,t));
            await Until(()=>pc.TurnNumber>t && queue.CombatState.ToString()=="PlayPhase","tactics advance",500);
            await Delay(.42);
        }
        for(int form=0;form<19;form++)
        {
            var sequence=Enumerable.Range(1,6).Select(i=>FinaleTactics.Lookup(FinaleTactics.Select(form,i)))
                .OfType<FinaleTactic>().ToArray();
            Verify(sequence.Length==6 && sequence.All(x=>x.Icons().Any() && x.Text.Length>6) &&
                sequence.Any(x=>x.Amount>0) && sequence.SelectMany(x=>x.Effects).Any(e=>e.Card.Length>0 && e.Count>=2) &&
                sequence.SelectMany(x=>x.Effects).Any(e=>e.Debuff.Length>0 && e.Layers>=2),"rotation "+form);
        }
        await Delay(.55);
        if(Tag=="finalsparts")
        {
            var hud=View.Get("field").As<Control>().GetChildren().OfType<Control>().Single(c=>c.HasMethod("init_boss"));
            var enemy=boss.Creature;
            foreach(int i in new[]{0,1})
            {
                hud.Call("_pick",i);
                await CreatureCmd.Damage(new ThrowingPlayerChoiceContext(),enemy,270,ValueProp.Move,hero,null,null);
            }
            Verify(enemy.GetPowerAmount<SfStructureDamage>()==2 && boss.Scenery() is [0,0,..],"two fractures");
            await Next();await Next();
            Verify(enemy.GetPowerAmount<SfStructureDamage>()==2 && boss.Scenery() is [0,0,..],"repair cooldown");
            await Next();
            Verify(enemy.GetPowerAmount<SfStructureDamage>()==1 && boss.Scenery() is [243,0,..],"repair first");
            await Next();
            Verify(enemy.GetPowerAmount<SfStructureDamage>()==0 && boss.Scenery() is [243,216,..],"repair second");
        }
        else if(Tag=="finalsprepare")
        {
            await Next();await Next();
            var p=boss.Plan();
            Verify(p.Damage==0 && FinaleTactics.Lookup(p.Tactic)?.Prepare==true && p.Detail.Contains("不攻击"),"windup");
            int before=hero.CurrentHp;
            int amount=boss.Creature.GetPowerAmount<ArtifactPower>();
            // The previous two attacks leave stardust ticking on the player.
            int tick=hero.GetPowerAmount<SfStarDust>()+pc.Hand.Cards.OfType<SfDrift>().Count();
            await Next();
            Verify(boss.Creature.GetPowerAmount<ArtifactPower>()==amount+3,"shield stacks");
            Verify(before-hero.CurrentHp==tick && hero.GetPowerAmount<SfStarDust>()==Math.Max(0,tick-1),
                $"preparation damage {before-hero.CurrentHp}, expected stardust only ({tick})");
        }
        else
        {
            var ctx=new ThrowingPlayerChoiceContext();
            int deck=player.Deck.Cards.Count;
            Verify(pc.Hand.Cards.Any(c=>c is WanderStrike) && pc.Hand.Cards.Any(c=>c is WanderDefend),"both tiers");
            await CheckFinaleHover(boss);
            foreach(var c in pc.Hand.Cards)
            {
                bool mythic=c is WanderStrike;
                Verify(c.Rarity==(mythic ? CardRarity.Ancient : CardRarity.Rare),"rarity "+c.Id);
                var holder=NCombatRoom.Instance!.Ui.Hand.GetCardHolder(c)!;
                var face=holder.FindChild("CardContainer",true,false) as Control ??
                    throw new Exception("card missing "+holder.GetTreeString());
                foreach(var part in new[]{"Frame","TitleBanner","PortraitBorder","PortraitCanvasGroup/Portrait"})
                    Verify(face.GetNode<CanvasItem>(part).IsVisibleInTree(),"missing "+part);
                foreach(var part in new[]{"AncientBanner","AncientBorder","AncientTextBg","PortraitCanvasGroup/AncientPortrait"})
                    Verify(!face.GetNode<CanvasItem>(part).IsVisibleInTree(),"ancient "+part);
                foreach(var part in new[]{"TitleBanner","PortraitBorder","TypePlaque"})
                    Verify((face.GetNode<CanvasItem>(part).Material?.ResourcePath.EndsWith("mythic_card.tres")==true)==mythic,
                        "material "+part+" "+c.Id);
                string framePath=face.GetNode<TextureRect>("Frame").Texture.ResourcePath;
                string banner=face.GetNode<TextureRect>("TitleBanner").Texture.ResourcePath;
                Verify(!framePath.Contains("beta") && !banner.Contains("ancient") && banner.Contains("card_banner"),
                    "textures "+framePath+" "+banner);
            }
            using(var frame=View.GetViewport().GetTexture().GetImage())frame.SavePng("user://final-mythic.png");
            int hp=hero.CurrentHp;
            await Next();
            Verify(hp-hero.CurrentHp==60,"architect opener 20x3");
            Verify(FinaleTactics.Lookup(boss.Plan().Tactic)?.Effects.Any(e=>e.Card=="rejected" && e.Count==2)==true,"draft forecast");
            await Next();
            var drafts=pc.Hand.Cards.Concat(pc.DrawPile.Cards).OfType<SfRejectedDraft>().ToArray();
            Verify(drafts.Length==2,"two rejected drafts");
            var card=drafts[0];
            Verify(player.Deck.Cards.Count==deck && ValidCardArt(card) &&
                   card.Keywords.Contains(CardKeyword.Exhaust) && card.Keywords.Contains(CardKeyword.Ethereal),"draft");
            if(!pc.Hand.Cards.Contains(card))await CardPileCmd.Add(card,pc.Hand);
            await Delay(.7);
            using(var frame=View.GetViewport().GetTexture().GetImage())frame.SavePng("user://final-rejected.png");
            int weak=hero.GetPowerAmount<WeakPower>();
            var resolve=HarmonyLib.AccessTools.Method(typeof(CombatManager),"ResolveTurnEndCardEffects");
            await (Task)resolve.Invoke(CombatManager.Instance,[card,ctx,Task.CompletedTask])!;
            Verify(hero.GetPowerAmount<WeakPower>()==weak+1 && card.Pile?.Type==PileType.Exhaust,"draft left in hand");
            await CardPileCmd.Add(card,pc.Hand);
            int energy=pc.Energy;
            queue.RequestEnqueue(new PlayCardAction(card,null));
            await Until(()=>card.Pile?.Type==PileType.Exhaust,"spend energy");
            Verify(pc.Energy==energy-1 && hero.GetPowerAmount<WeakPower>()==weak+1 && player.Deck.Cards.Count==deck,"draft paid");
            await Next();
            Verify(FinaleTactics.Lookup(boss.Plan().Tactic)?.Effects.Any(e=>e.Debuff=="weak" && e.Layers==3)==true,"weakness forecast");
            await Next();
            Verify(hero.GetPowerAmount<WeakPower>()>0,"apply weakness");
        }
        GD.Print($"SF_TEST TACTICS PASS {Tag}");
        FinalHit=true;
        session.Complete(true);
    }
    private static async Task CheckFinaleHover(FinaleBoss boss)
    {
        var actor=NCombatRoom.Instance!.GetCreatureNode(boss.Creature)!;
        var viewport=View.GetViewport();
        var field=View.Get("field").As<Control>();
        var hud=field.GetChildren().OfType<Control>().Single(c=>c.HasMethod("init_boss"));
        var panel=hud.Get("frame").As<Control>();
        var pos=panel.Position;
        bool Shown()=>View.GetChildren().OfType<MegaCrit.Sts2.Core.Nodes.HoverTips.NHoverTipSet>()
            .Any(t=>t.IsVisibleInTree() && !t.IsQueuedForDeletion() && t.GetIndex()>field.GetIndex());
        async Task Point(Vector2 p)
        {
            // Hidden-window input can be followed by a physical mouse update.
            // Keep the probe's pointer matched to the injected viewport event.
            dragPosition=p;
            try
            {
                viewport.PushInput(new InputEventMouseMotion{Position=p,GlobalPosition=p},true);
                await Delay(.32);
                viewport.PushInput(new InputEventMouseMotion{Position=p,GlobalPosition=p},true);
            }
            finally {dragPosition=null;}
        }
        foreach(var node in new[]{actor.Hitbox,actor.IntentContainer.GetChild<Control>(0)})
        {
            await Point(node.GetGlobalTransformWithCanvas()*(node.Size*.5f));
            if(!Shown())throw new Exception("tip behind mechanics panel "+node.Name);
            var tip=View.GetChildren().OfType<MegaCrit.Sts2.Core.Nodes.HoverTips.NHoverTipSet>().Single(t=>t.IsVisibleInTree()&&!t.IsQueuedForDeletion());
            foreach(var child in tip.GetChildren().OfType<Control>().Where(c=>c.Visible && c.Size.X>0 && c.Size.Y>0))
            {
                if(child.GetGlobalRect().Intersects(panel.GetGlobalRect()))throw new Exception("tip still overlaps panel");
            }
            using(var img=viewport.GetTexture().GetImage())
                img.SavePng(node==actor.Hitbox?"user://finale-boss-tip.png":"user://finale-intent-tip.png");
            await Point(hud.GetGlobalTransformWithCanvas()*new Vector2(20,670));
            if(Shown() || panel.Position!=pos || !panel.IsVisibleInTree())throw new Exception("tip dismissal changed panel");
        }
        GD.Print("SF_TEST FINALE HOVER PASS boss and intent");
    }

    private static async Task CheckFinalAim(EngineSession session,FinaleBoss boss)
    {
        var viewport=View.GetViewport();
        var pc=session.Player!.PlayerCombatState!;
        var hud=View.Get("field").As<Control>().GetChildren().OfType<Control>().Single(c=>c.HasMethod("init_boss"));
        await Until(()=>session.GearState()==1 && pc.Hand.Cards.Count>=3,"aim hand ready");
        await Delay(.55);
        var body=hud.Get("body").As<Node2D>();
        var parts=body.Get("parts").As<Node2D>();
        var card=pc.Hand.Cards[2];
        var holder=NCombatRoom.Instance!.Ui.Hand.GetCardHolder(card)!;
        var before=boss.Scenery();
        int hp=boss.Creature.CurrentHp;
        int Choice()=>System.Text.Json.JsonSerializer.SerializeToElement(boss.Snapshot()).GetProperty("choice").GetInt32();
        if(card is not WanderStrike || Choice()!=0 || before[0]!=243 || before[1]!=216)throw new Exception("aim invalid strike fixture");
        Vector2 RightHorn()
        {
            var area=parts.Call("targets").AsGodotDictionary()[1].AsVector3();
            return parts.GetGlobalTransformWithCanvas()*new Vector2(area.X,area.Y);
        }
        void Shot(string name)
        {
            using var shot=viewport.GetTexture().GetImage();
            if(shot==null || shot.IsEmpty() || shot.SavePng("user://"+name+".png")!=Error.Ok)
                throw new Exception("aim screenshot failed "+name);
        }
        var src=holder.GetGlobalTransformWithCanvas()*new Vector2(0,-122);
        var dst=RightHorn();
        if(!viewport.GetVisibleRect().HasPoint(src) || !viewport.GetVisibleRect().HasPoint(dst))
            throw new Exception($"aim outside viewport {src} -> {dst} in {viewport.GetVisibleRect()}");
        GD.Print($"SF_TEST AIM DRAG {src} -> {dst} left={before[0]} right={before[1]}");
        try
        {
            dragPosition=src;
            viewport.PushInput(new InputEventMouseMotion{Position=src,GlobalPosition=src},true);
            await Delay(.30);
            viewport.PushInput(new InputEventMouseButton{Position=src,GlobalPosition=src,ButtonIndex=MouseButton.Left,Pressed=true},true);
            var previous=src;
            // Recompute from the animated actor including canvas transforms.
            for(int i=1;i<=16;i++)
            {
                dst=src.Lerp(RightHorn(),Math.Min(1f,i/12f));
                dragPosition=dst;
                viewport.PushInput(new InputEventMouseMotion{Position=dst,GlobalPosition=dst,ButtonMask=MouseButtonMask.Left,Relative=dst-previous},true);
                previous=dst;
                await Delay(.06);
            }
            Shot("finalsaim");
            dst=RightHorn();
            dragPosition=dst;
            GD.Print($"SF_TEST AIM RELEASE right={dst} pointer={viewport.GetMousePosition()} choice={Choice()}");
            viewport.PushInput(new InputEventMouseButton{Position=dst,GlobalPosition=dst,ButtonIndex=MouseButton.Left,Pressed=false},true);
            await Delay(.15);
        }
        finally {dragPosition=null;}
        for(int i=0;i<55 && boss.Creature.CurrentHp==hp;i++)await Delay(.08);
        await Delay(.4);
        Shot("finalsaim-hit");
        var after=boss.Scenery();
        int choice=Choice();
        string outcome=$"choice={choice} hp={hp}->{boss.Creature.CurrentHp} left={before[0]}->{after[0]} right={before[1]}->{after[1]}";
        if(choice!=1 || pc.Hand.Cards.Contains(card) || boss.Creature.CurrentHp>=hp || after[0]!=before[0] ||
            after[1]>=before[1] || before[1]-after[1]!=hp-boss.Creature.CurrentHp)
            throw new Exception("aim wrong target or unplayed card "+outcome);
        GD.Print("SF_TEST AIM PASS "+outcome);
    }
    // finalsburst tests the architect's combined life on turn one. The same
    // path tests the lamp above water after its first confirmed order.
    private static async Task BurstVictory(EngineSession session,FinaleBoss boss,int amount)
    {
        int n=Round;
        FinalHit=true;
        await CreatureCmd.Damage(new ThrowingPlayerChoiceContext(),boss.Creature,amount,
            ValueProp.Unpowered|ValueProp.Unblockable,null,null,null);
        if(boss.Creature.IsAlive)throw new Exception($"finals {n} survived {amount} with {boss.Creature.CurrentHp} HP");
        if(session==EngineSession.Current && CombatManager.Instance.IsInProgress)
            await CombatManager.Instance.CheckWinCondition();
        await Until(()=>session!=EngineSession.Current,"burst victory "+n,450);
        GD.Print($"SF_TEST BURST PASS {n} amount={amount}");
    }
    // --sf-check=gateproof (or gateproof0..7) checks the real victory path.
    // A known strike-only deck removes draw RNG. Large injected damage packets
    // go through the same mitigation, protection and on-hit hooks as play.
    private static async Task ProveGate(EngineSession session,SfGate boss)
    {
        var player=session.Player!;
        var hero=player.Creature;
        var pc=player.PlayerCombatState!;
        var enemy=boss.Creature;
        var ctx=new ThrowingPlayerChoiceContext();
        var queue=RunManager.Instance.ActionQueueSynchronizer;
        var hud=View.Get("field").As<Control>().GetChildren().OfType<Control>().Single(c=>c.HasMethod("init_boss"));
        void Check(bool ok,string label)
        {
            if(!ok)throw new Exception($"{FinalName} {label}, turn={pc.TurnNumber}, hp={enemy.CurrentHp}, {boss.Plan()}");
        }
        async Task Pick(int index)
        {
            await Until(()=>session.GearState()==1,"gate option");
            Check(boss.Plan().Options.Length>index,"missing option "+index);
            hud.Call("_pick",index);
            await Delay(.10);
        }
        async Task Next()
        {
            int turn=pc.TurnNumber;
            queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
            await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase" ||
                !enemy.IsAlive || EngineSession.Current!=session,"gate turn "+turn,450);
            await Delay(.22);
            if(!FinalHit)Check(enemy.IsAlive && hero.IsAlive,"premature death");
            if(enemy.IsAlive && EngineSession.Current==session)
                GD.Print($"SF_TEST GATE STEP {Round} t={pc.TurnNumber} hp={enemy.CurrentHp} {boss.Plan()}");
        }
        async Task StrikeCard(bool defend=false)
        {
            var card=pc.Hand.Cards.First(c=>defend?c is WanderDefend:c is WanderStrike);
            queue.RequestEnqueue(new PlayCardAction(card,defend?null:enemy));
            await Until(()=>!pc.Hand.Cards.Contains(card),"gate card");
            await Delay(.72);
        }
        async Task Hit(int n,bool ignoreBlock=true,bool partHit=false)
        {
            // A rivet or prototype records a real player hit even above 300.
            // Environmental packets only advance the boss to a health threshold.
            await CreatureCmd.Damage(ctx,enemy,n,ignoreBlock?ValueProp.Unpowered|ValueProp.Unblockable:ValueProp.Move,
                partHit || !ignoreBlock ? hero : null,null,null);
            await Delay(.20);
        }
        bool door=false;
        switch(Round-8)
        {
            case 0:
                await Hit(1430);await Next();
                await Pick(1);await StrikeCard();
                Check(boss.Plan().Damage==0,"redirect arrow");
                int beforeArrow=enemy.CurrentHp;
                await Next();
                Check(beforeArrow-enemy.CurrentHp==258,"trophy backfire");
                await Hit(enemy.CurrentHp-enemy.MaxHp/2);await Next();
                await Pick(1);await StrikeCard();await StrikeCard();
                Check(boss.Plan().Damage==0,"redirect roots");
                int beforeRoots=enemy.CurrentHp;
                await Next();
                Check(beforeRoots-enemy.CurrentHp==641,"five remaining trophies");
                Check(boss.Exposed,"root wound");
                break;
            case 1:
                await Pick(1);await Next();
                await Hit(1216);await Next();
                await Pick(1);await Next();
                await Hit(1216);await Next();
                await StrikeCard();
                await Until(()=>boss.Plan().Title.Contains("灯母腹中"),"gate swallow",110);
                await Next();await Next();await Next();
                await Pick(3);
                Check(boss.Plan().Detail.Contains("1285"),"two cannons");
                int beforeBell=enemy.CurrentHp;
                await Next();
                Check(beforeBell-enemy.CurrentHp==1285,"bell damage");
                Check(boss.Exposed,"bell");
                break;
            case 2:
                await Next();await Pick(1);await Next();
                await CreatureCmd.GainBlock(hero,400,ValueProp.Unpowered,null);
                await Next();await Next();await Next();await Next();
                await Pick(2);
                Check(boss.Plan().Title.Contains("心瓣"),"burial");
                int recorded=boss.Scenery().Skip(1).Take(3).Sum();
                int beforeRites=enemy.CurrentHp;
                await Next();await Next();
                Check(beforeRites-enemy.CurrentHp==496+recorded+609,"heart exchange damage");
                Check(boss.Exposed,"reflected rites");
                break;
            case 3:
                await Pick(2);await Hit(100,partHit:true);await Next();
                await Next();await Next();
                Check(boss.Scenery()[2]==100,"rivet retained damage across all three orders");
                foreach(int n in new[]{504,617,729})
                {
                    Check(boss.Scenery()[3]==n,"rivet health "+n);
                    await Pick(2);await Hit(n-boss.Scenery()[2],partHit:true);
                    Check(boss.Plan().Title.Contains("恢复救援指令"),"rescue");
                    int beforeRescue=enemy.CurrentHp;
                    await Next();
                    if(n==617)Check(beforeRescue-enemy.CurrentHp==473,"rescue recoil");
                }
                await Hit(enemy.CurrentHp-enemy.MaxHp/2);await Pick(3);
                Check(boss.Plan().Title.Contains("生还者"),"rescue exit");
                door=true;
                break;
            case 4:
                for(int i=0;i<2;i++){await Hit(enemy.MaxHp/4+1);await Pick(1);await Next();}
                await Hit(enemy.MaxHp/4+1);
                Check(enemy.CurrentHp<enemy.MaxHp/4 && enemy.IsAlive,"moth threshold");
                await Pick(2);await StrikeCard();
                Check(boss.Exposed,"white moth");
                break;
            case 5:
                await Pick(2);await StrikeCard();
                Check(hero.GetPower<SfPending>()!=null && enemy.CurrentHp==enemy.MaxHp,"held card");
                await Next();
                Check(hero.GetPower<SfPending>()==null && enemy.CurrentHp<=enemy.MaxHp-12,"released card");
                await Pick(1);await StrikeCard();await Hit(2205);
                int beforeReverse=enemy.CurrentHp;
                await Next();
                Check(beforeReverse-enemy.CurrentHp==181,"reversed slash");
                await Hit(enemy.CurrentHp-enemy.MaxHp/2);
                Check(boss.Plan().Title.Contains("日落") && boss.Plan().Detail.Contains("反弹的 1 刀"),"sunset");
                int beforeDusk=enemy.CurrentHp;
                await Next();
                Check(beforeDusk-enemy.CurrentHp==249,"sunset damage");
                Check(boss.Exposed,"sunset wound");
                break;
            case 6:
                await Next();await Pick(1);await Next();await Next();
                Check(enemy.Block>=423 && boss.Scenery()[8]==423,"ice plating");
                await Pick(1);await Hit(1200,false);
                Check(boss.Plan().Detail.Contains("不合格"),"cracked");
                await Next();await Next();
                Check(boss.Scenery()[9]==531,"prototype durability");
                await Pick(1);await Hit(531,partHit:true);await Next();
                Check(boss.Plan().Title.Contains("最终验收"),"tower core");
                await Pick(1);
                door=true;
                break;
            case 7:
                Check(boss.Scenery().Take(5).Count(v=>v==1)==5 && boss.Plan().Detail.Contains("打击"),"five copied attacks");
                Check(boss.Scenery()[7]==5 && player.Deck.Cards.Count(card=>card.Keywords.Contains(ExpeditionKeywords.Hearthward))==43,
                    "only non-hearthward copies");
                var models=Loadout.Models();
                Dictionary<string,string> coverage=[];
                foreach(var record in G.Get("cards").AsGodotDictionary().Values)
                {
                    var item=record.AsGodotDictionary();
                    var id=item["id"].AsString();
                    if(coverage.ContainsKey(id) || !models.TryGetValue(id,out var model) ||
                        item.TryGetValue("inactive",out var inactive) && inactive.AsBool())continue;
                    var values=item["v"].AsGodotArray();
                    var spec=new CardSpec(id,item["tier"].AsInt32(),values[0].AsInt32Array(),values[1].AsInt32Array());
                    try{coverage[id]=SfGate.MirrorAudit(model,spec);}
                    catch(Exception error){throw new Exception("mirror snapshot "+id,error);}
                }
                GD.Print($"SF_TEST MIRROR SUPPORTED {coverage.Count(k=>k.Value=="")}/{coverage.Count}");
                foreach(var group in coverage.Where(k=>k.Value!="").GroupBy(k=>k.Value))
                    GD.Print($"SF_TEST MIRROR SKIP {group.Key} {string.Join(",",group.Select(k=>k.Key))}");
                int start=hero.CurrentHp;
                int baseDamage=boss.Plan().Damage*boss.Plan().Hits;
                await StrikeCard();await Next();
                Check(start-hero.CurrentHp>=baseDamage+5*6 && boss.Explain(0).Contains("花费5点能量"),"five paid strikes and a base attack");
                Check(boss.Scenery().Take(5).Count(v=>v==1)==5,"mirror refills");
                Check(player.Deck.Cards.Count==48,"player deck untouched");
                break;
        }
        GD.Print($"SF_TEST GATE MECHANIC PASS {Round} {(door?"door":"combat")}");
        FinalHit=true;
        if(door)await Next();
        else
        {
            for(int i=0;i<6 && enemy.IsAlive && session==EngineSession.Current;i++)
            {
                await Hit(enemy.MaxHp+100);
                if(enemy.IsAlive && session==EngineSession.Current)await Next();
            }
        }
        if(session==EngineSession.Current && enemy.IsAlive)throw new Exception("no native victory "+FinalName);
        // An injected packet bypasses the native action executor's post-action
        // win check. Door victories already execute inside EndPlayerTurnAction.
        if(!door && session==EngineSession.Current && CombatManager.Instance.IsInProgress)
            await CombatManager.Instance.CheckWinCondition();
        await Until(()=>session!=EngineSession.Current,"gate cleanup",400);
    }
    private static async Task CheckArchitectTransition(FinaleBoss boss,MegaCrit.Sts2.Core.Entities.Creatures.Creature hero)
    {
        var hud=View.Get("field").As<Control>().GetChildren().OfType<Control>().Single(c=>c.HasMethod("init_boss"));
        string Banner()
        {
            if(hud.Get("fx").AsGodotObject() is {} fx && GodotObject.IsInstanceValid(fx))
                return fx.Get("last_message").AsString().Replace("　","").Replace(" ","");
            var callout=hud.Get("callout").AsGodotObject() as Control;
            if(!GodotObject.IsInstanceValid(callout))return "";
            return string.Concat(callout!.GetChildren().OfType<Label>().Select(l=>l.Text)).Replace("　","").Replace(" ","");
        }
        if(Tag=="finals16")
        {
            await Delay(1.1);
            if(boss.Scenery() is not [377,377,377])throw new Exception("architect blueprint durability");
            var layer=hud.Get("fx").As<Node2D>();
            var point=layer.GetGlobalTransformWithCanvas()*new Vector2(793,411);
            var view=hud.GetViewport();
            if(layer.Call("plan_at",point).AsInt32()!=2)throw new Exception("blueprint hitbox");
            foreach(bool down in new[]{true,false})
                view.PushInput(new InputEventMouseButton{ButtonIndex=MouseButton.Left,Pressed=down,Position=point,GlobalPosition=point},true);
            await Delay(.3);
            using var shot=view.GetTexture().GetImage();
            shot.SavePng("user://final-plans.png");
            int selected=System.Text.Json.JsonSerializer.SerializeToElement(boss.Snapshot()).GetProperty("choice").GetInt32();
            if(selected!=2)throw new Exception("clicking blueprint did not change choice");
            GD.Print("SF_TEST FINAL BLUEPRINT PASS index=2");
        }
        var ctx=new ThrowingPlayerChoiceContext();
        var enemy=boss.Creature;
        // Use a real damage event and carry exactly 22 points into the hand.
        var defeat=CreatureCmd.Damage(ctx,enemy,enemy.CurrentHp+22,ValueProp.Unpowered|ValueProp.Unblockable,null,null,null);
        await Until(()=>Banner()=="胜利" || defeat.IsCompleted,"architect victory banner");
        bool won=Banner()=="胜利";
        await Until(()=>Banner().Contains("作废") || defeat.IsCompleted,"architect void banner");
        bool voided=Banner().Contains("作废");
        await defeat;
        int form=System.Text.Json.JsonSerializer.SerializeToElement(boss.Snapshot()).GetProperty("form").GetInt32();
        if(!won || !voided || form!=17 || enemy.MaxHp!=4968 || enemy.CurrentHp!=4946 || boss.Plan().Options.Length!=8)
            throw new Exception($"architect hand won={won} voided={voided} form={form} hp={enemy.CurrentHp}/{enemy.MaxHp} doors={boss.Plan().Options.Length}");
        GD.Print("SF_TEST FINALS HAND PASS form=17 overkill=22 doors=8");
        if(Tag=="finals16")
        {
            await Delay(2.75);
            var layer=hud.Get("fx").As<Node2D>();
            var point=layer.GetGlobalTransformWithCanvas()*layer.Call("door_center",3).AsVector2();
            var view=hud.GetViewport();
            if(layer.Call("door_at",point).AsInt32()!=3)throw new Exception("third phase portal hitbox");
            view.PushInput(new InputEventMouseMotion{Position=point,GlobalPosition=point},true);
            foreach(bool down in new[]{true,false})
                view.PushInput(new InputEventMouseButton{ButtonIndex=MouseButton.Left,Pressed=down,Position=point,GlobalPosition=point},true);
            await Delay(.35);
            int picked=System.Text.Json.JsonSerializer.SerializeToElement(boss.Snapshot()).GetProperty("choice").GetInt32();
            using var shot=view.GetTexture().GetImage();
            shot.SavePng("user://final-doors.png");
            if(picked!=3)throw new Exception("clicking painted portal did not change choice");
            GD.Print("SF_TEST FINAL PORTAL PASS index=3");
        }
        var fall=CreatureCmd.Damage(ctx,hero,hero.CurrentHp+12,ValueProp.Move|ValueProp.Unblockable,enemy,null,null);
        await Until(()=>Banner().Contains("涅奥") || fall.IsCompleted,"hearthward dialogue");
        bool neow=Banner().Contains("涅奥");
        await fall;
        if(!neow || !hero.IsAlive || hero.CurrentHp!=34)
            throw new Exception($"architect hearthward dialogue={neow} hp={hero.CurrentHp}");
        GD.Print("SF_TEST FINALS HEARTH PASS hp=34");
    }
    private static async Task FinishFinal(JsonObject result)
    {
        if(!FinalHit || result["key"]?.GetValue<string>()!=Key || result["win"]?.GetValue<bool>()!=true ||
           EngineSession.Current!=null || View.Get("inside_engine").AsBool() || Json.Stringify(Data)!=FinalSave)
            throw new Exception($"finals receipt or isolation {FinalName} {result.ToJsonString()}");
        GD.Print($"SF_TEST FINALS ROOM PASS {Round} {FinalName}");
        if((Tag=="finals" && ++Round<17) || (Tag=="gateproof" && ++Round<16))
        {
            await Delay(.7);
            await StartFinal();
            return;
        }
        GD.Print("SF_TEST FINALS PASS");
        View.GetTree().Quit();
    }

    // --sf-check=mentorframes. Exercise the deck and warehouse through the
    // actual camp view, including its hover preview, on the installed build.
    private static async Task MentorFrames()
    {
        var models=Loadout.Models();
        var deck=new Godot.Collections.Array{"PommelStrike:0","Backflip:0","BallLightning:0","Bodyguard:0",
            "FoolishShot:0","CrescentSpear:0"};
        if(G.Get("watcher").AsBool())deck.Add("WatcherEruption_P:0");
        var stash=new Godot.Collections.Array{"FallingStar:0","FallingStar:0+","FallingStar:2","Stardust:1",
            "DefendRegent:0","AstralPulse:0","FallingStar:1","FallingStar:3+"};
        Data["deck"]=deck;
        Data["stash"]=stash;
        View.Call("open_game");
        View.Call("go","deck");
        await Until(()=>View.Get("book").As<Control>().HasNode("Scroll_compare_stash"),"camp deck");
        await Delay(.6);
        var book=View.Get("book").As<Control>();
        var pools=new HashSet<string>();
        void Check(string key,Control face)
        {
            var row=G.Call("card",key).AsGodotDictionary();
            var id=row["id"].AsString();
            var stats=row["v"].AsGodotArray();
            var spec=new CardSpec(id,row["tier"].AsInt32(),stats[0].AsInt32Array(),stats[1].AsInt32Array());
            var card=models[id].ToMutable();
            Loadout.Configure(card,spec,key.EndsWith('+'),false,false);
            var pool=card.VisualCardPool;
            var frame=face.GetNode<TextureRect>("Frame");
            var orb=face.GetNode<TextureRect>("EnergyIcon");
            var star=face.GetNode<TextureRect>("StarIcon");
            var cost=star.GetNode<Label>("StarLabel");
            var expected=card.HasStarCostX ? "X" : card.CurrentStarCost<0 ? "" : card.CurrentStarCost.ToString();
            var material=pool.FrameMaterial.ResourcePath;
            var texture=card.EnergyIcon.ResourcePath;
            pools.Add(pool.GetType().Name);
            GD.Print($"SF_TEST FRAME {key} {pool.GetType().Name} frame={frame.Material?.ResourcePath} orb={orb.Texture?.ResourcePath} star={(star.Visible ? cost.Text : "hidden")}");
            if(!frame.IsVisibleInTree() || frame.Material?.ResourcePath!=material || frame.Modulate!=Colors.White || frame.SelfModulate!=Colors.White)
                throw new Exception($"{key} expected frame {material} without extra tint");
            if(!orb.IsVisibleInTree() || orb.Texture?.ResourcePath!=texture || orb.GetNode<Label>("EnergyLabel").Text!=G.Call("fee_text",key).AsString())
                throw new Exception($"{key} expected energy icon {texture} with cost");
            if(star.IsVisibleInTree()!=(expected!="") || cost.IsVisibleInTree()!=(expected!=""))
                throw new Exception($"{key} expected star '{expected}'");
            if(expected=="")return;
            if(star.Texture==null || cost.Text!=expected || cost.Modulate.A<=0 || cost.SelfModulate.A<=0 ||
               cost.GetVisibleLineCount()<1 || !star.GetGlobalRect().HasPoint(cost.GetGlobalRect().GetCenter()))
                throw new Exception($"{key} expected visible star label '{expected}' over icon, got '{cost.Text}'");
        }
        Control Inspect(string zone,Godot.Collections.Array keys)
        {
            var scroll=book.GetNode<ScrollContainer>("Scroll_compare_"+zone);
            var rows=scroll.GetChild<Control>(0);
            var faces=rows.GetChildren().Select(c=>c.GetNodeOrNull<Control>("CardContainer")).OfType<Control>().ToArray();
            if(faces.Length!=keys.Count)throw new Exception($"camp {zone}: expected {keys.Count} cards, found {faces.Length}");
            for(int i=0;i<keys.Count;i++)Check(keys[i].AsString(),faces[i]);
            return rows;
        }
        void Save(string name)
        {
            using var shot=View.GetViewport().GetTexture().GetImage();
            var path="user://"+name+".png";
            if(shot.SavePng(path)!=Error.Ok)throw new Exception("cannot save "+path);
            GD.Print("SF_TEST screenshot "+ProjectSettings.GlobalizePath(path));
        }
        Inspect("deck",deck);
        var storage=Inspect("stash",stash);
        if(pools.Count!=deck.Count)throw new Exception("duplicate visual pools: "+string.Join(",",pools));
        Save("mentorframes");
        var previewKey=stash[0].AsString();
        storage.GetChildren().OfType<Button>().First(b=>b.Text==G.Call("cname",previewKey).AsString())
            .EmitSignal(Control.SignalName.MouseEntered);
        await Delay(.4);
        Check(previewKey,book.GetNode<Control>("Magnified/CardContainer"));
        Save("mentorframes-star");
        Data["crew"].AsGodotArray().Add("储君");
        Data["rep"].AsGodotDictionary()["储君"]=755;
        View.Set("resident","储君");
        View.Call("go","study");
        await Delay(.6);
        var lessons=View.Get("book").As<Control>().GetNode<ScrollContainer>("Scroll_study").GetChild<Control>(0);
        var faces=lessons.GetChildren().Select(node=>node.GetNodeOrNull<Control>("CardContainer")).OfType<Control>().ToArray();
        foreach(var key in new[]{"FallingStar:0","DefendRegent:0","AstralPulse:0","Stardust:0"})
            Check(key,faces.Single(f=>f.GetNode<Label>("TitleLabel").Text==G.Call("cname",key).AsString()));
        Save("mentorframes-study");
        GD.Print($"SF_TEST MENTORFRAMES PASS pools={pools.Count} cards={deck.Count+stash.Count} + preview + study={faces.Length}");
    }

    internal static async void Start(CanvasLayer view)
    {
        var arg = OS.GetCmdlineArgs().FirstOrDefault(s => s.StartsWith("--sf-check="));
        if (arg == null || !OS.GetUserDataDir().Contains("SpireFrontier-Engine-Smoke-030")) return;
        Tag = arg.Split('=')[1];
        View = view;
        try
        {
            view.Set("demo_test",true);
            await Delay(1.5);
            if (NModalContainer.Instance?.OpenModal != null) NModalContainer.Instance.Clear();
            G.Call("fresh",Tag.StartsWith("tide") && !Tag.Contains("replay"));
            if(Tag=="mentorframes")
            {
                await MentorFrames();
                view.GetTree().Quit();
                return;
            }
            if(Tag=="cardart")
            {
                CheckCardArt();
                view.GetTree().Quit();
                return;
            }
            if(Tag=="ember")
            {
                // Enter through the normal campaign, not the disposable selector.
                var story=Data["finale"].AsGodotDictionary();
                var regions=new Godot.Collections.Array();
                foreach(var map in FinalMaps)regions.Add(map);
                story["keys"]=regions;
                story["gates"]=regions.Duplicate();
                story["heard"]=true;
                view.Call("open_game");
                var f=view.Get("finale").AsGodotObject();
                f.Call("enter",8);
                if(f.Get("mode").AsString()!="climb")throw new Exception("missing summit approach");
                await Until(()=>f.Get("stage").AsGodotObject().Get("waiting").AsBool(),"summit interaction",200);
                await Delay(.25);
                var summit=f.Get("stage").AsGodotObject();
                if(summit.Get("speaker").AsString()!="建筑师" || !summit.Get("text").AsString().Contains("它们只是这座塔的八种材料"))throw new Exception("missing architect line");
                using(var img=View.GetViewport().GetTexture().GetImage())img.SavePng("user://summit-scene.png");
                f.Call("ignite");
                await Until(()=>Stage=="battle","summit start",180);
                return;
            }
            if(FinalTour)
            {
                if(GateProof)
                {
                    int gate=0;
                    if(Tag!="gateproof" && (!int.TryParse(Tag[9..],out gate) || gate is <0 or >7))
                        throw new Exception("expected gateproof or gateproof0..gateproof7");
                    Round=8+gate;
                }
                else if(Tag=="finalstactics")Round=16;
                else if(Tag=="finalsprepare")Round=3;
                else if(Tag is "finalsaim" or "finalsparts")Round=0;
                else if(Tag=="finalsburst")Round=16;
                else if(Tag!="finals" && (!int.TryParse(Tag[6..],out Round) || Round is <0 or >16))
                    throw new Exception("expected finals or finals0..finals16");
                view.Call("open_game");
                FinalSave=Json.Stringify(Data);
                await StartFinal();
                return;
            }
            if(Tag.StartsWith("lamp"))
            {
                var trial=view.Get("lantern").AsGodotObject();
                if(Tag.Contains("dev"))
                {
                    await Until(()=>trial.Get("mode").AsString()=="index","select");
                    await Capture("lampSelect");
                    trial.Call("segment",8.67);
                    await Delay(.55);
                    await Capture("lampLight");
                    trial.Call("pause_clip");
                    trial.Call("step",1.0);
                    trial.Call("rate");
                    trial.Call("mark");
                    await Delay(.55);
                    trial.Call("index");
                    trial.Call("encounter",4);
                    return;
                }
                trial.Call("begin");
                if(trial.Get("mode").AsString()!="intro") throw new Exception("cannot enter intro");
                if (Tag.Contains("movie"))
                {
                    await Until(()=>trial.Get("stage").AsGodotObject().Get("waiting").AsBool(),"climb",500);
                    await Capture("lampTop");
                    trial.Call("light");
                    await Until(()=>trial.Get("mode").AsString()=="duel","transition",600);
                }
                else trial.Call("fight");
                return;
            }
            view.Call("open_game");
            if(Tag.StartsWith("tide"))
            {
                if(Tag.Contains("replay"))
                {
                    Data["wins"]=4;
                    Data["lv"]=9;
                    Data["quest"]="done";
                    Data["crew"].AsGodotArray().Add("铁甲战士");
                    Data["deck"].AsGodotArray()[2]="PommelStrike:2+";
                    view.Call("go","help");
                    Key=Json.Stringify(Data);
                    view.Get("tide").AsGodotObject().Call("review");
                }
                return;
            }
            GD.Print($"SF_TEST {Tag} ready {view.Get("opened")} {view.Get("fatal")}");
            if(Tag=="inspect35img")
            {
                G.Call("fresh");Data["lv"]=42;
                Data["relics"]=new Godot.Collections.Array{"ink_lotus:1","anchor:0","gate_gauge:2","ink_lotus:3:2"};
                view.Call("go","relics");
                await Delay(.5);
                var ui=view.Get("gear_ui").AsGodotObject();
                var campSlot=View.Get("book").As<Control>().GetGlobalTransformWithCanvas()*new Vector2(200,292);
                view.GetViewport().PushInput(new InputEventMouseMotion{Position=campSlot,GlobalPosition=campSlot},true);
                await Delay(.3);
                foreach(var pressed in new[]{true,false})
                    view.GetViewport().PushInput(new InputEventMouseButton{Position=campSlot,GlobalPosition=campSlot,ButtonIndex=MouseButton.Right,Pressed=pressed},true);
                await Capture("inspect-camp");
                var gallery=View.GetNode<Control>("ExpeditionRelicInspection");
                if(!gallery.Visible || gallery.GetNode<Label>("%RelicName").Text!="夜墨莲盏")
                    throw new Exception("relic screen did not open");
                gallery.Call("SetRelic",1);
                await Capture("inspect-anchor");
                if(gallery.GetNode<TextureRect>("%RelicImage").Material!=null || gallery.GetNode<Label>("%RelicName").Text=="夜墨莲盏")
                    throw new Exception("native page not restored");
                ui.Call("dismiss");await Delay(.65);
                if(gallery.Visible)throw new Exception("relic screen still up");
                view.Call("go","");Act("launch");FixturePool("sylph_crown");
                await Delay(.4);
                var fieldPoint=View.Get("book").As<Control>().GetGlobalTransformWithCanvas()*new Vector2(40,89);
                view.GetViewport().PushInput(new InputEventMouseMotion{Position=fieldPoint,GlobalPosition=fieldPoint},true);
                await Capture("inspect-field");
                Act("move",1);
                return;
            }
            if(Tag.StartsWith("ally352"))
            {
                Engine.TimeScale=4;
                G.Call("fresh");
                Data["map"]=AllyFixture.Map;
                Data["armor"]=24; // The human passes every turn, even against late bosses.
                Act("launch");
                FixturePool(AllyFixture.Encounter);
                Data["relics"]=new Godot.Collections.Array();
                Act("move",1);
                return;
            }
            if(Tag=="vakuu363")
            {
                Engine.TimeScale=3;
                view.Set("launch_engine",Callable.From<string>(input=>{
                    var request=JsonNode.Parse(input)!.AsObject();
                    request["relics"]=new JsonArray(
                        new JsonObject {["id"]="pael_gore",["amount"]=4,["tier"]=0},
                        new JsonObject {["id"]="pael_heart",["amount"]=2,["tier"]=1},
                        new JsonObject {["id"]="pael_hide",["amount"]=9,["tier"]=1},
                        new JsonObject {["id"]="pael_gore",["amount"]=6,["tier"]=1});
                    request["bonds"]=new JsonArray(
                        new JsonObject {["id"]="TanxVigor",["n"]=8},
                        new JsonObject {["id"]="TanxStretch",["n"]=8},
                        new JsonObject {["id"]="TanxStrength",["n"]=1},
                        new JsonObject {["id"]="TanxDexterity",["n"]=1});
                    request["retained"]=new JsonArray("SfReflux","SfLastingReflux");
                    _vakuuSeat=request.ToJsonString();
                    request["retained"]=new JsonArray("Dazed","Dazed","SfLostTrail");
                    EngineSession.Start(view,request.ToJsonString());
                }));
                Act("launch");
                FixturePool("nibbit");
                Data["relics"]=new Godot.Collections.Array();
                Act("move",1);
                return;
            }
            if(Tag.StartsWith("charm351"))
            {
                Engine.TimeScale=3;
                G.Call("fresh");Data["lv"]=8;
                var crew=Data["crew"].AsGodotArray();
                crew.Add("铁甲战士");
                bool full=Tag.Contains("max");
                Data["rep"].AsGodotDictionary()["铁甲战士"]=full?755:26;
                if(!Tag.Contains("off"))Act("charm");
                if(full)
                {
                    foreach(var name in new[]{"愚者","观者","静默猎手","故障机器人","铁匠·烬锤","坦克斯"})crew.Add(name);
                    foreach(var name in new[]{"铁匠·烬锤","坦克斯"})Data["rep"].AsGodotDictionary()[name]=755;
                }
                Act("launch");
                FixturePool("nibbit");
                var deck=Data["deck"].AsGodotArray();
                for(int i=0;i<deck.Count;i++)deck[i]="WanderStrike:0";
                Data["relics"]=new Godot.Collections.Array();
                Act("move",1);
                return;
            }
            if(Tag=="glass35")
            {
                Engine.TimeScale=4;
                G.Call("fresh");Data["map"]="dune";Act("launch");FixturePool("hourglass");
                Data["relics"]=new Godot.Collections.Array();Act("move",1);return;
            }
            if(Tag.StartsWith("crew31") || Tag=="plays31" || Tag.StartsWith("storm31"))
            {
                Engine.TimeScale=4;
                G.Call("fresh");Act("launch");
                FixturePool("sylph_crown");
                if(Tag=="crew31bar")
                {
                    var bag=Data["bag"].AsGodotArray();
                    bag.Clear();
                    for(int i=0;i<32;i++)bag.Add(i==31?"block_potion:3":"energy_potion");
                }
                if(Tag=="plays31" || Tag.StartsWith("storm31"))
                {
                    var deck=Data["deck"].AsGodotArray();
                    for(int i=0;i<deck.Count;i++)deck[i]=Tag.StartsWith("storm31")?"Tempest:"+Tag[^1]+"+":"Zap:3+";
                }
                Act("move",1);
                return;
            }
            if(Tag=="ascent33")
            {
                var models=Loadout.Models();
                int checkedFaces=0;
                foreach(var row in G.Get("cards").AsGodotDictionary().Values)
                {
                    var record=row.AsGodotDictionary();
                    if(!record.ContainsKey("frame") || record["frame"].AsString()!="游荡者")continue;
                    var id=record["id"].AsString();
                    var rows=record["v"].AsGodotArray();
                    var spec=new CardSpec(id,record["tier"].AsInt32(),rows[0].AsInt32Array(),rows[1].AsInt32Array());
                    foreach(bool plus in new[]{false,true})
                    {
                        var c=(ElementCard)models[id].ToMutable();
                        Loadout.Configure(c,spec,plus,false,false);
                        var values=plus?spec.Up:spec.Base;
                        if(c.Pool is not WandererPool || ResourceLoader.Load<Texture2D>(c.PortraitPath)==null ||
                            (c.Type==CardType.Attack && c.Element==ForestElement.Physical) ||
                            (values[1]>0 && c.DynamicVars.Damage.IntValue!=values[1]) ||
                            (values[3]>0 && c.DynamicVars.Block.IntValue!=values[3]) ||
                            (values[14]>0 && c.DynamicVars["Essence"].IntValue!=values[14]))
                            throw new Exception("card face "+id);
                        _=c.GetDescriptionForPile(PileType.Deck);
                        checkedFaces++;
                    }
                }
                if(checkedFaces!=448)throw new Exception($"checked {checkedFaces}");
                var extras=G.Get("world").AsGodotDictionary()["journey"].AsGodotDictionary();
                foreach(var entry in extras)
                {
                    var row=entry.Value.AsGodotDictionary();
                    var model=ModelDb.AllRelics.First(r=>r.Id.Entry.ToLowerInvariant()==entry.Key.AsString());
                    if(!ResourceLoader.Exists(model.IconPath) || model.Rarity.ToString()=="Ancient")throw new Exception(model.Id.Entry);
                    if(row.TryGetValue("scale",out var fields))
                        foreach(var k in fields.AsGodotArray())_=model.DynamicVars[k.AsString()];
                }
                GD.Print($"SF_TEST ASCENT faces={checkedFaces} relics={extras.Count}");
                Data["lv"]=10;
                Data["relics"]=new Godot.Collections.Array {"mango:0","divine_right:0","cracked_core:0","burning_blood:0","ring_of_the_snake:0"};
                Act("launch");
                FixturePool("grove_warden");
                Data["deck"]=new Godot.Collections.Array {"SfRipcurrent:0","SfEelSnare:0","SfBeaconVolley:0+","SfFrostCircuit:1+","SfPinprick:0","SfRedline:0","SfGateFang:0"};
                Act("move",1);
                return;
            }
            if(Tag=="mentor31")
            {
                var models=Loadout.Models();
                int n=0,checkedBase=0;
                foreach(var t in new[]{1,2,3})
                foreach(var energy in new[]{0,1,2,4})
                foreach(bool upgraded in new[]{false,true})
                {
                    int count=energy+(upgraded?1:0);
                    if(LessonActions.Channels(true,t,energy,upgraded)!=count*t ||
                       LessonActions.Channels(false,t,energy,upgraded)!=count*(t==3?2:1))throw new Exception("X scaling");
                }
                foreach(var row in G.Get("cards").AsGodotDictionary().Values)
                {
                    var record=row.AsGodotDictionary();
                    var id=record["id"].AsString();
                    if(!MentorStats.Known(id) || record["inactive"].AsBool())continue;
                    var vars=record["v"].AsGodotArray();
                    var spec=new CardSpec(id,record["tier"].AsInt32(),vars[0].AsInt32Array(),vars[1].AsInt32Array());
                    var source=models[id];
                    if(NativeGrade(source)==spec.Tier && !ResourceLoader.Exists(source.PortraitPath))GD.Print("SF_TEST ART "+id);
                    foreach(bool plus in new[]{false,true})
                    {
                        var c=source.ToMutable();
                        try{
                            Loadout.Configure(c,spec,plus,false,false);
                            _=c.GetDescriptionForPile(PileType.Deck);
                            if(NativeGrade(source)==spec.Tier)
                            {
                                var native=source.ToMutable();
                                if(plus){native.UpgradeInternal(true);native.FinalizeUpgradeInternal();}
                                if(c.BaseStarCost!=native.BaseStarCost || c.EnergyCost.GetWithModifiers(CostModifiers.All)!=native.EnergyCost.GetWithModifiers(CostModifiers.All) ||
                                    native.DynamicVars.Any(k=>c.DynamicVars[k.Key].BaseValue!=k.Value.BaseValue))
                                    throw new Exception("baseline changed");
                                checkedBase++;
                            }
                            n++;
                        }catch(Exception e){GD.Print("SF_TEST BAD "+id+" "+spec.Tier+" "+plus+" "+e.Message);}
                    }
                }
                GD.Print("SF_TEST MENTORS "+n+" baseline "+checkedBase);
                static int NativeGrade(CardModel c)=>c.Rarity switch {CardRarity.Ancient=>3,CardRarity.Rare=>2,CardRarity.Uncommon=>1,_=>0};
                View.GetTree().Quit();return;
            }
            if(Tag.StartsWith("layout"))
            {
                Engine.TimeScale=3;
                Round=int.Parse(new string(Tag.Where(char.IsDigit).DefaultIfEmpty('0').ToArray()));
                StartGallery();
                return;
            }
            if(Tag.StartsWith("menurace")){Engine.TimeScale=2;ExerciseResume();return;}
            if(Tag=="imbue372"){Engine.TimeScale=3;StartImbues();return;}
            if(Tag.StartsWith("seals")){Engine.TimeScale=3;StartSeals();return;}
            if(Tag.StartsWith("tactic"))
            {
                Engine.TimeScale=4;
                Round=int.Parse(new string(Tag.Where(char.IsDigit).DefaultIfEmpty('0').ToArray()));
                CheckCardArt();
                StartTactic();
                return;
            }
            if(Tag.StartsWith("foundry"))
            {
                Round=int.Parse(new string(Tag.Where(char.IsDigit).DefaultIfEmpty('0').ToArray()));
                Engine.TimeScale=4;
                StartIndustry();
                return;
            }
            if(Tag.StartsWith("burrow"))
            {
                Round=int.Parse(new string(Tag.Where(char.IsDigit).DefaultIfEmpty('0').ToArray()));
                Engine.TimeScale=4;
                StartBurrow();
                return;
            }
            if(Tag.StartsWith("astral"))
            {
                Round=int.Parse(new string(Tag.Where(char.IsDigit).DefaultIfEmpty('0').ToArray()));
                Engine.TimeScale=4;
                StartAstral();
                return;
            }
            if(Tag.StartsWith("waste"))
            {
                Round=int.Parse(new string(Tag.Where(char.IsDigit).DefaultIfEmpty('0').ToArray()));
                Engine.TimeScale=4.0;
                StartWaste();
                return;
            }
            if(Tag.StartsWith("harbor"))
            {
                Round=int.Parse(new string(Tag.Where(char.IsDigit).DefaultIfEmpty('0').ToArray()));
                StartHarbor();
                return;
            }
            if(Tag.StartsWith("rank"))
            {
                Data["nibbit_tooth"]=1;
                view.Call("go","imprint");
                await Delay(.8);
                for(int i=1;i<4;i++)
                {
                    await Click(720+.86f*(528+i*99-720),242);
                    await Until(()=>view.Get("tier").AsInt32()==i,"bite tier "+i);
                    await Delay(.45);
                }
                await Capture("mythicBite19");
                GD.Print("SF_TEST BITE TIER PASS");
                view.GetTree().Quit();
                return;
            }
            if(Tag.StartsWith("steamoffline"))
            {
                var expected=new Steamworks.CSteamID(76561198000000001UL);
                var token="--sf-join="+expected.m_SteamID+"-"+new string('B',32)+"-3";
                if(SteamExpedition.ParseInvite(token,expected) is not {Seat:3} ||
                    SteamExpedition.ParseInvite(token,default) is null ||
                    SteamExpedition.ParseInvite(token,new Steamworks.CSteamID(76561198000000002UL))!=null ||
                    SteamExpedition.ParseInvite(token+"0",default)!=null ||
                    SteamExpedition.ParseInvite(token.Replace("-3","-4"),default)!=null ||
                    SteamExpedition.ParseInvite("junk"+token,default)!=null)
                    throw new Exception("invite parsing");
                var status=Net.Call("steam","friends").AsGodotDictionary();
                if(!status.ContainsKey("error"))throw new Exception("expected offline");
                view.Call("go","net");
                await Capture("steam19offline");
                GD.Print("SF_TEST STEAM OFFLINE PASS");
                view.GetTree().Quit();
                return;
            }
            if(Tag.StartsWith("essence"))
            {
                Round=int.Parse(new string(Tag.Where(char.IsDigit).ToArray()));
                if (Tag.Contains("img") && Round==0)
                {
                    var defs=G.Get("world").AsGodotDictionary();
                    foreach(var mat in defs["materials"].AsGodotDictionary().Values)
                        Data[mat.AsGodotDictionary()["stock"].AsString()]=20;
                    Data["bench"]=new Godot.Collections.Array {4,4,4,4,4,4,4};
                    Data["plans"]=new Godot.Collections.Array {"plan/potion/blood_potion","plan/relic/anchor"};
                    foreach(var key in defs["monster_cards"].AsGodotDictionary().Keys)
                        for(int tier=0;tier<4;tier++)
                        {
                            var tag=key.AsString()+":"+tier;
                            var text=G.Call("describe",tag).AsString();
                            if(text.Length<3 || text.Contains('{') || !ResourceLoader.Exists(G.Call("card_art",tag).AsString()))
                                throw new Exception("native preview "+tag+" "+text);
                            if (tier==3) GD.Print($"SF_TEST DESC {tag} {text.Replace("\n"," ")}");
                        }
                    view.Call("go","imprint");
                    view.Call("inspect_power",1,3);
                    await Capture("essence18book");
                    await Click(1130,596);
                    await Delay(.5);
                    if (!Data["stash"].AsGodotArray().Any(k=>k.AsString()=="SfGust:0")) throw new Exception("learn click");
                    view.Call("open_work",2);
                    await Capture("essence18forge");
                    view.Call("open_work",3);
                    await Capture("essence18brew");
                    await Click(1157,370);
                    await Delay(.4);
                    if(Data["recipes"].AsGodotArray().Count!=1 || Data["potions"].AsGodotArray().Count!=2)
                        throw new Exception("manual recipe");
                    await Click(1157,398);
                    await Delay(.4);
                    if(Data["potions"].AsGodotArray().Count!=3)throw new Exception("brew click");
                    view.Call("go","stores");
                    await Capture("essence18stores");
                    view.Call("go","");
                }
                StartEssences();
                return;
            }
            if(Tag.StartsWith("inventory"))
            {
                var crew=Data["crew"].AsGodotArray();
                Data["quest"]="done";
                crew.Add("铁甲战士");
                crew.Add("铁匠·烬锤");
                foreach(var who in new[]{"捏奥","铁甲战士","铁匠·烬锤"})
                {
                    view.Call("visit",who);
                    await Capture("inv"+who);
                    view.Call("go","");
                }
                view.Call("go","journal");
                await Capture("invJournal");
                Data["stash"]=new Godot.Collections.Array {"CrushingSweep:2", "CrushingSweep:2~2+","Whirlwind:3","Backflip:3","DemonForm:3"};
                view.Call("go","deck");
                await Capture("invDeck");
                view.Call("begin_fusion","deck/20");
                await Delay(.4);
                await Click(961,439);
                await Delay(.5);
                await Click(961,361);
                await Capture("invFusion");
                await Click(1135,679);
                await Delay(.6);
                if(Data["deck"].AsGodotArray()[20].AsString()!="CrushingSweep:3~i" || Data["stash"].AsGodotArray().Count!=3) throw new Exception($"fusion {Data["deck"]} stash={Data["stash"]} note={Net.Get("note")}");
                view.Call("go","stash");
                await Capture("invMythic");
                view.Call("visit","铁甲战士");
                view.Call("go","study");
                await Capture("invStudy");
                Data["rep"].AsGodotDictionary()["铁甲战士"]=230;
                view.Call("choose_tier",3);
                await Capture("invMythwall");
                Data["relics"]=new Godot.Collections.Array {"anchor:0","vajra:1","lantern:0"};
                Data["vault"]=new Godot.Collections.Array {"oddly_smooth_stone:1","bag_of_marbles:2","blood_vial:3","strawberry:0"};
                Data["bottles"]=new Godot.Collections.Array {"poison_potion","strength_potion"};
                view.Call("go","relics");
                await Capture("invRelics");
                view.Call("go","bag");
                await Capture("invPack");
                view.Call("go","stores");
                await Capture("invStock");
                view.Call("go","");
                Act("launch");
                var bag=Data["bag"].AsGodotArray();
                foreach(var k in new[]{"mat/herb/5","mat/stone/4","mat/ore/3","mat/energy/2","mat/wind/1","mat/nibbit_tooth/1","mat/essence/5","mat/mawler_tooth/1","PommelStrike:2","strawberry:0"})bag.Add(k);
                view.Call("go","bag");
                await Capture("invField");
                GD.Print("SF_TEST INVENTORY PASS");
                view.GetTree().Quit();
                return;
            }
            if(Tag=="gifts334")
            {
                var gifts = G.Get("world").AsGodotDictionary()["relics"].AsGodotDictionary();
                int models = 0;
                foreach(var entry in gifts)
                {
                    if(entry.Value.AsGodotArray()[1].AsString()!="先古")continue;
                    var resourceId=G.Call("relic_model",entry.Key).AsString();
                    var model=ModelDb.AllRelics.FirstOrDefault(r=>r.Id.Entry.ToLowerInvariant()==resourceId);
                    if(model==null || !ResourceLoader.Exists(model.IconPath))throw new Exception("Ancient icon "+entry.Key.AsString());
                    models++;
                }
                if(models!=95)throw new Exception("Ancient models "+models);
                Data["lv"]=54;
                Data["relics"]=new Godot.Collections.Array{"paels_legion:3","iron_club:3","pumpkin_candle:3","paels_claw:3",
                    "nutritious_soup:3","tanxs_whistle:3","beautiful_bracelet:3","paels_growth:3","philosophers_stone:3"};
                Act("launch");
                FixturePool("shrinker_beetle");
                Act("move",1);
                return;
            }
            if(Tag.StartsWith("ancient"))
            {
                for(int i=0;i<22;i++)Data["deck"].AsGodotArray()[i]="CrushingSweep:3~i";
                Act("launch");
                FixturePool("shrinker_beetle");
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("quest"))
            {
                G.Get("rng").AsGodotObject().Set("seed",307);
                Act("launch");
                var target = G.Call("objective").AsInt32();
                if (target<0) throw new Exception("no raiders");
                var atlas=view.Get("book").As<Node>().GetChildren().First(n=>n.HasMethod("locate"));
                if (atlas.Get("known").AsGodotDictionary().ContainsKey(target))throw new Exception("leaked fog");
                await Capture("qmap");
                var edges=Data["layout"].AsGodotDictionary()["edges"].AsGodotArray();
                var edge=edges.Select(x=>x.AsGodotArray()).First(x=>x.Contains(target));
                Data["pos"]=edge[0].AsInt32()+edge[1].AsInt32()-target;
                Act("move",target);
                return;
            }
            if (Tag.StartsWith("cartography"))
            {
                G.Get("rng").AsGodotObject().Set("seed",307);
                Act("launch");
                Act("move",2);
                Act("search_cache");
                Act("pass");
                var atlas=view.Get("book").As<Node>().GetChildren().First(n=>n.HasMethod("locate"));
                var known=atlas.Get("known").AsGodotDictionary();
                var lit=atlas.Get("lit").AsGodotDictionary();
                var previous=known.Keys.First(k=>!lit.ContainsKey(k));
                if (known.Count<=lit.Count || lit.Count!=19)throw new Exception("fog coverage");
                view.Set("zoom",.72f);
                atlas.Call("select",previous);
                await Delay(.94);
                GD.Print($"SF_TEST map {view.GetViewport().GetTexture().GetImage().SavePng("user://memory14.png")}");
                GD.Print($"SF_TEST CARTOGRAPHY PASS known={known.Count} live={lit.Count}");
                view.GetTree().Quit();
                return;
            }
            if (Tag.StartsWith("text"))
            {
                var table=G.Get("cards").AsGodotDictionary();
                var samples=new[]{"PommelStrike:1","PommelStrike:3+","Pillage:0","Aggression:0+","Backflip:0",
                    "BladeDance:0","WayfarerElixir:1~i","WanderStrike:1~i+","CrushingSweep:2~i","FeralBite:0"};
                int verified=0,missing=0;
                foreach(var key in table.Keys)
                {
                    foreach (var suffix in new[]{"","+"})
                    {
                        var name=key.AsString()+suffix;
                        var result=G.Call("native_text",name).AsGodotDictionary();
                        if (!result.ContainsKey("rich") || string.IsNullOrWhiteSpace(result["plain"].AsString())
                            || result["plain"].AsString().Contains("res://") || result["plain"].AsString().Contains("{"))
                        {
                            GD.Print($"SF_TEST MISSING TEXT {name}");
                            missing++;
                        }
                        verified++;
                    }
                }
                GD.Print($"SF_TEST descriptions={verified} missing={missing}");
                foreach (var k in samples)
                    GD.Print($"SF_TEXT {k} "+G.Call("describe",k).AsString().Replace("\n"," "));
                if (Tag.Contains("img"))
                {
                    var deck=Data["deck"].AsGodotArray();
                    view.Call("go","deck");
                    view.Call("turn_page",1);
                    await Delay(.94);
                    GD.Print($"SF_TEST starter {view.GetViewport().GetTexture().GetImage().SavePng("user://starter14.png")}");
                    deck.Clear();
                    foreach (var k in samples) deck.Add(k);
                    for (var j=0;j<8;j++) deck.Add(j<5?"WanderStrike:1~i":"WanderDefend:1~i");
                    Data["lv"]=3;
                    view.Call("go","deck");
                    await Delay(.24);
                    view.GetViewport().PushInput(new InputEventMouseMotion {Position=new Vector2(30,60),GlobalPosition=new Vector2(30,60)},true);
                    await Delay(.24);
                    GD.Print($"SF_TEST samples {view.GetViewport().GetTexture().GetImage().SavePng("user://texts14.png")}");
                }
                if (missing!=0 || verified!=1482)throw new Exception("descriptions");
                // Load an edited in-memory CSV to check the cache, formatting and upgrades.
                var lines=view.Get("sheet").AsString().Split('\n');
                int index=Array.FindIndex(lines,l=>l.StartsWith("PommelStrike,") && l.Split(',')[5]=="稀有");
                var cols=lines[index].Split(',');
                cols[8]="37"; cols[11]="4"; cols[23]="41"; cols[26]="6";
                lines[index]=string.Join(',',cols);
                if (G.Call("setup",string.Join('\n',lines)).AsString()!="")throw new Exception("custom CSV");
                var normal=G.Call("describe","PommelStrike:1").AsString();
                var upgraded=G.Call("describe","PommelStrike:1+").AsString();
                if (!normal.Contains("37") || !normal.Contains("4") || !upgraded.Contains("41") || !upgraded.Contains("6"))
                    throw new Exception($"custom descriptions {normal} / {upgraded}");
                GD.Print("SF_TEST EDITED CSV PASS");
                GD.Print("SF_TEST TEXT PASS");
                view.GetTree().Quit();
                return;
            }
            if (Tag.StartsWith("hearth"))
            {
                var inventory=Data["deck"].AsGodotArray();
                inventory.Add("WanderDefend:0");
                inventory.Add("FeralBite:0~2");
                if (!G.Call("grant_keyword","deck",19,"归火").AsBool()) throw new Exception("grant");
                if (Tag.Contains("img"))
                {
                    view.Call("go","deck");
                    view.Call("turn_page",1);
                    await Delay(.94);
                    GD.Print($"SF_TEST hearth deck {view.GetViewport().GetTexture().GetImage().SavePng("user://hearth-deck.png")}");
                    view.Call("go","");
                }
                Act("launch");
                FixturePool("mawler");
                var bag=Data["bag"].AsGodotArray();
                bag.Add("Backflip:0");
                bag.Add("Backflip:0+");
                if (!G.Call("grant_keyword","bag",3,"归火").AsBool()) throw new Exception("field grant");
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("wander"))
            {
                if (Data["deck"].AsGodotArray().Count!=22 || Data["stash"].AsGodotArray().Count!=12)
                    throw new Exception("starter");
                if (Tag.Contains("img"))
                {
                    var comparison=Data["deck"].AsGodotArray();
                    comparison.Add("FeralBite:0");
                    comparison.Add("PommelStrike:0");
                    view.Call("go","deck");
                    view.Call("turn_page",1);
                    await Delay(.9);
                    GD.Print($"SF_TEST deck art {view.GetViewport().GetTexture().GetImage().SavePng("user://origins.png")}");
                    comparison.RemoveAt(19);
                    comparison.RemoveAt(18);
                    view.Call("go","");
                }
                Act("launch");
                FixturePool("mawler");
                if (Tag.Contains("img"))
                {
                    // Force a comparison hand only in the screenshot fixture.
                    var deck=Data["deck"].AsGodotArray();
                    deck.Clear();
                    foreach (var k in new[]{"WanderStrike:1~i","WanderDefend:1~i","WayfarerElixir:1~i","CrushingSweep:2~i","FeralBite:0"})
                        deck.Add(k);
                }
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("tooth"))
            {
                Act("launch");
                if(Tag.Contains("img")) await Capture("travel19");
                FixturePool("nibbit");
                Act("move",1);
                return;
            }
            if(Tag.StartsWith("story"))
            {
                Act("launch");
                var nodes=Data["layout"].AsGodotDictionary()["nodes"].AsGodotArray();
                var stories=Enumerable.Range(0,nodes.Count).Where(i=>nodes[i].AsGodotArray()[3].AsString()=="event").ToArray();
                void EnterStory(int index,int story)
                {
                    Data["pos"]=index;
                    Data["pos"]=G.Call("neighbors").AsGodotArray()[0];
                    Act("move",index);
                    if(Stage!="event")throw new Exception("story entrance");
                    Data["event_id"]=story;
                    view.Call("render");
                }
                Button Option(int index)=>View.Get("book").As<Control>().FindChild($"EventChoice{index}",true,false) as Button
                    ?? throw new Exception("missing choice");
                async Task SelectStory(int index)
                {
                    // Wait for the same layout pass even if screenshots are disabled.
                    await Delay(.42);
                    var b=Option(index);
                    var center=View.Get("book").As<Control>().GetGlobalTransformWithCanvas().AffineInverse()*
                        (b.GetGlobalTransformWithCanvas()*(b.Size/2));
                    await Click(center.X,center.Y);
                    await Delay(.43);
                }
                var hero=G.Call("my").AsGodotDictionary();
                hero["hp"]=4;
                EnterStory(stories[0],1);
                await Capture("story17-stone");
                if(!Option(0).Disabled||Option(1).Disabled)throw new Exception("hp requirement");
                await SelectStory(0);
                if(Stage!="event"||hero["hp"].AsInt32()!=4)throw new Exception("disabled event");
                hero["hp"]=52;
                Data["event_id"]=2;
                view.Call("render");
                if(Option(1).Disabled||Option(0).Disabled||Data.ContainsKey("steps"))throw new Exception("bridge event");
                Data["event_id"]=0;
                view.Call("render");
                await Delay(.6);
                await Click(1265,25);
                await Delay(.55);
                if(view.Get("tab").AsString()!="route")throw new Exception("event map");
                await Click(1300,765);
                await Delay(.5);
                if(view.Get("tab").AsString()!=""||Stage!="event"||Data["event_id"].AsInt32()!=0)throw new Exception("resume event");
                await Capture("story17-spring");
                await SelectStory(1);
                if(Stage!="loot"||Data["floor"].AsGodotArray()[0].AsString()!="mat/herb/9")throw new Exception("story material");
                Act("pass");
                EnterStory(stories[1],3);
                view.Call("go","pause");
                await Delay(.46);
                await Click(722,599);
                await Delay(.45);
                if(Stage!="map"||Data.ContainsKey("event_id"))throw new Exception("skip event");
                var echo=Enumerable.Range(0,nodes.Count).First(i=>nodes[i].AsGodotArray()[3].AsString()=="echo"&&nodes[i].AsGodotArray()[4].AsInt32()==4);
                EnterStory(echo,4);
                await Capture("story17-echo");
                await SelectStory(0);
                if(Stage!="loot"||Data["offers"].AsGodotArray()[0].AsGodotArray().Count!=3)throw new Exception("mentor reward");
                Act("reward",3);
                Act("pass");
                var events=G.Call("region").AsGodotDictionary()["events"].AsGodotArray();
                var nextStory=2;
                for(int i=0;i<events.Count;i++)
                {
                    var entry=events[i].AsGodotDictionary();
                    if(!entry.ContainsKey("biome"))continue;
                    var choice=entry["choices"].AsGodotArray()[0].AsGodotDictionary();
                    var payment=choice.TryGetValue("pay",out var cost)?cost.AsGodotDictionary():new Dict();
                    hero["hp"]=52;
                    var expectedHp=52+(choice.TryGetValue("hp",out var delta)?delta.AsInt32():0);
                    EnterStory(stories[nextStory++],i);
                    if(payment.Count>0)
                    {
                        if(!Option(0).Disabled)throw new Exception("missing materials allowed");
                        foreach(var mat in payment.Keys)
                            Data["bag"].AsGodotArray().Add($"mat/{mat.AsString()}/{payment[mat].AsInt32()}");
                        view.Call("render");
                    }
                    if(Option(0).Disabled)throw new Exception("funded biome choice blocked");
                    if(entry["biome"].AsString()=="风元素圣所")await Capture("storm26");
                    await SelectStory(0);
                    var key=Data["floor"].AsGodotArray()[0].AsString();
                    foreach(var mat in payment.Keys)
                        if(G.Call("carried",mat).AsInt32()!=0)throw new Exception("unpaid biome choice");
                    var eligible=G.Call("local_relic_pool",entry["biome"]).AsGodotArray();
                    if(Stage!="loot" || !eligible.Contains(key.Split(':')[0]) || hero["hp"].AsInt32()!=expectedHp)
                        throw new Exception("biome choice "+key);
                    Act("take");
                    Act("pass");
                }
                if(nextStory!=8)throw new Exception("all six events");
                GD.Print("SF_TEST STORY PASS");
                view.GetTree().Quit();
                return;
            }
            if(Tag.StartsWith("vantom"))
            {
                Act("launch");
                var map=Data["layout"].AsGodotDictionary();
                var nodes=map["nodes"].AsGodotArray();
                var target=Enumerable.Range(0,nodes.Count).Single(i=>map["biomes"].AsGodotArray()[i].AsInt32()==0 &&
                    nodes[i].AsGodotArray()[3].AsString()=="boss");
                Data["pos"]=target;
                Data["pos"]=G.Call("neighbors").AsGodotArray()[0];
                Act("move",target);
                return;
            }
            if(Tag.StartsWith("tierplay"))
            {
                G.Call("fresh");
                Act("launch");
                FixturePool("sylph_crown");
                var sample=Data["deck"].AsGodotArray();
                sample.Clear();
                string[] ids=Tag.Contains("top") ?
                    ["Havoc:3","Cascade:2","Malaise:2","DefendSilent:3","DeadlyPoison:3"] :
                    ["Anger:3","BodySlam:3","Aggression:3","CrimsonMantle:0","Colossus:3"];
                foreach(var id in ids)sample.Add(id);
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("audit"))
            {
                Audit();
                view.GetTree().Quit();
                return;
            }
            if (Tag.StartsWith("wild"))
            {
                Round=int.Parse(new string(Tag.Where(char.IsDigit).ToArray()));
                BeginWild();
                return;
            }
            if(Tag.Contains("quad")){await QuadStart();return;}
            if (Host || Guest) { await PairedStart(); return; }
            if (Tag.StartsWith("oath"))
            {
                Data["crew"].AsGodotArray().Add("铁甲战士");
                Data["quest"]="done";
                Data["rep"].AsGodotDictionary()["铁甲战士"]=230;
                Data["rep"].AsGodotDictionary()["捏奥"]=230;
                Data["charm"]=true;
                Data["bless"]="booming_conch";
                Data["relics"]=new Godot.Collections.Array{"neows_talisman:3","anchor:0","stone_humidifier:3",
                    "ink_lotus:0","ink_mask:0","ink_shell:0","seed_heart:0","thorn_coil:0","bark_gate:0","bone_fang:0"};
                Data["runes"]=new Godot.Collections.Array{"anchor"};
                Act("launch");
                if(Tag.Contains("wide"))
                {
                    var gear=Data["relics"].AsGodotArray();
                    while(gear.Count<34)gear.Add("ink_mask:0");
                    gear.Add("bone_drum:0");
                }
                var layout=Data["layout"].AsGodotDictionary();
                layout["nodes"].AsGodotArray()[1].AsGodotArray()[3]="elite";
                layout["biomes"].AsGodotArray()[1]=0;
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("relicscan") || Tag=="wingcheck")
            {
                Engine.TimeScale=5;
                Act("launch");
                FixturePool("sylph_crown");
                Data["relics"]=Tag=="wingcheck" ? new Godot.Collections.Array{"wing_censer:1"} : new Godot.Collections.Array();
                Act("move",1);
                return;
            }
            if (Tag=="bowcheck")
            {
                Act("launch");
                FixturePool("sylph_crown");
                Data["relics"]=new Godot.Collections.Array{"grove_bow:1","vajra:2","bog_sting:1","grove_bow:1"};
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("gear"))
            {
                Data["crew"].AsGodotArray().Add("铁甲战士");
                foreach(var key in G.Call("stock_keys").AsGodotArray()) Data[key]=100;
                view.Call("change_zone",2);
                view.Get("camp_ui").AsGodotObject().Call("select","铁甲战士");
                view.Call("go","study");
                await Delay(.55);
                await Click(121,259);
                await Delay(.41);
                if (Data["stash"].AsGodotArray().Count!=13 || view.Get("field").As<Node>().GetNodeOrNull("StorageCard0")==null)
                    throw new Exception("lesson flight");
                GD.Print("SF_TEST native trail "+(view.Get("field").As<Node>().GetNodeOrNull("StorageTrail")!=null));
                if(Tag.Contains("img"))View.GetViewport().GetTexture().GetImage().SavePng("user://learn26.png");
                await Delay(1.35);
                view.Call("go","");
                Act("launch");
                FixturePool("sylph_crown");
                Data["layout"].AsGodotDictionary()["rings"].AsGodotArray()[1]=11;
                Data["party"].AsGodotArray()[0].AsGodotDictionary()["hp"]=35;
                Data["relics"]=Tag.Contains("wind") ?
                    new Godot.Collections.Array{"grove_lamp:0","grove_crown:0","grove_bow:0","gale_rotor:1","gale_conch:0","gale_boot:0","bog_sting:0","bog_cap:0","bog_spider:0","gale_rotor:0"} :
                    new Godot.Collections.Array{"ink_lotus:0","ink_mask:0","ink_shell:0","seed_heart:0","thorn_coil:0","bark_gate:0","bone_fang:0","bone_drum:0:6","bone_horn:0","anchor:0"};
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("way"))
            {
                Data["relics"]=new Godot.Collections.Array{"anchor:0","anchor:1"};
                Act("launch");
                FixturePool("inklet");
                Data["layout"].AsGodotDictionary()["rings"].AsGodotArray()[1]=11;
                Data["party"].AsGodotArray()[0].AsGodotDictionary()["hp"]=42;
                var cards=Data["deck"].AsGodotArray();
                cards.Clear();
                foreach(var k in new[]{"CrushingSweep:3+","WayfarerElixir:3+","WanderDefend:0~0","CrushingSweep:0","WanderDefend:1~i"})cards.Add(k);
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("field"))
            {
                if (Tag.Contains("watch"))
                {
                    var pack=OS.GetEnvironment("SF_TEST_WATCHER_PCK");
                    if (string.IsNullOrEmpty(pack) || !ProjectSettings.LoadResourcePack(pack,false))
                        throw new Exception("Optional camp pack unavailable");
                }
                foreach (var zone in new[]{4,0,1,2,3})
                {
                    view.Call("change_zone",zone);
                    await Delay(1.0);
                    if (zone==2)
                    {
                        bool optional=View.Get("camp_ui").AsGodotObject().Get("watcher_native").AsBool();
                        GD.Print($"SF_TEST watcher scene {optional}");
                        if(optional!=Tag.Contains("watch"))throw new Exception("camp dependency");
                    }
                    GD.Print($"SF_TEST zone {zone} {View.GetViewport().GetTexture().GetImage().SavePng($"user://camp{zone}.png")}");
                    view.Call("toggle_marks");
                    await Delay(.35);
                    GD.Print($"SF_TEST labels {zone} {View.GetViewport().GetTexture().GetImage().SavePng($"user://marked{zone}.png")}");
                    view.Call("toggle_marks");
                }
                view.Call("toggle_marks");
                await Delay(.4);
                GD.Print($"SF_TEST names {View.GetViewport().GetTexture().GetImage().SavePng("user://named.png")}");
                view.Call("toggle_marks");
                var ancients=new[]{"捏奥","达弗","诺奴佩普","欧洛巴斯","佩尔","坦克斯","特兹卡塔拉","瓦库"};
                if(View.Get("camp_ui").AsGodotObject().Get("portraits").AsGodotDictionary().Count!=ancients.Length)
                    throw new Exception("shrine count");
                for (int j=0; j<ancients.Length; ++j)
                {
                    var who = ancients[j];
                    View.Get("camp_ui").AsGodotObject().Call("select",who);
                    await Delay(.45);
                    if(View.Get("resident").AsString()!=who)throw new Exception("ancient "+who);
                    GD.Print($"SF_TEST ancient {j} {View.GetViewport().GetTexture().GetImage().SavePng($"user://shrine{j}.png")}");
                }
                var crew = Data["crew"].AsGodotArray();
                foreach (var name in new[] { "铁甲战士", "静默猎手", "储君", "观者", "亡灵契约师", "愚者", "故障机器人", "药师·芦苇", "巡林人·萨因" }) crew.Add(name);
                view.Call("change_zone",2);
                await Delay(1.2);
                GD.Print($"SF_TEST crew {View.GetViewport().GetTexture().GetImage().SavePng("user://crew.png")}");
                if(Tag.Contains("camp"))
                {
                    view.Call("change_zone",4);
                    await Delay(.55);
                    var canvas=View.Get("book").As<Control>();
                    var point=canvas.GetGlobalTransformWithCanvas()*new Vector2(335,440);
                    View.GetViewport().PushInput(new InputEventMouseMotion { Position=point, GlobalPosition=point },true);
                    await Delay(.35);
                    GD.Print($"SF_TEST focus {View.Get("camp_ui").AsGodotObject().Get("focus")} {View.GetViewport().GetTexture().GetImage().SavePng("user://forge_hover.png")}");
                    await Click(335,440);
                    await Delay(.4);
                    if(View.Get("district").AsInt32()!=0)throw new Exception("forge click");
                    await Click(1110,585);
                    await Delay(.35);
                    if(View.Get("tab").AsString()!="repair")throw new Exception("repair click");
                    GD.Print("SF_TEST CAMP PASS");
                    view.GetTree().Quit();
                    return;
                }
                G.Call("fresh");
                view.Call("change_zone",0);
                G.Get("rng").AsGodotObject().Set("seed",307);
                view.Call("open_work",1);
                await Delay(.5);
                GD.Print($"SF_TEST craft {View.GetViewport().GetTexture().GetImage().SavePng("user://craft.png")}");
                view.Call("go","deck");
                await Delay(.5);
                GD.Print($"SF_TEST cards {View.GetViewport().GetTexture().GetImage().SavePng("user://cards.png")}");
                view.Call("go","");
                Act("launch");
                await Delay(1.0);
                GD.Print($"SF_TEST field {View.GetViewport().GetTexture().GetImage().SavePng("user://field.png")}");
                var atlas=view.Get("book").As<Node>().GetChildren().First(n=>n.HasMethod("locate"));
                var control=(Control)atlas;
                var cursor=control.GetGlobalTransformWithCanvas()*atlas.Call("screen",3).AsVector2();
                View.GetViewport().PushInput(new InputEventMouseMotion { Position=cursor, GlobalPosition=cursor },true);
                await Delay(.5);
                GD.Print($"SF_TEST hover={atlas.Get("hover")} scout={atlas.Get("scout")}");
                GD.Print($"SF_TEST scout {View.GetViewport().GetTexture().GetImage().SavePng("user://scout.png")}");
                atlas.Call("frame",true);
                await Delay(.6);
                GD.Print($"SF_TEST atlas {View.GetViewport().GetTexture().GetImage().SavePng("user://atlas.png")}");
                Data["bag"].AsGodotArray().Add("Backflip:1");
                Data["deck"].AsGodotArray()[0]="PommelStrike:0~1@0+";
                view.Call("go","field_deck");
                await Delay(.65);
                GD.Print($"SF_TEST deck {View.GetViewport().GetTexture().GetImage().SavePng("user://change.png")}");
                view.Call("go","");
                Data["bag"].AsGodotArray().RemoveAt(2);
                Act("move",2);
                Act("search_cache");
                await Delay(.7);
                GD.Print($"SF_TEST cache {View.GetViewport().GetTexture().GetImage().SavePng("user://cache.png")}");
                Data["offers"].AsGodotArray().Add(new Godot.Collections.Array{"WayfarerElixir:1","CrushingSweep:2","Backflip:0"});
                View.Call("render");
                await Delay(.9);
                GD.Print($"SF_TEST reward {View.GetViewport().GetTexture().GetImage().SavePng("user://rewards.png")}");
                Act("reward",1);
                var ground = Data["floor"].AsGodotArray();
                ground.Clear();
                foreach (var item in new[] { "PommelStrike:3+", "vajra:2", "anchor:1", "block_potion" }) ground.Add(item);
                Act("take",1);
                ground.Clear();
                foreach(var item in new[]{"mat/stone/4","mat/herb/3","mat/essence/1","block_potion"})ground.Add(item);
                foreach(var item in new[]{"mat/stone/6","mat/herb/5","mat/essence/2","anchor:1"})Data["bag"].AsGodotArray().Add(item);
                View.Call("render");
                await Delay(1.0);
                GD.Print($"SF_TEST inventory {View.GetViewport().GetTexture().GetImage().SavePng("user://inventory.png")}");
                Act("pass");
                await Delay(.75);
                if(Math.Abs(view.Get("zoom").AsDouble()-.218)>.00001 || view.Get("camera").AsVector2()!=new Vector2(720,405))
                    throw new Exception("camera jumped after loot");
                GD.Print("SF_TEST STABLE CAMERA PASS");
                Act("move",0);
                Act("move",14);
                await Delay(.7);
                if(Stage!="event")throw new Exception("Expected story");
                GD.Print($"SF_TEST event {View.GetViewport().GetTexture().GetImage().SavePng("user://story.png")}");
                Act("event",2);
                var zones=Data["layout"].AsGodotDictionary()["biomes"].AsGodotArray();
                var loc=Enumerable.Range(0,zones.Count).First(i=>zones[i].AsInt32()==0);
                Data["pos"]=loc;
                Data["visited"].AsGodotArray().Add(loc);
                View.Set("camera_ready",false);
                View.Call("render");
                await Delay(.55);
                GD.Print($"SF_TEST patch {View.GetViewport().GetTexture().GetImage().SavePng("user://patch.png")}");
                var visited=Data["visited"].AsGodotArray();
                for(int i=0;i<zones.Count;i++)if(!visited.Contains(i))visited.Add(i);
                View.Call("render");
                var overview=View.Get("book").As<Node>().GetChildren().First(n=>n.HasMethod("locate"));
                overview.Call("frame",true);
                await Delay(.6);
                GD.Print($"SF_TEST overview {View.GetViewport().GetTexture().GetImage().SavePng("user://overview.png")}");
                G.Call("fresh");
                Data["stash"].AsGodotArray().Add("Backflip:1~0");
                Data["deck"].AsGodotArray()[0]="PommelStrike:1~2+";
                view.Call("render");
                view.Call("go","repair");
                await Delay(.65);
                GD.Print($"SF_TEST repair {View.GetViewport().GetTexture().GetImage().SavePng("user://repair.png")}");
                view.GetTree().Quit();
                return;
            }
            Act("launch");
            if(Tag.StartsWith("repeat"))
            {
                view.Set("camera",new Vector2(681,378));
                view.Set("zoom",1.12);
                Act("move",1);
                return;
            }
            Move();
        }
        catch (Exception ex) { Fail(ex); }
    }
    private static void Audit()
    {
        var cards = Loadout.Models();
        var items = G.Get("cards").AsGodotDictionary();
        var world = G.Get("world").AsGodotDictionary();
        int count=0;
        foreach (var row in items.Values)
        {
            var record = row.AsGodotDictionary();
            var id = record["id"].AsString();
            var vars = record["v"].AsGodotArray();
            var spec = new CardSpec(id,record["tier"].AsInt32(),vars[0].AsInt32Array(),vars[1].AsInt32Array());
            if (!cards.TryGetValue(id,out var model)) {GD.Print($"SF_TEST MISSING {id}"); continue;}
            var card = model.ToMutable();
            for(int i=0; i<2; i++)
            {
                var stock = model.ToMutable();
                if(i==1)
                {
                    stock.UpgradeInternal(true);
                    card.UpgradeInternal(true);
                }
                spec.Apply(card, i==1);
                if(i==1) card.FinalizeUpgradeInternal();
                if(Tag.Contains("tiers"))
                {
                    if(i==1)stock.FinalizeUpgradeInternal();
                    static object ReadStats(CardModel c)=>new {
                        cost=c.EnergyCost.CostsX ? 0 : c.EnergyCost.GetWithModifiers(MegaCrit.Sts2.Core.Entities.Cards.CostModifiers.All),
                        vars=c.DynamicVars.ToDictionary(p=>p.Key,p=>p.Value.BaseValue)
                    };
                    var origin=record.TryGetValue("origin",out var originalRarity)?originalRarity.AsString():"";
                    var sourceTier=origin switch { "Basic" or "Common"=>0, "Uncommon"=>1, "Rare"=>2, "Ancient"=>3, _=>-1 };
                    if(sourceTier>=0 && (record["who"].AsString() is "战士" or "猎人") && spec.Tier==sourceTier &&
                       (model.Rarity.ToString()!=origin ||
                        System.Text.Json.JsonSerializer.Serialize(ReadStats(stock))!=System.Text.Json.JsonSerializer.Serialize(ReadStats(card))))
                        throw new Exception($"Original tier changed: {id}/{i}");
                    GD.Print("SF_CARD "+System.Text.Json.JsonSerializer.Serialize(new {
                        id, tier=spec.Tier, upgrade=i, rarity=model.Rarity.ToString(),
                        stock=ReadStats(stock), applied=ReadStats(card),
                        text=TierEffects.UsesExtra(id)?CardText.Plain(TierEffects.Describe(
                            card.GetDescriptionForPile(MegaCrit.Sts2.Core.Entities.Cards.PileType.Deck),spec,i==1)):""
                    }));
                }
                foreach(var (key,v) in card.DynamicVars)
                {
                    var original=stock.DynamicVars[key].BaseValue;
                    if (original!=v.BaseValue && spec.Tier==0)
                        GD.Print($"SF_AUDIT {id} {i} {key} stock {original} applied {v.BaseValue}");
                }
                count++;
            }
        }
        foreach(var key in world["potions"].AsGodotDictionary().Keys)
            if(!ModelDb.AllPotions.Any(x=>x.Id.Entry==key.AsString().Split(':')[0].ToUpperInvariant())) throw new Exception($"Missing potion {key}");
        foreach(var key in world["relics"].AsGodotDictionary().Keys)
        {
            if(world["active"].AsGodotDictionary().ContainsKey(key))continue;
            var resourceId=G.Call("relic_model",key.AsString().Split(':')[0]).AsString();
            if(!ModelDb.AllRelics.Any(x=>x.Id.Entry==resourceId.ToUpperInvariant())) throw new Exception($"Missing relic {key}");
        }
        foreach(var name in world["native_encounters"].AsGodotDictionary().Values)
            if(ForestLineup.Resolve(name.AsString())==null && !ModelDb.AllEncounters.Any(x=>x.GetType().Name==name.AsString())) throw new Exception($"Missing encounter {name}");
        if (count!=items.Count*2) throw new Exception("Missing cards");
        GD.Print($"SF_TEST AUDIT PASS cards={count}");
    }
    private static readonly string[] Wild = ["breeze_wisp","oak_walker","bramble_bear","blight_oak","grove_warden","air_elemental","gale_sentinel","cyclone_engine","sylph_crown","viper","widow","bog_toad","husk_centipede","scorpion_regent"];
    private static void BeginWild()
    {
        Act("launch");
        FixturePool(Wild[Round]);
        if(Tag.Contains("boost"))
        {
            var layout=Data["layout"].AsGodotDictionary();
            layout["rings"].AsGodotArray()[1]=8;
            layout["surges"].AsGodotArray()[1]=60;
        }
        Act("move",1);
    }
    private static async Task CheckWild(EngineSession session,CombatState state)
    {
        var target=state.HittableEnemies.Single();
        var actor=(ForestMonster)target.Monster!;
        var hero=session.Player!.Creature;
        var body=NCombatRoom.Instance!.GetCreatureNode(target)!.Visuals.Body;
        GD.Print($"SF_TEST WILD {actor.Key} {target.Name} hp={target.MaxHp} move={actor.Announced?.Name} scene={body.Get("key")}");
        if(actor.Key!=Wild[Round] || target.Name!=actor.Spec.Name || ScaledHp(actor.Spec.Hp,session.Scale)!=target.MaxHp ||
            actor.Key!=body.Get("key").AsString() || actor.Announced!=actor.Spec.Moves[0])throw new Exception("wrong wild actor");
        if(Tag.Contains("img"))
        {
            await Delay(2.1);
            var path="user://wild-"+actor.Key+".png";
            GD.Print($"SF_TEST SHOT {path} {View.GetViewport().GetTexture().GetImage().SavePng(path)}");
        }
        var ctx=new ThrowingPlayerChoiceContext();
        await CreatureCmd.Damage(ctx,target,1,ValueProp.Move,hero);
        if(actor.Motion!="Hit")throw new Exception("no hit");
        if(Tag.Contains("boost"))
        {
            var queue=RunManager.Instance.ActionQueueSynchronizer;
            var pc=session.Player.PlayerCombatState!;
            if(session.Scale!=2m) throw new Exception("surge cap");
            int expectedHp=hero.CurrentHp;
            var rotation=actor.Spec.Moves;
            for(int turn=1;turn<=3;turn++)
            {
                var move=rotation[turn-1];
                int hit=ScaledAmount(session,move.Damage);
                int expectedDex=hit==0 ? 0 : -Math.Max(0,move.Hits-hero.Block/hit);
                expectedHp-=Math.Max(0,hit*move.Hits-hero.Block);
                queue.RequestEnqueue(new EndPlayerTurnAction(session.Player,pc.TurnNumber));
                await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","wind duration");
                int dex=hero.GetPowerAmount<DexterityPower>();
                GD.Print($"SF_TEST BOOST turn={pc.TurnNumber} hp={hero.CurrentHp} dex={dex} guard={target.Block}");
                if(hero.CurrentHp!=expectedHp || dex!=expectedDex || actor.Announced!=rotation[turn%3] ||
                    (turn==3 && (target.Block!=ScaledAmount(session,move.Block) || target.GetPowerAmount<StrengthPower>()!=move.Strength)))
                    throw new Exception("surge damage or wind duration");
            }
        }
        else if(Tag.Contains("check"))
        {
            bool toxin=actor.Key=="widow";
            var pc=session.Player.PlayerCombatState!;
            var first=actor.Announced!;
            int initial=hero.GetPowerAmount<DexterityPower>();
            int total=first.Damage*first.Hits;
            foreach(var block in new[]{total,total-1,first.Damage,0})
            {
                hero.LoseBlockInternal(hero.Block);
                hero.GainBlockInternal(block);
                int before=hero.CurrentHp;
                int old=toxin ? hero.GetPowerAmount<PoisonPower>() : hero.GetPowerAmount<SfWindRecovery>();
                await actor.NextMove.PerformMove([hero]);
                int count=toxin ? hero.GetPowerAmount<PoisonPower>() : hero.GetPowerAmount<SfWindRecovery>();
                int expected=first.Hits-block/first.Damage;
                GD.Print($"SF_TEST HITS {first.Element} block={block} loss={before-hero.CurrentHp} stacks={count-old} dex={hero.GetPowerAmount<DexterityPower>()}");
                if(count-old!=expected || before-hero.CurrentHp!=total-block)throw new Exception("elemental hit count");
                if(!toxin && hero.GetPowerAmount<DexterityPower>()!=initial-count)throw new Exception("wind dex");
            }
            if(toxin)
            {
                int hp=hero.CurrentHp;
                await hero.GetPower<PoisonPower>()!.Trigger();
                if(hero.CurrentHp!=hp-4 || hero.GetPowerAmount<PoisonPower>()!=3)throw new Exception("poison recursion");
            }
            else
            {
                await hero.GetPower<SfWindRecovery>()!.AfterSideTurnEnd(ctx,CombatSide.Player,[hero]);
                if(hero.GetPowerAmount<DexterityPower>()!=initial || hero.GetPowerAmount<SfWindRecovery>()!=0)throw new Exception("dex recovery");
            }
        }
        else if(actor.Spec.Moves.Any(m=>m.Element=="wind"))
        {
            int start=actor.Spec.Moves[0].Summon>0 ? 1 : 0;
            if(start==1)
            {
                await actor.PerformMove();
                actor.RollMove([hero]);
                var saplings=state.HittableEnemies.Where(e=>e.Monster is SfSapling).ToArray();
                var oak=WildSpec.For("oak_walker");
                if(saplings.Length!=4 || saplings.Sum(e=>e.MaxHp)!=2*oak.Hp ||
                    saplings.Any(e=>e.MaxHp!=ScaledHp(e.Monster!.MaxInitialHp,session.Scale)) ||
                    saplings.Select(e=>e.SlotName).Distinct().Count()!=4)
                    throw new Exception("warden opening");
                var trees=saplings.Select(e=>(SfSapling)e.Monster!).ToArray();
                for(int i=0;i<oak.Moves.Length;i++)
                    if(trees.Sum(x=>x.Spec.Moves[i].Damage)!=oak.Moves[i].Damage*2 ||
                       trees.Sum(x=>x.Spec.Moves[i].Block)!=oak.Moves[i].Block*2)
                        throw new Exception("sapling split");
                foreach(var tree in trees)
                {
                    await tree.PerformMove();
                    tree.RollMove([hero]);
                }
                var attack=trees.Sum(x=>x.Announced!.Damage);
                if(trees.Any(t=>t.Creature.Block!=ScaledAmount(session,t.Spec.Moves[0].Block)) || attack!=oak.Moves[1].Damage*2)
                    throw new Exception("half guard/attack");
                GD.Print($"SF_TEST SAPLINGS count={saplings.Length} hp={saplings.Sum(e=>e.MaxHp)} guard={saplings.Sum(e=>e.Block)} attack={attack}");
            }
            var moves=actor.Spec.Phase ?? actor.Spec.Moves;
            var volley=actor.Announced!;
            if(volley!=actor.Spec.Moves[start] || volley.Element!="wind" || volley.Hits<3)throw new Exception("wind opener");
            // Cross the threshold during the announced volley. The next move must still be a heavy strike.
            if(actor.Spec.Phase!=null)target.SetCurrentHpInternal(5);
            await actor.PerformMove();
            actor.RollMove([hero]);
            var heavy=actor.Announced!;
            if(heavy!=moves[1] || heavy.Hits!=1 || heavy.Damage<=volley.Damage*volley.Hits)throw new Exception("wind finisher");
            await actor.PerformMove();
            actor.RollMove([hero]);
            var buff=actor.Announced!;
            if(buff!=moves[2] || buff.Damage!=0 || buff.Strength+buff.Dexterity<=0)throw new Exception("wind buff");
            await actor.PerformMove();
            actor.RollMove([hero]);
            if(actor.Announced!=moves[0] || target.Block<buff.Block || target.GetPowerAmount<DexterityPower>()!=buff.Dexterity ||
                target.GetPowerAmount<StrengthPower>()!=buff.Strength)throw new Exception($"wind restart {actor.Key} block={target.Block}");
            GD.Print($"SF_TEST WIND {actor.Key} {volley.Name} -> {heavy.Name} -> {buff.Name} -> {actor.Announced!.Name}");
        }
        else
        {
            await actor.PerformMove();
            actor.RollMove([hero]);
            if(actor.Announced!=actor.Spec.Moves[1])throw new Exception("first transition");
            if(actor.Spec.Phase is { } phase)
            {
                target.SetCurrentHpInternal(5);
                await actor.PerformMove();
                actor.RollMove([hero]);
                if(actor.Announced!=phase[0])throw new Exception("phase switch");
            }
        }
        await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
        await CombatManager.Instance.CheckWinCondition();
    }
    // --sf-check=vakuu363 stages two human seats in one isolated native room.
    private static string _vakuuSeat="";
    private static async Task CheckVakuu(EngineSession battle,CombatState state)
    {
        var p=battle.Player!;
        var catalog=Loadout.Models().Where(kv=>EncounterStatuses.Name(kv.Key)!=null).ToArray();
        if(catalog.Length!=32 || catalog.Any(kv=>kv.Value.Type!=CardType.Status))
            throw new Exception("native/custom status pool "+catalog.Length);
        if(p.Deck.Cards.Count(c=>c.GetType().Name=="Dazed")!=2 ||
            p.Deck.Cards.Count(c=>c is SfLostTrail)!=1 || battle.StatusReport(p,true).Count!=0)
            throw new Exception("retained statuses or starting deck incorrectly remembered");
        static void CheckBonuses(MegaCrit.Sts2.Core.Entities.Creatures.Creature hero,string seat,int expectedBlock)
        {
            int vigor=hero.GetPowerAmount<VigorPower>(),stretch=hero.GetPowerAmount<StretchPower>();
            int strength=hero.GetPowerAmount<StrengthPower>(),dexterity=hero.GetPowerAmount<DexterityPower>();
            string report=$"{seat} vigor={vigor} stretch={stretch} strength={strength} dexterity={dexterity} block={hero.Block}";
            GD.Print("SF_TEST PAEL TANX "+report);
            // The two horns stack with Tanx. The hide grants unpowered block, leaving Stretch intact.
            if(vigor!=8+4+6 || stretch!=8 || strength!=1 || dexterity!=1 || hero.Block!=expectedBlock)
                throw new Exception("Pael / Tanx "+report);
        }
        CheckBonuses(p.Creature,"host-turn1",9);
        battle.Exchange(1,_vakuuSeat,"");
        var q=RunManager.Instance.ActionQueueSynchronizer;
        q.RequestEnqueue(new EndPlayerTurnAction(p,p.PlayerCombatState!.TurnNumber));
        await Until(()=>battle.Support?.PlayerCombatState?.Hand.Cards.Count>0 &&
            q.CombatState.ToString()=="PlayPhase","vakuu admission",440);
        var ally=battle.Support!;
        CheckBonuses(ally.Creature,"reinforcement-turn1",9);
        CheckBonuses(p.Creature,"host-turn2",0);
        if(ally.Deck.Cards.Count(c=>c is SfReflux)!=1 ||
            ally.Deck.Cards.Count(c=>c is SfLastingReflux)!=1)throw new Exception("ally retention");
        await CardPileCmd.AddToCombatAndPreview<MegaCrit.Sts2.Core.Models.Cards.Burn>(p.Creature,PileType.Discard,1,p);
        await CardPileCmd.AddToCombatAndPreview<MegaCrit.Sts2.Core.Models.Cards.Wound>(p.Creature,PileType.Discard,2,null);
        await CardPileCmd.AddToCombatAndPreview<SfDrowning>(p.Creature,PileType.Discard,1,null);
        var drowning=p.PlayerCombatState!.DiscardPile.Cards.Single(c=>c is SfDrowning);
        await CardCmd.Exhaust(new ThrowingPlayerChoiceContext(),drowning);
        await CardPileCmd.AddToCombatAndPreview<SfEclipse>(ally.Creature,PileType.Discard,1,null);
        if(battle.StatusReport(p,false).Count!=0 || battle.StatusReport(ally,false).Count!=0)
            throw new Exception("defeat should not grant statuses");
        foreach(var enemy in state.HittableEnemies.ToArray())await CreatureCmd.Kill(enemy,force:true);
        await CombatManager.Instance.CheckWinCondition();
    }

    private static void Move()
    {
        FixturePool(Tag.StartsWith("pause") ? "kin_priest" : "shrinker_beetle");
        var deck = Data["deck"].AsGodotArray();
        if(!Tag.StartsWith("screen"))
            for (int i = 0; i < deck.Count; i++) deck[i] = "PommelStrike:3+";
        else
        {
            deck[0]="Aggression:0+";
            deck[1]="PommelStrike:3+";
            deck[2]="PommelStrike:1";
            deck[3]="PommelStrike:2+";
            deck[4]="PommelStrike:3";
        }
        Act("move",1);
        GD.Print($"SF_TEST request {Stage} {Data["bag"]}");
    }
    internal static async void Entered(EngineSession session)
    {
        if (Tag.Length == 0) return;
        try
        {
            var player = session.Player!;
            var queue = RunManager.Instance.ActionQueueSynchronizer;
            var state = CombatManager.Instance.DebugOnlyGetState()!;
            await Until(() => queue.CombatState.ToString()=="PlayPhase" && player.PlayerCombatState!.Hand.Cards.Count>0, "draw");
            await Delay(.5);
            var pc = player.PlayerCombatState!;
            var hand = pc.Hand.Cards;
            if(Tag.StartsWith("ally352"))
            {
                var actors=state.Players.Where(session.IsCompanion).ToArray();
                if(actors.Length!=AllyFixture.Actors.Length || session.Region!=AllyFixture.Map)throw new Exception("NPC roster/region");
                var enemies=state.Enemies.ToArray();
                int start=enemies.Sum(e=>e.MaxHp);
                for(int n=0;n<3;n++)
                {
                    int turn=pc.TurnNumber;
                    await Until(()=>actors.All(a=>CombatManager.Instance.IsPlayerReadyToEndTurn(a)),"NPC play",480);
                    // Count lost HP, including summon damage even after the rods leave play.
                    int dealt=CombatManager.Instance.History.Entries.OfType<MegaCrit.Sts2.Core.Combat.History.Entries.DamageReceivedEntry>()
                        .Where(e=>e.Receiver.IsEnemy).Sum(e=>e.Result.UnblockedDamage);
                    GD.Print($"SF_TEST ALLY {Tag} {AllyFixture.Encounter} round={n+1} actors={actors.Length} hp={start} dealt={dealt} scale={session.Scale}");
                    if(n==0 && (dealt<=0 || dealt*10>start*3 || actors.Any(a=>a.Creature.Block==0)))
                        throw new Exception("NPC opening");
                    if(n==2)
                    {
                        if(dealt*10<start*4 || dealt*10>start*6)throw new Exception("NPC output");
                        break;
                    }
                    queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                    await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","NPC turn",480);
                }
                GD.Print("SF_TEST ALLY PASS "+Tag);
                View.GetTree().Quit();return;
            }
            if(Tag.StartsWith("charm351"))
            {
                var hero=player.Creature;
                bool full=Tag.Contains("max");
                int expected=full?11:Tag.Contains("off")?1:2;
                var str=hero.GetPowerAmount<StrengthPower>();
                var dex=hero.GetPowerAmount<DexterityPower>();
                GD.Print($"SF_TEST CHARM {Tag} str={str} dex={dex} guard={hero.Block} hand={hand.Count} energy={pc.Energy}");
                await Capture(Tag);
                var target=state.HittableEnemies.First();
                var before=target.CurrentHp+target.Block;
                var strikeCard=hand.First();
                queue.RequestEnqueue(new PlayCardAction(strikeCard,target));
                await Until(()=>!hand.Contains(strikeCard),strikeCard.Title);
                await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                await Delay(.4);
                var damage=before-target.CurrentHp-target.Block;
                GD.Print($"SF_TEST CHARM {Tag} strike={damage}");
                if(str!=expected || damage!=6+expected || dex!=(full?3:0) || hero.Block!=(full?27:2) ||
                    hand.Count!=4 || pc.Energy!=(full?3:2))throw new Exception("crew bonus mismatch");
                if(full)
                    for(int turn=2;turn<=3;turn++)
                    {
                        var old=pc.TurnNumber;
                        queue.RequestEnqueue(new EndPlayerTurnAction(player,old));
                        await Until(()=>pc.TurnNumber>old && queue.CombatState.ToString()=="PlayPhase","crew turn",400);
                        await Delay(.3);
                        GD.Print($"SF_TEST CHARM turn={turn} energy={pc.Energy} hand={hand.Count} guard={hero.Block}");
                        if(pc.Energy!=(turn==2?4:3) || hand.Count!=(turn==2?6:5) || hero.Block!=0)
                            throw new Exception("timed companion effects turn "+turn);
                    }
                GD.Print("SF_TEST CHARM PASS");
                View.GetTree().Quit();return;
            }
            if(Tag=="inspect35img")
            {
                await Delay(1);
                var node=View.GetTree().Root;
                var active=(Button)node.FindChild("Gear_0",true,false);
                var passive=(Button)node.FindChild("Gear_2",true,false);
                var gallery=View.GetNode<Control>("ExpeditionRelicInspection");
                var vp=View.GetViewport();
                async Task Point(Control button,MouseButton mouse)
                {
                    var pt=button.GetGlobalTransformWithCanvas()*(button.Size/2f);
                    vp.PushInput(new InputEventMouseMotion{Position=pt,GlobalPosition=pt},true);
                    await Delay(.3);
                    if(mouse==MouseButton.None)return;
                    foreach(var down in new[]{true,false})
                        vp.PushInput(new InputEventMouseButton{Position=pt,GlobalPosition=pt,ButtonIndex=mouse,Pressed=down},true);
                    await Delay(.55);
                }
                await Point(active,MouseButton.None);
                await Capture("inspect-hover");
                if(!node.FindChildren("*","",true,false).OfType<MegaCrit.Sts2.Core.Nodes.HoverTips.NHoverTipSet>().Any(t=>t.IsVisibleInTree()))throw new Exception("no native tip");
                await Point(active,MouseButton.Right);
                await Capture("inspect-combat");
                if(!gallery.Visible || session.GearLeft(0)!=2)throw new Exception("view spent charge");
                await Point(gallery.GetNode<Control>("%RightArrow"),MouseButton.Left);
                if(gallery.GetNode<TextureRect>("%RelicImage").Material!=null)throw new Exception("right arrow");
                await Click(55,353);await Delay(.6);
                if(gallery.Visible)throw new Exception("close");
                await Point(passive,MouseButton.Left);
                await Capture("inspect-passive");
                if(!gallery.Visible || gallery.GetNode<Label>("%Rarity").Text!="传说")throw new Exception("passive");
                await Click(55,353);await Delay(.6);
                await Point(active,MouseButton.Left);
                await Until(()=>session.GearLeft(0)==1,"activation");
                if(session.GearLeft(3)!=1)throw new Exception("duplicate charge");
                await Point(active,MouseButton.Right);
                await Capture("inspect-charges");
                if(!gallery.Visible || !gallery.GetNode<RichTextLabel>("%RelicDescription").GetParsedText().Contains("1/3"))throw new Exception("charges not refreshed");
                gallery.Call("SetRelic",3);
                if(gallery.GetNode<Label>("%Rarity").Text!="神话" || !gallery.GetNode<RichTextLabel>("%RelicDescription").GetParsedText().Contains("抽 4"))throw new Exception("wrong duplicate");
                await Capture("inspect-mythic");
                gallery.Call("Close");
                GD.Print("SF_TEST INSPECT PASS native tooltip, duplicate, arrows, live charges, left/right, passive");
                View.GetTree().Quit();return;
            }
            if(Tag=="glass35")
            {
                await CheckSandsea(session,state);return;
            }
            if(Tag=="ember")
            {
                if(!session.IsFinale || state.HittableEnemies.Single().Monster is not FinaleBoss {Art:16} architect)
                    throw new Exception("wrong campaign encounter");
                await Delay(.85);
                var hud=View.Get("field").As<Control>().GetChildren().OfType<Control>().Single(c=>c.HasMethod("init_boss"));
                var panel=hud.Get("frame").As<Control>();
                var origin=panel.Position;
                var start=hud.GetGlobalTransformWithCanvas()*(origin+new Vector2(120,18));
                var end=hud.GetGlobalTransformWithCanvas()*(origin+new Vector2(425,120));
                hud.Call("_input",new InputEventMouseButton {Position=start,ButtonIndex=MouseButton.Left,Pressed=true});
                hud.Call("_input",new InputEventMouseMotion {Position=end,ButtonMask=MouseButtonMask.Left});
                hud.Call("_input",new InputEventMouseButton {Position=end,ButtonIndex=MouseButton.Left,Pressed=false});
                if(panel.Position.DistanceTo(origin)<280)throw new Exception("panel drag");
                var placed=panel.Position;
                hud.Get("fold").As<Button>().EmitSignal(Button.SignalName.Pressed);
                await Delay(.3);
                if(hud.Get("frame").As<Control>().Size.Y>50)throw new Exception("panel fold");
                using(var img=View.GetViewport().GetTexture().GetImage())img.SavePng("user://summit-folded.png");
                hud.Get("fold").As<Button>().EmitSignal(Button.SignalName.Pressed);
                await Delay(.3);
                if(hud.Get("frame").As<Control>().Position!=placed || hud.Get("frame").As<Control>().Size.Y<100)
                    throw new Exception("panel restore");
                GD.Print("SF_TEST EMBER PANEL PASS");
                await BurstVictory(session,architect,35000);
                return;
            }
            if(FinalTour){await CheckFinal(session,state);return;}
            if(Tag.StartsWith("lamp"))
            {
                var trial=session.Lantern;
                var enemy=state.HittableEnemies.Single();
                var boss=(SfLamp)enemy.Monster!;
                async Task WaitTurn()
                {
                    int old=pc.TurnNumber;
                    queue.RequestEnqueue(new EndPlayerTurnAction(player,old));
                    await Until(()=>pc.TurnNumber>old && queue.CombatState.ToString()=="PlayPhase","bell turn",400);
                    await Delay(.18);
                    GD.Print($"SF_TEST LAMP turn={pc.TurnNumber} move={boss.NextMove.Id} hp={enemy.CurrentHp} water={boss.Water} guns={boss.Ships} phase={trial.Get("phase")}");
                }
                if(Tag.Contains("retry"))
                {
                    if (enemy.CurrentHp!=184 || player.Creature.CurrentHp!=76 || boss.Ships!=0 || boss.Water!=0 ||
                        pc.TurnNumber!=1 || !session.IsLamp || hand.Count!=5 || boss.NextMove.Id!="FIRST_MOVE")
                        throw new Exception("unclean first turn");
                    if (Round==0)
                    {
                        trial.Call("choose",1);
                        await WaitTurn();
                        if (boss.Ships!=1)throw new Exception("missing ship before defeat");
                        await CreatureCmd.Kill(player.Creature,force:true);
                    }
                    else
                    {
                        GD.Print("SF_TEST LAMP RETRY CLEAN");
                        await CreatureCmd.Kill(enemy,force:true);
                        await CombatManager.Instance.CheckWinCondition();
                    }
                    return;
                }
                if(Tag.Contains("dev"))
                {
                    int cp=session.LampCheckpoint;
                    await Delay(1.3);
                    GD.Print($"SF_TEST LAMP checkpoint={cp} move={boss.NextMove.Id} ships={boss.Ships} water={boss.Water} inside={boss.Inside}");
                    if (cp==4)
                    {
                        if(!boss.Inside || boss.Water!=3 || boss.Ships!=2)throw new Exception("flood setup");
                        await Capture("lampHigh");
                        trial.Call("choose",3);
                        await WaitTurn();
                        if(boss.Water!=1 || boss.Ships!=0 || enemy.CurrentHp!=enemy.MaxHp-66)throw new Exception("full tide");
                    }
                    else if(cp==2)
                    {
                        if(boss.NextMove.Id!="GULP_MOVE")throw new Exception("gulp setup");
                        await WaitTurn();
                        if(!boss.Inside || boss.Ships!=2)throw new Exception("gulp handoff");
                    }
                    else if(cp==3)
                    {
                        trial.Call("choose",1);
                        await WaitTurn();
                        trial.Call("choose",2);
                        await WaitTurn();
                        if(!boss.Inside || boss.Water!=1 || boss.Ships!=1)throw new Exception("drain");
                    }
                    else if(cp==1 && (boss.NextMove.Id!="SECOND_MOVE" || boss.Ships!=1))throw new Exception("second setup");
                    trial.Call("index");
                    return;
                }
                if(Tag.Contains("play"))
                {
                    for (int t=1;t<=15 && enemy.IsAlive && player.Creature.IsAlive;t++)
                    {
                        if(boss.Inside)trial.Call("choose",boss.Water>=3 ? 3 : boss.Ships>0 ? 1 : 0);
                        else if(t==1 || t==3)trial.Call("choose",1);
                        await Delay(.7);
                        if(t==1)await Capture("lampSurface");
                        if(t==6)await Capture("lampBelly");
                        for(int step=0;step<5 && enemy.IsAlive;step++)
                        {
                            var chosen=hand.FirstOrDefault(c=>c.GetType().Name=="WayfarerElixir") ??
                                (pc.Energy>0?hand.FirstOrDefault(c=>c.Type.ToString()=="Attack")??hand.FirstOrDefault():null);
                            if(chosen==null)break;
                            queue.RequestEnqueue(new PlayCardAction(chosen,chosen.TargetType.ToString()=="AnyEnemy"?enemy:null));
                            await Until(()=>!hand.Contains(chosen) || !enemy.IsAlive,"trial play");
                            if(t==5 && step==0)
                            {
                                await Until(()=>trial.Get("stage").AsGodotObject().Get("swallow").AsDouble()>.49,"teeth",150);
                                if(Tag.Contains("img")) View.GetViewport().GetTexture().GetImage().SavePng("user://lampTeeth.png");
                                if(Tag.Contains("pause"))
                                {
                                    var tree=View.GetTree();
                                    var layer=View.Get("book").AsGodotObject() as Control;
                                    var teeth=layer!.GetChildren().OfType<Node2D>().Single(n=>n.Get("teeth_only").AsBool());
                                    var back=trial.Get("stage").AsGodotObject();
                                    int energy=pc.Energy;
                                    var same=hand.ToArray();
                                    tree.Paused=true;
                                    try
                                    {
                                        double frame=teeth.Get("swallow").AsDouble();
                                        double sky=back.Get("swallow").AsDouble();
                                        await Delay(1.15);
                                        if (session.LeaveLamp() || boss.Inside ||
                                            Math.Abs(teeth.Get("swallow").AsDouble()-frame)>.001 ||
                                            Math.Abs(back.Get("swallow").AsDouble()-sky)>.001)
                                            throw new Exception("paused cutscene drift");
                                    }
                                    finally {tree.Paused=false;}
                                    await Until(()=>trial.Get("phase").AsInt32()==3,"resume");
                                    if (pc.Energy!=energy || !same.SequenceEqual(hand) || pc.TurnNumber!=5)
                                        throw new Exception("swallow changed hand or energy");
                                    GD.Print("SF_TEST LAMP PAUSE PASS");
                                }
                                await Until(()=>trial.Get("phase").AsInt32()==3,"new stage");
                            }
                            await Delay(.53);
                        }
                        if(!enemy.IsAlive || EngineSession.Current!=session)return;
                        int old=pc.TurnNumber;
                        queue.RequestEnqueue(new EndPlayerTurnAction(player,old));
                        await Until(()=>!enemy.IsAlive || !player.Creature.IsAlive || (pc.TurnNumber>old && queue.CombatState.ToString()=="PlayPhase"),"ordinary play",320);
                        if(!enemy.IsAlive || !player.Creature.IsAlive)return;
                    }
                    throw new Exception("trial lasted too long");
                }
                trial.Call("choose",1);
                await Delay(1.35);
                await Capture("lampSurface");
                await WaitTurn();
                if(boss.Ships!=1 || boss.Element!="dark")throw new Exception("ship collision");
                await WaitTurn();
                await WaitTurn();
                if(boss.Element!="water")throw new Exception("resupply");
                await WaitTurn();
                if(boss.NextMove.Id!="GULP_MOVE")throw new Exception("bell");
                if(!Tag.Contains("pass"))
                {
                    var play=hand.First();
                    queue.RequestEnqueue(new PlayCardAction(play,play.TargetType.ToString()=="AnyEnemy"?enemy:null));
                    await Until(()=>trial.Get("stage").AsGodotObject().Get("swallow").AsDouble()>.48,"jaws",120);
                    if(Tag.Contains("img")) View.GetViewport().GetTexture().GetImage().SavePng("user://lampTeeth.png");
                    await Until(()=>boss.Inside && trial.Get("phase").AsInt32()==3,"swallow",230);
                    if(pc.TurnNumber!=5 || pc!=player.PlayerCombatState || hand.Count!=4) throw new Exception("native hand");
                    await Delay(.55);
                    await Capture("lampBelly");
                }
                await WaitTurn();
                if(!boss.Inside || boss.Ships!=1)throw new Exception("no swallow");
                if(Tag.Contains("pass"))await Capture("lampBelly");
                trial.Call("choose",1);
                int oldHp=enemy.CurrentHp;
                await WaitTurn();
                if(boss.Ships!=0 || enemy.CurrentHp!=oldHp-24) throw new Exception("cannon");
                await WaitTurn();
                await WaitTurn();
                if(boss.Water!=3)throw new Exception("no high tide");
                oldHp=enemy.CurrentHp;
                trial.Call("choose",3);
                await WaitTurn();
                if(boss.Water!=1 || enemy.CurrentHp!=oldHp-42)throw new Exception("no reversal");
                await CreatureCmd.Kill(enemy,force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag=="ascent33")
            {
                var hero=player.Creature;
                var target=state.HittableEnemies.First();
                GD.Print($"SF_TEST ASCENT hand={hand.Count} max={hero.MaxHp} stars={pc.Stars} str={hero.GetPowerAmount<StrengthPower>()} guard={hero.Block}");
                if(hand.Count!=7 || hero.MaxHp!=G.Call("maxhp").AsInt32() || pc.Stars!=3 ||
                    hero.GetPowerAmount<StrengthPower>()!=1 || hero.Block!=2)throw new Exception("level and starting relics");
                await PlayerCmd.GainEnergy(16,player);
                async Task Play<T>(bool aim=false) where T:CardModel
                {
                    var card=hand.Single(c=>c is T);
                    queue.RequestEnqueue(new PlayCardAction(card,aim?target:null));
                    await Until(()=>!hand.Contains(card),card.Title);
                    await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                    await Delay(.3);
                }
                await Play<SfRipcurrent>(true);
                var energy=pc.Energy;
                await Play<SfEelSnare>(true);
                if(pc.Energy!=energy || target.GetPowerAmount<SfWet>()!=2 || target.GetPowerAmount<SfBlind>()!=1)throw new Exception("wet setup");
                await Play<SfFrostCircuit>();
                await Play<SfBeaconVolley>();
                if(hero.GetPowerAmount<SfIceSphere>()!=3 || target.GetPowerAmount<SfStarDust>()!=3 || target.GetPowerAmount<SfOverflow>()!=3)
                    throw new Exception("dual and ice effects");
                GD.Print("SF_TEST ASCENT PASS");
                View.GetTree().Quit();return;
            }
            if(Tag.StartsWith("crew31"))
            {
                await Until(()=>state.Players.Where(session.IsCompanion).All(p=>CombatManager.Instance.IsPlayerReadyToEndTurn(p)),"story actors");
                var actors=state.Players.Where(session.IsCompanion).ToArray();
                if(actors.Length!=3 || actors.Any(p=>p.Creature.Name!=EngineSession.PublicName(session.StoryName(p)) || p.Creature.Block<1))throw new Exception("story AI");
                if(Tag=="crew31bar")
                {
                    var bar=NRun.Instance!.GlobalUi.TopBar;
                    var rack=bar.PotionContainer;
                    var row=rack.GetNode<Control>("MarginContainer/PotionHolders");
                    await Delay(.55);
                    using(var img=View.GetViewport().GetTexture().GetImage())img.SavePng("user://expedition-kit.png");
                    if(bar.RoomIconsContainer.Visible || bar.BossIcon.IsVisibleInTree() || rack.Holders.Count!=32 ||
                       rack.Holders.Count(p=>p.IsVisibleInTree())!=8)throw new Exception($"belt size {rack.Holders.Count}");
                    foreach(var p in actors)
                    {
                        var name=MegaCrit.Sts2.Core.Platform.PlatformUtil.GetPlayerNameRaw(RunManager.Instance.NetService.Platform,p.NetId);
                        if(name!=session.DisplayName(p))throw new Exception("wrong actor label "+name);
                    }
                    row.GetNode<Button>("SfPrev").EmitSignal(Button.SignalName.Pressed);
                    await Delay(.25);
                    using(var img=View.GetViewport().GetTexture().GetImage())img.SavePng("user://expedition-belt.png");
                    if(!rack.Holders[31].IsVisibleInTree() || rack.Holders[0].IsVisibleInTree() || rack.Holders.Count(p=>p.IsVisibleInTree())!=8 || row.GetNode<Label>("SfPage").Text!="4/4")throw new Exception("belt last page");
                    if(MegaCrit.Sts2.Core.Platform.PlatformUtil.GetPlayerNameRaw(RunManager.Instance.NetService.Platform,player.NetId)!="灰烬旅人")throw new Exception("seat name");
                    await Until(()=>queue.CombatState.ToString()=="PlayPhase" && !CombatManager.Instance.IsPlayerReadyToEndTurn(player),"potion window",400);
                    GD.Print($"SF_TEST POTION pre {rack.Holders[31].HasPotion} {player.Creature.Block} {player.Potions.Count()}");
                    await rack.Holders[31].UsePotion();
                    await Delay(.7);
                    GD.Print($"SF_TEST POTION post {rack.Holders[31].HasPotion} {player.Creature.Block} {player.Potions.Count()}");
                    await Until(()=>!rack.Holders[31].HasPotion && player.Creature.Block>=12,"last potion",460);
                    if(!rack.Holders[0].HasPotion)throw new Exception("wrong item consumed");
                    GD.Print("SF_TEST BELT PASS names=3 last=31");
                }
                GD.Print("SF_TEST CREW "+string.Join(",",actors.Select(p=>p.Creature.Name+"="+p.Creature.Block)));
                View.GetTree().Quit();return;
            }
            if(Tag.StartsWith("storm31"))
            {
                int tier=Tag[^1]-'0';
                var storm=pc.Hand.Cards.First();
                var energy=pc.Energy;
                int Channels()=>CombatManager.Instance.History.Entries.OfType<MegaCrit.Sts2.Core.Combat.History.Entries.OrbChanneledEntry>()
                    .Count(e=>e.Actor.Player==player);
                var target=tier*(energy+1);
                GD.Print($"SF_TEST STORM {storm.Title} {storm.GetDescriptionForPile(PileType.Hand)} expect {target}");
                queue.RequestEnqueue(new PlayCardAction(storm,null));
                await Until(()=>Channels()>=target,"storm orbs");
                await Delay(.75);
                if(Channels()!=target)throw new Exception($"storm expected {target} got {Channels()}");
                GD.Print($"SF_TEST STORM PASS {tier} energy={energy} count={Channels()}");
                View.GetTree().Quit();return;
            }
            if(Tag=="plays31")
            {
                var ctx=new ThrowingPlayerChoiceContext();
                var rnd=pc.Hand.Cards[0];
                GD.Print("SF_TEST ZAP "+rnd.GetDescriptionForPile(PileType.Hand));
                queue.RequestEnqueue(new PlayCardAction(rnd,null));
                await Until(()=>pc.OrbQueue.Orbs.Count==3,"mythic zap");
                await Delay(.7);
                var choices=session.Choices(3);
                foreach(var id in new[]{"BlotOutTheSky","WhiteNoise","InfernalBlade","Tyranny","MythicForm","HammerTime","Darkness","Rainbow","Dualcast","DoubleEnergy","WatcherStudy"})
                {
                    var pair=(id=="InfernalBlade"?session.Choices(1):choices).FirstOrDefault(x=>x.Value.Id==id);
                    if(id=="Dualcast")
                    {
                        var item=G.Get("cards").AsGodotDictionary()["Dualcast:3"].AsGodotDictionary()["v"].AsGodotArray();
                        pair=new(Loadout.Models()["Dualcast"],new CardSpec(id,3,item[0].AsInt32Array(),item[1].AsInt32Array()));
                    }
                    if(pair.Key==null){GD.Print("SF_TEST SKIP "+id);continue;}
                    var c=state.CreateCard(pair.Key,player);
                    session.Cards[c]=pair.Value;
                    pair.Value.Apply(c,false);
                    var before=pc.Hand.Cards.Count;
                    var invoke=HarmonyLib.AccessTools.Method(c.GetType(),"OnPlay");
                    await (Task)invoke.Invoke(c,[ctx,null])!;
                    if(id is "BlotOutTheSky" or "WhiteNoise" or "InfernalBlade")
                    {
                        if(pc.Hand.Cards.Count!=before+1 || pc.Hand.Cards.Last().Rarity!=(id=="InfernalBlade"?CardRarity.Uncommon:CardRarity.Ancient))
                            throw new Exception("quality "+id);
                    }
                    if(id=="WatcherStudy" && player.Creature.Powers.All(p=>p.GetType().Name!="StudyPower" || p.Amount!=3))
                        throw new Exception("insight amount");
                    GD.Print("SF_TEST ACTION "+id+" "+c.Title+" "+pc.OrbQueue.Orbs.Count);
                }
                var sacrifice=choices.First(x=>x.Value.Id=="Sacrifice");
                var offering=state.CreateCard(sacrifice.Key,player);
                session.Cards[offering]=sacrifice.Value;
                await OstyCmd.Summon(ctx,player,7,offering);
                var hp=player.Osty!.MaxHp;
                var savedBlock=player.Creature.Block;
                var play=new CardPlay{Player=player,Card=offering,Target=player.Creature,ResultPile=PileType.Discard,Resources=default!,IsAutoPlay=false,PlayIndex=0,PlayCount=1};
                await (Task)HarmonyLib.AccessTools.Method(offering.GetType(),"OnPlay").Invoke(offering,[ctx,play])!;
                if(player.Creature.Block!=savedBlock+hp*4 || player.IsOstyAlive)throw new Exception("sacrifice "+player.Creature.Block+" / "+savedBlock+" / "+hp);
                GD.Print("SF_TEST OFFERING OK");
                if(player.Creature.GetPowerAmount<TyrannyPower>()!=2)throw new Exception("tyranny stacks");
                GD.Print("SF_TEST PLAYS OK");
                View.GetTree().Quit();return;
            }
            if(Tag.StartsWith("layout"))
            {
                await InspectRoom(session,state);
                return;
            }
            if(Tag.StartsWith("menurace"))
            {
                if(View.GetNode<Control>("FrontierMenuShield").Visible)throw new Exception("combat input blocked");
                GD.Print($"SF_TEST RESUMED hp={player.Creature.CurrentHp} deck={player.Deck.Cards.Count}");
                await Capture("resumed");
                foreach(var foe in state.HittableEnemies.ToArray())await CreatureCmd.Kill(foe,force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag=="vakuu363"){await CheckVakuu(session,state);return;}
            if(Tag=="imbue372"){await CheckImbues(session,state);return;}
            if(Tag.StartsWith("seals")){await CheckSeals(session);return;}
            if(Tag.StartsWith("tactic"))
            {
                await CheckTactic(session,state);
                return;
            }
            if(Tag.StartsWith("foundry"))
            {
                await CheckIndustry(session,state);
                return;
            }
            if(Tag.StartsWith("burrow"))
            {
                await CheckBurrow(session,state);
                return;
            }
            if(Tag.StartsWith("astral"))
            {
                await CheckAstral(session,state);
                return;
            }
            if(Tag.StartsWith("waste"))
            {
                var hero=player.Creature;
                var ctx=new ThrowingPlayerChoiceContext();
                var key=WastePacks[Round];
                var target=state.HittableEnemies.First(c=>c.Monster is WasteMonster w && w.Key==(key=="gun_squad"?"gun_captain":key));
                var unit=(WasteMonster)target.Monster!;
                void Check(bool ok,string msg)
                {
                    if(!ok)throw new Exception(key+" "+msg+" / "+string.Join(",",state.Enemies.Select(c=>c.Name+"="+c.CurrentHp)));
                }
                async Task Next()
                {
                    // These scenarios check several waves before the player acts.
                    if(Round is 1 or 2 or 3)hero.GainBlockInternal(100);
                    int prev=pc.TurnNumber;
                    queue.RequestEnqueue(new EndPlayerTurnAction(player,prev));
                    await Until(()=>pc.TurnNumber>prev && queue.CombatState.ToString()=="PlayPhase",key+" turn",400);
                }
                GD.Print("SF_TEST WASTE START "+key+" "+unit.Announced?.Name);
                Check(session.IsWastes && session.Scale==(Round==10 && Tag.Contains("far") ? 1.99m : 1.15m),"map and distance");
                if(Round==0)
                {
                    var models=G.Get("world").AsGodotDictionary()["native_encounters"].AsGodotDictionary();
                    foreach(var id in G.Call("region").AsGodotDictionary()["trophies"].AsGodotDictionary().Keys)
                        Check(ForestLineup.Resolve(models[id].AsString())!=null,id.AsString());
                    await Next();
                    Check(state.Enemies.Count==4 && unit.Protected,"protected");
                    Check(state.Enemies.All(c=>c.MaxHp==ScaledHp(c.Monster!.MaxInitialHp,session.Scale)),"giant and guards");
                    int hp=target.CurrentHp;
                    await ForestDamage.RelicHit(ctx,hero,target,8,ForestElement.Physical);
                    await PowerCmd.Apply<WeakPower>(ctx,target,2,hero,null);
                    Check(hp==target.CurrentHp && target.HasPower<WeakPower>(),"shield");
                    await PowerCmd.Apply<DoomPower>(ctx,target,hp,hero,null);
                    Check(target.HasPower<DoomPower>() && DoomPower.GetDoomedCreatures([target]).Count==0,"delay execution");
                    await PowerCmd.Remove(target.GetPower<DoomPower>()!);
                    var guards=state.Enemies.Where(c=>c!=target).ToArray();
                    for(int i=0;i<3;i++)
                    {
                        Check(guards[i].HasPower<MinionPower>(),"minion");
                        await CreatureCmd.Kill(guards[i],force:true);
                        Check(unit.Protected==(i<2),"ward count");
                    }
                    await ForestDamage.RelicHit(ctx,hero,target,7,ForestElement.Physical);
                    Check(hp-target.CurrentHp==7,"unshielded");
                }
                if(Round==1)
                {
                    Check(state.Enemies.Count==5,"parts");
                    Check(state.Enemies.All(c=>c.MaxHp==ScaledHp(c.Monster!.MaxInitialHp,session.Scale)),"module health");
                    await Next();
                    Check(state.Enemies.All(c=>c.HasPower<SfDarkSurge>()==(c.Monster is SfSlayModule)),"surge targets");
                    Check(state.Enemies.Where(c=>c.Monster is SfSlayModule).All(c=>((WasteMonster)c.Monster!).Announced?.Hits==3),"triple");
                    await Next();Check(unit.Announced?.Effect=="mend","repair");
                }
                if(Round==2)
                {
                    await Next();await Next();await Next();await Next();
                    Check(state.Enemies.Count==7 && unit.Announced?.Effect=="empower","caps");
                    await CreatureCmd.Damage(ctx,target,target.CurrentHp-5,ValueProp.Unblockable|ValueProp.Unpowered,hero,null,null);
                    Check(unit.Announced?.Effect=="serpent","phase switch");
                    await Next();
                    Check(state.Enemies.Any(c=>c.Monster is SfSchismBloom && c.HasPower<SfMalleable>()) && unit.Announced?.Effect=="bless","flower");
                }
                if(Round==3)
                {
                    var build=state.Enemies.Single(c=>c.Monster is SfBuildingGolem);
                    int hp=build.CurrentHp;
                    await ForestDamage.RelicHit(ctx,hero,build,8,ForestElement.Physical);
                    await PowerCmd.Apply<WeakPower>(ctx,build,2,hero,null);
                    Check(hp==build.CurrentHp && !build.HasPower<WeakPower>(),"assembly immunity");
                    await Next();
                    Check(state.Enemies.Count==4,"two rabbits");
                    await Next();await Next();await Next();
                    var golem=(WasteMonster)build.Monster!;
                    Check(state.Enemies.Count==5 && !build.HasPower<SfAssembly>() && golem.Announced==golem.Spec.Moves[1],"built and wolf");
                    await PowerCmd.Apply<WeakPower>(ctx,build,2,hero,null);
                    Check(build.HasPower<WeakPower>(),"assembly complete");
                    for(int i=0;i<3;i++)await Next();
                    Check(state.Enemies.Count==6 && state.Enemies.Any(c=>c.Monster is SfTaintedBear),"bear wave");
                }
                if(Round==4)
                {
                    await Next();
                    Check(state.Enemies.Count==5,"escort");
                    await CreatureCmd.Kill(state.Enemies.First(c=>c.Monster is SfBoatWisp),force:true);
                    Check(unit.Announced?.Effect=="ferry","interrupt");
                    await Next();Check(state.Enemies.Count==5,"replacement");
                }
                if(Round==5)
                {
                    await Next();
                    foreach(var guard in state.Enemies.Where(c=>c!=target).ToArray())
                    {
                        Check(guard.HasPower<MinionPower>() && guard.HasPower<StrengthPower>() && guard.HasPower<DexterityPower>(),"court buffs");
                        await CreatureCmd.Kill(guard,force:true);
                    }
                    Check(unit.Announced?.Damage>0,"king attack");
                }
                if(Round==6)
                {
                    await CreatureCmd.Kill(target,force:true);
                    Check(state.Enemies.Count==3 && state.Enemies.All(c=>c.GetPowerAmount<StrengthPower>()==4),"captain");
                }
                if(Round==7)Check(state.Enemies.Count==4 && hero.HasPower<WeakPower>() && hero.HasPower<FrailPower>(),"skiff");
                if(Round==8)
                {
                    await Next();Check(state.Enemies.Count==4 && state.Enemies.Count(c=>c.HasPower<MinionPower>())==3,"caller");
                }
                if(Round==9)
                {
                    await Next();await Next();await Next();await Next();
                    Check(state.Enemies.Count==4 && state.Enemies.All(c=>!c.HasPower<MinionPower>()) && hero.HasPower<DoomPower>(),"watch");
                }
                if(Round==10)
                {
                    var skin=target.GetPower<SfMalleable>()!;
                    Check(skin.Amount==3 && skin.Title.GetFormattedText()=="柔韧" && skin.Icon!=null,"malleable");
                    var source=state.CreateCard(ModelDb.Card<WanderStrike>(),player);
                    int Guard(int n)=>ScaledAmount(session,n);
                    async Task Strike(int n,int hits)
                    {
                        await DamageCmd.Attack(n).FromCard(source,null).Targeting(target)
                            .WithNoAttackerAnim().WithHitCount(hits).Execute(ctx);
                    }
                    int hp=target.CurrentHp;
                    await Strike(4,3);
                    Check(hp-target.CurrentHp==12 && target.Block==Guard(3)+Guard(4)+Guard(5) && skin.Amount==6,"three hits before reactive block");
                    int guard=target.Block;
                    await Strike(2,1);
                    Check(target.Block==guard-2 && skin.Amount==6,"next attack uses existing block");
                    await CreatureCmd.LoseBlock(ctx,target,target.Block,hero);
                    target.GainBlockInternal(5);
                    await Strike(4,3);
                    Check(hp-target.CurrentHp==19 && target.Block==Guard(6)+Guard(7) && skin.Amount==8,"one absorbed, two unblocked");
                    await CreatureCmd.LoseBlock(ctx,target,target.Block,hero);
                    await CreatureCmd.Damage(ctx,target,1,ValueProp.Unpowered,hero,null,null);
                    Check(target.Block==0 && skin.Amount==8,"non-attack");
                    await ForestDamage.RelicHit(ctx,hero,target,6,ForestElement.Physical);
                    Check(target.Block==Guard(8) && skin.Amount==9,"single relic");
                    await CreatureCmd.LoseBlock(ctx,target,target.Block,hero);
                    hp=target.CurrentHp;
                    await ForestDamage.RelicHit(ctx,hero,target,8,ForestElement.Wind,hits:2);
                    Check(hp-target.CurrentHp==16 && target.Block==Guard(9)+Guard(10) && skin.Amount==11,"two arrows before reactive block");
                    await skin.BeforeSideTurnStart(ctx,target.Side,[target],state);
                    Check(skin.Amount==3,"reset");
                    var move=unit.Spec.Moves.First();
                    Check(move is {Damage:8,Hits:3,Element:"poison"},"bite");
                    hero.GainBlockInternal(300);
                    var act=HarmonyLib.AccessTools.Method(typeof(ForestMonster),"Act");
                    for(int layers=0;layers<=2;layers+=2)
                    {
                        if(layers>0)await PowerCmd.Apply<SfImmuneWeakness>(ctx,hero,layers,target,null);
                        int before=hero.Block;
                        await (Task)act.Invoke(unit,[move,new[]{hero}])!;
                        int expected=(int)(session.Scale*8*(1m+layers*.2m));
                        GD.Print($"SF_TEST BLOOM scale={session.Scale} weakness={layers} damage={before-hero.Block} expected={expected}x3");
                        Check(before-hero.Block==expected*3,"damage scale applied once");
                    }
                    await CreatureCmd.LoseBlock(ctx,target,target.Block,hero);
                    await Strike(target.CurrentHp-1,2);
                    Check(target.IsDead && target.Block==0,"no block after lethal sequence");
                }
                if(Round==11)
                {
                    await Next();Check(state.Enemies.Count==3 && state.Enemies.All(c=>!c.HasPower<MinionPower>()),"independent");
                }
                if(Round==12)
                {
                    int hp=hero.CurrentHp;
                    const int hit=3, hits=3;
                    int shield=ScaledAmount(session,hit)+1;
                    int loss=ScaledAmount(session,hit)*hits-shield;
                    await CreatureCmd.GainBlock(hero,shield,ValueProp.Unpowered,null);
                    await DamageCmd.Attack(hit).FromMonster(unit).WithHitCount(hits).WithNoAttackerAnim().Execute(null);
                    Check(hp-hero.CurrentHp==loss && hero.GetPowerAmount<DoomPower>()==loss &&
                        hero.GetPowerAmount<SfBlind>()==hits-1 && hero.GetPowerAmount<DexterityPower>()==1-hits,"triple tags");
                }
                if(Round==13)Check(player.Potions.Count()==12 && player.Relics.Count()==12,"inventory");
                if(Round==14)
                {
                    for(int i=0;i<6;i++)
                    {
                        Check(session.ClickRelic(i),"click "+i);
                        await Until(()=>session.GearLocked(i),"item");
                        await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                    }
                    Check(hero.HasPower<SfDarkSurge>() && hero.Block>0 && target.HasPower<SfImmuneWeakness>(),"effects");
                }
                if(Round==15)Check(hero.HasPower<VigorPower>() && hero.HasPower<ArtifactPower>() && target.HasPower<DoomPower>(),"passive");
                GD.Print("SF_TEST WASTE PASS "+key);
                if(Round is 2 or 3)await CreatureCmd.Kill(target,force:true);
                else await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag.StartsWith("harbor"))
            {
                var hero=player.Creature;
                var target=state.HittableEnemies.First();
                if(!session.IsHarbor || state.HittableEnemies.Count!=new[]{1,1,4,3,4,2,1,1}[Round])
                    throw new Exception("harbor encounter count "+state.HittableEnemies.Count);
                GD.Print("SF_TEST HARBOR "+HarborPacks[Round]+" "+string.Join(",",state.HittableEnemies.Select(e=>e.Name)));
                await Capture("harbor-"+Round);
                var models=G.Get("world").AsGodotDictionary()["native_encounters"].AsGodotDictionary();
                foreach(var key in G.Call("region").AsGodotDictionary()["trophies"].AsGodotDictionary().Keys)
                {
                    var scene=models[key].AsString();
                    var encounter=ForestLineup.Resolve(scene) ?? ModelDb.AllEncounters.First(e=>e.GetType().Name==scene);
                    if(!encounter.AllPossibleMonsters.Any())throw new Exception("empty "+scene);
                }
                if(Round==5)
                {
                    var ctx=new ThrowingPlayerChoiceContext();
                    await CreatureCmd.GainBlock(hero,4,ValueProp.Unpowered,null);
                    queue.RequestEnqueue(new UsePotionAction(player.Potions.First(),hero,true));
                    await Until(()=>player.Potions.Count()==2,"fortify");
                    await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                    if (hero.Block!=20)throw new Exception("fortify upgrade "+hero.Block);
                    // Bypass interactive selection for the other two bottles.
                    var oldEnergy=pc.Energy;
                    int oldCards=hand.Count;
                    foreach(var item in player.Potions.ToArray())
                        await MegaCrit.Sts2.Core.Hooks.Hook.AfterPotionUsed(state.RunState,state,item,hero);
                    if(pc.Energy!=oldEnergy+1 || hand.Count!=oldCards+3)throw new Exception("potion bonuses");
                    // The native spinner's first intent is not an attack. Classify
                    // an explicit attack without rewriting its move graph.
                    await DamageCmd.Attack(21).FromMonster(target.Monster!).WithNoAttackerAnim().Execute(null);
                    if(hero.GetPowerAmount<SfWet>()!=1)throw new Exception("native water strike");
                    GD.Print("SF_TEST HARBOR POTIONS PASS");
                }
                if(Round==6)
                {
                    for(int i=0;i<6;i++)
                    {
                        if(!session.ClickRelic(i))throw new Exception("activate "+i);
                        await Until(()=>session.GearLeft(i)==0,"active "+i);
                        await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                        if(session.ClickRelic(i))throw new Exception("repeat activation");
                    }
                    if(target.GetPowerAmount<SfWet>()!=4 || target.GetPowerAmount<SfBlind>()!=4)
                        throw new Exception("active stacks "+target.GetPowerAmount<SfWet>()+"/"+target.GetPowerAmount<SfBlind>());
                    GD.Print("SF_TEST HARBOR ACTIVE PASS");
                }
                if(Round==7)
                {
                    if(hero.Block!=7 || hero.GetPowerAmount<ThornsPower>()!=2 ||
                       target.GetPowerAmount<SfBlind>()!=1 || target.GetPowerAmount<SfWet>()!=2)
                        throw new Exception("passive opening state");
                    for(int i=0;i<12;i++)if(session.ClickRelic(i))throw new Exception("passive activated");
                    for(int i=0;i<2;i++)
                    {
                        int turn=pc.TurnNumber;
                        queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                        await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","passive turn",300);
                        await Delay(.3);
                        GD.Print($"SF_TEST PASSIVES turn={pc.TurnNumber} block={hero.Block} cards={hand.Count} energy={pc.Energy} blind={hero.GetPowerAmount<SfBlind>()}");
                        if(hand.Count!=6 || (i==1 && pc.Energy!=4))throw new Exception("turn bonuses");
                    }
                    GD.Print("SF_TEST HARBOR PASSIVE PASS");
                }
                if(Round==0)
                {
                    var ctx=new ThrowingPlayerChoiceContext();
                    if(target.GetPowerAmount<SfWet>()!=2 || target.GetPowerAmount<SfBlind>()!=1 ||
                        !session.GearLocked(0) || !session.GearLocked(1) || session.GearLocked(2))
                        throw new Exception("passive slots "+target.GetPowerAmount<SfWet>()+" / "+target.GetPowerAmount<SfBlind>());
                    if(!session.ClickRelic(2))throw new Exception("rotor click");
                    await Until(()=>target.GetPowerAmount<SfBlind>()==2,"dual strike");
                    await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                    if(target.GetPowerAmount<SfWet>()!=3)throw new Exception("water stacks");
                    await CreatureCmd.GainBlock(target,11,ValueProp.Unpowered,null);
                    if(target.Block!=6 || target.GetPowerAmount<SfWet>()!=0)throw new Exception("11 x .55 "+target.Block);
                    int before=hero.CurrentHp;
                    await CreatureCmd.GainBlock(hero,4,ValueProp.Unpowered,null);
                    await DamageCmd.Attack(6).FromMonster(target.Monster!).WithHitCount(3).WithNoAttackerAnim().Execute(null);
                    if(before-hero.CurrentHp!=8 || hero.GetPowerAmount<SfWet>()!=2 || target.GetPowerAmount<SfBlind>()!=0)
                        throw new Exception($"three strikes lost={before-hero.CurrentHp} wet={hero.GetPowerAmount<SfWet>()} blind={target.GetPowerAmount<SfBlind>()}");
                    await CreatureCmd.GainBlock(hero,11,ValueProp.Unpowered,null);
                    if(hero.Block!=7 || hero.GetPowerAmount<SfWet>()!=0)throw new Exception("hero wet");
                    await PowerCmd.Apply<SfWet>(ctx,hero,8,target,null);
                    await CreatureCmd.GainBlock(hero,9,ValueProp.Move,null);
                    if(hero.Block!=7 || hero.GetPowerAmount<SfWet>()!=0)throw new Exception("zero clamp");
                    GD.Print("SF_TEST HARBOR ELEMENTS PASS");
                }
                if(Round==1)
                {
                    async Task EndTurn()
                    {
                        int previous=pc.TurnNumber;
                        queue.RequestEnqueue(new EndPlayerTurnAction(player,previous));
                        await Until(()=>pc.TurnNumber>previous && queue.CombatState.ToString()=="PlayPhase","jiao turn",300);
                    }
                    await EndTurn();
                    var child=state.HittableEnemies.Single(c=>c.Monster is SfJiaoPup);
                    if(child.GetPower<MinionPower>()==null)throw new Exception("pup is not a minion");
                    await CreatureCmd.Kill(child,force:true);
                    await EndTurn();
                    await EndTurn();
                    if(!state.HittableEnemies.Any(c=>c.Monster is SfJiaoPup && c!=child && c.GetPower<MinionPower>()!=null))
                        throw new Exception("missing replacement");
                    GD.Print("SF_TEST HARBOR RESUMMON PASS");
                }
                if(Round==4 && (player.Potions.Count()!=12 || player.Relics.Count()!=12))
                    throw new Exception("harbor native inventory");
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag.StartsWith("oath"))
            {
                var str=player.Creature.GetPowerAmount<StrengthPower>();
                GD.Print($"SF_TEST OATH hand={hand.Count} energy={pc.Energy} block={player.Creature.Block} str={str}");
                if(hand.Count!=7 || pc.Energy!=4 || player.Creature.Block!=10 || str!=5)
                    throw new Exception("native blessings");
                if(Tag.Contains("wide"))
                {
                    var tray=View.GetTree().Root.FindChild("ExpeditionRelicScroll",true,false) as ScrollContainer;
                    var high=tray?.FindChild("Gear_34",true,false) as Button;
                    if(tray==null || high==null || high.Disabled)throw new Exception("missing overflow tray");
                    tray.ScrollHorizontal=10000;
                    await Delay(.4);
                    if(!tray.GetGlobalRect().HasPoint(high.GetGlobalRect().GetCenter()))throw new Exception("scroll to last relic");
                    for(int left=1;left>=0;left--)
                    {
                        if(!session.ClickRelic(34))throw new Exception("high activation");
                        await Until(()=>session.GearLeft(34)==left,"high activation receipt");
                    }
                    if(session.ClickRelic(34) || session.GearLocked(3) || session.GearLocked(10))
                        throw new Exception("cross-slot lock");
                    GD.Print("SF_TEST OVERFLOW ACTIVE PASS");
                }
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag.StartsWith("relicscan"))
            {
                await RelicProbe.Run(player,state.HittableEnemies.Single(),Tag[^1]-'0');
                View.GetTree().Quit();
                return;
            }
            if(Tag=="wingcheck")
            {
                int turn=pc.TurnNumber;
                var hero=player.Creature;
                var ctx=new ThrowingPlayerChoiceContext();
                await PowerCmd.Apply<SfOverflow>(ctx,hero,1,state.HittableEnemies.Single(),null);
                queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","wing turn",480);
                GD.Print($"SF_TEST CENSER block={hero.Block}");
                if(hero.Block!=10 || hero.HasPower<SfOverflow>())throw new Exception("overflow at turn start");
                GD.Print("SF_TEST CENSER PASS");
                View.GetTree().Quit();
                return;
            }
            if(Tag=="bowcheck")
            {
                var actor=player.Creature;
                var foe=state.HittableEnemies.Single();
                var context=new ThrowingPlayerChoiceContext();
                await PowerCmd.Apply<VulnerablePower>(context,foe,2,actor,null);
                if(actor.GetPowerAmount<StrengthPower>()<3 || foe.GetPowerAmount<VulnerablePower>()!=2)throw new Exception("setup");
                async Task Fire(int slot,int expected)
                {
                    int before=foe.CurrentHp;
                    if(!session.ClickRelic(slot))throw new Exception("bow activation");
                    await Until(()=>session.GearLeft(slot)==0 && foe.CurrentHp<before,"fire");
                    await Delay(1.6);
                    int loss=before-foe.CurrentHp;
                    GD.Print($"SF_TEST RELIC {slot} str={actor.GetPowerAmount<StrengthPower>()} vuln={foe.GetPowerAmount<VulnerablePower>()} expected={expected} actual={loss}");
                    if(loss!=expected || session.ClickRelic(slot))throw new Exception("fixed damage, one activation");
                }
                await Fire(0,16);
                if(foe.GetPowerAmount<SfWindRecovery>()!=2)throw new Exception($"two wind marks got {foe.GetPowerAmount<SfWindRecovery>()}, dex={foe.GetPowerAmount<DexterityPower>()}");
                await Fire(2,16);
                if(foe.GetPowerAmount<PoisonPower>()!=2)throw new Exception("two venom marks");
                await PowerCmd.Apply<SfSway>(context,foe,5,actor,null);
                await CreatureCmd.GainBlock(foe,14,ValueProp.Unpowered,null);
                await Fire(3,14);
                if(foe.GetPowerAmount<SfWindRecovery>()!=3 || foe.Block!=0)throw new Exception("Sway and block");
                GD.Print("SF_TEST RELIC DAMAGE PASS");
                View.GetTree().Quit();
                return;
            }
            if(Tag.StartsWith("gear"))
            {
                await Delay(1.35);
                var hero=player.Creature;
                var target=state.HittableEnemies.First();
                var initialHp=target.CurrentHp;
                var energy=pc.Energy;
                var root=View.GetTree().Root;
                async Task Press(Control btn)
                {
                    var point=btn.GetGlobalTransformWithCanvas()*(btn.Size*.5f);
                    var pos=View.Get("book").As<Control>().GetGlobalTransformWithCanvas().AffineInverse()*point;
                    GD.Print($"SF_TEST click {btn.Name} at {pos} visible {btn.IsVisibleInTree()}");
                    await Click(pos.X,pos.Y);
                    await Delay(.24);
                }
                int[] batteries=Tag.Contains("wind") ? [0,1] : [0,2,3,5,7];
                if(Round>0)
                {
                    int expected=Round-1;
                    foreach(var i in batteries)
                    {
                        if(session.GearLeft(i)!=expected || session.ClickRelic(i)!=(expected>0))
                            throw new Exception("wrong recharge "+Round+"/"+i);
                        if(expected>0)await Delay(.6);
                    }
                    if(!session.ClickRelic(1))throw new Exception("normal relic did not reset");
                    await Delay(1.6);
                    GD.Print("SF_TEST CYCLE "+Round+" PASS");
                    await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                    await CombatManager.Instance.CheckWinCondition();
                    return;
                }
                var first=root.FindChild("Gear_0",true,false) as Button;
                GD.Print($"SF_TEST gear {session.GearState()} {first} enemy {initialHp}");
                await Capture("gear26");
                if(first==null)throw new Exception("no tray");
                var map=root.FindChildren("*","",true,false).OfType<MegaCrit.Sts2.Core.Nodes.TopBar.NTopBarMapButton>().First(b=>b.IsVisibleInTree());
                await Press(map);
                var plot=View.Get("battle_chart").As<Control>();
                if(plot==null)throw new Exception("map did not open");
                await Capture("chart26");
                await Click(1300,765);
                await Delay(.25);
                if(View.Get("battle_chart").VariantType!=Variant.Type.Nil || Stage!="battle")throw new Exception("map did not close");
                for(int i=0;i<(Tag.Contains("wind")?10:9);i++)
                {
                    if(i==0)await Press(first);
                    else if(!session.ClickRelic(i))throw new Exception("cannot use "+i);
                    await Delay(.63);
                    int expected=batteries.Contains(i) ? (i==7?2:1) : 0;
                    await Until(()=>session.GearLeft(i)==expected,"first use "+i);
                    if(expected==0 && session.ClickRelic(i))throw new Exception("reused "+i);
                    GD.Print($"SF_TEST charge {i} mask={session.GearState()} hp={hero.CurrentHp} block={hero.Block} energy={pc.Energy} foe={target.CurrentHp}");
                }
                await Delay(1.2);
                if (Tag.Contains("wind"))
                {
                    if (hero.CurrentHp!=37 || hero.GetPowerAmount<DexterityPower>()!=1 || pc.Energy!=energy+2 ||
                        hero.GetPowerAmount<SfImbuePower>()!=1 || target.GetPowerAmount<SfSway>()!=2 ||
                        target.GetPowerAmount<PoisonPower>()<6 || target.CurrentHp>initialHp-50)
                        throw new Exception("element effects");
                }
                else if(hero.CurrentHp!=38 || hero.Block<19 || pc.Energy!=energy+1 ||
                    hero.GetPowerAmount<ThornsPower>()!=2 || hero.GetPowerAmount<StrengthPower>()!=2 ||
                    hero.GetPowerAmount<DexterityPower>()!=1 || target.GetPowerAmount<WeakPower>()!=1 ||
                    target.GetPowerAmount<VulnerablePower>()!=1 || target.CurrentHp>initialHp-23 || session.ClickRelic(9))
                    throw new Exception("forest effects");
                await Capture("gearLeft27");
                foreach(int i in batteries)
                {
                    for(int left=session.GearLeft(i)-1;left>=0;left--)
                    {
                        if(!session.ClickRelic(i))throw new Exception("second activation "+i);
                        await Until(()=>session.GearLeft(i)==left,"partial charge "+i);
                        await Delay(.55);
                    }
                    if(session.ClickRelic(i))throw new Exception("exhausted "+i);
                }
                await Delay(1.2);
                if(Tag.Contains("wind") ? hero.CurrentHp!=39 || hero.GetPowerAmount<DexterityPower>()!=2 || pc.Energy!=energy+3 :
                    hero.CurrentHp!=41 || hero.GetPowerAmount<DexterityPower>()!=2 || hero.GetPowerAmount<StrengthPower>()!=4 ||
                    pc.Energy!=energy+2 || hero.Block<38 || pc.Hand.Cards.Count!=9)
                    throw new Exception("charge effects");
                await Capture("gearUsed26");
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Tag.StartsWith("tide"))
            {
                var tide=View.Get("tide").AsGodotObject();
                var target=state.HittableEnemies.Single();
                if(target.Monster is not SfFirstTide || target.CurrentHp!=35 || player.Creature.CurrentHp!=60)
                    throw new Exception("wrong opening party");
                await Capture("tide-start");
                if((Tag.Contains("retry") || Tag.Contains("quit")) && Round++==0)
                {
                    if(Tag.Contains("quit"))await NGame.Instance!.ReturnToMainMenu();
                    else await CreatureCmd.Kill(player.Creature,true);
                    return;
                }
                for(int turn=0;turn<8;turn++)
                {
                    var n=pc.TurnNumber;
                    while(pc.Energy>0)
                    {
                        var next=hand.FirstOrDefault(c=>c is CrushingSweep or WanderStrike);
                        if(next==null)break;
                        bool lethal=target.CurrentHp<=(next is CrushingSweep ? 7 : 6);
                        GD.Print($"SF_TEST TIDE round={n} hp={target.CurrentHp} playing {next.Title}");
                        queue.RequestEnqueue(new PlayCardAction(next,next is WanderStrike?target:null));
                        if(lethal)
                        {
                            await Until(()=>target.CurrentHp==9999,"resurrection");
                            if(target.MaxHp!=9999 || session.Counterstroke)throw new Exception("resurrection hp");
                            GD.Print($"SF_TEST RISE {target.CurrentHp}/{target.MaxHp}");
                            await Delay(.9);
                            if(target.Monster.NextMove.Id!="UNDERTOW_MOVE")throw new Exception("old intent after revival");
                            await Capture("tide-rise");
                            await Until(()=>tide.Get("page").AsInt32()==0,"struck down");
                            if(!player.Creature.IsDead || !session.Counterstroke)throw new Exception("target survived");
                            await Delay(.5);
                            await Capture("tide-defeat");
                            await Click(1160,668);
                            await Until(()=>tide.Get("page").AsInt32()==1,"promise");
                            await Capture("tide-vow");
                            await Click(1160,668);
                            return;
                        }
                        await Until(()=>!hand.Contains(next),"strike");
                        await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                        await Delay(.25);
                    }
                    queue.RequestEnqueue(new EndPlayerTurnAction(player,n));
                    await Until(()=>pc.TurnNumber>n && queue.CombatState.ToString()=="PlayPhase","next draw");
                    await Delay(.42);
                }
                throw new Exception("prologue too long");
            }
            var card = hand.First();
            GD.Print($"SF_TEST turn {pc.TurnNumber} hand {hand.Count} {card.Id} {card.Rarity} " +
                string.Join(",", card.DynamicVars.Select(x => $"{x.Key}={x.Value.BaseValue}")) + $" block {player.Creature.Block}");
            if(Tag.StartsWith("tierplay"))
            {
                var target=state.HittableEnemies.Single();
                var hero=player.Creature;
                async Task Play(string id,bool aim=false)
                {
                    var item=hand.Single(c=>c.GetType().Name==id);
                    GD.Print($"SF_TEST BEFORE {id} energy={pc.Energy} block={hero.Block} hp={target.CurrentHp}");
                    queue.RequestEnqueue(new PlayCardAction(item,aim?target:null));
                    await Until(()=>!hand.Contains(item),id);
                    await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                    await Delay(.27);
                }
                if(Tag.Contains("top"))
                {
                    for(int n=0;n<6;n++)
                    {
                        var extra=state.CreateCard(ModelDb.Card<WanderDefend>(),player);
                        await CardPileCmd.AddGeneratedCardToCombat(extra,MegaCrit.Sts2.Core.Entities.Cards.PileType.Draw,player);
                    }
                    await Play("Havoc");
                    if(pc.DrawPile.Cards.Count!=2)throw new Exception("Havoc count "+pc.DrawPile.Cards.Count);
                    pc.Energy=1;
                    await Play("Cascade");
                    if(pc.DrawPile.Cards.Count!=1)throw new Exception("Cascade native X");
                    pc.Energy=1;
                    await Play("Malaise",true);
                    if(target.GetPower<WeakPower>()?.Amount!=1)throw new Exception("Malaise native X");
                    pc.Energy=2;
                    await Play("DeadlyPoison",true);
                    if(target.GetPower<PoisonPower>()?.Amount!=17)throw new Exception("poison");
                }
                else
                {
                    await PlayerCmd.GainEnergy(10,player);
                    int hp=target.CurrentHp;
                    await Play("Anger",true);
                    if(hp-target.CurrentHp!=16)throw new Exception("anger "+(hp-target.CurrentHp));
                    await Play("Colossus");
                    if(hero.GetPower<ColossusPower>()?.DynamicVars["DamageDecrease"].BaseValue!=.1m)throw new Exception("reduction");
                    hp=target.CurrentHp;
                    int expected=(hero.Block+6)*2;
                    await Play("BodySlam",true);
                    if(hp-target.CurrentHp!=expected)throw new Exception($"slam {hp-target.CurrentHp} vs {expected}");
                    await Play("Aggression");
                    if(hero.GetPower<AggressionPower>()?.Amount!=2)throw new Exception("retrieve count");
                    await Play("CrimsonMantle");
                    if(hero.GetPower<CrimsonMantlePower>()?.DynamicVars["SelfDamage"].BaseValue!=2)throw new Exception("mantle");
                }
                GD.Print("SF_TEST TIER EFFECTS PASS");
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag.StartsWith("essence"))
            {
                var hero=player.Creature;
                var target=state.HittableEnemies.First();
                var ctx=new MegaCrit.Sts2.Core.GameActions.Multiplayer.ThrowingPlayerChoiceContext();
                var count=new[]{1,3,2,2,2,2,2,1,1,1,2}[Round];
                GD.Print($"SF_TEST PACK {Packs[Round]} {string.Join(",",state.HittableEnemies.Select(c=>c.Name+" "+c.MaxHp))}");
                if (state.HittableEnemies.Count!=count || player.Potions.First()!.DynamicVars.Single().Value.BaseValue!=21)
                    throw new Exception("formation or upgraded potion");
                await PlayerCmd.GainEnergy(15,player);
                async Task Use<T>(bool aimed=false) where T:CardModel
                {
                    var next=hand.Single(c=>c is T);
                    queue.RequestEnqueue(new PlayCardAction(next,aimed?target:null));
                    await Until(()=>!hand.Contains(next),next.Title);
                    await RunManager.Instance.ActionExecutor.FinishedExecutingActions();
                    await Delay(.25);
                }
                async Task End()
                {
                    var turn=pc.TurnNumber;
                    queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                    await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","forest turn",300);
                    await Delay(.32);
                }
                if(Round==0)
                {
                    await Delay(1.6);
                    await Capture("essence18hand");
                    await Use<SfImbue>();
                    await Use<SfGust>(true);
                    await Delay(.75);
                    GD.Print($"SF_TEST GUST hp={target.CurrentHp} sway={target.GetPowerAmount<SfSway>()} imbue={hero.GetPowerAmount<SfImbuePower>()} dex={target.GetPowerAmount<DexterityPower>()}");
                    if (target.GetPowerAmount<SfSway>()!=4 || hero.GetPowerAmount<SfImbuePower>()!=3 ||
                        target.GetPowerAmount<DexterityPower>()!=-6 || target.GetPowerAmount<SfWindRecovery>()!=6 ||
                        target.MaxHp-target.CurrentHp!=30) throw new Exception("three wind hits plus three wind riders");
                    await Use<SfMastery>();
                    int beforeStrike=target.CurrentHp;
                    await Use<WanderStrike>(true);
                    if (beforeStrike-target.CurrentHp!=15 || target.GetPowerAmount<SfWindRecovery>()!=7)
                        throw new Exception("physical to poison (+45%) plus one wind rider");
                    await Use<SfBarrier>();
                    if (target.GetPowerAmount<PoisonPower>()!=1 || hero.GetPowerAmount<SfMasteryPower>()!=45 ||
                        hero.GetPowerAmount<SfBarrierPower>()!=1) throw new Exception("mastery and barrier");
                    var hp=hero.CurrentHp;
                    await PowerCmd.Apply<PoisonPower>(ctx,hero,6,target,null);
                    await hero.GetPower<PoisonPower>()!.Trigger();
                    if (hero.CurrentHp!=hp || hero.GetPowerAmount<PoisonPower>()!=5) throw new Exception("protected poison tick");
                    await PowerCmd.Remove(hero.GetPower<PoisonPower>());
                    await CreatureCmd.Damage(ctx,hero,20,ValueProp.Unpowered,target,null,null);
                    if(hero.CurrentHp!=hp-2)throw new Exception("barrier must not stop physical damage");
                    await Capture("essence18powers");
                    await End();
                    if (target.GetPowerAmount<SfSway>()!=3 || hero.GetPowerAmount<SfBarrierPower>()!=0 ||
                        state.Enemies.Count(c=>c.Monster is SfSapling)!=4) throw new Exception("summons, decay, barrier expiry");
                    var trees=state.Enemies.Where(c=>c.Monster is SfSapling).ToArray();
                    if (Math.Abs(NCombatRoom.Instance!.GetCreatureNode(trees[0])!.GlobalPosition.X-
                                 NCombatRoom.Instance.GetCreatureNode(trees[1])!.GlobalPosition.X)<150)
                        throw new Exception("overlapping tree slots");
                    await Delay(1.1);
                    await Capture("essence18trees");
                }
                if (Round==1)
                {
                    await Delay(1.8);
                    await Capture("essence18marsh");
                    await Use<SfSac>();
                    await Use<SfFangs>(true);
                    await Use<SfCoat>(true);
                    await Use<SfCloud>();
                    await Use<SfStep>();
                    if (hero.GetPowerAmount<SfSacPower>()!=4 || target.GetPowerAmount<PoisonPower>()!=10)
                        throw new Exception("poison deck");
                    await End();
                    var widow=state.Enemies.Single(c=>c.Monster is SfWidow);
                    await PowerCmd.Apply<StrengthPower>(ctx,widow,3,widow,null);
                    if (widow.GetPowerAmount<SfConcentrate>()!=1) throw new Exception("venom strength stacks");
                }
                if (Round==2)
                {
                    await Use<SfChime>();
                    await Use<SfGale>();
                    await Use<SfDust>(true);
                    await Use<SfSickle>(true);
                    await Use<SfTempest>();
                    if (hero.GetPowerAmount<SfChimePower>()!=4 || hero.Block<20) throw new Exception("wind powers");
                    await End();
                    if (state.Enemies.Any(c=>c.GetPowerAmount<SfSway>()<2)) throw new Exception("gale");
                }
                if(Round==5 && state.Enemies.Any(c=>c.GetPowerAmount<StrengthPower>()!=1))throw new Exception("mawler strength");
                if(Round==10)
                {
                    await End();
                    var fruit=state.Enemies.Single(c=>c.Monster?.GetType().Name=="SnappingJaxfruit");
                    if(fruit.GetPowerAmount<StrengthPower>()!=3)throw new Exception("native strength");
                }
                if(Round is 8 or 9)
                {
                    await End();
                    if(target.GetPowerAmount<DexterityPower>()!=2)throw new Exception("dexterity");
                }
                GD.Print("SF_TEST ELEMENT PASS "+Packs[Round]);
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag.StartsWith("vantom"))
            {
                var target=state.HittableEnemies.Single();
                var id=Data["enemy"].AsGodotDictionary()["id"].AsString();
                var expected=Math.Round(173m*session.Scale,MidpointRounding.AwayFromZero);
                if(id!="vantom" || target.Monster!.GetType().Name!="Vantom" || target.MaxHp!=expected || session.Scale>2m)
                    throw new Exception("bog boss roster or scaling");
                GD.Print($"SF_TEST VANTOM name={target.Name} hp={target.MaxHp} scale={session.Scale}");
                if(Tag.Contains("img")) {await Delay(1.7); await Capture("vantom17");}
                var turn=pc.TurnNumber;
                queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","Vantom turn");
                await CreatureCmd.Kill(target,force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag=="gifts334")
            {
                var probePlayer=session.Player!;
                var marks=probePlayer.Deck.Cards.Count(c=>c.Enchantment!=null);
                if(marks<10 || !probePlayer.Deck.Cards.Any(c=>c.GetType().Name=="Whistle") ||
                    !probePlayer.Relics.Any(r=>r.Id.Entry=="IRON_CLUB"))throw new Exception("Ancient activation, marks "+marks);
                GD.Print($"SF_TEST GIFTS PASS models=95 marks={marks}");
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag.StartsWith("ancient"))
            {
                await Delay(1.5);
                await Capture("invBattle");
                if(hand.Any(c=>c.Rarity.ToString()!="Ancient"))throw new Exception("mythic combat rarity");
                GD.Print("SF_TEST ANCIENT PASS");
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Tag.StartsWith("quest"))
            {
                var ally=session.Escort ?? throw new Exception("missing escort");
                if(state.Enemies.Count!=3 || state.Enemies.Any(e=>!e.Monster!.GetType().Name.EndsWith("RubyRaider")))throw new Exception("enemy pool");
                if(Tag.Contains("natural"))
                {
                    // This path uses only the new character's starting deck and fire potion.
                    for(int n=0;n<14 && EngineSession.Current==session;n++)
                    {
                        var turn=pc.TurnNumber;
                        await Until(()=>CombatManager.Instance.IsPlayerReadyToEndTurn(ally) || EngineSession.Current!=session,"auto",230);
                        if(EngineSession.Current!=session || !state.HittableEnemies.Any())return;
                        if(n==0)
                        {
                            await Capture("qbattle");
                            var bottle=player.Potions.First(x=>x.Id.Entry=="FIRE_POTION");
                            queue.RequestEnqueue(new UsePotionAction(bottle,state.HittableEnemies.MinBy(c=>c.CurrentHp),true));
                            await Until(()=>!player.Potions.Contains(bottle),"fire");
                            await Delay(.5);
                        }
                        foreach(var c in pc.Hand.Cards.OrderBy(c=>c switch {WayfarerElixir=>0, CrushingSweep=>1, WanderDefend when player.Creature.Block<5=>2, WanderStrike=>3,_=>4}).ToArray())
                        {
                            if(EngineSession.Current!=session || !state.HittableEnemies.Any())return;
                            var t=c is WanderStrike ? state.HittableEnemies.MinBy(e=>e.CurrentHp+e.Block) : null;
                            if(!c.CanPlayTargeting(t))continue;
                            queue.RequestEnqueue(new PlayCardAction(c,t));
                            await Until(()=>!pc.Hand.Cards.Contains(c) || EngineSession.Current!=session,"play");
                            await Delay(.5);
                        }
                        if(!state.HittableEnemies.Any() || EngineSession.Current!=session)return;
                        GD.Print($"SF_TEST natural turn={turn} hp={player.Creature.CurrentHp} foes={state.HittableEnemies.Count}");
                        queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                        await Until(()=>EngineSession.Current!=session || (pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase"),"natural turn",320);
                    }
                    return;
                }
                for(int n=0;n<2;n++)
                {
                    var turn=pc.TurnNumber;
                    await Until(()=>CombatManager.Instance.IsPlayerReadyToEndTurn(ally),"escort turn");
                    var ap=ally.PlayerCombatState!;
                    GD.Print($"SF_TEST AI turn={turn} block={ally.Creature.Block} hp={ally.Creature.CurrentHp} used={string.Join(",",ap.DiscardPile.Cards.Select(c=>c.Id))}");
                    if(ap.DiscardPile.Cards.Count!=3 || ap.Energy!=0 || ally.Creature.Block<=0 ||
                        ap.DiscardPile.Cards.Count(c=>c.Id.Entry=="DEFEND_IRONCLAD")!=2 ||
                        ap.DiscardPile.Cards.Count(c=>c.Id.Entry=="BREAKTHROUGH")!=1)throw new Exception("escort action mismatch");
                    if(n==1)break;
                    await Capture("qbattle");
                    queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                    await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","second turn",250);
                }
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Tag.StartsWith("hearth"))
            {
                bool Bound(CardModel c)=>c.Keywords.Contains(ExpeditionKeywords.Hearthward);
                var deck=player.Deck.Cards;
                var gift=deck.First(c=>c is WanderDefend && Bound(c));
                var ordinary=deck.Single(c=>c is WanderDefend && !Bound(c));
                var info=gift.GetDescriptionForPile(MegaCrit.Sts2.Core.Entities.Cards.PileType.Deck);
                GD.Print($"SF_TEST HEARTH text={info.Replace("\n"," ")} keyword={ExpeditionKeywords.Hearthward} protected={deck.Count(Bound)}");
                if (deck.Count(Bound)!=19 || !Bound(deck.Single(c=>c is FeralBite)) ||
                    !info.Contains("归火") || !gift.HoverTips.OfType<MegaCrit.Sts2.Core.HoverTips.HoverTip>().Any(t=>t.Title=="归火" && t.Description.Contains("阵亡")) ||
                    ordinary.GetDescriptionForPile(MegaCrit.Sts2.Core.Entities.Cards.PileType.Deck).Contains("归火") ||
                    hand.Count(Bound)<4) throw new Exception("native keyword");
                await CreatureCmd.Kill(player.Creature,force:true);
                return;
            }
            if (Tag.StartsWith("wander"))
            {
                var body=NCombatRoom.Instance!.GetCreatureNode(player.Creature)!.Visuals.Body;
                if (!MegaCrit.Sts2.Core.Helpers.AscensionHelper.GetPortraitHoverTip(session.State!).Title!.Contains("游荡者"))throw new Exception("portrait title");
                if (!body.HasMethod("perform") || player.Creature.Name!="游荡者")throw new Exception("player model");
                if (hand.Any(c=>c.Pool.IsColorless || (c is FeralBite ? c.Pool is not BeastPool : c.Pool is not WandererPool)))
                    throw new Exception("card origins: "+string.Join(",",hand.Select(c=>c.Pool.Title)));
                if (Tag.Contains("img"))
                {
                    await Delay(1.9);
                    GD.Print($"SF_TEST wanderer art {View.GetViewport().GetTexture().GetImage().SavePng("user://wander.png")}");
                    var target=state.HittableEnemies.Single();
                    var hp=target.CurrentHp;
                    var strike=hand.Single(c=>session.Cards[c].Id=="WanderStrike");
                    queue.RequestEnqueue(new PlayCardAction(strike,target));
                    await Until(()=>target.CurrentHp<hp,"strike");
                    await Delay(.5);
                    if (body.Get("motions").AsInt32()==0 || hp-target.CurrentHp!=7)throw new Exception("strike motion/amount");
                    var block=player.Creature.Block;
                    var defend=hand.Single(c=>session.Cards[c].Id=="WanderDefend");
                    queue.RequestEnqueue(new PlayCardAction(defend,null));
                    await Until(()=>player.Creature.Block>=block+6,"guard");
                    await Delay(.5);
                    queue.RequestEnqueue(new PlayCardAction(hand.Single(c=>c is WayfarerElixir),null));
                    await Until(()=>pc.Energy==3,"elixir");
                    if (body.Get("motions").AsInt32()<3)throw new Exception("guard/cast animations");
                    GD.Print($"SF_TEST WANDER actions={body.Get("motions")} damage={hp-target.CurrentHp} block={player.Creature.Block-block}");
                }
                else
                {
                    if (player.Deck.Cards.Count!=22 || player.Deck.Cards.Any(c=>c.Pool is not WandererPool))
                        throw new Exception("native starting deck");
                    if (Tag.Contains("fresh"))
                    {
                        await Delay(1.6);
                        GD.Print($"SF_TEST initial {View.GetViewport().GetTexture().GetImage().SavePng("user://initial.png")}");
                        var turn=pc.TurnNumber;
                        queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                        await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","next turn");
                        GD.Print($"SF_TEST initial hit motions={body.Get("motions")} hp={player.Creature.CurrentHp}");
                    }
                }
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Tag.StartsWith("tooth"))
            {
                var target=state.HittableEnemies.Single();
                string expected=new[]{"Nibbit","Mawler","Nibbit","Mawler","SfBreezeWisp","Mawler"}[Round];
                if (target.Monster!.GetType().Name!=expected) throw new Exception("unexpected enemy");
                if (Round>=2)
                {
                    var bite=hand.First(c=>c is FeralBite);
                    var hp=target.CurrentHp;
                    var block=player.Creature.Block;
                    if (Tag.Contains("img") && Round==2)
                    {
                        await Delay(2.1);
                        GD.Print($"SF_TEST bite art {View.GetViewport().GetTexture().GetImage().SavePng("user://biteplay.png")}");
                    }
                    queue.RequestEnqueue(new PlayCardAction(bite,target));
                    await Until(()=>player.Creature.Block>=block+Round,"bite block");
                    await Delay(.45);
                    GD.Print($"SF_TEST BITE {expected} damage={hp-target.CurrentHp} block={player.Creature.Block-block} energy={pc.Energy}");
                    if(hp-target.CurrentHp!=(Round==4?2*Round:2*(int)(Round*1.5)) || player.Creature.Block-block!=Round || pc.Energy!=2)
                        throw new Exception("bite effect");
                }
                await CreatureCmd.Kill(target,force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Tag.StartsWith("wild"))
            {
                await CheckWild(session,state);
                return;
            }
            if (Tag.StartsWith("way"))
            {
                var targets=state.HittableEnemies.ToArray();
                var elixir=hand.Single(c=>c is WayfarerElixir);
                var strike=hand.Single(c=>c is CrushingSweep && c.DynamicVars.Damage.BaseValue==13);
                var opener=hand.Single(c=>c is CrushingSweep && c.DynamicVars.Damage.BaseValue==5);
                var broken=hand.Single(c=>c.Keywords.Contains(MegaCrit.Sts2.Core.Entities.Cards.CardKeyword.Unplayable));
                GD.Print($"SF_TEST special {elixir.Title} {strike.Title} {broken.Title} monsters={targets.Length} HP={string.Join(",",targets.Select(t=>t.MaxHp))}");
                if (targets.Length!=3 || targets.Any(t=>t.MaxHp!=2*t.MonsterMaxHpBeforeModification) || broken.CanPlay(out _,out _)) throw new Exception("scaled hp or damaged card");
                if(Tag.Contains("img")) {
                    await Delay(2.6);
                    GD.Print($"SF_TEST special capture {View.GetViewport().GetTexture().GetImage().SavePng("user://way.png")}");
                }
                var energy=pc.Energy;
                var hp=player.Creature.CurrentHp;
                if(player.Creature.Block!=15)throw new Exception("stacked anchors "+player.Creature.Block);
                queue.RequestEnqueue(new PlayCardAction(elixir,null));
                await Until(()=>pc.Energy==energy+3,"elixir energy");
                if(player.Creature.CurrentHp!=hp+3)throw new Exception("elixir health");
                queue.RequestEnqueue(new PlayCardAction(opener,null));
                await Until(()=>targets.All(t=>t.CurrentHp==t.MaxHp-1 && !t.HasPower<MegaCrit.Sts2.Core.Models.Powers.SlipperyPower>()),"slippery");
                queue.RequestEnqueue(new PlayCardAction(strike,null));
                await Until(()=>targets.All(t=>t.CurrentHp==t.MaxHp-14),"aoe");
                await CreatureCmd.GainBlock(targets[0],5m,MegaCrit.Sts2.Core.ValueProps.ValueProp.Move,null);
                if(targets[0].Block!=10)throw new Exception("enemy block");
                var turn=pc.TurnNumber;
                queue.RequestEnqueue(new EndPlayerTurnAction(player,turn));
                await Until(()=>pc.TurnNumber>turn && queue.CombatState.ToString()=="PlayPhase","scaled damage");
                GD.Print($"SF_TEST scaled damage hp={player.Creature.CurrentHp}");
                if(player.Creature.CurrentHp!=36)throw new Exception("Expected 45+15-24");
                GD.Print("SF_TEST SPECIAL PASS");
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Tag.StartsWith("pause"))
            {
                if (Round==0)
                {
                    Key=Data["battle_key"].AsString();
                    GD.Print($"SF_TEST quitting boss fight, enemies={state.Enemies.Count}");
                    await NGame.Instance!.ReturnToMainMenu();
                }
                else
                {
                    if(Key!=Data["battle_key"].AsString()) throw new Exception("Seed changed");
                    RunManager.Instance.Abandon();
                }
                return;
            }
            if (Tag.StartsWith("repeat"))
            {
                if(Data["pos"].AsInt32()!=1 || Key==Data["battle_key"].AsString()) throw new Exception("Reused encounter");
                Key=Data["battle_key"].AsString();
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Tag.StartsWith("screen"))
            {
                await Delay(1.6);
                GD.Print($"SF_TEST rendered {View.GetViewport().GetTexture().GetImage().SavePng("user://combat.png")} modal={NModalContainer.Instance?.OpenModal}");
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if(Tag.Contains("quad")){await QuadLeader(session,state,player);return;}
            if (Host || Guest)
            {
                await Until(() => Data.ContainsKey("reinforcement"),"queued",300);
                if(Tag.Contains("early"))
                {
                    await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                    await CombatManager.Instance.CheckWinCondition();
                    return;
                }
                await Delay(.55);
                if(session.State!.Players.Count!=(Tag.Contains("raiders")?2:1) || session.Support!=null)throw new Exception("premature join");
                GD.Print("SF_TEST SOLO ROUND PASS");
                queue.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
                await Until(() => pc.TurnNumber>1 && queue.CombatState.ToString()=="PlayPhase","second turn");
                if (session.Support==null || state.Players.Count!=(Tag.Contains("raiders")||Tag.Contains("chron31")?3:2)) throw new Exception("missing ally");
                foreach(var member in state.Players)
                    if(member!=session.Escort && !NCombatRoom.Instance!.GetCreatureNode(member.Creature)!.Visuals.Body.HasMethod("perform"))
                        throw new Exception("reinforcement character");
                GD.Print($"SF_TEST JOIN hp={player.Creature.CurrentHp} ally={session.Support.Creature.CurrentHp}");
                if(QueueFixture)await CheckAuthorityQueue(session,state);
                if(Tag.Contains("show")) {
                    await Delay(.5);
                    GD.Print($"SF_TEST team {View.GetViewport().GetTexture().GetImage().SavePng("user://team.png")}");
                }
                if(Tag.Contains("tourfx"))
                {
                    await Until(()=>session.Support!.Potions.Count()==1,"tour ready",500);
                    await Delay(.8);
                    await CueTour(session,state);
                }
                queue.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
                await Until(()=>pc.TurnNumber>2 && queue.CombatState.ToString()=="PlayPhase","shared end",650);
                if(Tag.Contains("chain"))
                {
                    if(Tag.Contains("guard"))
                    {
                        var bear=state.HittableEnemies.Last();
                        var context=new ThrowingPlayerChoiceContext();
                        await CreatureCmd.GainBlock(bear,6m,ValueProp.Unpowered,null);
                        int before=bear.CurrentHp;
                        await CreatureCmd.Damage(context,bear,2,ValueProp.Unpowered,player.Creature);
                        if(bear.CurrentHp!=before || bear.Block<1)throw new Exception("fully blocked");
                        await CreatureCmd.Damage(context,bear,bear.Block+3,ValueProp.Unpowered,player.Creature);
                        if(bear.CurrentHp!=before-3 || bear.Block!=0)throw new Exception("partial block");
                    }
                    queue.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
                    await Until(()=>pc.TurnNumber>3 && queue.CombatState.ToString()=="PlayPhase","fourth turn",400);
                }
                if(Tag.Contains("show"))return;
                await Delay(1.5);
                if(QueueFixture && QueueEncounter!="sylph_crown")
                {
                    foreach(var monster in state.HittableEnemies.ToArray())
                        await CreatureCmd.Damage(new ThrowingPlayerChoiceContext(),monster,
                            monster.CurrentHp+monster.Block+9,ValueProp.Unpowered,player.Creature);
                }
                else await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Round > 0)
            {
                await CreatureCmd.Kill(player.Creature,force:true);
                return;
            }
            queue.RequestEnqueue(new PlayCardAction(card,state.HittableEnemies.First()));
            await Until(() => pc.Energy < 3,"spend");
            await Delay(.8);
            GD.Print($"SF_TEST played energy {pc.Energy} hand {hand.Count}");
            queue.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
            await Until(() => pc.TurnNumber > 1 && queue.CombatState.ToString()=="PlayPhase","turn2");
            await Delay(.5);
            GD.Print($"SF_TEST second turn {pc.TurnNumber} hp {player.Creature.CurrentHp}");
            queue.RequestEnqueue(new UsePotionAction(player.Potions.First(x => x.Id.Entry == "FIRE_POTION"),state.HittableEnemies.First(),true));
            await Delay(1.2);
            for(int i=0; i<8 && EngineSession.Current==session && state.HittableEnemies.Count>0; i++)
            {
                if (pc.Energy>0 && hand.Count>0) queue.RequestEnqueue(new PlayCardAction(hand.First(),state.HittableEnemies.First()));
                else queue.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
                await Delay(1.2);
            }
        }
        catch (Exception ex) { Fail(ex); }
    }

    internal static async void Returned(CanvasLayer view, JsonObject result)
    {
        if (Tag.Length == 0) return;
        try
        {
            GD.Print($"SF_TEST returned {Stage} result={result.ToJsonString()} error={view.Get("start_error")}");
            if(Tag=="vakuu363")
            {
                var mine=result["statuses"]!.AsArray();
                var ally=result["supports"]!["1"]!["statuses"]!.AsArray();
                if(mine.Count!=2 || !mine.Any(c=>c!["id"]!.GetValue<string>()=="Wound") ||
                    !mine.Any(c=>c!["name"]!.GetValue<string>()=="溺水") ||
                    ally.Count!=1 || ally[0]!["id"]!.GetValue<string>()!="SfEclipse")
                    throw new Exception("wrong status recipients");
                GD.Print("SF_TEST VAKUU PASS host=2 reinforcement=1");
                view.GetTree().Quit();
                return;
            }
            if(Tag=="ember")
            {
                var f=view.Get("finale").AsGodotObject();
                if(Stage!="report" || f.Get("mode").AsString()!="ending" || result["win"]?.GetValue<bool>()!=true)
                    throw new Exception("architect result");
                var door=f.Get("door").AsGodotObject();
                door.Call("finish");
                await Until(()=>door.Get("sent").AsBool(),"exit");
                await Delay(.8);
                f.Call("extract");
                await Delay(.65);
                if(Stage!="camp" || f.Get("mode").AsString()!="congrats" ||
                  view.Get("book").As<Control>().FindChild("FinaleCongratulations",true,false)==null)
                    throw new Exception("summit return");
                using(var img=View.GetViewport().GetTexture().GetImage())img.SavePng("user://summit-return.png");
                f.Call("resume_camp");
                await Delay(.5);
                if(view.Get("district").AsInt32()!=3 || !G.Call("restore",Json.Stringify(Data)).AsBool() ||
                    !Data["finale"].AsGodotDictionary()["won"].AsBool())throw new Exception("summit save");
                f.Call("pick",8);
                await Delay(.3);
                using(var img=View.GetViewport().GetTexture().GetImage())img.SavePng("user://summit-replay.png");
                if(!G.Call("act","gate","8").AsBool())throw new Exception("replay locked");
                GD.Print("SF_TEST EMBER RETURN PASS ending, camp, congratulations, reload, repeat");
                view.GetTree().Quit();return;
            }
            if(FinalTour){await FinishFinal(result);return;}
            if(Tag.StartsWith("tide"))
            {
                var tide=view.Get("tide").AsGodotObject();
                if(Round==1 && ((Tag.Contains("retry") && result["awakened"]?.GetValue<bool>()==false) ||
                    (Tag.Contains("quit") && result["retry"]?.GetValue<bool>()==true)))
                {
                    if(tide.Get("mode").AsString()!="retry" || Data.ContainsKey("first_tide"))throw new Exception("early defeat");
                    GD.Print(Tag.Contains("quit") ? "SF_TEST QUIT SAFE" : "SF_TEST EARLY LOSS SAFE");
                    await Delay(.7);
                    tide.Call("retry");
                    return;
                }
                if(result["awakened"]?.GetValue<bool>()!=true || Stage!="camp" || tide.Get("mode").AsString()!="hall" ||
                    Data["deck"].AsGodotArray().Count!=22 || Data["stash"].AsGodotArray().Count!=12 ||
                    Data["wins"].AsInt32()!=(Tag.Contains("replay") ? 4 : 0) || Data["xp"].AsInt32()!=0 || Data["potions"].AsGodotArray().Count!=2)
                    throw new Exception("story settlement");
                await Delay(.7);
                await Capture("tide-shrine");
                await Click(1160,667);
                await Delay(.65);
                if(Tag.Contains("replay"))
                {
                    if(view.Get("tab").AsString()!="help" || Json.Stringify(Data)!=Key)
                        throw new Exception("replay modified save");
                    GD.Print("SF_TEST REPLAY PASS");
                    view.GetTree().Quit();
                    return;
                }
                if(Data["quest"].AsString()!="search" || view.Get("tutorial").AsGodotObject().Get("step").AsInt32()!=1)
                    throw new Exception("story did not reach tutorial");
                GD.Print("SF_TEST TIDE PASS");
                view.GetTree().Quit();
                return;
            }
            if(Tag.StartsWith("tierplay"))
            {
                if(Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("tier settlement");
                GD.Print("SF_TEST TIER SETTLED");
                view.GetTree().Quit();
                return;
            }
            if(Tag.StartsWith("layout"))
            {
                if(++Round<Gallery.Length && !Tag.Contains("single"))
                {
                    await Delay(1.4);
                    StartGallery();
                }
                else {GD.Print("SF_TEST LAYOUT PASS");view.GetTree().Quit();}
                return;
            }
            if(Tag.StartsWith("menurace"))
            {
                if(Stage!="loot" || !view.GetNode<Control>("FrontierMenuShield").Visible || RunManager.Instance.IsInProgress)
                    throw new Exception("bad return "+Stage);
                if(++_resumeVisits<2){await Delay(.5);ExerciseResume();return;}
                view.Call("close_game");
                if(!ResumeGuard.Prefix() || view.GetNode<Control>("FrontierMenuShield").Visible)throw new Exception("vanilla menu stayed locked");
                GD.Print("SF_TEST MENU RACE PASS");
                view.GetTree().Quit();return;
            }
            if(Tag.StartsWith("seals"))
            {
                if(Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("seal settlement");
                GD.Print("SF_TEST SEALS COMPLETE");
                view.GetTree().Quit();
                return;
            }
            if(Tag.StartsWith("tactic"))
            {
                if(Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("tactic settlement");
                if(Tag.Contains("tour") && ++Round<Tactics.Length)
                {
                    await Delay(6);
                    StartTactic();
                }
                else {GD.Print("SF_TEST TACTICS COMPLETE");view.GetTree().Quit();}
                return;
            }
            if(Tag.StartsWith("foundry"))
            {
                if(Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("foundry settlement");
                if(Tag.Contains("tour") && ++Round<Industry.Length && (!Tag.Contains("batch") || Round%10!=0))
                {
                    await Delay(.9);
                    StartIndustry();
                }
                else {GD.Print("SF_TEST FOUNDRY TOUR PASS");view.GetTree().Quit();}
                return;
            }
            if(Tag.StartsWith("burrow"))
            {
                if(Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("burrow settlement");
                if(Tag.Contains("tour") && ++Round<NewMaps.Length && (!Tag.Contains("batch") || Round%10!=0))
                {
                    await Delay(.9);
                    StartBurrow();
                }
                else {GD.Print("SF_TEST BURROW TOUR PASS");view.GetTree().Quit();}
                return;
            }
            if(Tag.StartsWith("astral"))
            {
                if(Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("astral settlement");
                if(Tag.Contains("tour") && ++Round<AstralPacks.Length)
                {
                    await Delay(.9);
                    StartAstral();
                }
                else {GD.Print("SF_TEST ASTRAL TOUR PASS");view.GetTree().Quit();}
                return;
            }
            if(Tag.StartsWith("waste"))
            {
                if(Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("waste settlement");
                if(Tag.Contains("tour") && ++Round<WastePacks.Length)
                {
                    await Delay(.7);
                    StartWaste();
                }
                else {GD.Print("SF_TEST WASTE TOUR PASS");view.GetTree().Quit();}
                return;
            }
            if(Tag.StartsWith("harbor"))
            {
                if(Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("harbor settlement");
                if(Tag.Contains("tour") && ++Round<HarborPacks.Length)
                {
                    await Delay(.7);
                    StartHarbor();
                }
                else {GD.Print("SF_TEST HARBOR TOUR PASS");view.GetTree().Quit();}
                return;
            }
            if(Tag.StartsWith("essence"))
            {
                if (Stage!="loot" || result["win"]?.GetValue<bool>()!=true)throw new Exception("formation settlement");
                if (Tag.Contains("tour") && ++Round<Packs.Length)
                {
                    await Delay(.7);
                    StartEssences();
                }
                else {GD.Print("SF_TEST ESSENCE PASS");view.GetTree().Quit();}
                return;
            }
            if(Tag.StartsWith("vantom"))
            {
                if(Stage!="loot" || Data["bosses"].AsInt32()!=1 || result["win"]?.GetValue<bool>()!=true)
                    throw new Exception("bog boss settlement");
                GD.Print("SF_TEST VANTOM PASS");
                view.GetTree().Quit();
                return;
            }
            if(Tag.StartsWith("lamp"))
            {
                var trial=view.Get("lantern").AsGodotObject();
                if(Tag.Contains("retry") && Round==0)
                {
                    if(Stage!="camp" || trial.Get("win").AsBool() || trial.Get("mode").AsString()!="result" ||
                       result["win"]?.GetValue<bool>()!=false) throw new Exception("defeat not isolated");
                    await Capture("lampDefeat");
                    var oldKey=trial.Get("key").AsString();
                    Round++;
                    trial.Call("fight");
                    if(trial.Get("key").AsString()==oldKey)throw new Exception("stale trial retry");
                    return;
                }
                if(Tag.Contains("dev"))
                {
                    if (trial.Get("mode").AsString()!="index")throw new Exception("not back");
                    GD.Print("SF_TEST LAMP DEV RETURN");
                    await Delay(.65);
                    if(++Round<4)trial.Call("encounter",new int[]{4,2,3,1}[Round]);
                    else {GD.Print("SF_TEST LAMP DEV PASS");view.GetTree().Quit();}
                    return;
                }
                if(Stage!="camp" || !trial.Get("win").AsBool() || trial.Get("mode").AsString()!="result")throw new Exception("trial settlement");
                await Capture("lampResult");
                GD.Print("SF_TEST LAMP PASS");
                view.GetTree().Quit();
                return;
            }
            if(Tag=="gifts334" || Tag.StartsWith("ancient")) { view.GetTree().Quit();return; }
            if (Tag.StartsWith("quest"))
            {
                if(Stage!="loot") throw new Exception("quest outcome");
                if(!Tag.Contains("img"))
                {
                    GD.Print("SF_TEST NATURAL PASS");
                    view.GetTree().Quit();
                    return;
                }
                await Capture("qloot");
                await Click(680,291);
                await Delay(.5);
                if (Data["floor"].AsGodotArray().Count!=0)throw new Exception("loot click");
                await Click(1252,620);
                await Delay(.6);
                if(Stage!="rescue")throw new Exception("conversation");
                await Capture("qtalk");
                Act("recruit");
                Data["pos"]=0;
                Act("exit");
                Act("camp");
                view.Call("change_zone",3);
                view.Get("camp_ui").AsGodotObject().Call("select","捏奥");
                await Capture("qneow");
                view.Call("act","report_job","捏奥");
                if(Data["quest"].AsString()!="done")throw new Exception("turn in");
                view.Call("go","");
                view.Call("change_zone",2);
                view.Get("camp_ui").AsGodotObject().Call("select","铁甲战士");
                await Capture("qmentor");
                view.Call("go","study");
                await Capture("qlearn");
                await Click(121,259);
                if(Data["stash"].AsGodotArray().Count!=13) throw new Exception("lesson click");
                await Delay(.6);
                Data["rep"].AsGodotDictionary()["铁甲战士"]=230;
                view.Call("render");
                await Delay(.5);
                var scroll=view.Get("book").As<Node>().GetNode<ScrollContainer>("Scroll_study");
                scroll.ScrollVertical=500;
                await Delay(.3);
                if(scroll.ScrollVertical<470)throw new Exception("scroll");
                await Capture("qscroll");
                await Click(121,259);
                await Delay(.6);
                if(view.Get("book").As<Node>().GetNode<ScrollContainer>("Scroll_study").ScrollVertical<470 || Data["stash"].AsGodotArray().Count!=14)
                    throw new Exception("scrolled lesson");
                GD.Print("SF_TEST SCROLL PASS");
                view.Call("go","deck");
                await Capture("qdeck");
                GD.Print("SF_TEST QUEST PASS");
                view.GetTree().Quit();
                return;
            }
            if (Tag.StartsWith("hearth"))
            {
                var deck=Data["deck"].AsGodotArray();
                var stash=Data["stash"].AsGodotArray();
                if (Stage!="report" || deck.Count!=19 || !deck.Any(k=>k.AsString()=="FeralBite:0!hearth~1") ||
                    deck.Any(k=>k.AsString()=="WanderDefend:0") || stash.Count!=13 || stash[12].AsString()!="Backflip:0!hearth+" ||
                    Data["bag"].AsGodotArray().Count!=0)throw new Exception("hearth settlement");
                if (Tag.Contains("img"))
                {
                    await Delay(.95);
                    GD.Print($"SF_TEST hearth report {view.GetViewport().GetTexture().GetImage().SavePng("user://hearth-report.png")}");
                }
                Act("camp");
                GD.Print("SF_TEST HEARTH PASS");
                view.GetTree().Quit();
                return;
            }
            if (Tag.StartsWith("wander"))
            {
                if(Stage!="loot")throw new Exception("return to field");
                GD.Print("SF_TEST WANDER PASS");
                view.GetTree().Quit();
                return;
            }
            if (Tag.StartsWith("tooth"))
            {
                await Delay(.6);
                if (Stage!="loot" || Data["offers"].AsGodotArray().Count!=0)throw new Exception("ordinary loot");
                var floor=Data["floor"].AsGodotArray();
                if (Round<4)
                {
                    string expected=Round%2==0?"mat/nibbit_tooth/1":"mat/mawler_tooth/1";
                    if(floor.Count<1 || floor[0].AsString()!=expected) throw new Exception("wrong tooth");
                    GD.Print($"SF_TEST TOOTH {expected}");
                    if(Tag.Contains("img") && Round==1)
                        GD.Print($"SF_TEST tooth art {view.GetViewport().GetTexture().GetImage().SavePng("user://toothdrop.png")}");
                    Act("take",0);
                }
                Act("pass");
                Act("move",0);
                if(++Round==2)
                {
                    Act("exit");
                    Act("camp");
                    if(Data["nibbit_tooth"].AsInt32()!=1 || Data["mawler_tooth"].AsInt32()!=1)throw new Exception("deposit");
                    view.Call("change_zone",0);
                    if(Tag.Contains("img"))
                    {
                        await Delay(.72);
                        GD.Print($"SF_TEST smith {view.GetViewport().GetTexture().GetImage().SavePng("user://newsmith.png")}");
                        view.Call("go","imprint");
                        await Delay(.7);
                        if(view.Get("tab").AsString()!="imprint") throw new Exception("imprint hotspot");
                        GD.Print($"SF_TEST imprint {view.GetViewport().GetTexture().GetImage().SavePng("user://imprint.png")}");
                        await Delay(.65);
                        await Click(809,242);
                        await Until(()=>view.Get("tier").AsInt32()==3,"mythic bite");
                        await Delay(.55);
                        await Capture("bite19");
                        await Click(1130,596);
                        await Delay(.55);
                    }
                    else view.Call("act","learn","FeralBite");
                    var stash=Data["stash"].AsGodotArray();
                    if (stash[stash.Count-1].AsString()!="FeralBite:0" || Data["nibbit_tooth"].AsInt32()!=0 ||
                        Data["mawler_tooth"].AsInt32()!=0)throw new Exception("learn");
                    view.Call("go","");
                    Act("add",stash.Count-1);
                    if(!Data["deck"].AsGodotArray().Any(k=>k.AsString()=="FeralBite:0"))throw new Exception("equip");
                    GD.Print("SF_TEST LEARN PASS");
                    Act("launch");
                    // Guarantee the learned card is drawn in the first hand.
                    var cards=Data["deck"].AsGodotArray();
                    while(cards.Count>5)cards.RemoveAt(0);
                }
                if(Round>=6)
                {
                    GD.Print("SF_TEST TOOTH PASS");
                    view.GetTree().Quit();
                    return;
                }
                if(Round>=3)
                {
                    var testDeck=Data["deck"].AsGodotArray();
                    testDeck[testDeck.Count-1]="FeralBite:"+(Round-2);
                }
                FixturePool(new[]{"nibbit","mawler","nibbit","mawler","breeze_wisp","mawler"}[Round]);
                Act("move",1);
                return;
            }
            if (Tag.StartsWith("wild"))
            {
                if (result["win"]?.GetValue<bool>()!=true) throw new Exception("wild encounter did not settle");
                if(result["observed"]?.AsArray().Any(x=>x?.GetValue<string>()==Wild[Round])!=true)
                    throw new Exception("Missing encounter sighting");
                GD.Print($"SF_TEST WILD PASS {Wild[Round]}");
                if (Tag.Contains("tour") && ++Round<Wild.Length)
                {
                    await Delay(.6);
                    G.Call("fresh");
                    BeginWild();
                }
                else View.GetTree().Quit();
                return;
            }
            if (Tag.StartsWith("pause"))
            {
                await Delay(.8);
                if (Round++==0)
                {
                    if (Stage!="battle" || result["retry"]==null) throw new Exception("Retry failure");
                    View.Call("retry_native");
                }
                else
                {
                    if (Stage!="report" || result["win"]!.GetValue<bool>()) throw new Exception("Abandon failure");
                    GD.Print("SF_TEST PAUSE PASS");
                    View.GetTree().Quit();
                }
                return;
            }
            if (result["error"] != null || view.Get("start_error").AsString()!="") throw new Exception("Return failed");
            await Delay(.8);
            if(Tag.StartsWith("oath"))
            {
                if(Stage!="loot") throw new Exception("oath return");
                if(Tag.Contains("wide") && Data["relics"].AsGodotArray()[34].AsString()!="bone_drum:0:1")
                    throw new Exception("high slot settlement");
                GD.Print("SF_TEST OATH PASS");view.GetTree().Quit();return;
            }
            if(Tag.StartsWith("gear"))
            {
                if(Stage!="loot")throw new Exception("loot");
                var relics=Data["relics"].AsGodotArray();
                if(relics[0].AsString()!=(Tag.Contains("wind")?"grove_lamp":"ink_lotus")+":0:"+(Round==1?2:1))
                    throw new Exception("charge settlement "+relics[0]);
                if(Tag.Contains("cycle") && Round<2)
                {
                    Round++;
                    Act("pass");
                    Act("move",0);
                    Act("move",1);
                    return;
                }
                Data["offers"]=new Godot.Collections.Array {new Godot.Collections.Array {"WanderStrike:0"}};
                int count=Data["bag"].AsGodotArray().Count;
                Act("reward");
                await Delay(.25);
                if(Data["bag"].AsGodotArray().Count!=count+1 || view.Get("field").As<Node>().GetNodeOrNull("StorageCard0")==null)
                    throw new Exception("bag flight");
                if(Tag.Contains("img"))View.GetViewport().GetTexture().GetImage().SavePng("user://pickup26.png");
                await Delay(1.35);
                GD.Print("SF_TEST GEAR PASS");view.GetTree().Quit();return;
            }
            if (Tag.StartsWith("way")) { if(Stage!="loot") throw new Exception("special transition"); GD.Print("SF_TEST WAY PASS"); view.GetTree().Quit(); return; }
            if (Tag.StartsWith("repeat"))
            {
                if (Stage!="loot") throw new Exception("Expected reward");
                Act("pass");
                if (Stage!="map" || view.Get("camera").AsVector2()!=new Vector2(681,378)
                    || Math.Abs(view.Get("zoom").AsDouble()-1.12)>.00001) throw new Exception("View changed after combat");
                if(++Round<3)
                {
                    Act("move",0);
                    Act("move",1);
                    return;
                }
                GD.Print("SF_TEST REPEAT PASS");
                View.GetTree().Quit();
                return;
            }
            if (Tag.StartsWith("screen"))
            {
                if (Stage!="loot") throw new Exception("Expected loot");
                Act("pass");
                await Delay(1.2);
                GD.Print($"SF_TEST map {View.GetViewport().GetTexture().GetImage().SavePng("user://returned.png")}");
                View.GetTree().Quit();
                return;
            }
            if(Tag.Contains("quad"))
            {
                int count=Tag.Contains("gone")?2:3;
                if(result["supports"]?.AsObject().Count!=count)throw new Exception("team receipt");
                GD.Print("SF_TEST RECEIPTS "+count);
                await Until(()=>Stage=="loot","owner loot",400);
                await Extract();
                return;
            }
            if (Host || Guest)
            {
                await Until(()=>Stage=="loot","leader loot");
                if(Tag.Contains("drop"))
                {
                    if(Live || result["supports"]!=null)throw new Exception("drop receipt");
                    GD.Print("SF_TEST HOST DROP PASS");
                    View.GetTree().Quit();
                    return;
                }
                if(!Live || ((result["supports"]==null) != Tag.Contains("early"))) throw new Exception("missing joint receipt");
                await Extract();
                return;
            }
            if (Round++ == 0)
            {
                if (Stage!="loot" || result["used"]!.AsArray().Count!=1) throw new Exception("Loot mismatch");
                Act("pass");
                Act("move",0);
                Act("exit");
                GD.Print($"SF_TEST extracted {Stage}");
                Act("camp");
                G.Call("fresh");
                Act("launch");
                Move();
            }
            else
            {
                if(Stage!="report" || result["win"]!.GetValue<bool>()) throw new Exception("Death mismatch");
                GD.Print("SF_TEST PASS");
                view.GetTree().Quit();
            }
        }
        catch(Exception ex) { Fail(ex); }
    }
}
