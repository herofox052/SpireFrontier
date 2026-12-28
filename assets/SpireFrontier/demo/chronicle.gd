extends RefCounted

const N="捏奥"
const I="铁甲战士"
const H="静默猎手"
const PEOPLE=["捏奥","铁甲战士","静默猎手","达弗","诺奴佩普","亡灵契约师","瓦库","储君","欧洛巴斯","愚者","坦克斯","特兹卡塔拉","佩尔","故障机器人","观者","铁匠·烬锤","药师·芦苇","巡林人·萨因"]
const LINES=["捏奥","铁甲战士","静默猎手","达弗","诺奴佩普","亡灵契约师","瓦库","储君","欧洛巴斯","愚者","坦克斯","特兹卡塔拉","佩尔","故障机器人","观者","铁匠·烬锤","药师·芦苇","巡林人·萨因","寻·达弗","寻·诺奴佩普","寻·亡灵契约师","寻·瓦库","寻·储君","寻·欧洛巴斯","寻·愚者","寻·坦克斯","寻·特兹卡塔拉","寻·佩尔","寻·故障机器人","寻·观者","寻·铁匠·烬锤","寻·药师·芦苇","寻·巡林人·萨因"]
const XP=[0,16,32,48,64,80,100,120,140,160,180,205,230,255,280,305,335,365,395,425,455,490,525,560,595,635,675,715,755]
const STORY_REV=3
const MAX_RANK=28
const MAX_JOBS=3
const Blueprints=preload("res://SpireFrontier/demo/blueprint_jobs.gd")
const LEGACY_GATE=48
# Stable native model IDs. The expedition stores only mythic copies.
# Name, tier, expedition text, magnitude, blessing / purchase / craft ranks, prices.
const TIDES={
	"neows_talisman":["涅奥的护符",3,"拾起时各升级 1 张打击和防御。",1,2,3,4,{"stone":26,"essence":10,"shale":3},{"shale":2,"beetle_shell":3,"weapon":2,"ore":9}],
	"fishing_rod":["钓鱼竿",3,"每 3 场普通战斗随机升级 1 张牌。",3,3,4,5,{"herb":30,"energy":10,"branch":5},{"branch":4,"vine":2,"fang":2,"ore":9}],
	"new_leaf":["新叶",3,"每次远征随机变化1张基础牌。",0,4,7,10,{"ore":18,"essence":8,"branch":3},{"branch":5,"sap":3,"ore":10}],
	"booming_conch":["轰鸣海螺",3,"精英战首回合额外抽 2 张牌，获得 1 点能量。",2,5,6,7,{"ore":20,"essence":14,"spirit":5},{"spirit":4,"beetle_shell":3,"wind":1,"ore":10}],
	"phial_holster":["药瓶皮套",3,"出发背包+1格，获得2瓶随机药水。",0,5,8,11,{"ore":19,"essence":8,"skin":3,"water":10},{"skin":6,"venom":3,"ore":10}],
	"nutritious_oyster":["营养牡蛎",3,"拾起时最大生命值 +11。",11,6,7,8,{"energy":26,"herb":18,"slime":5,"water":10},{"slime":5,"beetle_shell":4,"sap":2,"ore":10}],
	"leafy_poultice":["树叶药膏",3,"变化一对打击和防御，本次远征初始生命−12。",0,7,10,13,{"ore":21,"essence":9,"sap":4,"water":11},{"sap":6,"fungus":4,"ore":11}],
	"lost_coffer":["失物盒",3,"首胜获得一次选牌和一瓶随机药水。",0,7,10,13,{"ore":21,"essence":9,"beetle_shell":4},{"beetle_shell":6,"sap":4,"ore":11}],
	"dowsing_rod":["寻龙尺",3,"每次远征第4场胜利后获得一件遗物和3份精华。",0,8,11,14,{"ore":22,"essence":10,"vine":4},{"vine":6,"branch":4,"ore":12}],
	"lead_paperweight":["铅制镇纸",3,"首胜从2张怪物力量牌中选1张。",0,8,11,14,{"ore":22,"essence":10,"shale":4},{"shale":6,"parts":4,"ore":12}],
	"stone_humidifier":["石炉加湿器",3,"每处营火首次休息时，本次远征的最大生命值增加 3 点。",3,8,9,10,{"stone":42,"essence":22,"shale":5,"water":10},{"shale":4,"parts":3,"skin":1,"ore":11}],
	"precise_scissors":["精准剪刀",3,"战斗时暂时移除1张基础牌。",0,9,12,15,{"ore":23,"essence":10,"parts":4},{"parts":6,"fang":4,"ore":12}],
	"lava_rock":["熔岩石",3,"第一阶段首领额外掉落 2 件遗物，触发一次。",2,10,11,12,{"ore":38,"energy":30,"rite":3},{"rite":2,"shale":4,"parts":3,"ore":12}],
	"precarious_shears":["松动羊毛剪",3,"战斗时暂时移除2张基础牌，出发失去16点生命。",0,10,13,16,{"ore":24,"essence":11,"weapon":4},{"weapon":7,"parts":4,"ore":13}],
	"pomander":["橙型香盒",3,"出发时随机升级一张牌，撤离后还原。",0,11,14,17,{"ore":25,"essence":11,"fungus":4},{"fungus":7,"sap":4,"ore":13}],
	"scroll_boxes":["卷轴箱",3,"首胜获得2次选牌。",0,12,15,18,{"ore":26,"essence":12,"branch":4},{"branch":7,"token":5,"ore":14}],
	"arcane_scroll":["奥术卷轴",3,"首胜掉落一张随机传说牌。",0,13,16,19,{"ore":27,"essence":12,"rite":4},{"rite":7,"spirit":5,"ore":14}],
	"small_capsule":["小型扭蛋",3,"首胜额外获得一件遗物。",0,13,16,19,{"ore":27,"essence":12,"beetle_shell":4},{"beetle_shell":7,"token":5,"ore":14}],
	"neows_torment":["涅奥的苦痛",3,"战斗牌组加入1张涅奥之怒。",0,14,17,20,{"ore":28,"essence":13,"bone":5},{"bone":7,"whalesong":5,"ore":15}],
	"massive_scroll":["巨大卷轴",3,"首胜从3张不同旅人的稀有牌中选1张。",0,15,18,21,{"ore":29,"essence":13,"vine":5},{"vine":8,"archive":5,"ore":15}],
	"neows_sacrifice":["涅奥的牺牲",3,"出发获得龙涎香，战斗牌组加入1张愧疚。",0,15,18,21,{"ore":29,"essence":13,"spirit":5,"water":15},{"spirit":8,"whalesong":5,"ore":15}],
	"hefty_tablet":["沉重石板",3,"首胜获得传说选牌，战斗牌组加入1张受伤。",0,16,19,22,{"ore":30,"essence":14,"shale":5},{"shale":8,"stone_tools":5,"ore":16}],
	"kaleidoscope":["万花筒",3,"首胜获得2次跨职业选牌。",0,16,19,22,{"ore":30,"essence":14,"glass_chip":5},{"glass_chip":8,"refraction":5,"ore":16}],
	"large_capsule":["巨大扭蛋",3,"首胜获得2件遗物，战斗牌组加入一对打击和防御。",0,17,20,23,{"ore":31,"essence":14,"beetle_shell":5},{"beetle_shell":8,"skin":5,"ore":16}],
	"winged_boots":["羽翼之靴",3,"每次远征可向视野内不相邻的地点飞行3次。",0,19,22,25,{"ore":33,"essence":15,"wind":5},{"wind":8,"wingfilm":6,"ore":17}],
	"silver_crucible":["白银熔炉",3,"前3组选牌自动升级，第一个搜刮点无法取物。",0,20,23,26,{"ore":34,"essence":16,"parts":5},{"parts":9,"star_iron":6,"ore":18}],
	"neows_bones":["涅奥骨骰",3,"首胜获得两件不同的涅奥遗物，战斗牌组加入1张诅咒。",0,25,27,28,{"ore":39,"essence":18,"bone":6},{"bone":10,"whalesong":7,"ore":20}],
	"runic_pyramid":["符文金字塔",3,"回合结束时不再丢弃手牌。",0,6,10,16,{"energy":34,"ore":42,"branch":7},{"branch":8,"token":5,"ore":13}],
	"empty_cage":["空鸟笼",3,"战斗时暂时移除最多2张基础牌。",0,10,13,16,{"ore":24,"essence":11,"gripper":4},{"gripper":7,"vine":4,"ore":13}],
	"philosophers_stone":["贤者之石",3,"每回合能量+1，所有敌人初始力量+1。",0,13,16,19,{"ore":27,"essence":12,"shale":4},{"shale":7,"prism_heart":5,"ore":14}],
	"astrolabe":["星盘",3,"出发时随机变化3张牌并升级，仅本次远征有效。",0,14,17,20,{"ore":28,"essence":13,"star_slag":5},{"star_slag":7,"star_token":5,"ore":15}],
	"sozu":["添水",3,"每回合能量+1，无法获得新药水。",0,16,19,22,{"ore":30,"essence":14,"branch":5},{"branch":8,"water_pouch":5,"ore":16}],
	"snecko_eye":["异蛇之眼",3,"每回合多抽 2 张牌，战斗开始时陷入混乱。",0,18,22,28,{"energy":34,"ore":42,"skin":7},{"skin":8,"wind":5,"ore":17}],
	"velvet_choker":["天鹅绒颈圈",3,"每回合能量+1，每回合最多打出6张牌。",0,18,21,24,{"ore":32,"essence":15,"silk":5},{"silk":8,"noose":6,"ore":17}],
	"black_star":["黑星",3,"击败精英额外掉落一件遗物。",0,20,23,26,{"ore":34,"essence":16,"stardust":5},{"stardust":9,"dark_core":6,"ore":18}],
	"calling_bell":["召唤铃铛",3,"首胜获得3件遗物，战斗牌组加入铃铛的诅咒。",0,21,24,27,{"ore":35,"essence":16,"old_bell":6},{"old_bell":9,"rite":6,"ore":18}],
	"pandoras_box":["潘多拉魔盒",3,"出发时随机变化所有打击和防御，仅本次远征有效。",0,23,26,28,{"ore":37,"essence":17,"black_box":6},{"black_box":9,"token":6,"ore":19}],
	"dusty_tome":["尘封魔典",3,"首胜获得一张随机神话牌。",0,24,27,28,{"ore":38,"essence":18,"archive":6},{"archive":9,"quill":7,"ore":20}],
	"brilliant_scarf":["艳丽围巾",3,"每回合第 6 张打出的牌免费。",0,6,10,16,{"energy":34,"ore":42,"kelp":7},{"kelp":8,"pearl":5,"ore":13}],
	"looming_fruit":["布质果实",3,"拾起时生命上限+31。赐福只在本次远征有效。",0,11,14,17,{"ore":25,"essence":11,"kelp":4,"water":13},{"kelp":7,"coral_marrow":4,"ore":13}],
	"diamond_diadem":["钻石头冠",3,"开战获得20点格挡，第2回合开始时保留格挡。",0,12,16,22,{"ore":34,"energy":26,"attendant_seal":5},{"attendant_seal":4,"star_iron":5,"spirit_heart":2,"ore":15}],
	"delicate_frond":["娇嫩蕨草",3,"每场战斗前随机补充药水，最多补至3瓶。",0,15,18,21,{"ore":29,"essence":13,"kelp":5,"water":15},{"kelp":8,"gills":5,"ore":15}],
	"glitter":["亮片",3,"此次远征新选取的奖励牌在战斗中附魔华彩。",0,17,20,23,{"ore":31,"essence":14,"lumen":5},{"lumen":8,"pearl":5,"ore":16}],
	"blessed_antler":["赐福鹿角",3,"能量上限 +1，开战时将 3 张晕眩洗入抽牌堆。",0,18,22,28,{"energy":34,"ore":42,"coral_marrow":7},{"coral_marrow":8,"jiao_scale":5,"ore":17}],
	"beautiful_bracelet":["华美手镯",3,"战斗时为前4张可附魔的牌附加迅捷2。",0,20,23,26,{"ore":34,"essence":16,"clam_shell":5},{"clam_shell":9,"jiao_scale":6,"ore":18}],
	"jewelry_box":["珠宝盒",3,"战斗牌组加入1张神化。",0,22,25,28,{"ore":36,"essence":17,"pearl":6},{"pearl":9,"mask_shard":6,"ore":19}],
	"fur_coat":["皮草大衣",3,"随机标记8个普通战斗点，首次遇敌仅有1点生命。",0,24,27,28,{"ore":38,"essence":18,"bear_hide":6},{"bear_hide":9,"fur":7,"ore":20}],
	"sand_castle":["沙堡",3,"拾起时随机升级 6 张可升级的牌。",0,6,10,16,{"energy":34,"ore":42,"star_slag":7},{"star_slag":8,"stardust":5,"ore":13}],
	"alchemical_coffer":["炼金箱",3,"出发背包+4格，获得4瓶随机药水。",0,9,12,15,{"ore":23,"essence":10,"divine_vial":4,"water":12},{"divine_vial":6,"powder":4,"ore":12}],
	"electric_shrymp":["放电异虾",3,"战斗时为首张可附魔的技能牌附加注能。",0,11,14,17,{"ore":25,"essence":11,"eel_resonator":4},{"eel_resonator":7,"battery":4,"ore":13}],
	"radiant_pearl":["发光珍珠",3,"战斗开始时获得一张冷光。",0,12,16,22,{"essence":26,"ore":22,"pearl":5},{"pearl":5,"sun_core":3,"spirit_heart":2,"ore":15}],
	"driftwood":["浮木",3,"每组卡牌奖励可重掷一次。",0,14,17,20,{"ore":28,"essence":13,"keel":5},{"keel":7,"branch":5,"ore":15}],
	"prismatic_gem":["棱彩宝石",3,"能量上限 +1，野外随机卡牌奖励可来自其他职业。",0,18,22,28,{"energy":34,"ore":42,"sun_core":7},{"sun_core":8,"star_iron":5,"ore":17}],
	"sea_glass":["海玻璃",3,"首胜可从5组跨职业牌中各选1张。",0,19,22,25,{"ore":33,"essence":15,"glass_chip":5},{"glass_chip":8,"pearl":6,"ore":17}],
	"orobas_glass_eye":["玻璃眼珠",3,"首胜获得2组普通、2组稀有、1组传说选牌。",0,21,24,27,{"ore":35,"essence":16,"glass_chip":6},{"glass_chip":9,"lost_eye":6,"ore":18}],
	"archaic_tooth":["古老牙齿",3,"出发时将一张初始攻击牌暂时变化为神话牌。",0,22,25,28,{"ore":36,"essence":17,"astral_beak":6},{"astral_beak":9,"star_slag":6,"ore":19}],
	"touch_of_orobas":["欧洛巴斯之触",3,"出发时使首件可升阶遗物临时提高一阶的战斗数值。",0,24,27,28,{"ore":38,"essence":18,"star_token":6},{"star_token":9,"spirit_heart":7,"ore":20}],
	"paels_blood":["佩尔之血",3,"每回合多抽 1 张牌。",0,6,10,16,{"energy":34,"ore":42,"glass_chip":7,"water":10},{"glass_chip":8,"water_pouch":5,"ore":13}],
	"paels_horn":["佩尔之角",3,"战斗牌组加入2张放松。",0,9,12,15,{"ore":23,"essence":10,"soul_rock":4},{"soul_rock":6,"lion_jaw":4,"ore":12}],
	"paels_claw":["佩尔之爪",3,"战斗时为所有基础防御附加黏糊。",0,10,13,16,{"ore":24,"essence":11,"slime":4},{"slime":7,"soft_slime":4,"ore":13}],
	"paels_legion":["佩尔的士兵",3,"将一张牌提供的格挡翻倍，随后休眠2回合。",0,13,16,19,{"ore":27,"essence":12,"slime":4},{"slime":7,"shield_plate":5,"ore":14}],
	"paels_tooth":["佩尔之牙",3,"前5次胜利各随机升级1张牌。",0,15,18,21,{"ore":29,"essence":13,"sand_fang":5},{"sand_fang":8,"slime":5,"ore":15}],
	"paels_wing":["佩尔之翼",3,"每跳过两组卡牌奖励，获得一件遗物。",0,17,20,23,{"ore":31,"essence":14,"wingfilm":5},{"wingfilm":8,"slime":5,"ore":16}],
	"paels_flesh":["佩尔之肉",3,"从第 3 回合起能量上限 +1。",0,18,22,28,{"energy":34,"ore":42,"blank_face":7,"water":10},{"blank_face":8,"mirage_pearl":5,"ore":17}],
	"paels_tears":["佩尔之泪",3,"留有未用能量结束回合时，下回合能量+2。",0,19,22,25,{"ore":33,"essence":15,"lake_shell":5,"water":17},{"lake_shell":8,"water_core":6,"ore":17}],
	"paels_growth":["佩尔的增生组织",3,"战斗时为首张可附魔的牌附加克隆。",0,21,24,27,{"ore":35,"essence":16,"regen_gland":6},{"regen_gland":9,"slime":6,"ore":18}],
	"paels_eye":["佩尔之眼",3,"每场首次未出牌便结束回合时，消耗手牌并获得额外回合。",0,23,26,28,{"ore":37,"essence":17,"blank_face":6},{"blank_face":9,"mirage_pearl":6,"ore":19}],
	"sai":["钗",3,"回合开始时获得 7 点格挡。",0,6,10,16,{"energy":34,"ore":42,"dig_jaw":7},{"dig_jaw":8,"bite_gear":5,"ore":13}],
	"meat_cleaver":["切肉刀",3,"营火自动烹饪，额外回复12点生命。",0,9,12,15,{"ore":23,"essence":10,"weapon":4,"water":12},{"weapon":6,"jiao_meat":4,"ore":12}],
	"tanxs_whistle":["坦克斯的哨子",3,"战斗牌组加入1张吹哨。",0,12,15,18,{"ore":26,"essence":12,"merc_whistle":4},{"merc_whistle":7,"choir_cord":5,"ore":14}],
	"throwing_axe":["投斧",3,"战斗中打出的第一张牌额外打出一次。",0,12,16,22,{"ore":34,"energy":26,"lion_jaw":5},{"lion_jaw":5,"weapon":6,"scope":2,"ore":15}],
	"spiked_gauntlets":["带刺手甲",3,"每回合额外获得1点能量，能力牌费用增加1。",0,14,18,24,{"ore":38,"energy":34,"shield_plate":5},{"sand_fang":6,"shield_plate":5,"lion_jaw":2,"ore":16}],
	"claws":["利爪",3,"战斗时将最多6张基础打击替换为撕咬。",0,15,18,21,{"ore":29,"essence":13,"dig_jaw":5},{"dig_jaw":8,"crab_claw":5,"ore":15}],
	"iron_club":["铁棒",3,"每打出4张牌，抽1张牌。",0,17,20,23,{"ore":31,"essence":14,"weapon":5},{"weapon":8,"bite_gear":5,"ore":16}],
	"crossbow":["十字弓",3,"回合开始时获得一张本回合免费的随机攻击牌。",0,18,22,28,{"energy":34,"ore":42,"knight_pin":7},{"knight_pin":8,"wingfilm":5,"ore":17}],
	"war_hammer":["战锤",3,"每次击败精英随机升级4张牌。",0,21,24,27,{"ore":35,"essence":16,"hammer_chip":6},{"hammer_chip":9,"bite_gear":6,"ore":18}],
	"tri_boomerang":["三刃回旋镖",3,"战斗时前3张可附魔的攻击牌获得本能。",0,23,26,28,{"ore":37,"essence":17,"wingfilm":6},{"wingfilm":9,"knight_pin":6,"ore":19}],
	"very_hot_cocoa":["烫嘴可可",3,"第一回合额外获得 4 点能量。",0,6,10,16,{"energy":34,"ore":42,"ember_plume":7,"water":10},{"ember_plume":8,"fuel":5,"ore":13}],
	"golden_compass":["黄金罗盘",3,"出发时标出所有撤离点，视野+1。",0,11,14,17,{"ore":25,"essence":11,"gnomon":4},{"gnomon":7,"slow_sand":4,"ore":13}],
	"pumpkin_candle":["南瓜蜡烛",3,"前5场战斗每回合能量+1，营火重新点燃。",0,13,16,19,{"ore":27,"essence":12,"fuel":4},{"fuel":7,"wick":5,"ore":14}],
	"nutritious_soup":["营养汤",3,"战斗时所有基础打击获得特兹塔卡拉的余烬。",0,14,17,20,{"ore":28,"essence":13,"ember_plume":5,"water":15},{"ember_plume":7,"jiao_meat":5,"ore":15}],
	"yummy_cookie":["美味饼干",3,"出发时随机升级4张牌，撤离后还原。",0,16,19,22,{"ore":30,"essence":14,"hive_honey":5,"water":16},{"hive_honey":8,"fuel":5,"ore":16}],
	"toasty_mittens":["烘焙手套",3,"每回合消耗手牌中的一张牌，获得 1 点力量。",0,18,22,28,{"energy":34,"ore":42,"lizard_skin":7},{"lizard_skin":8,"fire_core":5,"ore":17}],
	"biiig_hug":["大～抱抱",3,"战斗时暂时移除4张基础牌，每次洗牌加入煤灰。",0,19,22,25,{"ore":33,"essence":15,"fur":5},{"fur":8,"blue_ash":6,"ore":17}],
	"storybook":["故事书",3,"战斗牌组加入1张至亮之焰。",0,22,25,28,{"ore":36,"essence":17,"old_banner":6},{"old_banner":9,"fire_core":6,"ore":19}],
	"toy_box":["玩具盒",3,"首胜后获得5件临时战斗遗物，每3场胜利融化一件。",0,24,27,28,{"ore":38,"essence":18,"wax":6},{"wax":9,"old_bell":7,"ore":20}],
	"music_box":["音乐盒",3,"每回合首次打出攻击牌时，将其虚无复制加入手牌。",0,6,10,16,{"energy":34,"ore":42,"obol":7},{"obol":8,"rot_staff":5,"ore":13}],
	"blood_soaked_rose":["血染玫瑰",3,"每回合能量+1，战斗牌组加入1张执迷。",0,12,15,18,{"ore":26,"essence":12,"infected_seed":4},{"infected_seed":7,"heart_tissue":5,"ore":14}],
	"sere_talon":["原初之爪",3,"出发失去9点生命，战斗牌组加入3张许愿。",0,14,17,20,{"ore":28,"essence":13,"wolf_tooth":5},{"wolf_tooth":7,"charged_beak":5,"ore":15}],
	"preserved_fog":["腌制活雾",3,"战斗时暂时移除3张基础牌，加入1张愚行。",0,16,19,22,{"ore":30,"essence":14,"ghost_soul":5,"water":16},{"ghost_soul":8,"mist":5,"ore":16}],
	"jeweled_mask":["宝石面具",3,"开战时从抽牌堆抽取随机能力牌，本场免费。",0,18,22,28,{"energy":34,"ore":42,"ghost_soul":7},{"ghost_soul":8,"rot_crown":5,"ore":17}],
	"choices_paradox":["选择悖论",3,"开战时从5张随机牌中选1张加入手牌并保留。",0,19,22,25,{"ore":33,"essence":15,"rot_lantern":5},{"rot_lantern":8,"ghost_soul":6,"ore":17}],
	"distinguished_cape":["卓越斗篷",3,"战斗牌组加入2张诅咒与3张灵体。",0,20,23,26,{"ore":34,"essence":16,"pale_sail":5},{"pale_sail":9,"rot_crown":6,"ore":18}],
	"whispering_earring":["低语耳环",3,"每回合能量+1，瓦库接管第一回合。",0,21,24,27,{"ore":35,"essence":16,"obol":6},{"obol":9,"ghost_soul":6,"ore":18}],
	"fiddle":["小提琴",3,"每回合额外抽2张牌，回合内不能再抽牌。",0,23,26,28,{"ore":37,"essence":17,"hex_branch":6},{"hex_branch":9,"strings":6,"ore":19}]
}
const PATRON={
	"neows_talisman":"捏奥","fishing_rod":"捏奥","new_leaf":"捏奥","booming_conch":"捏奥","phial_holster":"捏奥","nutritious_oyster":"捏奥","leafy_poultice":"捏奥","lost_coffer":"捏奥","dowsing_rod":"捏奥","lead_paperweight":"捏奥","stone_humidifier":"捏奥","precise_scissors":"捏奥","lava_rock":"捏奥","precarious_shears":"捏奥","pomander":"捏奥","scroll_boxes":"捏奥","arcane_scroll":"捏奥","small_capsule":"捏奥","neows_torment":"捏奥","massive_scroll":"捏奥","neows_sacrifice":"捏奥","hefty_tablet":"捏奥","kaleidoscope":"捏奥","large_capsule":"捏奥","winged_boots":"捏奥","silver_crucible":"捏奥","neows_bones":"捏奥",
	"runic_pyramid":"达弗","empty_cage":"达弗","philosophers_stone":"达弗","astrolabe":"达弗","sozu":"达弗","snecko_eye":"达弗","velvet_choker":"达弗","black_star":"达弗","calling_bell":"达弗","pandoras_box":"达弗","dusty_tome":"达弗",
	"brilliant_scarf":"诺奴佩普","looming_fruit":"诺奴佩普","diamond_diadem":"诺奴佩普","delicate_frond":"诺奴佩普","glitter":"诺奴佩普","blessed_antler":"诺奴佩普","beautiful_bracelet":"诺奴佩普","jewelry_box":"诺奴佩普","fur_coat":"诺奴佩普",
	"sand_castle":"欧洛巴斯","alchemical_coffer":"欧洛巴斯","electric_shrymp":"欧洛巴斯","radiant_pearl":"欧洛巴斯","driftwood":"欧洛巴斯","prismatic_gem":"欧洛巴斯","sea_glass":"欧洛巴斯","orobas_glass_eye":"欧洛巴斯","archaic_tooth":"欧洛巴斯","touch_of_orobas":"欧洛巴斯",
	"paels_blood":"佩尔","paels_horn":"佩尔","paels_claw":"佩尔","paels_legion":"佩尔","paels_tooth":"佩尔","paels_wing":"佩尔","paels_flesh":"佩尔","paels_tears":"佩尔","paels_growth":"佩尔","paels_eye":"佩尔",
	"sai":"坦克斯","meat_cleaver":"坦克斯","tanxs_whistle":"坦克斯","throwing_axe":"坦克斯","spiked_gauntlets":"坦克斯","claws":"坦克斯","iron_club":"坦克斯","crossbow":"坦克斯","war_hammer":"坦克斯","tri_boomerang":"坦克斯",
	"very_hot_cocoa":"特兹卡塔拉","golden_compass":"特兹卡塔拉","pumpkin_candle":"特兹卡塔拉","nutritious_soup":"特兹卡塔拉","yummy_cookie":"特兹卡塔拉","toasty_mittens":"特兹卡塔拉","biiig_hug":"特兹卡塔拉","storybook":"特兹卡塔拉","toy_box":"特兹卡塔拉",
	"music_box":"瓦库","blood_soaked_rose":"瓦库","sere_talon":"瓦库","preserved_fog":"瓦库","jeweled_mask":"瓦库","choices_paradox":"瓦库","distinguished_cape":"瓦库","whispering_earring":"瓦库","fiddle":"瓦库"
}
const COOK="特兹卡塔拉"
const WITCH="瓦库"
const EYE="欧洛巴斯"
const INK_COST={"essence":6,"energy":8,"stardust":2}
const RECIPES={
	"素叶卷":[2,{"herb":5,"vine":1},"生命上限",8],
	"岩盐鱼汤":[6,{"kelp":2,"jiao_meat":1,"water":3},"战后回血",3],
	"蜜烤根茎":[11,{"hive_honey":2,"herb":8},"初始格挡",12],
	"炉心辣汤":[16,{"ember_plume":2,"energy":5,"water":3},"力量",2],
	"雪酿":[22,{"ice_core":1,"water_pouch":2,"water":4},"首轮回能",1],
	"星火全席":[28,{"living_star":2,"fire_core":2,"herb":12},"首轮抽牌",3]
}
# Engravings are permanently learned for a relic family.
const RUNES={
	"anchor":["固守",2,4,{"beetle_shell":3,"shale":1}],
	"vajra":["淬锋",5,1,{"weapon":4,"mawler_tooth":2}],
	"oddly_smooth_stone":["卸力",7,1,{"slime":4,"vine":3}],
	"bag_of_marbles":["破阵",10,1,{"token":2,"weapon":3}],
	"blood_vial":["回春",3,2,{"glass_chip":3,"venom":2}],
	"strawberry":["丰饶",8,7,{"glass_chip":3,"herb":12}],
	"bag_of_preparation":["轻装",13,1,{"blank_face":2,"branch":5}],
	"lantern":["长明",21,1,{"glass_chip":5,"ember_plume":3}]
}
static func smith(id):
	return "佩尔" if id in ["blood_vial","strawberry","bag_of_preparation","lantern"] else I

