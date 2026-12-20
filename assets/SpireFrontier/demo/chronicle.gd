extends RefCounted

const N="捏奥"
const I="铁甲战士"
const H="静默猎手"
const PEOPLE=["捏奥","铁甲战士","静默猎手","达弗","诺奴佩普","亡灵契约师","瓦库","储君","欧洛巴斯","愚者","坦克斯","特兹卡塔拉","佩尔","故障机器人","观者","铁匠·烬锤","药师·芦苇","巡林人·萨因"]
const LINES=["捏奥","铁甲战士","静默猎手","达弗","诺奴佩普","亡灵契约师","瓦库","储君","欧洛巴斯","愚者","坦克斯","特兹卡塔拉","佩尔","故障机器人","观者","铁匠·烬锤","药师·芦苇","巡林人·萨因","寻·达弗","寻·诺奴佩普","寻·亡灵契约师","寻·瓦库","寻·储君","寻·欧洛巴斯","寻·愚者","寻·坦克斯","寻·特兹卡塔拉","寻·佩尔","寻·故障机器人","寻·观者","寻·铁匠·烬锤","寻·药师·芦苇","寻·巡林人·萨因"]
const XP=[0,16,32,48,64,80,100,120,140,160,180,205,230,255,280,305,335,365,395,425,455,490,525,560,595,635,675,715,755]
const MAX_RANK=28
const MAX_JOBS=3
const LEGACY_GATE=48
# Stable native model IDs. The expedition stores only mythic copies.
# Name, tier, expedition text, magnitude, blessing / purchase / craft ranks, prices.
const TIDES={
	"neows_talisman":["涅奥的护符",3,"拾起时各升级 1 张打击和防御。",1,2,3,4,{"stone":12,"essence":4,"shale":1},{"shale":2,"beetle_shell":3,"weapon":2}],
	"fishing_rod":["钓鱼竿",3,"每 3 场普通战斗随机升级 1 张牌。",3,3,4,5,{"herb":14,"energy":4,"branch":2},{"branch":4,"vine":2,"fang":2}],
	"booming_conch":["轰鸣海螺",3,"精英战首回合额外抽 2 张牌，获得 1 点能量。",2,5,6,7,{"ore":9,"essence":6,"spirit":2},{"spirit":4,"beetle_shell":3,"wind":1}],
	"nutritious_oyster":["营养牡蛎",3,"拾起时最大生命值 +11。",11,6,7,8,{"energy":12,"herb":8,"slime":2},{"slime":5,"beetle_shell":4,"sap":2}],
	"stone_humidifier":["石炉加湿器",3,"在营火休息时最大生命值 +5。",5,8,9,10,{"stone":20,"essence":10,"shale":2},{"shale":4,"parts":3,"skin":1}],
	"lava_rock":["熔岩石",3,"第一阶段首领额外掉落 2 件遗物，触发一次。",2,10,11,12,{"ore":18,"energy":14,"rite":1},{"rite":2,"shale":4,"parts":3}]
,
	"runic_pyramid":["符文金字塔",3,"回合结束时不再丢弃手牌。",0,6,10,16,{"energy":16,"ore":20,"branch":3},{"branch":8,"token":5}],
	"snecko_eye":["异蛇之眼",3,"每回合多抽 2 张牌，战斗开始时陷入混乱。",0,18,22,28,{"energy":16,"ore":20,"skin":3},{"skin":8,"wind":5}],
	"brilliant_scarf":["艳丽围巾",3,"每回合第 6 张打出的牌免费。",0,6,10,16,{"energy":16,"ore":20,"kelp":3},{"kelp":8,"pearl":5}],
	"blessed_antler":["赐福鹿角",3,"能量上限 +1，开战时将 3 张晕眩洗入抽牌堆。",0,18,22,28,{"energy":16,"ore":20,"coral_marrow":3},{"coral_marrow":8,"jiao_scale":5}],
	"music_box":["音乐盒",3,"每回合首次打出攻击牌时，将其虚无复制加入手牌。",0,6,10,16,{"energy":16,"ore":20,"obol":3},{"obol":8,"rot_staff":5}],
	"jeweled_mask":["宝石面具",3,"开战时从抽牌堆抽取随机能力牌，本场免费。",0,18,22,28,{"energy":16,"ore":20,"ghost_soul":3},{"ghost_soul":8,"rot_crown":5}],
	"sai":["钗",3,"回合开始时获得 7 点格挡。",0,6,10,16,{"energy":16,"ore":20,"dig_jaw":3},{"dig_jaw":8,"bite_gear":5}],
	"crossbow":["十字弓",3,"回合开始时获得一张本回合免费的随机攻击牌。",0,18,22,28,{"energy":16,"ore":20,"knight_pin":3},{"knight_pin":8,"wingfilm":5}],
	"paels_blood":["佩尔之血",3,"每回合多抽 1 张牌。",0,6,10,16,{"energy":16,"ore":20,"glass_chip":3},{"glass_chip":8,"water_pouch":5}],
	"paels_flesh":["佩尔之肉",3,"从第 3 回合起能量上限 +1。",0,18,22,28,{"energy":16,"ore":20,"blank_face":3},{"blank_face":8,"mirage_pearl":5}],
	"very_hot_cocoa":["烫嘴可可",3,"第一回合额外获得 4 点能量。",0,6,10,16,{"energy":16,"ore":20,"ember_plume":3},{"ember_plume":8,"fuel":5}],
	"toasty_mittens":["烘焙手套",3,"每回合消耗手牌中的一张牌，获得 1 点力量。",0,18,22,28,{"energy":16,"ore":20,"lizard_skin":3},{"lizard_skin":8,"fire_core":5}],
	"sand_castle":["沙堡",3,"拾起时随机升级 6 张可升级的牌。",0,6,10,16,{"energy":16,"ore":20,"star_slag":3},{"star_slag":8,"stardust":5}],
	"prismatic_gem":["棱彩宝石",3,"能量上限 +1，野外随机卡牌奖励可来自其他职业。",0,18,22,28,{"energy":16,"ore":20,"sun_core":3},{"sun_core":8,"star_iron":5}],
	"diamond_diadem":["钻石头冠",3,"开战获得20点格挡，第2回合开始时保留格挡。",0,12,16,22,{"ore":16,"energy":12,"attendant_seal":2},{"attendant_seal":4,"star_iron":5,"spirit_heart":2}],
	"radiant_pearl":["发光珍珠",3,"战斗开始时获得一张冷光。",0,12,16,22,{"essence":12,"ore":10,"pearl":2},{"pearl":5,"sun_core":3,"spirit_heart":2}],
	"throwing_axe":["投斧",3,"战斗中打出的第一张牌额外打出一次。",0,12,16,22,{"ore":16,"energy":12,"lion_jaw":2},{"lion_jaw":5,"weapon":6,"scope":2}],
	"spiked_gauntlets":["带刺手甲",3,"每回合额外获得1点能量，能力牌费用增加1。",0,14,18,24,{"ore":18,"energy":16,"shield_plate":2},{"sand_fang":6,"shield_plate":5,"lion_jaw":2}]
}
const PATRON={"diamond_diadem":"欧洛巴斯","radiant_pearl":"诺奴佩普","throwing_axe":"坦克斯","spiked_gauntlets":"坦克斯","runic_pyramid":"达弗","snecko_eye":"达弗","brilliant_scarf":"诺奴佩普","blessed_antler":"诺奴佩普","music_box":"瓦库","jeweled_mask":"瓦库","sai":"坦克斯","crossbow":"坦克斯","paels_blood":"佩尔","paels_flesh":"佩尔","very_hot_cocoa":"特兹卡塔拉","toasty_mittens":"特兹卡塔拉","sand_castle":"欧洛巴斯","prismatic_gem":"欧洛巴斯"}
const COOK="特兹卡塔拉"
const WITCH="瓦库"
const EYE="欧洛巴斯"
const INK_COST={"essence":6,"energy":8,"stardust":2}
const RECIPES={
	"素叶卷":[2,{"herb":5,"vine":1},"生命上限",8],
	"岩盐鱼汤":[6,{"kelp":2,"jiao_meat":1},"战后回血",3],
	"蜜烤根茎":[11,{"hive_honey":2,"herb":8},"初始格挡",12],
	"炉心辣汤":[16,{"ember_plume":2,"energy":5},"力量",2],
	"雪酿":[22,{"ice_core":1,"water_pouch":2},"首轮回能",1],
	"星火全席":[28,{"living_star":2,"fire_core":2,"herb":12},"首轮抽牌",3]
}
const PACTS={
	"伤口":[3,"Wound","初始格挡",8],
	"晕眩":[9,"Dazed","敏捷",1],
	"疑虑":[15,"Doubt","力量",2],
	"虚空":[24,"Void","首轮回能",2]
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
	for row in [RECIPES.get(s.get("meal","")),PACTS.get(s.get("hex",""))]:
		if row and row[2]==tag:n+=row[3]
	var rank=level(s,"坦克斯")
	match tag:
		"力量":n+=Growth.strength(s.lv)+int(rank>=4)+int(rank>=20)
		"敏捷":n+=int(rank>=9)+int(rank>=25)
		"初始格挡":n+=Growth.guard(s.lv)+3*int(rank/7)+2*int(level(s,"铁匠·烬锤")/6)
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
		"pact":
			if id not in PACTS or level(s,WITCH)<PACTS[id][0]:return false
			s.hex="" if s.hex==id else id
			s.news="已解除借咒" if not s.hex else "借咒   ·   "+id
		"inscribe":
			if id in s.inks:
				s.inks.erase(id)
				s.news="已抹去刻印"
			else:
				if not s.deck.any(func(c):return c.get_slice(":",0)==id) or not can_ink(g,id):return false
				if s.inks.size()>=ink_slots(s):return g.refuse("刻印已满")
				if not g.pay_materials(INK_COST):return false
				s.inks.append(id)
				s.news="星刻生效   ·   同名牌的基础伤害与格挡提高 2"
			g.previews.clear()
		_:return false
	return true

static func count(s,id):
	var n=int(s.get("loan","").get_slice(":",0)==id)
	for key in s.relics:
		if key.get_slice(":",0)==id:n+=1
	return n

static func text(key):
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
	elif id=="nutritious_oyster":
		if loan:s.rest_hp+=11
		else:s.fed=s.get("fed",0)+11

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
	s.erase("rest_hp")

static func rest(g):
	var hp=5*count(g.s,"stone_humidifier")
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
	for i in g.s.relics.size():g.s.relics[i]=advance(g,g.s.relics[i])
	if g.s.get("loan",""):g.s.loan=advance(g,g.s.loan)

static func init(g):
	var s=g.s
	s.tales={}
	s.story_rev=2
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
	s.runes=[]
	s.contracts=[]
	s.boards={}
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
		s[g.world.materials[gift.stock].stock]+=gift.amount
		if gift.has("plan"):s.plans.append(gift.plan)
	if level(s,k)>prev:
		g.advances.append([k,prev,level(s,k)])
		g.remember_materials()
		draw(g,k,false,skip)
	return k+"声望 +"+str(s.rep[k]-start)+("   ·   升至 %d 级"%level(s,k) if level(s,k)>prev else "")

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

static func story(g,k):
	var a=g.world.story.lines[k]
	var i=g.s.tales[k]
	if i>=a.size():return {}
	var row=a[i]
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
	return row.get("meet","找到"+row.proof+"，安全撤离后交给"+g.world.story.meta[k].owner)

static func lead_hint(g):
	if not g.s.leads:return ""
	var row=story(g,g.s.leads.keys().back())
	return row.prompt+"    "+objective_text(g,row)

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
	s.tales[k]+=1
	if row.card:
		if g.card(row.card).get("inactive",false):s.dust+=5
		else:s.stash.append(row.card)
	if row.relic:g.equip(row.relic)
	if row.has("plan"):s.plans.append(row.plan)
	for id in row.reward:s[g.world.materials[id].stock]+=row.reward[id]
	if row.has("join") and row.join not in s.crew:
		s.crew.append(row.join)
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
	if op=="charm":
		if I not in s.crew or lv<1:return false
		s.charm=not s.charm
		s.news="已佩戴铁甲战士的护身符" if s.charm else "已摘下护身符"
		return true
	if op=="rune":
		if smith(id) not in s.crew or id not in RUNES or id in s.runes or level(s,smith(id))<RUNES[id][1]:return false
		if not g.pay_materials(RUNES[id][3]):return false
		s.runes.append(id)
		s.news=g.relic(id)[0]+"   ·   已附魔「"+RUNES[id][0]+"」"
		return true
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

static func target(g,k):
	var s=g.s
	if k not in s.taking or k in s.found or k in s.proven or not s.has("layout"):return -1
	var row=story(g,k)
	if row.get("map","overgrowth")!=s.map:return -1
	if row.get("site") is int:return row.site
	if row.get("site")=="echo":return g.Jobs.site(g.region(),H)
	if not row.has("enemy"):return -1
	var m=g.region()
	if row.enemy=="ruby_raiders":return m.camp[0] if m.camp else -1
	var best=-1
	for i in m.nodes.size():
		var z=m.biomes[i]
		var kind=m.nodes[i][3]
		if z<0 or kind not in ["elite","boss"]:continue
		if row.enemy in m.generator.biomes[z][kind] and (best<0 or m.rings[i]<m.rings[best]):best=i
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
	var parts=[]
	var destination=g.world.maps[row.get("map","overgrowth")]
	if row.has("site") or row.has("enemy"):parts.append(destination.title)
	if row.has("gear"):parts.append("装备「"+g.relic(row.gear)[0]+"」")
	if row.has("potion"):parts.append("进场时背包备有"+g.world.potions[row.potion][0])
	if row.has("card_req"):parts.append("牌组带上可用的「"+g.cname(row.card_req+":0")+"」")
	if row.get("ally") and row.get("reveal",false):parts.append(row.ally+"会与你并肩作战")
	if row.has("enemy"):parts.append("击败"+g.world.monsters[row.enemy][0])
	if row.has("site"):
		var where="猎人的力量回响" if row.site is String else destination.generator.places[str(row.site)][0]
		parts.append("前往"+where+"，"+row.action)
	if row.has("proof") and not row.get("more",false):parts.append("安全带回"+row.proof)
	var prefix="同次远征 · 第%d段    "%row.step if row.has("step") else ""
	return prefix+"，".join(parts)

# Only expedition-relevant data is sent. Contracts and their random offers stay local.
static func pack(s):
	return {"tales":s.tales,"taking":s.taking,"proven":s.proven,"charm":s.charm,"bless":s.bless,"runes":s.runes,
		"rep":s.rep,"meal":s.meal,"hex":s.hex,"inks":s.inks}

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
	for field in ["hex","meal"]:
		var options=RECIPES if field=="meal" else PACTS
		var pick=d.get(field)
		var owner=COOK if field=="meal" else WITCH
		if not pick is String or (pick and (not options.has(pick) or level(d,owner)<options[pick][0])):return false
	if not d.get("inks") is Array or d.inks.size()>ink_slots(d):return false
	var known=[]
	for id in d.inks:
		if not id is String or id in known or not can_ink(g,id):return false
		known.append(id)
	for field in ["tales","taking","proven","charm","bless","runes","hex","meal","inks"]:s[field]=d[field]
	for k in PEOPLE:s.rep[k]=d.rep[k]
	return true

static func restore(g):
	var s=g.s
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
				s.tales[k]=g.world.story.lines[k].size()-int(i==old_last)
				s.shortcut.append(k)
	if s.story_rev!=2 or not s.get("leads") is Dictionary or not s.get("shortcut") is Array:return false
	if not load_party(g,pack(s)):return false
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
		var row=g.world.story.lines[k][s.tales[k]]
		var step=s.leads[k]
		if row.map!=s.map or not step is int or step<1 or step>=row.get("trail",[]).size():return false
	for item in s.safe:
		if not item is String:return false
		var mat=g.material_id(item)
		if mat:
			if mat not in g.world.materials or g.amount(item)<=0 or g.amount(item)>g.world.materials[mat].stack:return false
		elif not (g.is_plan(item) or item in g.world.potions or g.valid_relic(item) or g.valid_card(item)):return false
	return true
