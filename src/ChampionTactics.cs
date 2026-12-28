using System.Reflection;
using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Powers;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.HoverTips;
using MegaCrit.Sts2.Core.Localization;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.MonsterMoves.Intents;
using MegaCrit.Sts2.Core.MonsterMoves.MonsterMoveStateMachine;
using MegaCrit.Sts2.Core.ValueProps;

namespace SpireFrontier;

// All progress lives in the ordinary power amounts. An arriving player sees
// the same charges without a separate counter, and never repeats a trigger.
public sealed class SfTidalShell() : EssencePower("","潮壳",
    "攻击者每次打穿格挡并造成伤害时，获得1层潮湿。每次触发消耗1层潮壳。")
{
    public override string CustomPackedIconPath=>ForestMonster.ArtRoot+"art/harbor/clam_shell.tres";
    public override async Task AfterDamageReceived(PlayerChoiceContext ctx,Creature target,DamageResult result,
        ValueProp props,Creature? dealer,CardModel? cardSource)
    {
        if(EngineSession.Current is not {IsReplica:false} session || target!=Owner || !target.IsAlive ||
            Amount<=0 || !props.HasFlag(ValueProp.Move) || result.UnblockedDamage<=0 ||
            dealer?.Player is not {} player || !dealer.IsAlive || session.IsCompanion(player))return;
        await PowerCmd.Apply<SfWet>(ctx,dealer,1,target,null);
        if(target.GetPower<SfTidalShell>()==this)await PowerCmd.Decrement(this);
    }
}

public sealed class SfCinderMark() : EssencePower("","火种",SfCinderMark.Text)
{
    internal const string Text="每打出一张技能牌，获得1层灼烧并消耗1层火种。";
    public override PowerType Type=>PowerType.Debuff;
    public override string CustomPackedIconPath=>ForestMonster.ArtRoot+"art/burrow/ember_plume.tres";
    public override async Task AfterCardPlayed(PlayerChoiceContext ctx,CardPlay play)
    {
        var target=Owner;
        if(EngineSession.Current is not {IsReplica:false} || target.Player!=play.Player || !target.IsAlive ||
            Amount<=0 || play.Card.Type!=CardType.Skill)return;
        await PowerCmd.Apply<SfScorch>(ctx,target,1,Applier,null);
        if(target.GetPower<SfCinderMark>()==this)await PowerCmd.Decrement(this);
    }
}

// Extra actions belong to a specific encounter, species and move, not to a
// monster class globally. A summoned skull, lone Mawler or regular light elemental
// must not acquire the elite's move set. The mirage uses the real combat
// encounter so its borrowed kit follows each of the possible elite rolls.
[HarmonyPatch]
internal static class ChampionTactics
{
    private sealed record Boost(string Name,int Value,string Help,Func<Creature,Task> Apply,bool Guard=false)
    {
        public string Label=>$"{Name} {Value}";
        public HoverTip Describe(LocString title,string name,HoverTip original) =>
            new(title,$"{name}使敌人获得{Value}{(Guard?"点":Name.EndsWith("球")?"颗":"层")}{Name}。"+Help,original.Icon);
    }
    private sealed class Empower(string name,Boost boost) : BuffIntent,Disruption.IDetail
    {
        public string Label=>boost.Label;
        public HoverTip Tooltip(HoverTip original)=>boost.Describe(IntentTitle,name,original);
    }
    private sealed class Brace(string name,Boost boost) : DefendIntent,Disruption.IDetail
    {
        public string Label=>boost.Label;
        public HoverTip Tooltip(HoverTip original)=>boost.Describe(IntentTitle,name,original);
    }

    private static Boost Power<T>(string name,int count,string help) where T:PowerModel =>
        new(name,count,help,async source=>await PowerCmd.Apply<T>(new ThrowingPlayerChoiceContext(),source,count,source,null));

