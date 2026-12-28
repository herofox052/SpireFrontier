using System.Text.Json;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Multiplayer;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes.CommonUi;
using MegaCrit.Sts2.Core.Nodes.Relics;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

internal sealed record BiomeRelic(string Name,int[] Power,bool Recharge=false,bool Passive=false)
{
    private static readonly Dictionary<string,BiomeRelic> All = Load();
    // Pael's crafted gear is displayed by the expedition tray, not ModelDb.
    // The heart is resolved only after victory in the expedition settlement.
    internal static bool Known(string id)=>id is "pael_gore" or "pael_hide" or "pael_heart" || All.ContainsKey(id);
    private static Dictionary<string,BiomeRelic> Load()
    {
        using var file=typeof(BiomeRelic).Assembly.GetManifestResourceStream("active_relics.json")!;
        return JsonSerializer.Deserialize<Dictionary<string,BiomeRelic>>(file,
            new JsonSerializerOptions {PropertyNameCaseInsensitive=true})!;
    }

    internal static Dictionary<int,Charge> Equipped(JsonElement request)
    {
        var slots=new Dictionary<int,Charge>();
        int i=0;
        foreach(var item in request.GetProperty("relics").EnumerateArray())
        {
            var id=item.GetProperty("id").GetString()!;
            if(id is "pael_gore" or "pael_hide")
            {
                var amount=item.GetProperty("amount").GetInt32();
                if(amount>0)slots[i]=new Charge(id,amount,1,false,true);
            }
            else if(All.TryGetValue(id,out var spec))
            {
                int tier=item.GetProperty("tier").GetInt32();
                if(tier is <0 or >3)throw new InvalidDataException("Invalid relic tier");
                var initial=spec.Recharge ? item.GetProperty("charges").GetInt32() : 1;
                if(initial is <0 or >3)throw new InvalidDataException("Invalid initial charge");
                slots[i]=new Charge(id,spec.Power[tier],initial,spec.Recharge,spec.Passive);
            }
            i++;
        }
        return slots;
    }

    internal sealed class Charge(string id,int amount,int initial,bool rechargeable,bool passive)
    {
        public bool Rechargeable => rechargeable;
        public bool Passive => passive;
        private int _turns;

        internal static bool Due(string id,int t) => id switch {
                "cryo_timer" or "cap_band" or "fire_gauge" or "old_gavel" or "eternal_loop" or "tear_flame" or "whale_harp"=>t%2==0,
                "gear_raven" or "king_lights" or "feather_scale" or "seven_halo"=>t==2,
                "storm_circlet" or "green_vial" or "memory_lamp" or "wing_mask"=>t%3==0,
                "depth_bell"=>t==3,
                "blue_book" or "dawn_hand" or "gate_belt" or "rain_claw" or "split_edge"=>t==2,
                "wing_drum" or "counter_song" or "silk_coat" or "soul_chisel" or "cinder_cup"=>t%2==0,
                "molt_sack"=>t==3,
                "glass_eye" or "jade_heart" or "second_grain" or "lake_skin" or "mirror_loop" or "torch_ring"=>t%3==0,
                "eclipse_veil" or "sky_post" or "gate_gauge" or "moon_sail" or "passage" or "rib_fork"=>t==2,
                "hawk_talon" or "wing_censer" or "ossuary" or "cyst_censer"=>t%2==0,
                "fleet_key" or "star_pot" or "guiding_light" or "wolf_mantle" or "soul_dial" or "black_prism"=>t%3==0,
                "eddy_compass"=>t==3,
                "night_veil" or "sluice_gate"=>t%2==0,
                "lotus_bowl" or "lure_lamp" or "red_chain"=>t%3==0,
                _=>t==1
            };

        internal async Task StartTurn(Player player,bool overflowAtStart)
        {
            if (passive && Due(id,++_turns))await Fire(player,overflowAtStart);
        }
        public int Used;
        public int Remaining => initial-Used;
        public bool Queued;

