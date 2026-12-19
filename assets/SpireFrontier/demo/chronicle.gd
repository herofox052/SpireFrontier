extends RefCounted

const N="捏奥"
const I="铁甲战士"
const H="静默猎手"
const PEOPLE=[N,I]
const XP=[0,16,32,48,64,80,100,120,140,160,180,205,230]
const CATEGORIES=["追寻猎手","军团遗物"]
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
}
# Engravings are permanently learned for a relic family.
const RUNES={
	"anchor":["固守",2,4,{"beetle_shell":3,"shale":1}],
	"vajra":["淬锋",5,1,{"weapon":4,"mawler_tooth":2}],
	"oddly_smooth_stone":["卸力",7,1,{"slime":4,"vine":3}],
	"bag_of_marbles":["破阵",10,1,{"token":2,"weapon":3}]
}
static func register(g):
	for id in TIDES:
		var t=TIDES[id]
		var values=[null,null,null,null]
		values[t[1]]=t[3]
		g.world.relics[id]=[t[0],"先古",values]

static func level(s,k):
	var n=0
	while n+1<XP.size() and s.rep.get(k,0)>=XP[n+1]:n+=1
	return n

static func capacity(s,k):return 3+int(level(s,k)/3)
static func box_size(s):return int(level(s,N)>=1)+int(level(s,N)>=7)
static func strength(s):return 1+int(level(s,I)/4)
static func tide_key(id):return id+":"+str(TIDES[id][1])
static func bonus(s,tag):
	return strength(s) if s.charm and tag=="力量" else 0

static func grants(s):
	return {"力量":strength(s)} if s.charm else {}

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
	s.tales={N:0,I:0}
	s.taking=[]
	s.found=[]
	s.proven=[]
	s.safe=[]
	s.bless=""
	s.charm=false
	s.runes=[]
	s.contracts=[]
	s.boards={N:[],I:[]}
	for k in PEOPLE:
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
	if capacity(s,k)>3+int(prev/3):draw(g,k,false,skip)
	return k+"声望 +"+str(s.rep[k]-start)+("   ·   升至 %d 级"%level(s,k) if level(s,k)>prev else "")

static func story(g,k):
	var a=g.world.story.lines[k]
	var i=g.s.tales[k]
	return a[i] if i<a.size() else {}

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
	return k in g.s.taking and (not row.has("proof") or k in g.s.proven) and funded(g,row)

static func chapter(g,op,k):
	var s=g.s
	if k not in PEOPLE or k not in s.crew or s.quest!="done":return g.refuse("请先向捏奥复命")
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
	if row.card:s.stash.append(row.card)
	if row.relic:g.equip(row.relic)
	for id in row.reward:s[g.world.materials[id].stock]+=row.reward[id]
	if row.has("meet") and H not in s.crew:
		s.crew.append(H)
		if s.invite==H:
			s.invite=""
			s.clue=false
	s.news=row.title+"   ·   "+gain(g,k,row.xp)
	return true

static func contract(g,op,key):
	var s=g.s
	var row=task(g,key)
	var k=key.get_slice("/",0)
	if not row or k not in s.crew or key not in s.boards[k]:return false
	if op=="sign":
		if key in s.contracts:return false
		if s.contracts.size()>=MAX_JOBS:return g.refuse("最多同时接取三份普通委托")
		if level(s,k)>=12:return g.refuse("已达当前声望上限")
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
		if I not in s.crew or id not in RUNES or id in s.runes or lv<RUNES[id][1]:return false
		if not g.pay_materials(RUNES[id][3]):return false
		s.runes.append(id)
		s.news=g.relic(id)[0]+"   ·   已附魔「"+RUNES[id][0]+"」"
		return true
	if N not in s.crew or id not in TIDES:return false
	var t=TIDES[id]
	lv=level(s,N)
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
	if not arg.is_valid_int() or int(arg) not in [0,1]:return false
	var k=PEOPLE[int(arg)]
	var row=story(g,k)
	if not row.has("site") or target(g,k)!=g.s.pos:return false
	g.s.found.append(k)
	g.s.news=row.get("meet","找到"+row.proof+"，安全撤离后交给"+k)
	return true