    private static Boost Guard(int n)=>new("基础格挡",n,"实际数值受格挡修正影响。",
        async source=>await CreatureCmd.GainBlock(source,n,ValueProp.Move,null),true);
    private static Boost Shell(int n=1)=>Power<ArtifactPower>("人工制品",n,"每层可以抵挡一次减益。");
    private static Boost Tide(int n=2)=>Power<SfTidalShell>("潮壳",n,"攻击造成未格挡的伤害时，攻击者获得1层潮湿，敌人消耗1层潮壳。");
    private static Boost Ice(int n=1)=>Power<SfIceSphere>("冰霜充能球",n,"每颗在回合结束时提供2点格挡。");
    private static Boost Spark(int n=1)=>Power<SfVoltSphere>("闪电充能球",n,"每颗在回合结束时对一个目标造成3点雷伤。");
    private static Boost Venom(int n=1)=>Power<SfConcentrate>("浓缩毒液",n,"每层使毒伤增加10%。");
    private static Boost Heat(int n=1)=>Power<SfHeat>("燃烧增幅",n,"每层使火伤增加10%。");
    private static Boost Dark(int n=1)=>Power<SfDarkSurge>("暗能量涌动",n,"每层使暗伤增加10%。");
    private static Boost Stone(int n=1)=>Power<SfBedrock>("凝岩",n,"每层使土伤增加10%。");
    private static Boost Chime(int n=1)=>Power<SfChimePower>("风鸣",n,"每次造成未被格挡的风伤时，每层提供1点格挡。");
    private static Boost Imbue(int n=1)=>Power<SfImbuePower>("风附魔",n,"对手损失生命时，每层再造成1点风伤。");

    private sealed record ActionPlan(string Move,string Name,Disruption? Control,Boost? Gain)
    {
        public IEnumerable<AbstractIntent> Preview()
        {
            if(Control!=null)foreach(var icon in Control.Intents(Name))yield return icon;
            if(Gain!=null)yield return Gain.Guard?new Brace(Name,Gain):new Empower(Name,Gain);
        }
    }
    private static ActionPlan W(int index,string name,Disruption? control=null,Boost? gain=null) =>
        new($"FOREST_{index}_MOVE",name,control,gain);
    private static ActionPlan N(string move,string name,Disruption? control=null,Boost? gain=null) =>
        new(move,name,control,gain);
    private static Disruption D(string id,int layers=1)=>new(id,layers);
    private static Disruption Card(string id,bool shuffle=false,int n=1)=>new(Card:id,Shuffle:shuffle,Count:n);