static func register(g):
	for id in TIDES:
		var t=TIDES[id]
		var values=[null,null,null,null]
		values[t[1]]=t[3]
		g.world.relics[id]=[t[0],"先古",values]

static func level(s,k):
	var n=0
	while n+1<XP.size() and s.get("rep",{}).get(k,0)>=XP[n+1]:n+=1
	return n

const RANGER_PACK_RANKS=[5,10,15,20,25,28]
static func capacity(s,k):return mini(7,3+int(level(s,k)/3))
static func box_size(s):return int(level(s,N)>=1)+int(level(s,N)>=7)
static func strength(s):return 1+int(level(s,I)/4)
static func tide_key(id):return id+":"+str(TIDES[id][1])
const Journey=preload("res://SpireFrontier/demo/journey.gd")
const Growth=preload("res://SpireFrontier/demo/advancement.gd")
static func bonus(s,tag):
	var n=Journey.boost(s,tag)
	if s.get("charm",false) and tag=="力量":n+=strength(s)
	for row in [RECIPES.get(s.get("meal",""))]:
		if row and row[2]==tag:n+=row[3]
	match tag:
		"力量":n+=Growth.strength(s.lv)
		"初始格挡":n+=Growth.guard(s.lv)+2*int(level(s,"铁匠·烬锤")/6)
		"背包":
			var ranger=level(s,"巡林人·萨因")
			for milestone in RANGER_PACK_RANKS:
				if ranger>=milestone:n+=1
		"战后回血":n+=int(level(s,"药师·芦苇")/9)
	return n

