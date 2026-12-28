using System.Text.Json;
using System.Text.Json.Nodes;
using Godot;
using MegaCrit.Sts2.Core.Assets;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Acts;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Multiplayer;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Rooms;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Saves;
using MegaCrit.Sts2.Core.Saves.Validation;
using MegaCrit.Sts2.Core.Unlocks;

namespace SpireFrontier;

// The first arrival owns the native run for this encounter.
internal sealed partial class EngineSession
{
    internal static EngineSession? Current { get; private set; }
    internal string Region { get; private set; } = "";
    private int _biome = -1;
    internal TextureRect? BiomeBackdrop() => _biome < 0 ? null :
        _overlay.Call("biome_backdrop",Region,_biome).AsGodotObject() as TextureRect;
    internal uint FormationSeed => _key.Length>=8 ? Convert.ToUInt32(_key[..8],16) : 0;
    internal bool Mirage => _encounterName==nameof(SfMirageBladeFight);
    internal decimal EnemyFactor(MegaCrit.Sts2.Core.Entities.Creatures.Creature c) =>
        _encounterName==nameof(SfSpinyPackFight) && c.Monster is MegaCrit.Sts2.Core.Models.Monsters.SpinyToad ? Scale*2m/3 : Scale;
    internal bool IsAstral { get; private set; }
    internal bool IsWastes { get; private set; }
    internal bool IsHarbor { get; private set; }
    internal static bool Active => Current != null;
    internal readonly Dictionary<CardModel, CardSpec> Cards = new(ReferenceEqualityComparer.Instance);
    internal bool FragileEncounter { get; private set; }
    internal decimal Scale { get; private set; } = 1m;
    internal Player? Player { get; private set; }
    internal RunState? State { get; private set; }
    internal ProgressState? Progress { get; private set; }
    private readonly Dictionary<PotionModel, int> _bottles = new(ReferenceEqualityComparer.Instance);
    internal void ShowExpeditionMap()
    {
        if (_entered && !_leaving && !IsPrologue && !IsLamp) _overlay.Call("battle_map");
    }

    private readonly CanvasLayer _overlay;
    private readonly string _input;
    private string _key = "";
    private string _encounterName="";
    internal int LampCheckpoint {get;private set;}
    internal bool LeaveLamp()
    {
        // Share the native turn / player-ready / modal checks used by active gear.
        if (!IsLamp || _overlay.GetTree().Paused || GearState()!=1) return false;
        QueueReturn(new JsonObject{["lampMenu"]=true});
        return true;
    }
    internal bool IsLamp => _encounterName==nameof(SfLampFight);
    internal GodotObject Lantern => _overlay.Get("lantern").AsGodotObject();
    internal bool IsPrologue => _encounterName==nameof(SfFirstTideFight);
    internal bool Counterstroke;
    private int _max;
    private int PartySize=1;
    private bool _won;
    private bool _leaving;
    private int _extraCards;
    private bool _subscribed;
    private bool _switched;
    private EngineSession(CanvasLayer overlay, string input) => (_overlay, _input) = (overlay, input);

    internal static void Start(CanvasLayer overlay, string input)
    {
        if (Current != null) return;
        if (RunManager.Instance.IsInProgress || NGame.Instance?.MainMenu == null)
        {
            if(overlay.Get("replica").AsString()!=""){overlay.Call("replica_return");return;}
            overlay.Call("engine_return", "{\"error\":\"原版局仍在运行，请先回到主菜单。\"}");
            return;
        }
        var session = new EngineSession(overlay, input);
        Current = session;
        overlay.Set("native_transition", true);
        _ = session.Enter();
    }