    // W refers to the zero-based move index in wildlife.json. The main rotation
    // is followed by the low-health phase, then any first-pass replacements.
    // N refers to a native state ID. No RNG, turn counter or extra branch.
    private static readonly Dictionary<(string Encounter,string Unit),ActionPlan[]> Plans=new()
    {
        // 密林。风系敌人先制造摇曳，再借重击或下一轮的连击打出额外伤害。
        [("SfMawlerPack","Mawler")]=[N("ROAR_MOVE","护住侧腹",gain:Guard(4))],
        [("BygoneEffigyElite","BygoneEffigy")]=[N("WAKE_MOVE","扬起石粉",D("blind",2)),N("SLASHES_MOVE","石屑飞溅",Card("debris"))],
        [("VantomBoss","Vantom")]=[N("INK_BLOT_MOVE","泼墨",D("blind",2)),N("PREPARE_MOVE","凝聚墨汁",Card("slimed"),Guard(8))],
        [("PhrogParasiteElite","PhrogParasite")]=[N("INFECT_MOVE","破坏免疫",D("toxin")),N("LASH_MOVE","散播孢子",Card("pod"))],
        [("CeremonialBeastBoss","CeremonialBeast")]=[N("BEAST_CRY_MOVE","惊散队伍",Card("lost",true)),N("STOMP_MOVE","踩碎地面",D("burden",2),Guard(7))],
        [("ByrdonisElite","Byrdonis")]=[N("SWOOP_MOVE","翼尖带风",gain:Imbue()),N("PECK_MOVE","啄裂护甲",D("frail"))],
        [("TheKinBoss","KinPriest")]=[N("RITUAL_MOVE","献祭",Card("dazed",true),Shell()),N("BEAM_MOVE","致盲光束",D("blind",3))],
        [("SfBlightOakFight","blight_oak")]=[W(2,"枝条起风",D("sway",3)),W(5,"树皮再生",Card("lost",false,2),Chime(2))],
        [("SfGroveWardenFight","grove_warden")]=[W(2,"落叶遮路",Card("lost",false,2)),W(3,"唤风",D("sway",3)),W(4,"逆风",D("sway",3)),W(6,"荆棘环绕",Card("pod",false,2),Chime(3))],
        [("SfCycloneEngineFight","cyclone_engine")]=[W(0,"偏转气流",D("sway",4)),W(5,"涡轮冷却",D("sway",4),Chime(2))],
        [("SfSylphCrownFight","sylph_crown")]=[W(0,"卷入风眼",D("sway",4)),W(2,"风盾",gain:Chime(3)),W(3,"逆风压制",D("sway",4)),W(5,"狂风迷路",Card("lost",true,2),Imbue(2))],
        [("SfHuskCentipedeFight","husk_centipede")]=[W(1,"孢子扩散",Card("pod",true,2)),W(4,"黏液侵蚀",D("toxin",2))],
        [("SfScorpionRegentFight","scorpion_regent")]=[W(1,"钳住伤口",D("toxin",2)),W(3,"磨利毒刺",gain:Venom(2)),W(5,"钳碎护甲",D("frail",3)),W(6,"喷射毒囊",Card("pod",true,2))],

        // 暗港。潮湿削弱后续的格挡，失明削弱反击，水下杂物打乱抽牌。
        [("SfSpinnerPair","SludgeSpinner")]=[N("SLAM_MOVE","淤泥涂壳",gain:Guard(5))],
        [("TerrorEelElite","TerrorEel")]=[N("TERROR_MOVE","放电",D("shock",2)),N("CRASH_MOVE","水花四溅",D("wet"))],
        [("WaterfallGiantBoss","WaterfallGiant")]=[N("PRESSURIZE_MOVE","水汽遮眼",D("blind",2),Shell()),N("RAM_MOVE","卷入瀑流",Card("drowning",true)),N("SIPHON_MOVE","冲散护甲",D("wet",2))],
        [("PhantasmalGardenersElite","PhantasmalGardener")]=[N("ENLARGE_MOVE","吸收暗能量",gain:Dark()),N("FLAIL_MOVE","收拢迷雾",D("blind"))],
        [("SoulFyshBoss","SoulFysh")]=[N("FADE_MOVE","潜入暗流",gain:Dark(2)),N("DE_GAS_MOVE","吞没灯火",Card("eclipse",true)),N("SCREAM_MOVE","破坏平衡",D("wet",2))],
        [("SkulkingColonyElite","SkulkingColony")]=[N("INERTIA_MOVE","带起碎骨",Card("debris")),N("PIERCING_STABS_MOVE","缩回珊瑚",gain:Guard(7))],
        [("LagavulinMatriarchBoss","LagavulinMatriarch")]=[N("SLASH2_MOVE","撕开伤口",D("vulnerable")),N("DISEMBOWEL_MOVE","卷入黑潮",Card("drowning")),N("SOUL_SIPHON_MOVE","汲取暗能量",gain:Dark(2))],
        [("SfJadeJiaoFight","jade_jiao")]=[W(1,"浪涌",D("wet",2)),W(3,"龙鳞反光",D("blind",3))],
        [("SfOceanSpiritFight","ocean_spirit")]=[W(3,"潮汐护身",gain:Tide(4)),W(4,"退潮",D("wet",3)),W(6,"船队沉没",Card("drowning",true,2))],
        [("SfAbyssMusselFight","abyss_mussel")]=[W(1,"闭壳蓄水",gain:Tide(4)),W(2,"贝壳碎片",Card("debris",false,2))],
        [("SfDeepKrakenFight","deep_kraken")]=[W(3,"缠绕船身",gain:Dark(2)),W(4,"水下窒息",Card("drowning",true,2)),W(6,"墨汁扩散",D("blind",4),Dark(2))],
        [("SfVortexGuardFight","vortex_guard")]=[W(1,"水压",D("wet",2)),W(2,"镇守封印",gain:Shell(2))],
        [("SfVortexEngineFight","vortex_engine")]=[W(2,"磨损护甲",D("frail",3)),W(4,"倒灌",Card("drowning",true,2)),W(5,"卷起泥沙",D("blind",3),Tide(3))],

        // 腐败荒原。领队负责施压，避免同队三名枪手同时塞牌。
        [("SfChaosCallerFight","chaos_caller")]=[W(1,"诅咒缠身",D("frail",2)),W(2,"祭骨",Card("wither",false,2))],
        [("SfGunSquadFight","gun_captain")]=[W(2,"扬起硝烟",D("blind",2)),W(1,"加装护甲",gain:Guard(9))],
        [("SfBoneKingFight","bone_king")]=[W(0,"王命压制",D("weak",3)),W(1,"白骨碎裂",Card("debris",false,2)),W(2,"亡者诅咒",D("frail",3))],
        [("SfDuskKingFight","dusk_king")]=[W(3,"夜色加深",gain:Dark(2)),W(2,"剪灭灯火",D("blind",3))],
        [("SfNightMachineFight","night_machine")]=[W(0,"散播暗雾",D("blind",3)),W(1,"暗能量回收",Card("eclipse",true),Shell())],
        [("SfSchismBloomFight","schism_bloom")]=[W(0,"吸收毒液",gain:Venom(2)),W(1,"孢子飘散",Card("pod",false,2))],
        [("SfPlagueBishopFight","plague_bishop")]=[W(1,"传播瘟疫",D("toxin",2)),W(2,"结出孢囊",Card("pod",true,2)),W(4,"异化护体",gain:Shell(2)),W(5,"毒雾扩散",D("blind",3))],
        [("SfGiantSkullFight","giant_skull")]=[W(2,"颅内回声",gain:Dark(2)),W(1,"震荡",D("blind",3))],
        [("SfGiantHeartFight","giant_heart")]=[W(2,"骨片刺穿",Card("debris",false,2)),W(3,"心跳干扰",D("weak",3)),W(4,"血液凝固",D("frail",3),Guard(17))],
        [("SfGhostSkiffFight","ghost_skiff")]=[W(2,"冥河逆风",D("sway",3),Chime(2))],
        [("SfDeathEnvoyFight","death_envoy")]=[W(0,"渡口浓雾",D("blind",3)),W(1,"死者呼唤",Card("beckon",true,2)),W(2,"阴风回旋",D("sway",4),Dark(2))],
        [("SfBlackGolemFight","black_golem")]=[W(1,"暗影充能",gain:Dark(2)),W(2,"崩落石块",D("burden",3))],
        [("SfDarkBeaconFight","dark_beacon")]=[W(0,"兽群封路",Card("lost",true,2),Guard(14)),W(1,"信标致盲",D("blind",3))],

        // 星界坟场。星尘和光溢出会反过来给幸存的玩家蓝星、能量和力量。
        [("SfAstralEliteFight","light_elemental")]=[W(1,"聚光",D("blind",3)),W(2,"散光",Card("glare",false,2))],
        [("SfFallenAcolyteFight","fallen_acolyte")]=[W(0,"陨星余尘",D("dust",3)),W(3,"星尘护身",gain:Guard(10))],
        [("SfStarEaterFight","star_eater")]=[W(0,"撕碎星体",Card("drift",false,2)),W(1,"重力压制",D("burden",3)),W(3,"星尘沉降",D("dust",3),Guard(14))],
        [("SfLightGolemFight","light_golem")]=[W(1,"折射强光",D("blind",3)),W(2,"镀膜",gain:Shell(2))],
        [("SfAwakenedSpiritFight","awakened_spirit")]=[W(1,"刺眼日光",D("blind",4)),W(3,"光环",Card("glare",true,2)),W(4,"能量泄漏",D("burnout",4))],
        [("SfStarSaintFight","star_saint")]=[W(0,"光尘护体",gain:Guard(9)),W(2,"星神赐福",Card("drift",true,2))],
        [("SfReflectionFight","reflection")]=[W(0,"眩光",D("burnout",4)),W(1,"星雾",D("dust",3)),W(2,"倒映群星",Card("glare",true,2),Shell(2))],
        [("SfBrokenFrigateFight","frigate_deck")]=[W(1,"主炮致盲",D("blind",3)),W(2,"干扰通讯",Card("farewell",false,2))],
        [("SfBrokenFrigateFight","frigate_stern")]=[W(1,"能量外泄",D("burnout",4))],
        [("SfHomesickFight","homesick")]=[W(0,"压制射击",D("frail",3)),W(1,"弹片飞溅",Card("drift",true,2)),W(2,"频道阻塞",Card("farewell",true,2),Shell(2))],
        [("SfStarSmithFight","star_smith")]=[W(1,"扬起炉灰",D("dust",3)),W(2,"灼热铁屑",D("scorch",3))],
        [("SfForgeCoreFight","forge_core")]=[W(1,"炉火外泄",D("ember",3)),W(3,"炉渣飞溅",Card("searing",true,2)),W(4,"过热",D("burnout",4),Guard(13))],
        [("SfBridgeGuardFight","bridge_guard")]=[W(1,"星砂飞溅",Card("drift",false,2)),W(2,"盾面反光",D("blind",3))],
        [("SfLighthouseFight","lighthouse")]=[W(1,"光幕",gain:Guard(14)),W(2,"直射强光",D("blind",4)),W(3,"封锁航道",Card("farewell",true,2)),W(4,"漫天星屑",D("dust",3))],

        // 巢穴。各类虫群各有分工，晕眩、死亡和倒地重组时不触发附加效果。
        [("SfSpinyPackFight","SpinyToad")]=[N("PROTRUDING_SPIKES_MOVE","硬化表皮",gain:Guard(4))],
        [("EntomancerElite","Entomancer")]=[N("PHEROMONE_SPIT_MOVE","粘住护具",D("frail")),N("SPEAR_MOVE","蜂群干扰",Card("gnaw"))],
        [("KaiserCrabBoss","Crusher")]=[N("ENLARGING_STRIKE_MOVE","碾碎护具",D("frail",2)),N("ADAPT_MOVE","披甲",gain:Tide())],
        [("KaiserCrabBoss","Rocket")]=[N("CHARGE_UP_MOVE","热浪",D("scorch",2)),N("ROCKET_CLAW_MOVE","震落甲片",Card("debris"))],
        [("DecimillipedeElite","DecimillipedeSegmentFront")]=[N("WRITHE_MOVE","扬起沙尘",D("blind",2))],
        [("DecimillipedeElite","DecimillipedeSegmentBack")]=[N("BULK_MOVE","末节护甲",gain:Guard(6))],
        [("TheInsatiableBoss","TheInsatiable")]=[N("LIQUIFY_GROUND_MOVE","泥沼",D("wet",2)),N("SALIVATE_MOVE","消化液",Card("slimed",true)),N("LUNGING_BITE_MOVE","落石",D("burden",2),Guard(10))],
        [("InfestedPrismsElite","InfestedPrism")]=[N("WHIRLWIND_MOVE","碎光飞散",Card("splinter")),N("JAB_MOVE_2","折射",D("blind"))],
        [("KnowledgeDemonBoss","KnowledgeDemon")]=[N("CURSE_OF_KNOWLEDGE_MOVE","虫蚀书页",Card("gnaw",true,2)),N("SLAP_MOVE","封住视线",D("blind",2)),N("KNOWLEDGE_OVERWHELMING_MOVE","合上卷宗",gain:Guard(10))],
        [("SfToadNestFight","drum_toad")]=[W(1,"水波扩散",D("wet",2)),W(4,"孤鸣",Card("drowning",true,2))],
        [("SfChoirNewtFight","choir_newt")]=[W(0,"吸入潭水",D("wet",3),Guard(12)),W(2,"淹没洞穴",Card("drowning",true,2))],
        [("SfCoffinWeaverFight","coffin_weaver")]=[W(1,"收紧毒丝",D("toxin",2)),W(2,"重新结网",gain:Guard(9))],
        [("SfLoomMotherFight","loom_mother")]=[W(0,"剧毒丝线",D("toxin",2)),W(1,"蛛丝缠足",Card("gnaw",false,2)),W(2,"萃取毒液",gain:Venom(2))],
        [("SfClayKingFight","clay_king")]=[W(1,"碎土入眼",D("blind",3)),W(2,"岩甲",gain:Stone(2))],
        [("SfTerraformFight","terraform")]=[W(1,"搬运巨石",D("burden",3)),W(2,"地脉强化",gain:Stone(2)),W(3,"山体坍塌",D("frail",2))],

        // 灼热沙漠。保留打破面具、刀刃和镜面后的减弱行动。
        [("SfAntLionFight","ant_lion")]=[W(0,"沙坑掩护",gain:Guard(9)),W(2,"风沙遮眼",Card("grit",true,2))],
        [("SfTwoTimesFight","tomorrow")]=[W(1,"加快流沙",Card("grit",false,2))],
        [("SfTwoTimesFight","yesterday")]=[W(2,"凝固时间",gain:Shell(2))],
        [("AeonglassBoss","Aeonglass")]=[N("EBB_MOVE","逆转时间",D("lag")),N("EYE_LASERS_MOVE","沙尘遮眼",D("blind",2)),N("INCREASING_INTENSITY_MOVE","沙漏护罩",gain:Guard(10))],
        [("SoulNexusElite","SoulNexus")]=[N("SOUL_BURN_MOVE","灵火",D("scorch",2)),N("MAELSTROM_MOVE","尘土飞舞",Card("grit"))],
        [("SfMaskIdolFight","mask_idol")]=[W(1,"怒面碎岩",gain:Stone(2)),W(3,"哀面低语",D("weak",3)),W(5,"笑面惊吓",Card("dazed",true,2)),W(6,"石粉",D("blind",3))],
        [("SfGateShotFight","sun_sniper")]=[W(0,"弹药预热",gain:Heat(2)),W(2,"沙尘掩护",gain:Guard(7))],
        [("SfGateSquadFight","standard_bearer")]=[W(0,"关隘沙幕",Card("grit",true,2)),W(2,"破甲冲锋",D("frail",2))],
        [("SfGateSquadFight","cannon_lizard")]=[W(1,"燃烧弹",D("ember",3))],
        [("SfMirageBladeFight","mirage_blade")]=[W(0,"引风",D("sway",3)),W(1,"幻刃飞散",Card("splinter",false,2))],
        [("SfLakeTurtleFight","lake_turtle")]=[W(1,"龟甲硬化",gain:Stone(2)),W(2,"卷入湖底",Card("drowning",true,2)),W(3,"水幕护体",gain:Tide(4))],
        [("SfCrystalMantisFight","crystal_mantis")]=[W(0,"晶面耀眼",D("blind",3)),W(1,"甩出晶片",Card("splinter",true,2))],
        [("SfPrismDrakeFight","prism_drake")]=[W(0,"折射日光",D("blind",4)),W(1,"镜面剥落",Card("splinter",true)),W(13,"聚焦灼烧",D("scorch",3))],
        [("SfKilnGuardFight","kiln_guard")]=[W(2,"灼热炉壁",Card("searing",false,2)),W(3,"余烬",D("ember",3))],
        [("SfFlameKingFight","flame_king")]=[W(1,"高温",D("ember",3),Heat(2)),W(2,"余火",D("scorch",3)),W(3,"焰雨",Card("searing",true,2))],

        // 构装体工厂。保留打断生产线、击破冰柱和摧毁线圈后的空档。
        [("SfScrapPressFight","scrap_press")]=[W(0,"夹紧",D("burden",3)),W(1,"挤出废料",Card("debris",false,2))],
        [("SfFrostKingFight","frost_king")]=[W(0,"凝聚寒气",gain:Ice(2)),W(1,"冰雾",D("blind",3)),W(5,"深度冻结",Card("frozen",true,2))],
        [("SfPermafrostFight","permafrost")]=[W(1,"锁住寒气",gain:Shell(2)),W(2,"碎冰护甲",gain:Ice(3)),W(3,"低温冷却",D("frost",4))],
        [("SfTriForgeFight","tri_forge")]=[W(1,"三相短路",Card("overload",true,2)),W(2,"加装护板",gain:Shell(2))],
        [("SfMotherSevenFight","mother_seven")]=[W(0,"装配外壳",gain:Guard(12)),W(1,"废料排放",Card("debris",true,2)),W(3,"液压冲击",D("frail",3))],
        [("SfRodForgeFight","rod_forge")]=[W(0,"静电积聚",Card("overload",false,2)),W(5,"电弧封锁",D("blind",3))],
        [("SfSparkKingFight","spark_king")]=[W(0,"电场干扰",Card("overload",false,2)),W(1,"雷光",D("blind",3)),W(2,"炮口充能",gain:Spark(2))],
        [("MechaKnightElite","MechaKnight")]=[N("WINDUP_MOVE","引雷",D("shock",2)),N("HEAVY_CLEAVE_MOVE","灼热刀锋",D("ember",2),Guard(8))],
        [("SfSlaughterFight","slaughter")]=[W(0,"刀刃带电",D("shock",3)),W(1,"毒火弹匣",Card("searing",false,2),Heat(2))],
        [("SfTwinsFight","twin_red")]=[W(1,"毒膜",gain:Venom(2))],
        [("SfTwinsFight","twin_green")]=[W(1,"毒气弥漫",D("toxin",2))],
        [("TestSubjectBoss","TestSubject")]=[N("BITE_MOVE","残留药剂",Card("spill")),N("RESPAWN_MOVE","冷冻修复",gain:Ice()),N("PHASE3_LACERATE_MOVE","放电",D("shock",2)),N("BIG_POUNCE","压碎护甲",D("frail",2))],

        // 先古遗迹。回廊只强化当前可行动的节段。试炼随机抽到的每位精灵王都有自己的追加行动。
        [("SfDoorWardFight","door_ward")]=[W(0,"碎石飞溅",Card("debris",false,2)),W(1,"吸收碎石",gain:Stone(2))],
        [("SfCourtClerkFight","court_clerk")]=[W(0,"扣留证物",D("blind",3)),W(1,"休庭",gain:Guard(9))],
        [("SfTrialCourtFight","ScrollOfBiting")]=[N("MORE_TEETH","装订卷宗",gain:Guard(4))],
        [("SfTrialCourtFight","OwlMagistrate")]=[N("MAGISTRATE_SCRUTINY","宣读传票",Card("writ",true))],
        [("SfTrialCourtFight","court_clerk")]=[W(0,"判决生效",D("weak",2)),W(1,"驳回异议",gain:Shell(2))],
        [("SfSteleFight","stele_top")]=[W(0,"碑文褪色",D("blind",2))],
        [("SfSteleFight","stele_mid")]=[W(0,"石碑加固",gain:Guard(6))],
        [("SfSteleFight","stele_foot")]=[W(0,"地基松动",D("burden",2))],
        [("SfInfinityFight","mobius")]=[W(0,"回廊错位",D("blind",2)),W(1,"遗失记忆",Card("lost")),W(2,"回廊加固",gain:Shell())],
        [("KnightsElite","FlailKnight")]=[N("WAR_CHANT","点燃链锤",gain:Heat(2))],
        [("KnightsElite","SpectralKnight")]=[N("HEX","灵火缠身",D("scorch",2))],
        [("KnightsElite","MagiKnight")]=[N("PREP_MOVE","法术护盾",gain:Shell())],
        [("QueenBoss","Queen")]=[N("PUPPET_STRINGS_MOVE","扯紧丝线",D("weak")),N("BURN_BRIGHT_FOR_ME_MOVE","王座燃烧",D("ember",3),Heat(2)),N("OFF_WITH_YOUR_HEAD_MOVE","烛火四溅",Card("searing",true))],
        [("QueenBoss","TorchHeadAmalgam")]=[N("BEAM_MOVE","余烬",D("scorch",2))],
        [("SfBalanceFight","balance")]=[W(0,"天平偏斜",D("burden",3)),W(1,"打翻试剂",Card("spill",true,2))],
        [("SfAlchForgeFight","alch_forge")]=[W(0,"试剂溢出",Card("spill",true,2)),W(1,"提炼护符",gain:Shell(2)),W(3,"酸液侵蚀",D("frail",3),Guard(12))],
        [("SfBoneWhaleFight","bone_whale")]=[W(0,"鲸歌回荡",D("wet",2)),W(1,"水下回音",Card("drowning",true,2))],
        [("SfWhaleEchoFight","whale_echo")]=[W(1,"搅动泉水",D("wet",3),Tide(3))],
        [("SfFaeGuardFight","fae_guard")]=[W(1,"屏障",gain:Shell(2)),W(3,"元素冲击",D("frail",2))],
        [("SfFaeTrialFight","echo_wind")]=[W(0,"风眼",D("sway",2))],
        [("SfFaeTrialFight","echo_fire")]=[W(1,"火冠",gain:Heat(2))],
        [("SfFaeTrialFight","echo_earth")]=[W(2,"岩甲",gain:Stone(2))],
        [("SfFaeTrialFight","wild_sea_king")]=[W(1,"涨潮",D("wet",2))],
        [("SfFaeTrialFight","wild_ice_king")]=[W(0,"结霜",D("frost",2))],
        [("SfFaeTrialFight","wild_spark_king")]=[W(2,"电火花",Card("overload"))],
        [("SfFaeTrialFight","wild_dark_king")]=[W(2,"吞光",gain:Dark(2))]
    };