static func grants(s):
	var out={}
	for tag in ["力量","敏捷","初始格挡","首轮抽牌","首轮回能"]:
		var n=bonus(s,tag)
		if n:out[tag]=n
	return out

static func telescope(s):
	var n=level(s,"达弗")
	return int(n>=3)+int(n>=12)+int(n>=22)

static func salvage(s):
	var n=level(s,"诺奴佩普")
	return int(n>=3)+int(n>=11)+int(n>=19)+int(n>=27)

static func ink_slots(s):return int((level(s,EYE)+2)/5)

static func can_ink(g,id):
	for t in 4:
		var c=g.cards.get(id+":"+str(t))
		if c and (c.v[0][1]>0 or c.v[0][3]>0):return true
	return false

static func craft(g,op,id):
	var s=g.s
	match op:
		"cook":
			if s.meal or id not in RECIPES or level(s,COOK)<RECIPES[id][0]:return false
			if not g.pay_materials(RECIPES[id][1]):return false
			s.meal=id
			s.news="已备好"+id+"，下次远征生效"
		_:return false
	return true

static func count(s,id):
	var n=int(s.get("loan","").get_slice(":",0)==id)
	for key in s.relics:
		if key.get_slice(":",0)==id:n+=1
	return n

static func text(key):
	key=key.get_slice("!",0)
	var id=key.get_slice(":",0)
	var info=TIDES[id][2]
	if id=="fishing_rod":info+="    %d / 3"%int(key.get_slice(":",2))
	if id=="lava_rock" and key.count(":")==2:info+="    已触发"
	return info

