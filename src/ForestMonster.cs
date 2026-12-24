using System.Text.Json;
using BaseLib.Abstracts;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Rooms;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

internal sealed record WildMove(string Name, int Damage = 0, string Element = "", int Hits = 1,
    int Block = 0, int Strength = 0, int Dexterity = 0, int Summon = 0, string Effect = "",
    Disruption? Disrupt = null, WildMove? First = null, int BlockHits = 1)
{
    internal AbstractIntent[] Intents()
    {
        List<AbstractIntent> list = [];
        if (Disrupt!=null) list.AddRange(Disrupt.Intents(Name));
        if (Damage > 0) list.Add(Hits == 1 ? new SingleAttackIntent(Damage) : new MultiAttackIntent(Damage, Hits));
        if (Block > 0) list.Add(new DefendIntent());
        if (Strength > 0 || Dexterity > 0) list.Add(new BuffIntent());
        if (Summon > 0) list.Add(new SummonIntent());
        switch (Effect)
        {
            case "belt" or "finish" or "pillars" or "three" or "escort" or "rods" or "coils" or "weave" or "spawn" or "clay" or "torch" or "flames" or "restore" or "project" or "awaken" or "repairs" or "rescue" or "call" or "watch" or "court" or "walkers" or "plant" or "toad" or "serpent" or "bones" or "ferry" or "beasts":
                list.Add(new SummonIntent()); break;
            case "stele" or "guard" or "mask" or "armor" or "cover" or "rib": list.Add(new DefendIntent()); break;
            case "infection" or "curse": list.Add(new DebuffIntent()); break;
            case "feed" or "patch" or "mend" or "pulse": list.Add(new HealIntent()); break;
            case "royal" or "bless": list.Add(new DefendIntent()); list.Add(new BuffIntent()); break;
            case "open" or "flag" or "shine" or "stoke" or "hone" or "charge" or "reinforce" or "agility" or "surge" or "empower" or "build": list.Add(new BuffIntent()); break;
            case "silk": list.Add(new StatusIntent(1)); break;
            case "reflect" or "leave" or "heal" or "hunt" or "idle": list.Add(new UnknownIntent()); break;
        }
        return list.ToArray();
    }
}

internal sealed record WildSpec(string Name, int Hp, int Size, string Style, string Sheet,
    int Row, WildMove[] Moves, int Threshold = 0, WildMove[]? Phase = null, bool SyncPhase = false)
{
    private static readonly Dictionary<string,WildSpec> All = Read();
    internal static WildSpec For(string id) => All[id];
    private static Dictionary<string,WildSpec> Read()
    {
        using var stream = typeof(WildSpec).Assembly.GetManifestResourceStream("wildlife.json")!;
        return JsonSerializer.Deserialize<Dictionary<string,WildSpec>>(stream,
            new JsonSerializerOptions {PropertyNameCaseInsensitive=true})!;
    }
}

public abstract class ForestEncounter<T>(RoomType type) : CustomEncounterModel(type, autoAdd:false),
    ILocalizationProvider where T:ForestMonster
{
    private static T Unit => ModelDb.Monster<T>();
    public override bool IsValidForAct(ActModel act) => false;
    public override IEnumerable<MonsterModel> AllPossibleMonsters => Unit is SfGroveWarden ? [Unit,ModelDb.Monster<SfLeftSapling>(),ModelDb.Monster<SfRightSapling>()] : [Unit];
    protected override IReadOnlyList<(MonsterModel,string?)> GenerateMonsters() => [(Unit.ToMutable(), null)];
    public List<(string,string)> Localization => new EncounterLoc(Unit.Spec.Name, "倒在了远征途中。");
}

public abstract class ForestMonster(string key) : CustomMonsterModel, ILocalizationProvider
{
    internal string Key => key;
    internal virtual WildSpec Spec => WildSpec.For(Key);
    internal bool Toxic => Moves.Any(m => m.Element.Contains("poison"));
    internal string Strike { get; private set; } = "";
    internal string ReplayElement { get; set; } = "";
    internal int MotionSerial { get; private set; }
    internal string Motion { get; private set; } = "";
    internal string MotionElement { get; private set; } = "";
    internal const string ArtRoot = "res://SpireFrontier/demo/";
    public override bool HasDeathSfx => false;
    public override bool ShouldShowInCompendium => false;
    public override int MinInitialHp => Spec.Hp;
    public override int MaxInitialHp => Spec.Hp;
    protected override string VisualsPath => ArtRoot + "art/wildlife/" + Spec.Sheet + ".png";
    // A one-time variant needs its own ID so reinforcement clients can
    // distinguish it from the usual attack in exactly the same cycle slot.
    private IEnumerable<WildMove> Moves => Spec.Moves.Concat(Spec.Phase ?? [])
        .Concat(Spec.Moves.Select(m=>m.First).OfType<WildMove>());
    private static string MoveId(int i) => $"FOREST_{i}_MOVE";
    public List<(string,string)> Localization => new MonsterLoc(Spec.Name, Moves.Select((m,i)=>(MoveId(i),m.Name)));

