extends RefCounted

# Map IDs are persistent. Array order is also the native encounter numbering.
const MAPS=["overgrowth","underdocks","wastes","astral","hive","dune","factory","ruins"]
const DOORS=["萌芽之门","沉钟之门","安息之门","归航之门","蜕生之门","正午之门","验收之门","留名之门"]
const KEYS=["逆生鹿角","倒鸣钟舌","巨人的最后一搏","先子星的归航坐标","尚未孵化的王印","正午的影子","零号机的停机栓","空白判印"]
const WILD=["万枝鹿母","吞灯的海眼","抬城的巨尸","先子星·第七千次复原","万巢一身","行走的正午","自造母机","最幸运的人"]
const GUARDS=["猎尽密林之人","万船灯母","为你送葬的亡者之城","回应望乡号的东西","身披千代的女王","斩日者","废案·行走的尖塔","门内的游荡者"]
const ENTRIES=["沿鹿蹄印走进水里","解开水下的缆绳","把耳朵贴在地上","复原望乡号最后一次观测","敲击甬道的墙壁","站到自己影子的另一端","提交一件不存在的订单","查阅第一份赐福记录"]
const LAST="SfArchitectFight"

static func wild_id(i):return "SfHidden%dFight"%i
static func gate_id(i):return LAST if i==8 else "SfGate%dFight"%i
static func boss_name(id):
	if id==LAST:return "建筑师"
	for i in MAPS.size():
		if id==wild_id(i):return WILD[i]
		if id==gate_id(i):return GUARDS[i]
	return ""

static func register(world):
	# These fights have no ordinary scout entry, random spawn or loot table.
	world.native_encounters[LAST]=LAST
	for i in MAPS.size():
		world.native_encounters[wild_id(i)]=wild_id(i)
		world.native_encounters[gate_id(i)]=gate_id(i)

static func init(g):
	g.s.finale={"lines":{},"keys":[],"gates":[],"heard":false,"won":false}

static func lines(g,i):return g.s.finale.lines.get(MAPS[i],[])
static func total(g,i):return g.world.maps[MAPS[i]].generator.biomes.size()

# Never trust a teammate's pending loadout to contain a valid combat order.
static func valid(g,f):
	if not f is Dictionary or not f.get("lines") is Dictionary:return false
	if not f.get("heard") is bool or not f.get("won") is bool:return false
	for field in ["keys","gates"]:
		if not f.get(field) is Array or f[field].size()>MAPS.size():return false
		for id in f[field]:
			if id not in MAPS or f[field].count(id)!=1:return false
	if f.heard and f.keys.is_empty():return false
	if f.has("notice") and f.notice not in MAPS:return false
	if f.gates and (f.keys.size()!=MAPS.size() or not f.heard):return false
	if f.won and f.gates.size()!=MAPS.size():return false
	for id in f.lines:
		if id not in MAPS or not f.lines[id] is Array:return false
		var zones=g.world.maps[id].generator.biomes.map(func(z):return z.name)
		if f.lines[id].size()>zones.size():return false
		for zone in f.lines[id]:
			if zone not in zones or f.lines[id].count(zone)!=1:return false
	return true

static func restore(g):
	var s=g.s
	if not s.has("finale"):
		init(g)
		# Only a surviving map can identify sites cleared by an older build.
		if s.has("layout"):
			for pos in s.get("defeated_bosses",[]):trace_boss(g,pos)
	if not valid(g,s.finale):return false
	if s.has("door"):
		if not s.door is int or s.door<0 or s.door>8 or s.get("return_map") not in MAPS:return false
		if not s.get("door_potions") is int or s.door_potions<0 or s.door_potions>s.bag.size():return false
		if s.stage=="map":
			# Checkpoints omit the live connection. Never leave a disconnected
			# support stranded on a one-node arena, or give them a free victory.
			return close_gate(g,false,true)
		if s.stage!="battle" or s.get("enemy",{}).get("id")!=gate_id(s.door):return false
	return true

static func trace_boss(g,pos):
	var s=g.s
	var map=s.get("layout",{})
	if s.map not in MAPS or not pos is int or pos<0 or pos>=map.get("biomes",[]).size():return ""
	if pos>=map.nodes.size() or map.nodes[pos][3]!="boss":return ""
	var z=map.biomes[pos]
	var i=MAPS.find(s.map)
	if z<0 or z>=total(g,i):return ""
	var zone=g.world.maps[s.map].generator.biomes[z].name
	var known=lines(g,i)
	if zone in known:return ""
	known.append(zone)
	s.finale.lines[s.map]=known
	if known.size()==total(g,i):
		if s.map not in s.finale.keys:s.finale.notice=s.map
		return "你已击败这张地图的所有群落首领。返回起点即可挑战隐藏首领。"
	return "你已击败%s的首领。这张地图已完成%d/%d个群落。"%[zone,known.size(),total(g,i)]