static func valid_counter(key):
	if key in ["fishing_rod:3:1","fishing_rod:3:2","lava_rock:3:1"]:return true
	return false

static func give_upgrade(g,i):
	var card=g.s.deck[i]
	if card.ends_with("+"):return
	g.s.deck[i]=card+"+"
	if "@" in card and g.s.has("departure"):
		g.s.departure[int(card.get_slice("@",1))]=g.plain(card)+"+"

static func pickup(g,id,loan=false):
	var s=g.s
	if id=="neows_talisman":
		for kind in [["WanderStrike","StrikeIronclad","StrikeSilent"],["WanderDefend","DefendIronclad","DefendSilent"]]:
			for i in range(s.deck.size()-1,-1,-1):
				var key=s.deck[i]
				if key.get_slice(":",0) in kind and not key.ends_with("+"):
					give_upgrade(g,i)
					if loan:s.loan_upgrades.append(i)
					break
	elif id=="sand_castle":
		var eligible=[]
		for i in s.deck.size():
			if not s.deck[i].ends_with("+") and not g.pending_upgrade(s.deck[i]):eligible.append(i)
		for j in mini(6,eligible.size()):
			var i=eligible.pop_at(g.rng.randi_range(0,eligible.size()-1))
			give_upgrade(g,i)
			if loan:s.loan_upgrades.append(i)
	elif id in ["nutritious_oyster","looming_fruit"]:
		var amount=11 if id=="nutritious_oyster" else 31
		if loan:s.rest_hp+=amount
		else:s.fed=s.get("fed",0)+amount