        internal async Task Fire(Player player,bool overflowAtStart=false)
        {
            var self=player.Creature;
            var foes=self.CombatState!.HittableEnemies.ToArray();
            // Untargetable enemies still count for defensive passives. Self buffs
            // and draws must work even if every enemy is currently hiding.
            if(foes.Length==0 && !passive)return;
            int LivingFoes()=>self.CombatState!.Enemies.Count(enemy=>enemy.IsAlive);
            var ctx=new ThrowingPlayerChoiceContext();
            int n=amount;
            Task Hit(Creature foe,int strength,ForestElement element=ForestElement.Physical) =>
                ForestDamage.RelicHit(ctx,self,foe,strength,element);
            async Task Sweep(int strength,ForestElement element=ForestElement.Physical)
            {
                foreach(var foe in foes)if(foe.IsAlive)await Hit(foe,strength,element);
            }
            switch(id)
            {
                case "cryo_timer":case "cap_band":case "alchemy_ring":
                    if(id!="cap_band" && self.GetPower<SfRime>() is {} rime)await PowerCmd.Remove(rime);
                    if(id!="cryo_timer" && self.GetPower<SfShock>() is {} shock)await PowerCmd.Remove(shock);
                    if(id=="alchemy_ring" && self.GetPower<SfScorch>() is {} fire)await PowerCmd.Remove(fire);
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "tear_flame":
                    if(self.GetPower<SfScorch>() is {} flames)await PowerCmd.Remove(flames);
                    await PowerCmd.Apply<VigorPower>(ctx,self,n,self,null);break;
                case "cold_magnet":await Sweep(n,ForestElement.Ice);break;
                case "volt_spear":await Hit(foes.MaxBy(c=>c.CurrentHp)!,n,ForestElement.Volt);break;
                case "palm_gun":await Sweep(n,ForestElement.Fire|ForestElement.Poison);break;
                case "spring_punch":
                    int gained=(int)await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);
                    if(gained>0)await Hit(foes.MinBy(c=>c.CurrentHp)!,gained);
                    break;
                case "law_book":
                    await Sweep(n);
                    foreach(var c in foes.Where(c=>c.IsAlive))await PowerCmd.Apply<VulnerablePower>(ctx,c,1,self,null);
                    break;
                case "one_key":await Hit(foes.MaxBy(c=>c.CurrentHp)!,n,ForestElement.Dark);break;
                case "royal_flail":await Hit(foes.MaxBy(c=>c.CurrentHp)!,n,ForestElement.Fire);break;
                case "ocean_song":
                    await Sweep(n,ForestElement.Water);
                    if(self.CombatState?.HittableEnemies.Any()==true)await CardPileCmd.Draw(ctx,1,player);
                    break;
                case "wing_pin":await Sweep(n,ForestElement.Ice|ForestElement.Volt);break;
                case "helix":case "wing_mask":
                case "wax_veil":case "mirror_loop":await PowerCmd.Apply<ArtifactPower>(ctx,self,n,self,null);break;
                case "pael_gore":
                case "rime_pick":case "fire_gauge":case "wing_drum":case "stone_smile":case "split_edge":await PowerCmd.Apply<VigorPower>(ctx,self,n,self,null);break;
                case "forge_hammer":case "crab_jet":
                    var crab=foes.MaxBy(c=>c.CurrentHp)!;
                    await Hit(crab,n);
                    if(crab.IsAlive)await PowerCmd.Apply<VulnerablePower>(ctx,crab,1,self,null);
                    break;
                case "spare_arm":case "coil_plate":case "jade_heart":case "soul_chisel":await PowerCmd.Apply<PlatingPower>(ctx,self,n,self,null);break;
                case "green_vial":case "depth_bell":case "molt_sack":case "lake_skin":await CreatureCmd.Heal(self,n);break;
                case "pit_mill":await Sweep(n,ForestElement.Earth);break;
                case "oath_quill":case "gear_raven":case "memory_lamp":case "blue_book":case "second_grain":await CardPileCmd.Draw(ctx,n,player);break;
                case "glass_eye":await PowerCmd.Apply<SfBlind>(ctx,foes,n,self,null);break;
                case "worm_gear":
                    await Hit(foes.MinBy(c=>c.CurrentHp)!,n,ForestElement.Dark);
                    if(self.CombatState?.HittableEnemies.Any()==true)await CardPileCmd.Draw(ctx,1,player);
                    break;
                case "pael_hide":
                case "track_belt":case "eternal_loop":case "pond_guard":await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "whale_harp":case "counter_song":await PowerCmd.Apply<SfWet>(ctx,foes,n,self,null);break;
                case "echo_bell":
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);
                    await Sweep(n,ForestElement.Water);break;
                case "silk_coat":await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "brew_set":case "brood_pin":await PowerCmd.Apply<PoisonPower>(ctx,foes,n,self,null);break;
                case "old_gavel":case "silk_vise":await PowerCmd.Apply<WeakPower>(ctx,foes,n,self,null);break;
                case "feather_scale":case "earth_sole":await PowerCmd.Apply<DexterityPower>(ctx,self,n,self,null);break;
                case "fault":await Hit(foes.MaxBy(c=>c.CurrentHp)!,n+self.Block,ForestElement.Earth);break;
                case "king_lights":case "dawn_hand":await PlayerCmd.GainEnergy(n,player);break;
                case "clock_gong":
                    if(self.GetPower<SfLag>() is {} lag)await PowerCmd.Remove(lag);
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "face_hammer":await Hit(foes.MaxBy(c=>c.CurrentHp)!,n,ForestElement.Earth|ForestElement.Dark);break;
                case "seven_halo":case "storm_circlet":case "gate_banner":case "torch_ring":await PowerCmd.Apply<StrengthPower>(ctx,self,n,self,null);break;
                case "gate_belt":
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);
                    await PlayerCmd.GainEnergy(1,player);break;
                case "sun_scope":
                    var aim=foes.MinBy(c=>c.CurrentHp)!;
                    await Hit(aim,n,ForestElement.Fire);
                    if(aim.IsAlive)await PowerCmd.Apply<SfScorch>(ctx,aim,2,self,null);
                    break;
                case "rain_claw":
                    await PowerCmd.Apply<PoisonPower>(ctx,foes,n,self,null);
                    await PowerCmd.Apply<SfWet>(ctx,foes,1,self,null);break;
                case "lake_moon":await Sweep(n,ForestElement.Water|ForestElement.Wind);break;
                case "rainbow_lens":await Sweep(n,ForestElement.Fire|ForestElement.Earth);break;
                case "cinder_cup":
                    if(self.GetPower<SfScorch>() is {} scorch)await PowerCmd.ModifyAmount(ctx,scorch,-Math.Min(n,scorch.Amount),self,null);
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "red_sun":await PowerCmd.Apply<SfScorch>(ctx,foes,n,self,null);break;
                case "meteor_glass":await PlayerCmd.GainStars(n,player);break;
                case "hawk_talon":await PowerCmd.Apply<VigorPower>(ctx,self,n,self,null);break;
                case "star_maw":await Hit(foes.MaxBy(c=>c.CurrentHp)!,n+2*Math.Min(5,player.PlayerCombatState!.Stars));break;
                case "dawn_halo":await PowerCmd.Apply<ArtifactPower>(ctx,self,n,self,null);break;
                case "wing_censer":await CreatureCmd.GainBlock(self,n+(overflowAtStart || self.HasPower<SfOverflow>()?4:0),ValueProp.Unpowered,null);break;
                case "sun_dial":
                    if(self.GetPower<SfOverflow>() is {} glow)await PowerCmd.Remove(glow);
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "deity_tear":await PowerCmd.Apply<PlatingPower>(ctx,self,n,self,null);break;
                case "eclipse_veil":await PowerCmd.Apply<WeakPower>(ctx,foes,n,self,null);break;
                case "prism_eye":await Sweep(n,ForestElement.Light);break;
                case "fleet_key":await CreatureCmd.GainBlock(self,n+2*LivingFoes(),ValueProp.Unpowered,null);break;
                case "captain_mark":await CreatureCmd.GainBlock(self,n*LivingFoes(),ValueProp.Unpowered,null);break;
                case "rescue_call":
                    foreach(var foe in foes)if(foe.GetPower<ArtifactPower>() is {} plate)await PowerCmd.Decrement(plate);
                    await PowerCmd.Apply<VulnerablePower>(ctx,foes,n,self,null);break;
                case "star_pot":await PlayerCmd.GainStars(n,player);await PlayerCmd.GainEnergy(1,player);break;
                case "comet_hammer":await PowerCmd.Apply<StrengthPower>(ctx,self,n,self,null);break;
                case "red_anvil":
                    int stars=Math.Min(3,player.PlayerCombatState!.Stars);
                    if(stars>0)await PlayerCmd.LoseStars(stars,player);
                    await Sweep(n+stars*4);break;
                case "sky_post":await CardPileCmd.Draw(ctx,n,player);break;
                case "guiding_light":
                    if(self.GetPower<SfStarDust>() is {} mote)await PowerCmd.Decrement(mote);
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "return_bridge":
                    if(self.GetPower<SfStarDust>() is {} dust)
                    {
                        int stored=dust.Amount;
                        await PowerCmd.Remove(dust);
                        await PlayerCmd.GainStars(stored,player);
                    }
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "last_bell":await PowerCmd.Apply<DoomPower>(ctx,foes,n,self,null);break;
                case "ossuary":await CreatureCmd.GainBlock(self,n*LivingFoes(),ValueProp.Unpowered,null);break;
                case "kings_pistol":await Hit(foes.MinBy(c=>c.CurrentHp)!,n,ForestElement.Doom);break;
                case "raven_pin":await PowerCmd.Apply<SfBlind>(ctx,foes,n,self,null);break;
                case "black_prism":await Sweep(n,ForestElement.Dark);break;
                case "eclipse_drive":
                    await PowerCmd.Apply<SfDarkSurge>(ctx,self,n,self,null);
                    await Sweep(8,ForestElement.Dark);break;
                case "cyst_censer":await PowerCmd.Apply<PoisonPower>(ctx,foes,n,self,null);break;
                case "beak_mask":await PowerCmd.Apply<ArtifactPower>(ctx,self,n,self,null);break;
                case "thorn_beads":
                    await PowerCmd.Apply<SfImmuneWeakness>(ctx,foes,n,self,null);
                    await PowerCmd.Apply<PoisonPower>(ctx,foes,5,self,null);break;
                case "stone_fist":await PowerCmd.Apply<VigorPower>(ctx,self,n,self,null);break;
                case "rib_fork":await Sweep(n,ForestElement.Doom);break;
                case "titan_pulse":
                    if(self.GetPower<DoomPower>() is {} doom)await PowerCmd.Remove(doom);
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "passage":await CardPileCmd.Draw(ctx,n,player);await PlayerCmd.GainEnergy(1,player);break;
                case "soul_dial":await PowerCmd.Apply<SfSway>(ctx,foes,n,self,null);break;
                case "grave_anchor":await Sweep(n,ForestElement.Wind|ForestElement.Doom);break;
                case "antler_call":await PowerCmd.Apply<VigorPower>(ctx,self,n*LivingFoes(),self,null);break;
                case "wolf_mantle":
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);
                    await PowerCmd.Apply<DexterityPower>(ctx,self,1,self,null);break;
                case "night_snare":
                    var prey=foes.MaxBy(c=>c.CurrentHp)!;
                    await Hit(prey,n,ForestElement.Dark);
                    if(prey.IsAlive)await PowerCmd.Apply<WeakPower>(ctx,prey,2,self,null);break;
                case "gate_gauge":await Sweep(n,ForestElement.Water);break;
                case "sluice_gate":
                case "shell_buckler":await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);break;
                case "steam_gun":await Hit(foes.MaxBy(c=>c.CurrentHp)!,n,ForestElement.Water);break;
                case "drowned_bell":
                case "night_veil":await PowerCmd.Apply<SfBlind>(ctx,foes,n,self,null);break;
                case "moon_sail":
                case "lure_lamp":await CardPileCmd.Draw(ctx,n,player);break;
                case "wake_lantern":await Sweep(n,ForestElement.Dark);break;
                case "reef_crown":await PowerCmd.Apply<ThornsPower>(ctx,self,n,self,null);break;
                case "bone_dirk":await Hit(foes.MinBy(c=>c.CurrentHp)!,n+self.Block);break;
                case "jiao_charm":await PowerCmd.Apply<SfWet>(ctx,foes,n,self,null);break;
                case "lotus_bowl":await CreatureCmd.Heal(self,n);break;
                case "tide_fork":
                case "rotor_heart":
                    await Sweep(n,ForestElement.Water);
                    await Sweep(n,id=="tide_fork"?ForestElement.Water:ForestElement.Dark);
                    break;
                case "ink_flask":
                    await PowerCmd.Apply<SfBlind>(ctx,foes,n,self,null);
                    await PowerCmd.Apply<WeakPower>(ctx,foes,1,self,null);
                    break;
                case "eddy_compass":await PlayerCmd.GainEnergy(n,player);break;
                case "red_chain":
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);
                    await PowerCmd.Apply<SfWet>(ctx,foes,1,self,null);
                    break;
                case "ink_lotus":
                    await PlayerCmd.GainEnergy(1,player);
                    await CardPileCmd.Draw(ctx,n,player);
                    break;
                case "ink_mask":
                    await PowerCmd.Apply<WeakPower>(ctx,foes,n,self,null);
                    break;
                case "ink_shell":
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);
                    await CardPileCmd.Draw(ctx,player);
                    break;
                case "seed_heart":
                    await CreatureCmd.Heal(self,n);
                    await CreatureCmd.GainBlock(self,5,ValueProp.Unpowered,null);
                    break;
                case "thorn_coil":
                    await PowerCmd.Apply<ThornsPower>(ctx,self,2,self,null);
                    await Sweep(n);
                    break;
                case "bark_gate":
                    await CreatureCmd.GainBlock(self,n,ValueProp.Unpowered,null);
                    await PowerCmd.Apply<DexterityPower>(ctx,self,1,self,null);
                    break;
                case "bone_fang":await Hit(foes.MinBy(c=>c.CurrentHp)!,n);break;
                case "bone_drum":await PowerCmd.Apply<StrengthPower>(ctx,self,n,self,null);break;
                case "bone_horn":
                    await PowerCmd.Apply<VulnerablePower>(ctx,foes,n,self,null);
                    await Sweep(5);
                    break;
                case "grove_lamp":
                    await CreatureCmd.Heal(self,n);
                    await PlayerCmd.GainEnergy(1,player);
                    break;
                case "grove_crown":await PowerCmd.Apply<DexterityPower>(ctx,self,n,self,null);break;
                case "grove_bow":
                case "bog_sting":
                    var target=foes.MaxBy(c=>c.CurrentHp)!;
                    await ForestDamage.RelicHit(ctx,self,target,n,id=="grove_bow"?ForestElement.Wind:ForestElement.Poison,hits:2);
                    break;
                case "gale_rotor":await Sweep(n,ForestElement.Wind);break;
                case "gale_conch":
                    await PowerCmd.Apply<SfSway>(ctx,foes,n,self,null);
                    await Sweep(6,ForestElement.Wind);
                    break;
                case "gale_boot":
                    await PowerCmd.Apply<SfImbuePower>(ctx,self,n,self,null);
                    await PlayerCmd.GainEnergy(1,player);
                    break;
                case "bog_cap":
                    await PowerCmd.Apply<PoisonPower>(ctx,foes,n,self,null);
                    await PowerCmd.Apply<WeakPower>(ctx,foes,1,self,null);
                    break;
                case "bog_spider":
                    foreach(var foe in foes)
                        if(foe.IsAlive)await Hit(foe,foe.GetPowerAmount<PoisonPower>()>0?2*n:n,ForestElement.Poison);
                    break;
                default:throw new InvalidOperationException("Unknown active relic: "+id);
            }
        }
    }
}