    private sealed record Bound(MonsterModel Owner,ActionPlan Rule);
    private static readonly ConditionalWeakTable<MoveState,Bound> BoundPlans=new();
    private static readonly PropertyInfo IntentList=typeof(MoveState).GetProperty(nameof(MoveState.Intents))!;

    // Keep the original state objects. Replacing them would disconnect direct
    // transitions, transformations, stunned turns and dynamically selected moves.
    [HarmonyPostfix,HarmonyPatch(typeof(MonsterModel),nameof(MonsterModel.SetUpForCombat))]
    private static void Decorate(MonsterModel __instance)
    {
        if(EngineSession.Current is not {} session || __instance.Creature.CombatState is not {} combat ||
           !ReferenceEquals(combat.RunState,session.State) || combat.Encounter is not {} encounter)return;
        string key=__instance is ForestMonster actor ? actor.Key : __instance.GetType().Name;
        if(!Plans.TryGetValue((encounter.GetType().Name,key),out var rules))return;
        foreach(var original in rules)
        {
            // A mirage copies the move, but its attacks are always water + wind.
            // Bind the adapted plan once, for both the forecast and the action.
            var rule=session.Mirage && key=="sun_sniper" && original.Move=="FOREST_0_MOVE"
                ? original with {Name="风弦共鸣",Gain=Chime(2)} : original;
            if(__instance.MoveStateMachine!.States.GetValueOrDefault(rule.Move) is not MoveState state ||
               !BoundPlans.TryAdd(state,new(__instance,rule)))continue;
            var intents=Augment(state,state.Intents);
            if(key=="Aeonglass" && session.Region=="dune")
                for(int i=0;i<intents.Length;i++)
                    if(intents[i] is StatusIntent status)intents[i]=new RefluxWarning(status.CardCount);
            IntentList.SetValue(state,intents);
        }
    }