static func depart(g):
	var s=g.s
	s.loan=""
	s.rest_hp=0
	s.loan_upgrades=[]
	if s.bless!="":
		s.loan=tide_key(s.bless)
		pickup(g,s.bless,true)

static func finish_loan(s):
	# Cards keep their departure slot while moving between deck, bag and strongbox.
	for pool in [s.deck,s.bag,s.safe]:
		for i in pool.size():
			var key=pool[i]
			if "@" in key and int(key.trim_suffix("+").get_slice("@",1)) in s.get("loan_upgrades",[]):pool[i]=key.trim_suffix("+")
	s.meal=""
	s.erase("loan_upgrades")
	s.erase("loan")
	if s.bless and (PATRON[s.bless] not in s.crew or level(s,PATRON[s.bless])<TIDES[s.bless][4]):s.bless=""
	s.erase("rest_hp")

static func rest(g):
	var hp=TIDES["stone_humidifier"][3]*count(g.s,"stone_humidifier")
	g.s.rest_hp=g.s.get("rest_hp",0)+hp
	for h in g.s.party:h.hp+=hp
	return hp

# The engine builds one temporary run per battle, so room counters and
# permanent deck changes live with the expedition copy, including duplicates.
static func advance(g,key):
	var id=key.get_slice(":",0)
	var kind=g.s.enemy.kind
	if id=="fishing_rod" and kind in ["weak","normal"]:
		var n=int(key.get_slice(":",2))+1
		if n<3:return "fishing_rod:3:"+str(n)
		var pool=[]
		for i in g.s.deck.size():
			var card=g.s.deck[i]
			if not card.ends_with("+") and not g.pending_upgrade(card):pool.append(i)
		if pool:
			var i=g.random_item(pool)
			give_upgrade(g,i)
			g.s.news+="  钓鱼竿升级了"+g.cname(g.s.deck[i])
		return "fishing_rod:3"
	if key=="lava_rock:3" and kind=="boss" and g.s.map=="overgrowth":
		for i in 2:g.s.floor.append(g.relic_or_potion())
		return "lava_rock:3:1"
	return key

static func after_battle(g):
	for i in g.s.relics.size():g.s.relics[i]=advance(g,g.Bonds.strip(g.s.relics[i]))+g.Bonds.suffix(g.s.relics[i])
	if g.s.get("loan",""):g.s.loan=advance(g,g.s.loan)

