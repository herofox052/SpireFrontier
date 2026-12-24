extends RefCounted

# A contract belongs to its giver. The camp can sell a different grade of
# the same relic, but it cannot bypass a reserved grade at the workshop.
const MENTORS={"铁甲战士":"战士","静默猎手":"猎人","捏奥":"游荡者","储君":"储君","亡灵契约师":"亡灵契约师","愚者":"愚者","故障机器人":"故障机器人","观者":"观者"}
const Pathways=preload("res://SpireFrontier/demo/chronicle.gd")
const SCHOOLS=[
	["Anger","IronWave","PommelStrike","ShrugItOff","TwinStrike","Headbutt"],
	["Bash","DefendIronclad","StrikeIronclad","Armaments","BodySlam"],
	["Breakthrough","PerfectedStrike","SetupStrike","SwordBoomerang","Thunderclap"],
	["BloodWall","Taunt","Tremble","TrueGrit","Havoc"],
	["Cinder","MoltenFist","AshenStrike","Blaze","Inferno"],
	["BattleTrance","Bloodletting","Cruelty","Bully"],
	["FlameBarrier","StoneArmor","Colossus","DemonicShield","FeelNoPain"],
	["Inflame","Rage","Outrage","Rupture","Hemokinesis"],
	["BurningPact","EvilEye","InfernalBlade","HowlFromBeyond","ForgottenRitual"],
	["Stomp","FightMe","Stampede","ExpectAFight","DrumOfBattle"],
	["SecondWind","Whirlwind","Unrelenting","Juggling","Pillage"],
	["Dismantle","Uppercut","Bludgeon","Rampage"],
	["Vicious","Spite"]
]
const NEED=[0,10,20,30]
# Old clue IDs remain readable when migrating pre-chronicle saves.
# title, type of site, requested supply, count
const INVITES={
	"静默猎手":["无声的足迹","silent","herb",5],
	"铁匠·烬锤":["断裂的炉钳","plain","ore",6],
	"药师·芦苇":["遗落的药囊","event","herb",6],
	"巡林人·萨因":["树上的刻痕","rest","stone",8],
	"储君":["失落的印玺","normal","energy",5],
	"亡灵契约师":["林间挽歌","echo","essence",4],
	"愚者":["空匣里的信","cache","energy",4],
	"观者":["遥远的钟声","rest","essence",5],
	"故障机器人":["失灵的信标","elite","energy",6],
	"达弗":["残阶之下","elite","stone",14],
	"诺奴佩普":["潮声来处","event","essence",6],
	"欧洛巴斯":["凝视深处","normal","energy",7],
	"佩尔":["花环的记忆","echo","herb",12],
	"坦克斯":["沉重的契约","elite","ore",10],
	"特兹卡塔拉":["熔火之心","boss","energy",8],
	"瓦库":["风中的呼唤","elite","wind",1]
}
const FIRST=["Anger","IronWave","PommelStrike","ShrugItOff","TwinStrike","Headbutt",
	"Backflip","DaggerThrow","Neutralize","PoisonedStab","Survivor","Slice","WanderStrike","WanderDefend"]
const WIND=["Whirlwind","SecondWind","SwordBoomerang","StormOfSteel","FanOfKnives","DaggerSpray"]
const FEES=[[1,1],[2,2],[4,3],[7,5]]

static func trade_need(k):return Pathways.XP[[3,3,16,25][int(WORK[k][3].get_slice(":",1))]]

const FUTURE=99999

static func tier_start(name,t):
	return Pathways.XP[[0,4 if name=="捏奥" else 3,13,21][t]]

static func need(card):
	if card.get("inactive",false):return FUTURE
	if card.has("gate"):return Pathways.XP[card.gate]
	if card.who=="游荡者":
		var extra=2 if card.id=="WayfarerElixir" else 4 if card.id=="CrushingSweep" else 0
		return Pathways.XP[[0,4,13,21][card.tier]+extra]
	var slot=1+absi(card.id.hash())%12
	if card.who=="战士":
		for i in SCHOOLS.size():
			if card.id in SCHOOLS[i]:slot=i
	elif card.id in FIRST:slot=0
	var lv=[slot,3+ceili(slot*.75),13+slot%8,21+slot%8][card.tier]
	if card.get("origin","")=="Rare":lv=maxi(lv,13+slot%5)
	if card.get("origin","")=="Ancient":lv=maxi(lv,22+slot%7)
	return Pathways.XP[lv]

static func trade_cost(t):return {"stone":6+4*t,"ore":3+3*t,"essence":3+2*t}
static func lesson_cost(card):
	var price=FEES[card.tier]
	var costs={"essence":price[0],"energy":price[1]}
	if card.tier>=2 and card.id in WIND:costs.wind=1
	return costs