internal sealed partial class EngineSession
{
    // Keyed by player and equipment index. Duplicate items never share charges.
    private readonly Dictionary<Player,Dictionary<int,BiomeRelic.Charge>> _gear=new();
    private readonly Dictionary<Player,int> _equipmentSize=new();
    private readonly HashSet<int> _mirrorSpent=new();
    private void RegisterGear(Player p,JsonElement request)
    {
        RegisterTravelerTurns(p,request.GetProperty("crew"));
        if(request.TryGetProperty("bonds",out var list))_bondTurns[p]=new BondTurns(list);
        _gear[p]=BiomeRelic.Equipped(request);
        _equipmentSize[p]=request.GetProperty("relics").GetArrayLength();
    }

    // Snapshot and settlement share the same per-slot use counters. Only
    // equipment with persistent charges needs to report its consumption.
    private int[] RelicUses(Player p)
    {
        // Preserve the ten-entry minimum of receipts saved by older builds.
        var counts=new int[Math.Max(10,_equipmentSize.GetValueOrDefault(p))];
        if(_gear.TryGetValue(p,out var slots))
            foreach(var (i,c) in slots)if(c.Rechargeable)counts[i]=c.Used;
        return counts;
    }

    // Overflow resolves and clears before the side-start relics. Remember
    // only this turn's participants, not the previous party or another run.
    private readonly HashSet<Player> _overflowAtStart=new();
    internal void SnapshotGearTurn(IReadOnlyList<Creature> participants)
    {
        _overflowAtStart.Clear();
        foreach (var c in participants)
            if (c.Player is {} p && c.HasPower<SfOverflow>())_overflowAtStart.Add(p);
    }