static func init(g):
	var s=g.s
	s.tales={}
	s.story_rev=STORY_REV
	s.legacy_missions={}
	s.leads={}
	s.shortcut=[]
	for k in LINES:s.tales[k]=0
	s.meal=""
	s.hex=""
	s.inks=[]
	s.taking=[]
	s.found=[]
	s.proven=[]
	s.safe=[]
	s.bless=""
	s.charm=false
	s.keepsakes=[]
	s.runes=[]
	s.contracts=[]
	s.boards={}
	s.blue_jobs=[]
	s.blue_boards={}
	for k in PEOPLE:
		s.boards[k]=[]
		if s.errands.has(k):
			s.errands.erase(k)
			s.contracts.append(k+"/0")
		s.rep[k]=clampi(s.rep.get(k,0),0,XP[-1])
		draw(g,k,true)

static func draw(g,k,refresh=false,skip=""):
	var s=g.s
	var visible=s.boards[k]
	var previous=visible.duplicate()
	var pool=[]
	if refresh:
		visible.clear()
		for key in s.contracts:
			if key.get_slice("/",0)==k:visible.append(key)
	for i in g.world.story.jobs[k].size():
		var key=k+"/"+str(i)
		if key not in visible and key!=skip:pool.append(key)
	var fresh=pool.filter(func(key):return key not in previous)
	while visible.size()<capacity(s,k) and pool:
		var choices=fresh if fresh else pool
		if not visible and level(s,k)<3:
			var basic=choices.filter(func(key):return int(key.get_slice("/",1))<3)
			if basic:choices=basic
		var next=choices[g.rng.randi_range(0,choices.size()-1)]
		visible.append(next)
		fresh.erase(next)
		pool.erase(next)

static func gain(g,k,value,skip=""):
	var s=g.s
	var start=s.rep.get(k,0)
	var prev=level(s,k)
	s.rep[k]=mini(XP[-1],start+value)
	for lv in range(prev+1,level(s,k)+1):
		var gift=g.world.story.gifts[k][lv]
		s[g.world.materials[gift.stock].stock]+=g.material_reward(gift.stock,gift.amount,lv if k==EYE else -1)
	if level(s,k)>prev:
		g.advances.append([k,prev,level(s,k)])
		g.remember_materials()
		draw(g,k,false,skip)
		if k in Blueprints.OWNERS:Blueprints.offers(g,k)
	return "与%s的声望增加了 %d 点"%[k,s.rep[k]-start]+("，升至 %d 级。"%level(s,k) if level(s,k)>prev else "。")

static func unlocked(g,k,state=null):
	if k not in LINES:return false
	var s=g.s
	var m=g.world.story.meta[k]
	var progress=state if state else s
	return m.owner in s.crew and (m.early or s.quest=="done") and (m.requires=="" or m.requires in s.crew) and m.join not in s.crew and progress.tales[k]<g.world.story.lines[k].size() and level(progress,m.owner)>=required_rank(g,k,progress)

static func required_rank(g,k,progress=null):
	var i=(g.s if progress==null else progress).tales[k]
	var rows=g.world.story.lines[k]
	return rows[i].get("rank",0) if i>=0 and i<rows.size() else 0

static func chapter_row(g,k):
	var s=g.s
	if k in s.legacy_missions:
		return g.world.story.retired[k][str(s.legacy_missions[k])]
	var rows=g.world.story.lines[k]
	return rows[s.tales[k]] if s.tales[k]<rows.size() else {}

static func story(g,k):
	var row=chapter_row(g,k)
	if not row.has("trail") or k in g.s.found or k in g.s.proven:return row
	# Expose only the current objective to the journal, map and encounter hooks.
	var index=g.s.leads.get(k,0)
	var active=row.duplicate()
	active.erase("trail")
	active.merge(row.trail[index],true)
	active.step=index+1
	active.more=index+1<row.trail.size()
	if active.more:active.erase("proof")
	return active

static func advance_lead(g,k):
	var row=story(g,k)
	if row.get("more",false):
		# Put the latest advance last when two missions share an encounter.
		g.s.leads.erase(k)
		g.s.leads[k]=row.step
		return lead_hint(g)
	g.s.leads.erase(k)
	g.s.found.append(k)
	return row.get("meet","已找到「%s」。安全撤离后，回营交给%s。"%[row.proof,g.world.story.meta[k].owner])

static func lead_hint(g):
	if not g.s.leads:return ""
	var row=story(g,g.s.leads.keys().back())
	return "新线索　"+row.prompt+"\n任务目标　"+objective_text(g,row)

static func task(g,key):
	var k=key.get_slice("/",0)
	if k not in PEOPLE or key.count("/")!=1:return {}
	var i=int(key.get_slice("/",1))
	return g.world.story.jobs[k][i] if key==k+"/"+str(i) and i>=0 and i<g.world.story.jobs[k].size() else {}

static func funded(g,row):
	for id in row.get("cost",{}):
		if g.s[g.world.materials[id].stock]<row.cost[id]:return false
	return true

static func ready(g,k):
	var row=story(g,k)
	return k in g.s.taking and not row.get("more",false) and (not row.has("proof") or k in g.s.proven) and funded(g,row)

static func chapter(g,op,k):
	var s=g.s
	if not unlocked(g,k):return false
	var row=story(g,k)
	if not row:return false
	if op=="begin_story":
		if k in s.taking:return false
		s.taking.append(k)
		s.news="已接取   ·   "+row.title
		return true
	if not ready(g,k):return g.refuse("目标尚未完成，线索需安全带回")
	if not g.pay_materials(row.get("cost",{})):return false
	s.proven.erase(k)
	s.taking.erase(k)
	# A recovered objective pays out once. It cannot advance a different
	# chapter (in particular, it cannot stand in for the rescue battle).
	if not s.legacy_missions.erase(k):s.tales[k]+=1
	if row.card:
		if g.card(row.card).get("inactive",false):s.dust+=5
		else:s.stash.append(row.card)
	if row.relic:g.equip(row.relic)
	if row.has("plan"):s.plans.append(row.plan)
	for id in row.reward:s[g.world.materials[id].stock]+=g.material_reward(id,row.reward[id])
	if row.has("join"):
		g.welcome(row.join)
		if row.join in Blueprints.OWNERS:Blueprints.offers(g,row.join)
	g.remember_materials()
	s.news=row.title+"   ·   "+gain(g,g.world.story.meta[k].owner,row.xp)
	if row.has("join"):s.news+="   ·   "+row.join+"已回营"
	return true

static func contract(g,op,key):
	var s=g.s
	var row=task(g,key)
	var k=key.get_slice("/",0)
	if not row or k not in s.crew or key not in s.boards[k]:return false
	if op=="sign":
		if key in s.contracts:return false
		if s.contracts.size()>=MAX_JOBS:return g.refuse("最多同时接取三份普通委托")
		if level(s,k)>=MAX_RANK:return g.refuse("已达当前声望上限")
		s.contracts.append(key)
		s.news="已接取   ·   "+row.title
		return true
	if key not in s.contracts:return false
	if op=="resign":
		s.contracts.erase(key)
		s.news="已放弃   ·   "+row.title
		return true
	if not g.pay_materials(row.cost):return false
	s.contracts.erase(key)
	s.boards[k].erase(key)
	draw(g,k,false,key)
	s.news=row.title+"   ·   "+gain(g,k,row.xp,key)
	return true

