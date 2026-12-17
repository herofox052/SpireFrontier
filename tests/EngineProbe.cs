// Opt-in integration driver. Excluded from release builds.
using System.Text.Json.Nodes;
using Godot;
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
    private static int Round;
    private static string Key = "";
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
    private static async Task PairedStart()
    {
        if (Host)
        {
            Net.Call("host","127.0.0.1",38873);
            Net.Set("code","99417742");
            await Until(() => Net.Get("peer_ready").AsBool(), "ready",400);
            Act("launch");
            var encounters = Data["encounters"].AsGodotDictionary();
            encounters["1"]="nibbit";
            var remote = Net.Get("remote").AsGodotObject().Get("s").AsGodotDictionary()["encounters"].AsGodotDictionary();
            remote["3"]=encounters["3"]="shrinker_beetle";
            Act("move",1);
        }
        else
        {
            var deck=Data["deck"].AsGodotArray();
            for(int i=0;i<deck.Count;i++) deck[i]="PommelStrike:0+";
            Net.Call("join","127.0.0.1","99417742",38873);
            await Until(() => Live,"join");
            Net.Call("prepare");
            await Until(() => Stage=="map" && Mate=="battle","launch",220);
            await Send("move",2,"loot");
            await Send("pack",46,"loot");
            if (Data["slots"].AsGodotArray()[0].AsInt32()!=46) throw new Exception("Guest pack move failed");
            await Send("stow",4,"loot");
            if(Data["bag"].AsGodotArray().Count!=3) throw new Exception("Guest stow failed");
            await Send("unpack",2,"loot");
            GD.Print("SF_TEST GRID PASS");
            await Send("pass",0,"map");
            await Send("move",3,"battle");
        }
        GD.Print($"SF_TEST seed={Data["layout"].AsGodotDictionary()["seed"]} paired {Stage} pos={Data["pos"]} ally={Mate}");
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
            G.Call("fresh");
            view.Call("open_game");
            GD.Print($"SF_TEST {Tag} ready {view.Get("opened")} {view.Get("fatal")}");
            if (Tag.StartsWith("audit"))
            {
                Audit();
                view.GetTree().Quit();
                return;
            }
            if (Host || Guest) { await PairedStart(); return; }
            if (Tag.StartsWith("field"))
            {
                foreach (var zone in new[]{0,1,2,3})
                {
                    view.Call("change_zone",zone);
                    await Delay(1.0);
                    GD.Print($"SF_TEST zone {zone} {View.GetViewport().GetTexture().GetImage().SavePng($"user://camp{zone}.png")}");
                }
                var crew = Data["crew"].AsGodotArray();
                foreach (var name in new[] { "铁甲战士", "静默猎手", "储君", "观者", "亡灵契约师", "愚者", "故障机器人", "药师·芦苇", "巡林人·萨因" }) crew.Add(name);
                view.Call("change_zone",2);
                await Delay(1.2);
                GD.Print($"SF_TEST crew {View.GetViewport().GetTexture().GetImage().SavePng("user://crew.png")}");
                G.Call("fresh");
                view.Call("change_zone",0);
                Act("launch");
                await Delay(1.0);
                GD.Print($"SF_TEST field {View.GetViewport().GetTexture().GetImage().SavePng("user://field.png")}");
                Act("move",2);
                var ground = Data["floor"].AsGodotArray();
                ground.Clear();
                foreach (var item in new[] { "PommelStrike:3+", "vajra:2", "anchor:1", "block_potion" }) ground.Add(item);
                Act("stow",5);
                Act("stow",12);
                Act("stow",20);
                await Delay(1.0);
                GD.Print($"SF_TEST grid {View.GetViewport().GetTexture().GetImage().SavePng("user://grid.png")}");
                view.GetTree().Quit();
                return;
            }
            Act("launch");
            Move();
        }
        catch (Exception ex) { Fail(ex); }
    }
    private static void Audit()
    {
        var cards = ModelDb.AllCards.GroupBy(c => c.GetType().Name).ToDictionary(c => c.Key, c => c.First());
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
            if(!ModelDb.AllPotions.Any(x=>x.Id.Entry==key.AsString().ToUpperInvariant())) throw new Exception($"Missing potion {key}");
        foreach(var key in world["relics"].AsGodotDictionary().Keys)
            if(!ModelDb.AllRelics.Any(x=>x.Id.Entry==key.AsString().ToUpperInvariant())) throw new Exception($"Missing relic {key}");
        foreach(var name in world["native_encounters"].AsGodotDictionary().Values)
            if(!ModelDb.AllEncounters.Any(x=>x.GetType().Name==name.AsString())) throw new Exception($"Missing encounter {name}");
        if (count!=items.Count*2) throw new Exception("Missing cards");
        GD.Print($"SF_TEST AUDIT PASS cards={count}");
    }
    private static void Move()
    {
        var encounters = Data["encounters"].AsGodotDictionary();
        encounters["1"] = Tag.StartsWith("pause") ? "kin_priest" : "shrinker_beetle";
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
            var card = hand.First();
            GD.Print($"SF_TEST turn {pc.TurnNumber} hand {hand.Count} {card.Id} {card.Rarity} " +
                string.Join(",", card.DynamicVars.Select(x => $"{x.Key}={x.Value.BaseValue}")) + $" block {player.Creature.Block}");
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
            if (Tag.StartsWith("screen"))
            {
                await Delay(1.6);
                GD.Print($"SF_TEST rendered {View.GetViewport().GetTexture().GetImage().SavePng("user://combat.png")} modal={NModalContainer.Instance?.OpenModal}");
                await CreatureCmd.Kill(state.HittableEnemies.ToArray(),force:true);
                await CombatManager.Instance.CheckWinCondition();
                return;
            }
            if (Host)
            {
                await Until(() => Mate=="battle","both fighting",300);
                GD.Print($"SF_TEST overlap hand={hand.Count} playerCount={session.State!.Players.Count} ally={Mate}");
                queue.RequestEnqueue(new EndPlayerTurnAction(player,pc.TurnNumber));
                await Until(() => pc.TurnNumber>1 && queue.CombatState.ToString()=="PlayPhase","host second turn");
                GD.Print($"SF_TEST host turn {pc.TurnNumber} ally={Mate}");
                await Until(() => Mate=="camp" && Live,"guest extracted",500);
                GD.Print($"SF_TEST guest extracted while host in {Stage} hp={player.Creature.CurrentHp}");
                await CreatureCmd.Kill(player.Creature,force:true);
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
            if (Tag.StartsWith("screen"))
            {
                if (Stage!="loot") throw new Exception("Expected loot");
                Act("pass");
                await Delay(1.2);
                GD.Print($"SF_TEST map {View.GetViewport().GetTexture().GetImage().SavePng("user://returned.png")}");
                View.GetTree().Quit();
                return;
            }
            if (Guest)
            {
                await Until(() => Stage=="loot","remote loot");
                if(!Live || Mate!="battle" || Data["bag"].AsGodotArray().Count!=1) throw new Exception("Player separation");
                await Send("pass",0,"map");
                await Send("move",2,"map");
                await Send("move",0,"map");
                await Send("exit",0,"report");
                await Send("camp",0,"camp");
                GD.Print($"SF_TEST guest reached camp while host in {Mate}");
                await Until(() => !Net.Get("running").AsBool() && Live, "both camp",300);
                GD.Print("SF_TEST GUEST PASS");
                view.GetTree().Quit();
                return;
            }
            if (Host)
            {
                if(!Live || Mate!="camp" || Stage!="report") throw new Exception("Expected host loss");
                Act("camp");
                if (Net.Get("running").AsBool()) throw new Exception("Cannot finish session");
                GD.Print("SF_TEST HOST PASS");
                await Delay(1.0);
                view.GetTree().Quit();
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