    internal async Task StartGearTurn(Task previous,IReadOnlyList<Creature> participants)
    {
        await previous;
        // Count only turns an equipped player actually takes, including late arrivals.
        foreach (var unit in participants)
            if (unit.Player is {} p && _gear.TryGetValue(p,out var gear))
            {
                if (unit.IsAlive && Current==this && !_leaving && _bondTurns.TryGetValue(p,out var turns))
                    await turns.Start(p);
                foreach (var slot in gear.Values)
                    if (unit.IsAlive && Current==this && !_leaving) await slot.StartTurn(p,_overflowAtStart.Contains(p));
            }
    }

    internal int GearLeft(int slot)
    {
        if(Player==null || !_gear.TryGetValue(Player,out var slots) || !slots.TryGetValue(slot,out var item))
            return 0;
        return item.Remaining;
    }

    private int[] SpentSlots(Player p) => _gear.TryGetValue(p,out var slots)
        ? slots.Where(pair=>pair.Value.Remaining<=0 || pair.Value.Queued)
            .Select(pair=>pair.Key).Order().ToArray()
        : [];

    internal bool GearLocked(int slot)
    {
        if(Player==null || !_gear.TryGetValue(Player,out var slots) || !slots.TryGetValue(slot,out var charge))return true;
        return charge.Passive || charge.Remaining<=0 || charge.Queued || (IsReplica && _mirrorSpent.Contains(slot));
    }