static func can_wild(g):
	var s=g.s
	if not g.native_engine or s.stage!="map" or s.get("pos",-1)!=0 or s.has("door") or s.has("assist"):return false
	var i=MAPS.find(s.map)
	return i>=0 and not s.get("hidden_won",false) and (lines(g,i).size()==total(g,i) or s.map in s.finale.keys)

static func hidden(g):
	if not can_wild(g):return g.refuse("击败这张地图的所有群落首领，再回到起点挑战隐藏首领。每次远征只能击败一次隐藏首领。")
	g.leave_cache()
	g.fight(wild_id(MAPS.find(g.s.map)),"boss")
	return true

static func hear(g):
	var f=g.s.finale
	if f.keys.is_empty() or f.heard:return false
	f.heard=true
	g.s.news="涅奥委托你集齐八件门钥，再回到先古圣所。"
	return true

static func gate_issue(g,i):
	if not g.native_engine:return "请在游戏内挑战终章。"
	if i<0 or i>8:return "找不到这道门，请重新选择关卡。"
	var f=g.s.finale
	if not f.heard:return "请先在先古圣所与涅奥交谈。"
	if f.keys.size()<MAPS.size():return "你还需要收集%d件门钥。"%(MAPS.size()-f.keys.size())
	if i==8 and f.gates.size()<MAPS.size():return "点亮八道门后，才能登上塔顶。"
	return g.launch_issue()

static func arena(i):
	return {"nodes":[["塔顶" if i==8 else DOORS[i],720,405,"exit"]],"edges":[],"camp":[],"biomes":[-1]}

static func won(g):
	var s=g.s
	if s.has("door"):return close_gate(g,true)
	var i=MAPS.find(s.map)
	var first=s.map not in s.finale.keys
	if first:s.finale.keys.append(s.map)
	s.hidden_won=true
	s.finale.erase("notice")
	s.stage="map"
	s.news="你击败了%s。"%WILD[i]
	if i in [3,7]:s.key_story=s.map
	if first:
		s.news+="你获得了门钥「%s」，阵亡时不会丢失。"%KEYS[i]
		if not s.finale.heard:s.news+="返回营地后请与涅奥交谈。"
		elif s.finale.keys.size()==MAPS.size():s.news+="你已集齐八件门钥，可以在先古圣所选择关卡。"
	return true

# The stairway is a single fight, not a loot run. No borrowed cards, bonus
# bottles, opening choices or free extraction rewards carry back into camp.
static func close_gate(g,win,cancelled=false):
	var s=g.s
	var i=s.door
	var name="塔顶" if i==8 else DOORS[i]
	if win and i==8:
		s.finale.won=true
		s.report="第九扇门 · 终章完成\n\n你击败了建筑师，可以安全返回营地。"
	elif win:
		if MAPS[i] not in s.finale.gates:s.finale.gates.append(MAPS[i])
		var count=s.finale.gates.size()
		var next="你已点亮全部八道门，可以登上塔顶挑战建筑师。" if count==8 else "你已点亮%d道门，还剩%d道门。回到先古圣所即可选择下一关。"%[count,8-count]
		s.report="%s · 挑战成功\n\n你击败了%s，点亮了%s。\n\n%s"%[name,GUARDS[i],name,next]
	elif cancelled:s.report=name+" · 增援结束\n\n你没有加入战斗，已带着门钥和装备返回营地。"
	else:s.report=name+" · 挑战失败\n\n你保留了所有门钥，已点亮的门不会熄灭。\n调整装备后可以再次挑战。"
	var meal=s.meal
	g.Chronicle.finish_loan(s)
	if cancelled:s.meal=meal
	g.Journey.finish(s)
	s.deck=s.deck.map(g.plain)
	s.potions=s.bag.slice(0,s.door_potions)
	s.bag=[]
	s.floor=[]
	s.offers=[]
	s.stage="report"
	s.map=s.return_map
	s.news=""
	for field in ["layout","door","door_potions","return_map","gift","departure","brought","hunts","assist","reinforcement","battle_key","receipt"]:
		s.erase(field)
	return true