    internal WildMove? Announced => Moves.Where((m,i) => MoveId(i)==NextMove.Id).FirstOrDefault();
    internal void Record(string action)
    {
        MotionSerial++;
        Motion = action;
        MotionElement = action=="Attack" ? (EngineSession.Current?.IsReplica==true ? ReplayElement : Strike) : "";
    }

    public override async Task AfterAddedToRoom()
    {
        await base.AfterAddedToRoom();
        if(EngineSession.Current is {IsReplica:false} && Constructs.Built(Key))await Constructs.Grant(Creature);
    }

    protected override MonsterMoveStateMachine GenerateMoveStateMachine()
    {
        var rotations = Moves.Select((m,i) => new MoveState(MoveId(i), targets => Act(m,targets), m.Intents())).ToArray();
        if (this is FoundryMonster foundry) return foundry.Rotation(rotations);
        if (this is BurrowMonster burrow) return burrow.Rotation(rotations);
        if (this is AstralMonster astral) return astral.Rotation(rotations);
        if (this is WasteMonster waste) return waste.Rotation(rotations);
        var states = new List<MonsterState>(rotations);
        int boundary = Spec.Moves.Length;
        int start = Spec.Moves[0].Summon > 0 ? 1 : 0;
        if (Spec.SyncPhase && Spec.Phase?.Length != boundary-start)
            throw new InvalidOperationException($"{Key}: phase must match the repeating cycle");
        for (int i=0; i<rotations.Length; i++)
        {
            int next = i+1==boundary ? start : i+1;
            if (i>=boundary) rotations[i].FollowUpState = rotations[i+1==rotations.Length ? boundary : i+1];
            else if (Key=="jade_jiao" && i>0)
            {
                var call = new ConditionalBranchState("CALL_"+i);
                call.AddState(rotations[0], () => !CombatState!.Enemies.Any(c=>c.IsAlive && c.Monster is SfJiaoPup));
                call.AddState(rotations[next], () => true);
                states.Add(call);
                rotations[i].FollowUpState=call;
            }
            else if (Spec.Phase is null) rotations[i].FollowUpState = rotations[next];
            else
            {
                var branch = new ConditionalBranchState("PHASE_"+i);
                // Cross the threshold without resetting a telegraphed combo.
                // The warden's single summon has no counterpart in phase two.
                int phaseNext = boundary + (Spec.SyncPhase ? next-start : 0);
                branch.AddState(rotations[phaseNext], () => Creature.CurrentHp*100 <= Spec.Threshold*Creature.MaxHp);
                branch.AddState(rotations[next], () => true);
                states.Add(branch);
                rotations[i].FollowUpState = branch;
            }
        }
        return new MonsterMoveStateMachine(states, rotations[0]);
    }

    private async Task Act(WildMove move,IReadOnlyList<Creature> targets)
    {
        if(this is FoundryMonster foundry)move=foundry.Effective(move);
        if (move.Damage > 0)
        {
            Strike = EngineSession.Current?.Mirage==true ? "water+wind" : move.Element;
            try
            {
                await DamageCmd.Attack(move.Damage).FromMonster(this).WithHitCount(move.Hits)
                    .WithAttackerAnim("Attack", .24f)
                    .WithHitFx(Spec.Style=="heavy" ? "vfx/vfx_attack_blunt" : "vfx/vfx_attack_slash")
                    .Execute(null);
            }
            finally { Strike = ""; }
        }
        else await CreatureCmd.TriggerAnim(Creature, "Cast", .32f);
        if (!Creature.IsAlive) return;
        if (move.Disrupt!=null) await move.Disrupt.Apply(Creature,targets);
        if (this is FoundryMonster factory) await factory.Resolve(move,targets);
        if (this is BurrowMonster burrow) await burrow.Resolve(move,targets);
        if (this is AstralMonster astral) await astral.Resolve(move);
        if (this is WasteMonster waste) await waste.Resolve(move);
        for (int i=0; i<move.Summon; i++)
        {
            if (Key=="jade_jiao")
            {
                if (!CombatState!.Enemies.Any(c=>c.IsAlive && c.Monster is SfJiaoPup))
                {
                    var pup=await CreatureCmd.Add<SfJiaoPup>(CombatState!,"Young");
                    await PowerCmd.Apply<MinionPower>(new ThrowingPlayerChoiceContext(),pup,1,Creature,null);
                }
                break;
            }
            string slot = $"Sapling{i+1}";
            if (i%2==0) await CreatureCmd.Add<SfLeftSapling>(CombatState!,slot);
            else await CreatureCmd.Add<SfRightSapling>(CombatState!,slot);
        }
        if (move.Dexterity>0) await PowerCmd.Apply<DexterityPower>(new ThrowingPlayerChoiceContext(),
            Creature,move.Dexterity,Creature,null);
        if (move.Block>0) for(int part=0;part<move.BlockHits;part++)
            await CreatureCmd.GainBlock(Creature,move.Block,ValueProp.Move,null);
        if (move.Strength>0) await PowerCmd.Apply<StrengthPower>(new ThrowingPlayerChoiceContext(),
            Creature, move.Strength, Creature, null);
    }