    private bool CanActivate(Player p)
    {
        var manager=CombatManager.Instance;
        return Current==this && _entered && !_leaving && !IsPrologue && p.Creature.IsAlive &&
            manager.IsInProgress && !manager.IsPaused && !manager.IsEnding &&
            manager.DebugOnlyGetState() is {CurrentSide:CombatSide.Player} state &&
            ReferenceEquals(state.RunState,State) && state.HittableEnemies.Any() &&
            RunManager.Instance.ActionQueueSynchronizer.CombatState.ToString()=="PlayPhase" &&
            !manager.IsPlayerReadyToEndTurn(p);
    }
    // Shared mechanisms stay operable by the battle owner after a knockout
    // while a living reinforcement still has an open player turn.
    internal bool CanChooseFinale() => IsFinale && !IsReplica && Player!=null &&
        (GearState()==1 || (Player.Creature.IsDead && NModalContainer.Instance?.OpenModal==null &&
            State?.Players.Any(p=>!IsCompanion(p) && CanActivate(p))==true));

    internal int GearState()
    {
        if(Player==null || !_entered || _leaving || IsPrologue)return -1;
        bool active=IsReplica ? ReplicaReady && _activeReplica : CanActivate(Player);
        if(NModalContainer.Instance?.OpenModal!=null)active=false;
        return active ? 1 : 0;
    }

