extends RefCounted

# A contract belongs to its giver. The camp can sell a different grade of
# the same relic, but it cannot bypass a reserved grade at the workshop.
const MENTORS={"铁甲战士":"战士","静默猎手":"猎人","捏奥":"游荡者"}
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
# Seek one resident at a time. Each clue sits on an ordinary existing site.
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

static func trade_need(k):return Pathways.LEGACY_GATE if k in Pathways.PEOPLE else 10

const FUTURE=99999

static func tier_start(name,t):
	if t>=2:return FUTURE
	if name=="铁甲战士":return Pathways.XP[[0,3][t]]
	if name=="捏奥":return Pathways.XP[[0,4][t]]
	return NEED[t]

static func need(card):
	if card.tier>=2 or card.get("origin","") in ["Rare","Ancient"]:return FUTURE
	if card.who=="战士":
		for i in SCHOOLS.size():
			if card.id in SCHOOLS[i]:
				return Pathways.XP[3+ceili(i*.75) if card.tier else i]
		return FUTURE
	if card.who=="游荡者":
		var extra=2 if card.id=="WayfarerElixir" else 4 if card.id=="CrushingSweep" else 0
		return Pathways.XP[[0,4][card.tier]+extra]
	return 0 if card.id in FIRST and not card.tier else 10 if not card.tier else 20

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
	candidates.sort_custom(func(a,b):return map.rings[a]<map.rings[b])
	return candidates[INVITES.keys().find(name)%mini(3,candidates.size())]

static func invite(g,op,k):
	var s=g.s
	if not k in INVITES or k in s.crew:return false
	if s.quest!="done":return g.refuse("先向捏奥提交寻找铁甲战士的任务")
	if op=="seek":
		if k==Pathways.H:return g.refuse("请完成捏奥的「追寻猎手」任务线")
		if s.invite!="":return g.refuse("请先完成当前寻访")
		s.invite=k
		s.clue=false
		s.news="寻访"+k+"   ·   密林中已标记线索"
		return true
	if s.invite!=k:return false
	if op=="invite":
		if not s.clue:return g.refuse("尚未带回线索")
		var job=INVITES[k]
		if not g.pay_materials({job[2]:job[3]}):return false
		s.crew.append(k)
		s.news=k+"已加入营地"
	elif op=="cancel_seek" and not s.clue:s.news="已放弃寻访"
	else:return false
	s.invite=""
	s.clue=false
	return true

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
	if op in ["invite","seek","cancel_seek"]:return invite(g,op,arg)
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
			if t>1:return g.refuse("高阶遗物仅限野外获得或合成")
			if rep<trade_need(name):return g.refuse("声望不足")
			if not g.pay(2+t,0,1+2*t):return false
			var worn=s.relics.size()<g.RELIC_LIMIT
			g.equip(key)
			s.news=("已装备 " if worn else "已入藏 ")+g.item_title(key)
		_:return false
	return true
