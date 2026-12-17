extends RefCounted

# A contract belongs to its giver. The camp can sell a different grade of
# the same relic, but it cannot bypass a reserved grade at the workshop.
const MENTORS={"铁甲战士":"战士","静默猎手":"猎人","捏奥":"游荡者"}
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

static func need(card):
	var rank=0 if card.id in FIRST else {"Basic":10,"Common":10,"Uncommon":20,"Rare":30,"Ancient":30}.get(card.origin,10)
	return maxi(rank,NEED[card.tier])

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
			s.rep[name]=rep+10
			s.dust+=2
			s.news="寻找铁甲战士已完成   ·   捏奥声望 +10    精华 +2"
		"errand":
			if s.errands.has(name):return false
			s.errands[name]=true
			s.news="已接取   ·   "+job[0]
		"deliver":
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
			if rep<required:return g.refuse("需要"+name+"声望 "+str(required))
			if not g.pay_materials(lesson_cost(g.card(key))):return false
			s.stash.append(key)
			s.news="学会了「"+g.cname(key)+"」   ·   已存入仓库"
		"trade":
			var key=job[3]
			var t=g.grade(key)
			if rep<10:return g.refuse("声望不足")
			if (s.relics+s.vault).any(func(k):return k.get_slice(":",0)==key.get_slice(":",0) and g.grade(k)>=t):return g.refuse("已有同等或更高品质的遗物")
			if not g.pay(2+t,0,1+2*t):return false
			g.equip(key)
			s.news=("已装备 " if key in s.relics else "已入藏 ")+g.item_title(key)
		_:return false
	return true