    internal bool ClickRelic(int slot)
    {
        if(Player==null || GearState()!=1 || GearLocked(slot))return false;
        return IsReplica ? _overlay.Call("replica_order","relic",slot,-1).AsBool() : QueueRelic(Player,slot);
    }
    private bool QueueRelic(Player p,int slot)
    {
        if(!CanActivate(p) || !_gear.TryGetValue(p,out var slots) || !slots.TryGetValue(slot,out var item) ||
            item.Passive || item.Remaining<=0 || item.Queued || p.PlayerCombatState is not {} pc)return false;
        item.Queued=true;
        try
        {
            RunManager.Instance.ActionQueueSynchronizer.RequestEnqueue(new Activate(this,p,item,pc.TurnNumber));
            return true;
        }
        catch {item.Queued=false;throw;}
    }

    // Engine sessions are local runs. Only the battle owner executes actions.
    // Peers transmit an index and get authoritative per-slot availability in the next frame.
    private sealed class Activate(EngineSession session,Player player,BiomeRelic.Charge item,int turn) : GameAction
    {
        public override ulong OwnerId=>player.NetId;
        public override GameActionType ActionType=>GameActionType.CombatPlayPhaseOnly;
        public override bool RecordableToReplay=>false;
        public override INetAction ToNetAction()=>throw new NotSupportedException("Expedition local action");
        protected override void CancelAction()=>item.Queued=false;