    // The whale reconstructs its base intent list every round and on replica
    // updates. Append to the fresh forecast only; never duplicate old icons.
    internal static AbstractIntent[] Augment(MoveState move,IReadOnlyList<AbstractIntent> original) =>
        BoundPlans.TryGetValue(move,out var entry)
        ? [..original.Where(i=>i is not UnknownIntent),..entry.Rule.Preview()]
        : original.ToArray();

    // Observe the move that actually ran, even if the script selected its
    // successor before the native move callback returned. Only the host pays
    // out the extra actions. Clients receive powers and piles in the snapshot.
    [HarmonyPostfix,HarmonyPatch(typeof(MoveState),nameof(MoveState.PerformMove))]
    private static void FollowUp(MoveState __instance,ref Task __result)
    {
        if(EngineSession.Current is {IsReplica:false} session && BoundPlans.TryGetValue(__instance,out var entry))
            __result=Resolve(__result,session,entry);
    }
    private static async Task Resolve(Task move,EngineSession session,Bound entry)
    {
        await move;
        var source=entry.Owner.Creature;
        if(EngineSession.Current!=session || !source.IsAlive || source.CombatState is not {} combat ||
           !ReferenceEquals(combat.RunState,session.State) || !combat.Enemies.Contains(source))return;
        var heroes=combat.Players.Where(p=>p.Creature.IsAlive && !session.IsCompanion(p)).Select(p=>p.Creature).ToArray();
        if(heroes.Length==0)return;
        if(entry.Rule.Control is {} action)await action.Apply(source,heroes);
        if(source.IsAlive && entry.Rule.Gain is {} boost)await boost.Apply(source);
    }
}