static func perk(g,op,id):
	var s=g.s
	var lv=level(s,I)
	if op=="charm":return g.Bonds.toggle(g,g.Bonds.LEGION)
	if PATRON.get(id,N) not in s.crew or id not in TIDES:return false
	var t=TIDES[id]
	lv=level(s,PATRON.get(id,N))
	if op=="bless":
		if lv<t[4]:return false
		s.bless="" if s.bless==id else id
		s.news="出发赐福   ·   "+(t[0] if s.bless else "已取消")
		return true
	var forge=op=="tide_forge"
	if lv<t[6 if forge else 5]:return false
	if not g.pay_materials(t[8 if forge else 7]):return false
	pickup(g,id)
	g.equip(tide_key(id))
	s.news=("打造" if forge else "购得")+"   ·   "+t[0]
	return true

static func secure(g,op,index):
	var s=g.s
	if not index.is_valid_int() or s.stage not in ["loot","map"]:return false
	var i=int(index)
	if op=="secure":
		if i<0 or i>=s.bag.size() or s.safe.size()>=box_size(s):return false
		s.safe.append(s.bag.pop_at(i))
	else:
		if i<0 or i>=s.safe.size():return false
		if g.occupied()+g.volume(s.safe[i])>g.capacity():return g.refuse("背包空间不足")
		s.bag.append(s.safe.pop_at(i))
	return true

static func settle(g,win):
	var s=g.s
	var note=[]
	if win:
		for k in s.found:
			if k not in s.proven:
				s.proven.append(k)
				note.append(story(g,k).proof)
		for k in PEOPLE:draw(g,k,true)
	if win and s.leads:s.report+="\n未走完的连续线索下次需重新调查"
	s.leads.clear()
	s.found=[]
	for k in s.legacy_missions.keys():
		if k not in s.proven:s.legacy_missions.erase(k)
	var saved=[]
	for item in s.safe:
		var mat=g.material_id(item)
		if mat:s[g.world.materials[mat].stock]+=g.amount(item)
		elif g.is_plan(item):s.plans.append(item)
		elif g.is_card(item):s.stash.append(g.plain(item))
		elif item in g.world.potions:s.potions.append(item)
		else:s.vault.append(item)
		saved.append(g.item_title(item))
	s.safe=[]
	if note:s.report+="\n带回   ·   "+"、".join(note)
	if saved:s.report+="\n安全箱   ·   "+"、".join(saved)
	Blueprints.settle(g,win)

static func target(g,k):
	var s=g.s
	if k not in s.taking or k in s.found or k in s.proven or not s.has("layout"):return -1
	var row=story(g,k)
	if row.get("map","overgrowth")!=s.map:return -1
	# In-progress saves from before landmark placement keep their original IDs.
	if row.get("site") is int:return s.layout.get("quest_sites",{}).get(str(row.site),row.site)
	if row.get("site")=="echo":return g.Jobs.site(g.region(),H)
	if not row.has("enemy"):return -1
	var m=g.region()
	if row.enemy=="ruby_raiders":return m.camp[0] if m.camp else -1
	var best=-1
	for i in m.nodes.size():
		var z=m.biomes[i]
		var kind=m.nodes[i][3]
		if z<0 or kind not in ["elite","boss"] or g.boss_cleared(i):continue
		if row.enemy not in m.generator.biomes[z][kind]:continue
		# Mark the farther encounter on new maps without displacing rare enemies.
		if best<0 or (m.rings[i]>m.rings[best] if m.has("quest_sites") else m.rings[i]<m.rings[best]):best=i
	return best

static func inspect_site(g,arg):
	if not arg.is_valid_int() or int(arg)<0 or int(arg)>=LINES.size():return false
	var k=LINES[int(arg)]
	var row=story(g,k)
	if not row.has("site") or target(g,k)!=g.s.pos:return false
	g.s.news=advance_lead(g,k)
	return true

static func qualifies(g,row):
	if row.has("gear") and not g.s.relics.any(func(i):return i.get_slice(":",0)==row.gear):return false
	if row.has("potion") and not g.s.bag.any(func(i):return i.get_slice(":",0)==row.potion):return false
	if row.has("card_req") and not g.s.deck.any(func(i):return i.get_slice(":",0)==row.card_req and g.uses(i)!=0):return false
	return true

# Freeze the loadout before combat. A potion consumed during combat still counts.
static func eligible(g,id):
	var s=g.s
	var matches=[]
	for k in s.taking:
		var row=story(g,k)
		if row.get("map","overgrowth")==s.map and k not in s.proven and k not in s.found and row.get("enemy")==id and qualifies(g,row):matches.append(k)
	return matches

static func entered(g,id):
	g.s.hunts=eligible(g,id)

static func allies(g,id=""):
	var result=[]
	for k in (eligible(g,id) if id else g.s.hunts):
		var name=story(g,k).get("ally","")
		if name and name not in result:result.append(name)
	return result

static func won(g):
	for k in g.s.get("hunts",[]):
		if k in g.s.taking and k not in g.s.found and k not in g.s.proven and story(g,k).get("enemy")==g.s.enemy.id:
			advance_lead(g,k)
	g.s.erase("hunts")

static func objective_text(g,row):
	var destination=g.world.maps[row.get("map","overgrowth")]
	var where=destination.title
	var prefix="本次远征第 %d 步　"%row.step if row.has("step") else ""
	var details=[]
	if row.has("site"):
		var landmark="猎人的力量回响" if row.site is String else destination.generator.places[str(row.site)][0]
		details.append("前往%s的%s，%s。"%[where,landmark,row.action])
	elif row.has("enemy"):
		if row.has("gear"):details.append("战前装备「%s」。"%g.relic(row.gear)[0])
		if row.has("potion"):details.append("战前在背包里留一瓶%s。"%g.world.potions[row.potion][0])
		if row.has("card_req"):details.append("战前在卡组中放入一张可用的「%s」。"%g.cname(row.card_req+":0"))
		if row.enemy=="ruby_raiders":where+="的强盗营地"
		else:
			for zone in destination.generator.biomes:
				if row.enemy in zone.elite or row.enemy in zone.boss:
					where+="的"+zone.name
					break
		var aid="与%s一同"%row.ally if row.get("ally") and row.get("reveal",false) else ""
		details.append("前往%s，%s击败%s。"%[where,aid,g.world.monsters[row.enemy][0]])
	if row.has("proof") and not row.get("more",false):
		details.append("随后安全撤离。" if row.proof in row.get("action","") else "安全撤离，带回「%s」。"%row.proof)
	return prefix+"".join(details)

# Only accepted blueprint hunts travel with the player. All offers and ordinary commissions stay local.
static func pack(s):
	return {"tales":s.tales,"taking":s.taking,"proven":s.proven,"charm":s.charm,"keepsakes":s.get("keepsakes",["LegionI"] if s.charm else []),"bless":s.bless,"runes":s.runes,
		"rep":s.rep,"meal":s.meal,"hex":s.hex,"inks":s.inks,"blue_jobs":s.get("blue_jobs",[])}