    private async Task Enter()
    {
        var run = RunManager.Instance;
        var game = NGame.Instance!;
        try
        {
            using var data = JsonDocument.Parse(_input);
            var request = data.RootElement;
            _key = request.GetProperty("key").GetString()!;
            FragileEncounter = request.TryGetProperty("ancient", out var gifts) && gifts.GetProperty("fragile").GetBoolean();
            // The expedition already applies each map's cap, including surges.
            Scale = Math.Clamp(request.GetProperty("percent").GetInt32(), 100, 250) / 100m;
            _max = request.GetProperty("max").GetInt32();
            var encounterName = _encounterName = request.GetProperty("encounter").GetString()!;
            if (IsLamp && request.TryGetProperty("checkpoint",out var cp) && OS.GetCmdlineArgs().Contains("--sf-lantern-dev"))
                LampCheckpoint=Math.Clamp(cp.GetInt32(),0,4);
            // Keep the undisguised scene id on the wire and derive the same formation on replicas.
            if(Mirage)encounterName=(Convert.ToUInt32(_key[..8],16)%5) switch {
                0=>nameof(SfTwoTimesFight),1=>"SoulNexusElite",2=>nameof(SfGateShotFight),
                3=>nameof(SfKilnGuardFight),_=>nameof(SfMirageBladeFight)
            };
            IsReplica = request.TryGetProperty("replica", out var mirror) && mirror.GetBoolean();
            if(IsReplica) ArrivalRound=request.GetProperty("round").GetInt32();
            var encounter = ForestLineup.Resolve(encounterName) ?? ModelDb.AllEncounters.FirstOrDefault(e => e.GetType().Name == encounterName)
                ?? throw new InvalidOperationException($"Unknown encounter: {encounterName}");
            var old = SaveManager.Instance.Progress;
            Progress = ProgressState.FromSerializable(old.ToSerializable(), new DeserializationContext());
            Progress.EnableFtues = false;

            // Install the mixed loadout before constructing the run. The game
            // creates the combat copies and performs its own shuffle and draw.
            Player = Player.CreateForNewRun<Ironclad>(UnlockState.all, NetSingleplayerGameService.defaultNetId);
            Player.Gold = 0;
            Player.Deck.Clear(silent: true);
            foreach (var relic in Player.Relics.ToArray()) Player.RemoveRelicInternal(relic, silent: true);
            foreach (var potion in Player.Potions.ToArray()) Player.DiscardPotionInternal(potion, silent: true);
            RegisterGear(Player,request);
            Loadout.Fill(Player, request, Cards, _bottles);
            Player.Creature.SetMaxHpInternal(_max);
            Player.Creature.SetCurrentHpInternal(request.GetProperty("hp").GetInt32());

            if(request.TryGetProperty("names",out var names))
                _names=names.EnumerateArray().Take(4).Select(n=>(n.GetString()??"").Trim()).ToArray();
            _roster[Player]=request.TryGetProperty("slot",out var slot)?slot.GetInt32():0;
            if(request.TryGetProperty("partySize",out var count))PartySize=Math.Clamp(count.GetInt32(),1,4);
            if(!IsReplica && request.TryGetProperty("escort",out var escort) && escort.GetBoolean())
                RegisterEscort();
            if(!IsReplica && request.TryGetProperty("companions",out var companions))
                foreach(var name in companions.EnumerateArray().Select(n=>n.GetString()).OfType<string>().Distinct())
                    if(!_stories.ContainsValue(name))RegisterCompanion(name);
#if FRONTIER_TEST
            if(!IsReplica)EngineProbe.PrepareStory(this);
#endif
            IsHarbor = request.TryGetProperty("map",out var region) && region.GetString()=="underdocks";
            Region=region.ValueKind==JsonValueKind.String ? region.GetString()! : "";
            if (request.TryGetProperty("biome",out var zone) && zone.TryGetInt32(out var index))
                _biome = index;
            IsAstral = region.ValueKind==JsonValueKind.String && region.GetString()=="astral";
            IsWastes = region.ValueKind==JsonValueKind.String && region.GetString()=="wastes";
            var act = Region switch {
                "underdocks"=>ModelDb.Act<Underdocks>().ToMutable(),
                "hive"=>ModelDb.Act<Hive>().ToMutable(),
                "factory" or "ruins" or "dune"=>ModelDb.Act<Glory>().ToMutable(),
                _=>ModelDb.Act<Overgrowth>().ToMutable()
            };
            State = RunState.CreateForNewRun([Player,.._companions.Keys], [act], [],
                GameMode.Standard, isCustom: true, ascensionLevel: 0, seed: _key[..10].ToUpperInvariant());
            run.SetUpNewSingleplayer(State, shouldSave: false);
            // Expedition charges and drop-in seats are not part of the tower
            // replay format. This writer belongs to the disposable run only.
            if (PartySize > 1 || _gear[Player].Count != 0) run.CombatReplayWriter.IsEnabled=false;
            await game.Transition.FadeOut();
            RequireRun();
            var cast=State.Players.Select(p=>p.Character).ToList();
            if(IsReplica && request.TryGetProperty("companions",out var actors))
                foreach(var name in actors.EnumerateArray().Select(n=>n.GetString()).OfType<string>())
                    cast.Add(StoryHero(name));
            await PreloadManager.LoadRunAssets(cast.Distinct().ToArray());
            await PreloadManager.LoadActAssets(State.Act);
            // Do not reacquire existing equipment (e.g. Strawberry grants HP only once).
            RequireRun();
            run.Launch();
            var node = NRun.Create(State);
            game.RootSceneContainer.SetCurrentScene(node);
            _switched = true;
            await run.SetActInternal(0);
            RequireRun();
            CombatManager.Instance.CombatWon += OnWon;
            CombatManager.Instance.CombatEnded += OnEnded;
            _subscribed = true;
            _overlay.GetTree().ProcessFrame += DriveEscort;
            GD.Print($"[SpireFrontier] Native start: {encounterName} scale={Scale} cards={Player.Deck.Cards.Count} players={State.Players.Count}");
            // This entry point accepts an explicit mutable encounter, writes room
            // history and performs the normal enter / preload / combat lifecycle.
            await run.EnterMapCoordDebug(State.Map.StartingMapPoint.coord, encounter.RoomType,
                model: encounter.ToMutable(), showTransition: false);
            RequireRun();
            _entered=true;
            _overlay.Set("native_transition", false);
            if(!IsFinale)WasteHooks.FitBackdrop();
            BindFinale(request);
            if (IsLamp) CombatManager.Instance.DebugOnlyGetState()?.Enemies.Select(c=>c.Monster).OfType<SfLamp>().Single().Bind(this);
            RecordSightings(CombatManager.Instance);
#if FRONTIER_TEST
            if (!IsReplica) EngineProbe.Entered(this);
#endif
        }
        catch (Exception ex)
        {
            GD.PrintErr($"[SpireFrontier] Battle entry: {ex}");
            QueueReturn(new JsonObject { ["error"] = "战斗加载失败，已保留开战前状态。" + ex.Message });
        }
    }