        protected override async Task ExecuteAction()
        {
            item.Queued=false;
            if(item.Remaining<=0 || player.PlayerCombatState?.TurnNumber!=turn || !session.CanActivate(player))return;
            item.Used++;
            await item.Fire(player);
        }
    }

    internal void MountGear(NRelicInventory inventory)
    {
        if(!IsPrologue && Player!=null && _gear.TryGetValue(Player,out var slots))
            _overlay.Call("mount_relics",inventory);
    }
}

[HarmonyPatch(typeof(NRelicInventory),nameof(NRelicInventory.Initialize))]
internal static class ActiveRelicTray
{
    private static void Postfix(NRelicInventory __instance)=>EngineSession.Current?.MountGear(__instance);
}

[HarmonyPatch(typeof(MegaCrit.Sts2.Core.Hooks.Hook),nameof(MegaCrit.Sts2.Core.Hooks.Hook.BeforeSideTurnStart))]
internal static class RelicTurnSnapshot
{
    private static void Prefix(ICombatState combatState,CombatSide side,IReadOnlyList<Creature> participants)
    {
        if (side==CombatSide.Player && EngineSession.Current is {IsReplica:false} session &&
            ReferenceEquals(combatState.RunState,session.State))
            session.SnapshotGearTurn(participants);
    }
}

[HarmonyPatch(typeof(MegaCrit.Sts2.Core.Hooks.Hook),nameof(MegaCrit.Sts2.Core.Hooks.Hook.AfterSideTurnStart))]
internal static class HarborRelicTurns
{
    private static void Postfix(ICombatState combatState,CombatSide side,IReadOnlyList<Creature> participants,ref Task __result)
    {
        if (side==CombatSide.Player && EngineSession.Current is {IsReplica:false} session &&
            ReferenceEquals(combatState.RunState,session.State))
            __result=session.StartGearTurn(__result,participants);
    }
}