static func site(map,name):
	var type=INVITES[name][1]
	var candidates=[]
	for i in map.nodes.size():
		var n=map.nodes[i]
		if type=="silent":
			if n[3]!="echo" or map.events[n[4]].choices[0].mentor!="猎人":continue
		elif n[3]!=type or i in map.get("camp",[]):continue
		candidates.append(i)
	if not candidates.size():return -1
	if map.has("quest_sites"):
		var distant=candidates.filter(func(i):return map.rings[i]>=6)
		if distant:candidates=distant
		candidates.sort_custom(func(a,b):return absi(map.rings[a]-8)<absi(map.rings[b]-8))
	else:candidates.sort_custom(func(a,b):return map.rings[a]<map.rings[b])
	return candidates[INVITES.keys().find(name)%mini(3,candidates.size())]

# title, material, quantity, unlocked relic
const WORK={
	"捏奥":["余烬中的新生","essence",2,"blood_vial:1"],
	"达弗":["重砌门阶","stone",4,"anchor:2"],
	"诺奴佩普":["沉入水底的光","essence",2,"oddly_smooth_stone:2"],
	"欧洛巴斯":["石中回音","stone",4,"bag_of_marbles:2"],
	"佩尔":["褪色的花环","herb",4,"blood_vial:2"],
	"坦克斯":["不沉的铁锚","stone",5,"anchor:3"],
	"特兹卡塔拉":["燃尽后的结晶","essence",3,"vajra:3"],
	"瓦库":["幽暗中的灯火","essence",2,"lantern:2"],
	"铁甲战士":["重磨剑锋","stone",3,"vajra:1"],
	"静默猎手":["淬毒的叶片","herb",3,"oddly_smooth_stone:1"],
	"储君":["冠冕的碎片","essence",2,"bag_of_marbles:3"],
	"观者":["静心之香","herb",3,"bag_of_preparation:1"],
	"亡灵契约师":["逝者的药引","herb",4,"blood_vial:3"],
	"愚者":["口袋里的石子","stone",3,"bag_of_marbles:1"],
	"故障机器人":["核心的余光","essence",2,"vajra:2"],
	"药师·芦苇":["野外药圃","herb",3,"strawberry:0"],
	"巡林人·萨因":["照亮归途","herb",3,"lantern:0"],
	"铁匠·烬锤":["修补铸炉","stone",4,"anchor:1"]
}

static func owner(key):
	for name in WORK:
		if WORK[name][3]==key:return name
	return ""

static func present(s,name):
	return name in WORK and name in s.crew

static func interact(g,op,arg):
	var s=g.s
	if op in ["invite","seek","cancel_seek"]:return false
	var name=arg.get_slice("/",0)
	if not present(s,name):return g.refuse("这位旅人还没有回营")
	var rep=s.rep.get(name,0)
	var job=WORK[name]
	match op:
		"report_job":
			if name!="捏奥" or s.quest!="return" or "铁甲战士" not in s.crew:return false
			s.quest="done"
			Pathways.gain(g,name,10)
			s.dust+=2
			s.news="寻找铁甲战士已完成   ·   捏奥声望 +10    精华 +2"
		"errand":
			if name in Pathways.PEOPLE:return false
			if s.errands.has(name):return false
			s.errands[name]=true
			s.news="已接取   ·   "+job[0]
		"deliver":
			if name in Pathways.PEOPLE:return false
			if not s.errands.has(name):return false
			var mat=g.world.materials[job[1]]
			if s[mat.stock]<job[2]:return g.refuse(mat.name+"不足")
			s[mat.stock]-=job[2]
			s.errands.erase(name)
			s.rep[name]=rep+10
			s.news=job[0]+"已完成   ·   "+name+"声望 +10"
		"lesson":
			var key=arg.get_slice("/",1)
			if not name in MENTORS or not g.cards.has(key) or g.card(key).who!=MENTORS[name] or g.requires_ally(key):return false
			var required=need(g.card(key))
			if required==FUTURE:return g.refuse("本章尚未开放")
			if rep<required:return g.refuse("需要"+name+"声望 "+str(required))
			if not g.pay_materials(lesson_cost(g.card(key))):return false
			s.stash.append(key)
			s.news="学会了「"+g.cname(key)+"」   ·   已存入仓库"
		"trade":
			var key=job[3]
			var t=g.grade(key)
			if rep<trade_need(name):return g.refuse("声望不足")
			if not g.pay_materials(trade_cost(t)):return false
			var worn=g.wear_issue(key)==""
			g.equip(key)
			s.news=("已装备 " if worn else "已入藏 ")+g.item_title(key)
		_:return false
	return true