    private void RequireRun()
    {
        if (Current != this || _leaving || State == null || !ReferenceEquals(RunManager.Instance.DebugOnlyGetState(), State))
            throw new InvalidOperationException("战斗加载被中断，请重新进入本次遭遇。");
    }

    internal readonly HashSet<string> _seen = new();

    private void RecordSightings(CombatManager manager)
    {
        if (IsReplica || manager.DebugOnlyGetState() is not {} fight || !ReferenceEquals(fight.RunState,State)) return;
        foreach (var enemy in fight.Enemies)
        {
            if (!enemy.IsAlive || enemy.Monster is not {} monster) continue;
            var key = Mirage ? "mirage_blade" : monster is ForestMonster wild ? wild.Key : monster.Id.Entry.ToLowerInvariant();
            _seen.Add(key);
            if(Region=="ruins")FoundryRoster.Mark(this,enemy);
            foreach (var seat in _seats.Values)
                if (seat.Support != null && !seat.Offline) seat.Seen.Add(key);
        }
    }

    private void OnWon(CombatRoom room)
    {
        if (!ReferenceEquals(room.CombatState.RunState, State)) return;
        _won = true;
        foreach(var seat in _seats.Values)
            if(seat.Support is {} support && room.ExtraRewards.TryGetValue(support,out var drops))
                seat.Hunt=drops.Count(r=>r.GetType().Name.Contains("CardReward",StringComparison.Ordinal));
        if (Player != null && room.ExtraRewards.TryGetValue(Player, out var rewards))
            _extraCards = rewards.Count(r => r.GetType().Name.Contains("CardReward", StringComparison.Ordinal));
    }

    private void OnEnded(CombatRoom room)
    {
        if (ReferenceEquals(room.CombatState.RunState, State)) Complete(_won);
    }