static func load_party(g,d):
	if not d is Dictionary:return false
	var s=g.s
	for field in ["tales","rep"]:
		if not d.get(field) is Dictionary:return false
		for k in (PEOPLE if field=="rep" else LINES):
			var a=d[field].get(k)
			if field=="rep" and k not in s.crew and a!=0:return false
			if not a is int or a<0 or a>(XP[-1] if field=="rep" else g.world.story.lines[k].size()):return false
	for field in ["taking","proven","runes"]:
		if not d.get(field) is Array:return false
		var seen=[]
		for k in d[field]:
			if not k is String or k in seen:return false
			seen.append(k)
			if field=="runes":
				if k not in RUNES or level(d,smith(k))<RUNES[k][1] or smith(k) not in s.crew:return false
			elif not unlocked(g,k,d) or d.get("taking",[]).find(k)<0:return false
	if not d.get("charm") is bool or (d.charm and (level(d,I)<1 or I not in s.crew)):return false
	if not d.get("bless") is String or (d.bless!="" and (d.bless not in TIDES or level(d,PATRON.get(d.bless,N))<TIDES[d.bless][4] or PATRON.get(d.bless,N) not in s.crew)):return false
	var meal=d.get("meal")
	if not meal is String or (meal and (not RECIPES.has(meal) or level(d,COOK)<RECIPES[meal][0])):return false
	if d.get("hex","")!="":return false
	if not d.get("inks") is Array or d.inks.size()>ink_slots(d):return false
	var known=[]
	for id in d.inks:
		if not id is String or id in known or not can_ink(g,id):return false
		known.append(id)
	if not Blueprints.valid_party(g,d):return false
	if not g.Bonds.validate_loadout(g,d):return false
	s.blue_jobs=d.get("blue_jobs",[]).duplicate(true)
	for field in ["tales","taking","proven","charm","bless","runes","hex","meal","inks"]:s[field]=d[field]
	for k in PEOPLE:s.rep[k]=d.rep[k]
	return true

# The old nine-step lines used zero-based completion counts. The retained
# steps use their original one-based numbers so gaps never become extra credit.
static func kept_count(steps,completed):
	var n=0
	for step in steps:
		if step>completed:break
		n+=1
	return n

static func restore_recruitment(g):
	var s=g.s
	var book=g.world.story
	if not s.get("found") is Array or not s.get("hunts",[]) is Array:return false
	if not s.get("leads") is Dictionary or not s.get("shortcut") is Array:return false
	if s.story_rev==2:
		s.legacy_missions={}
		for k in book.retired:
			var old=s.tales.get(k)
			var steps=book.meta[k].steps
			if not old is int or old<0 or old>steps[-1]:return false
			s.tales[k]=kept_count(steps,old)
			# Unstarted or untouched objectives move directly to the next retained
			# step. Keep earned proof, partial trails and the current encounter.
			if k in s.taking and str(old+1) in book.retired[k] and has_progress(s,k):
				s.legacy_missions[k]=old+1
		s.story_rev=STORY_REV
	if s.story_rev!=STORY_REV or not s.get("legacy_missions") is Dictionary:return false
	for k in s.legacy_missions:
		var step=s.legacy_missions[k]
		if k not in s.taking or not has_progress(s,k) or not step is int:return false
		if k not in book.retired or str(step) not in book.retired[k]:return false
		if kept_count(book.meta[k].steps,step-1)!=s.tales.get(k):return false
	return true

static func has_progress(s,k):
	return k in s.found or k in s.proven or k in s.leads or (s.stage=="battle" and k in s.get("hunts",[]))

static func restore(g):
	var s=g.s
	s.hex="" # Legacy loaned curses are retired on load.
	if not s.has("tales"):
		init(g)
		return true
	for f in ["taking","proven","runes","charm","bless","contracts","boards","safe","found"]:
		if not s.has(f):return false
	if not s.get("loan_upgrades",[]) is Array or not s.get("rest_hp",0) is int:return false
	if s.stage in ["camp","report"] and (s.get("loan","") or s.get("rest_hp",0) or s.get("loan_upgrades",[])):return false
	if s.get("rest_hp",0)<0 or s.get("loan_upgrades",[]).size()>s.get("departure",[]).size():return false
	for i in s.get("loan_upgrades",[]):
		if not i is int or i<0 or i>=s.get("departure",[]).size():return false
	if not s.get("loan","") is String:return false
	if s.get("loan","") and (s.loan.get_slice(":",0)!=s.bless or not g.valid_relic(s.loan)):return false
	if not s.boards is Dictionary or not s.tales is Dictionary:return false
	if not s.has("inks"):
		# Pre-chronicle saves keep their equipment and residents. Retire old objectives.
		s.inks=[]
		s.meal=""
		s.hex=""
		s.invite=""
		s.clue=false
		s.taking=[]
		s.proven=[]
		s.found=[]
		s.hunts=[]
		for k in LINES:s.tales[k]=0
		for k in PEOPLE:
			s.rep[k]=clampi(s.rep.get(k,0),0,XP[-1]) if k in s.crew else 0
			if not s.boards.has(k):s.boards[k]=[]
			draw(g,k)
	for k in PEOPLE:
		if not s.rep.has(k):s.rep[k]=0
	if not s.get("taking") is Array or not s.get("proven") is Array:return false
	if not s.has("story_rev"):
		# 0.31 moved only the final recruitment mission. Keep accepted battles
		# and extracted proofs, and never invent journal history for skipped rows.
		s.story_rev=2
		s.leads={}
		s.shortcut=[]
		for k in LINES:
			if not g.world.story.meta[k].join:continue
			var old_last=7 if k==N else 2
			var i=s.tales.get(k,0)
			if not i is int or i<0 or i>old_last+1:return false
			if i>old_last or (i==old_last and k in s.taking):
				s.tales[k]=g.world.story.meta[k].steps[-1]-int(i==old_last)
				s.shortcut.append(k)
	if not restore_recruitment(g):return false
	# Two patrons were reversed before 0.33.4. Keep owned copies and a live loan.
	var current=pack(s)
	if s.bless in ["diamond_diadem","radiant_pearl"] and (PATRON[s.bless] not in s.crew or level(s,PATRON[s.bless])<TIDES[s.bless][4]):
		current.bless=""
		if not s.get("loan",""):s.bless=""
	if not load_party(g,current) or not Blueprints.restore(g):return false
	if not s.contracts is Array or s.contracts.size()>MAX_JOBS:return false
	for k in PEOPLE:
		if not s.boards.get(k) is Array or s.boards[k].size()>capacity(s,k):return false
		for key in s.boards[k]:
			if not key is String or not task(g,key) or key.get_slice("/",0)!=k or s.boards[k].count(key)!=1:return false
	for key in s.contracts:
		if not key is String or not task(g,key) or key not in s.boards[key.get_slice("/",0)] or s.contracts.count(key)!=1:return false
	if not s.safe is Array or s.safe.size()>box_size(s) or not s.found is Array:return false
	if s.stage in ["camp","report"] and (s.safe or s.found):return false
	for k in s.found:
		if k not in s.taking or k in s.proven:return false
	if s.leads and s.stage in ["camp","report"]:return false
	for k in s.leads:
		if k not in s.taking or k in s.found or k in s.proven:return false
		var row=chapter_row(g,k)
		var step=s.leads[k]
		if row.map!=s.map or not step is int or step<1 or step>=row.get("trail",[]).size():return false
	for item in s.safe:
		if not item is String:return false
		var mat=g.material_id(item)
		if mat:
			if mat not in g.world.materials or g.amount(item)<=0 or g.amount(item)>g.world.materials[mat].stack:return false
		elif not (g.is_plan(item) or item in g.world.potions or g.valid_relic(item) or g.valid_card(item)):return false
	return true