static func qualifies(g,row):
	if row.has("gear") and not g.s.relics.any(func(i):return i.get_slice(":",0)==row.gear):return false
	if row.has("potion") and not g.s.bag.any(func(i):return i.get_slice(":",0)==row.potion):return false
	if row.has("card_req") and not g.s.deck.any(func(i):return i.get_slice(":",0)==row.card_req and g.uses(i)!=0):return false
	return true

# Freeze the loadout before combat. A potion consumed during combat still counts.
static func entered(g,id):
	var s=g.s
	s.hunts=[]
	for k in s.taking:
		var row=story(g,k)
		if row.get("map","overgrowth")==s.map and k not in s.proven and k not in s.found and row.get("enemy")==id and qualifies(g,row):s.hunts.append(k)

static func won(g):
	for k in g.s.get("hunts",[]):
		if k in g.s.taking and story(g,k).get("enemy")==g.s.enemy.id and k not in g.s.found:g.s.found.append(k)
	g.s.erase("hunts")

static func objective_text(g,row):
	var parts=[]
	var destination=g.world.maps[row.get("map","overgrowth")]
	if row.has("site") or row.has("enemy"):parts.append(destination.title)
	if row.has("gear"):parts.append("装备「"+g.relic(row.gear)[0]+"」")
	if row.has("potion"):parts.append("进场时背包备有"+g.world.potions[row.potion][0])
	if row.has("card_req"):parts.append("牌组带上可用的「"+g.cname(row.card_req+":0")+"」")
	if row.has("enemy"):parts.append("击败"+g.world.monsters[row.enemy][0])
	if row.has("site"):
		var where="猎人的力量回响" if row.site is String else destination.generator.places[str(row.site)][0]
		parts.append("前往"+where+"，"+row.action)
	if row.has("proof"):parts.append("安全带回"+row.proof)
	return "，".join(parts)

# Only expedition-relevant data is sent. Contracts and their random offers stay local.
static func pack(s):
	return {"tales":s.tales,"taking":s.taking,"proven":s.proven,"charm":s.charm,"bless":s.bless,"runes":s.runes,
		"rep":{N:s.rep.get(N,0),I:s.rep.get(I,0)}}

static func load_party(g,d):
	if not d is Dictionary:return false
	var s=g.s
	for field in ["tales","rep"]:
		if not d.get(field) is Dictionary:return false
		for k in PEOPLE:
			var a=d[field].get(k)
			if not a is int or a<0 or a>(XP[-1] if field=="rep" else g.world.story.lines[k].size()):return false
	for field in ["taking","proven","runes"]:
		if not d.get(field) is Array:return false
		var seen=[]
		for k in d[field]:
			if not k is String or k in seen:return false
			seen.append(k)
			if field=="runes":
				if k not in RUNES or level(d,I)<RUNES[k][1] or I not in s.crew:return false
			elif k not in PEOPLE or k not in s.crew or d.tales[k]>=g.world.story.lines[k].size() or d.get("taking",[]).find(k)<0:return false
	if not d.get("charm") is bool or (d.charm and (level(d,I)<1 or I not in s.crew)):return false
	if not d.get("bless") is String or (d.bless!="" and (d.bless not in TIDES or level(d,N)<TIDES[d.bless][4] or N not in s.crew)):return false
	for field in ["tales","taking","proven","charm","bless","runes"]:s[field]=d[field]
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
	if s.get("rest_hp",0)<0 or s.get("loan_upgrades",[]).size()>2:return false
	for i in s.get("loan_upgrades",[]):
		if not i is int or i<0 or i>=s.get("departure",[]).size():return false
	if not s.get("loan","") is String:return false
	if s.get("loan","") and (s.loan.get_slice(":",0)!=s.bless or not g.valid_relic(s.loan)):return false
	if not load_party(g,pack(s)) or not s.boards is Dictionary:return false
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
	for item in s.safe:
		if not item is String:return false
		var mat=g.material_id(item)
		if mat:
			if mat not in g.world.materials or g.amount(item)<=0 or g.amount(item)>g.world.materials[mat].stack:return false
		elif not (g.is_plan(item) or item in g.world.potions or g.valid_relic(item) or g.valid_card(item)):return false
	return true