    internal void Complete(bool win)
    {
        if (_leaving || Player == null) return;
        if (IsReplica) { QueueReturn(new JsonObject()); return; }
        if (IsPrologue)
        {
            // This intentional defeat is never a field receipt.
            QueueReturn(new JsonObject { ["key"]=_key, ["awakened"]=Counterstroke && Player.Creature.IsDead });
            return;
        }
        bool victory = win;
        win &= Player.Creature.CurrentHp > 0;
        var used = new JsonArray();
        foreach (var (bottle, index) in _bottles)
            if (!Player.Potions.Any(p => ReferenceEquals(p, bottle))) used.Add(index);
        var report = new JsonObject {
            ["key"] = _key, ["win"] = win, ["hp"] = win ? Player.Creature.CurrentHp : 0,
            ["statuses"] = StatusReport(Player,win),
            ["tail"] = Loadout.TailUsed(Player), ["relicUses"] = JsonSerializer.SerializeToNode(RelicUses(Player)),
            ["observed"] = JsonSerializer.SerializeToNode(_seen), ["growth"] = Math.Max(0, Player.Creature.MaxHp - _max), ["used"] = used, ["hunt"] = _extraCards
        };
        var results=new JsonObject();
        foreach(var (id,seat) in _seats)
            if(seat.Support!=null && !seat.Offline)results[id.ToString()]=seat.AllyResult(victory);
        if(results.Count>0)report["supports"]=results;
        if(results.Count>0)SendTerminalFrames(victory);
        GD.Print($"[SpireFrontier] Native result: victory={win} hp={Player.Creature.CurrentHp} spent={used.Count}");
        QueueReturn(report);
    }

    private void Detach()
    {
        DetachFinale();
        RemoveSupportHooks();
        if (!_subscribed) return;
        CombatManager.Instance.CombatWon -= OnWon;
        CombatManager.Instance.CombatEnded -= OnEnded;
        _overlay.GetTree().ProcessFrame -= DriveEscort;
        _subscribed = false;
    }

    private void QueueReturn(JsonObject result)
    {
        if (_leaving) return;
        _leaving = true;
        _overlay.Set("native_transition", true);
        Detach();
        // Leave after the native action and CombatEnded listeners have returned.
        Callable.From(() => { _ = ReturnAsync(result); }).CallDeferred();
    }

    private async Task ReturnAsync(JsonObject result)
    {
        try
        {
            var game = NGame.Instance!;
            if (_switched)
            {
                await game.ToSignal(game.GetTree().CreateTimer(0.45), SceneTreeTimer.SignalName.Timeout);
                if(IsReplica)await FinishReplicaDeaths(game);
                if (IsPrologue && result["awakened"]?.GetValue<bool>()==true)
                {
                    _overlay.Call("tide_fallen");
                    while (GodotObject.IsInstanceValid(_overlay) && _overlay.IsInsideTree() &&
                           _overlay.Call("tide_speaking").AsBool())
                        await game.ToSignal(game.GetTree(),SceneTree.SignalName.ProcessFrame);
                }
                // RunManager.CleanUp returns early with no State, leaving MapChanged
                // subscribed to a disposed map on retries after interrupted setup.
                if (!RunManager.Instance.IsInProgress && NRun.Instance is { } orphan &&
                    GodotObject.IsInstanceValid(orphan) && orphan.IsInsideTree() &&
                    orphan.GlobalUi?.MapScreen is { } map && GodotObject.IsInstanceValid(map))
                    map.CleanUp();
                await game.ReturnToMainMenu();
            }
            else
            {
                if (State != null && ReferenceEquals(RunManager.Instance.DebugOnlyGetState(), State))
                    RunManager.Instance.CleanUp();
                await game.Transition.FadeIn();
            }
        }
        catch (Exception ex)
        {
            GD.PrintErr($"[SpireFrontier] Native cleanup: {ex}");
            if (RunManager.Instance.IsInProgress && ReferenceEquals(RunManager.Instance.DebugOnlyGetState(), State))
                RunManager.Instance.CleanUp();
        }
        Deliver(result);
    }

    // A manual save-and-quit from the game's settings has already left the
    // temporary run. Restart the exact same encounter from its entry snapshot.
    internal static void MenuReturned()
    {
        if (Current is { _leaving: false, _switched: true } current && !RunManager.Instance.IsInProgress)
            current.Deliver(new JsonObject { ["retry"] = true });
    }

    private void Deliver(JsonObject report)
    {
        if (Current != this) return;
        Detach();
        Current = null;
        if (!GodotObject.IsInstanceValid(_overlay)) return;
        _overlay.Set("native_transition", false);
        if(IsReplica)
        {
            _overlay.Call("replica_return");
            return;
        }
        _overlay.Call("engine_return", report.ToJsonString());
#if FRONTIER_TEST
        EngineProbe.Returned(_overlay, report);
#endif
    }
}