    public override NCreatureVisuals CreateCustomVisuals()
    {
        var unit = ResourceLoader.Load<PackedScene>(ArtRoot+"wild_actor.tscn").Instantiate<Node2D>();
        // Native combat and reinforcement replicas both create the same actor
        // from the encounter and slot. Never size a summon by living count.
        var state = Creature.CombatState;
        string scene = state?.Encounter switch
        {
            WasteGroup group => group.VisualScene,
            SfGroveWardenFight => ArtRoot+"grove_court.tscn",
            SfJadeJiaoFight => ArtRoot+"jiao_pool.tscn",
            Formation pack => $"auto/{Math.Clamp(pack.VisualCount, 1, 4)}",
            _ => "auto/1"
        };
        var bounds = unit.Call("configure", Key, Spec.Size, scene, Creature.SlotName ?? "").AsVector2();
        var body = PaintedActor.Build("ForestBody", unit, bounds.X, bounds.Y);
        // Leave room for the health bars of a second row of enemies.
        int gap = scene.EndsWith("fae_trial.tscn", StringComparison.Ordinal) ? 33 : bounds.Y <= 205 ? 49 : 62;
        body.GetNode<Marker2D>("IntentPos").Position = new(0, -bounds.Y-gap);
        return body;
    }
}

[HarmonyPatch]
internal static class ForestPresentation
{
    [HarmonyPostfix, HarmonyPatch(typeof(NCreature),nameof(NCreature.SetAnimationTrigger))]
    private static void Animate(NCreature __instance,string trigger)
    {
        if (__instance.Entity.Monster is not ForestMonster m || trigger is not ("Hit" or "Attack" or "Cast" or "Dead")) return;
        m.Record(trigger);
        __instance.Visuals.Body.Call("perform", trigger, m.MotionElement);
    }

    [HarmonyPrefix, HarmonyPatch(typeof(NCreature),nameof(NCreature.StartDeathAnim))]
    private static void Death(NCreature __instance) => Animate(__instance,"Dead");

    [HarmonyPostfix, HarmonyPatch(typeof(NIntent),nameof(NIntent.UpdateIntent))]
    private static void Tint(NIntent __instance, AbstractIntent intent, Creature owner)
    {
        if (owner.Monster is not (ForestMonster or FinaleBoss) && EngineSession.Current is not ({IsHarbor:true} or {Region:"dune" or "factory" or "ruins"})) return;
        if(EngineSession.Current?.Mirage==true && owner.GetCreatureNode()?.Visuals is {} figure)
            figure.Modulate=new Color(.54f,1.12f,1.27f,.79f);
        if (owner.Monster is ForestMonster burrow && (burrow is BurrowMonster || burrow.Key=="court_clerk") && owner.GetCreatureNode()?.Visuals.Body is {} actor &&
            actor.HasMethod("tell") && burrow.Announced is {} next)
            actor.Call("tell",next.Hits,next.Name);
        var icon = __instance.GetNode<Sprite2D>("%Intent");
        string tag = intent is AttackIntent ? ForestDamage.IntentElement(owner) : "";
        if (tag=="") { icon.Material=null; return; }
        var fx=new ShaderMaterial { Shader=ResourceLoader.Load<Shader>(ForestMonster.ArtRoot+"element.gdshader") };
        fx.SetShaderParameter("ice",tag.Contains("ice"));
        fx.SetShaderParameter("volt",tag.Contains("volt"));
        fx.SetShaderParameter("solar",tag.Contains("light"));
        fx.SetShaderParameter("stardust",tag.Contains("dust"));
        fx.SetShaderParameter("fire",tag.Contains("fire"));
        fx.SetShaderParameter("earth",tag.Contains("earth"));
        fx.SetShaderParameter("toxin",tag.Contains("poison"));
        fx.SetShaderParameter("water",tag.Contains("water"));
        fx.SetShaderParameter("shadow",tag.Contains("dark"));
        fx.SetShaderParameter("doom",tag.Contains("doom"));
        fx.SetShaderParameter("gale",tag.Contains("wind"));
        icon.Material=fx;
    }
}
