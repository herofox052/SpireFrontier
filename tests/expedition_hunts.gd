extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const B=C.Blueprints
var failures=0
var near=99
var targets=0
var wins=0

func check(ok,msg):
	if ok:return
	failures+=1
	if failures<15:printerr("FAIL ",msg)

func init(g,key):
	g.fresh()
	g.native_engine=true
	g.s.crew=C.PEOPLE.duplicate()
	g.s.quest="done"
	g.s.map=key
	for owner in C.PEOPLE:g.s.rep[owner]=C.XP[28]

func success(g,statuses=[]):
	var r={"key":g.s.battle_key,"hp":30,"used":[],"growth":0,"hunt":0,"win":true,"statuses":statuses}
	check(g.settle(r) and not g.settle(r),"receipt exactly once")
	wins+=1

func route(players,key,seed_value):
	for index in players.size():
		var g=players[index]
		init(g,key)
		g.rng.seed=seed_value+100*index
		for owner in B.OWNERS:
			if key not in B.maps(owner):continue
			var pool=B._pool(g,owner,key)
			var enemies=g.world.maps[key].pools.normal
			g.s.blue_boards[owner]=[]
			for n in mini(3,pool.size()):
				var plan=pool[(index*3+n)%pool.size()]
				var row={"owner":owner,"map":key,"plan":plan,"enemy":enemies[(n+index)%enemies.size()]}
				g.s.blue_boards[owner].append(row)
				check(g.act("blue_take",plan),"accept "+key)
		g.set_party(players.filter(func(other):return other!=g))
	var leader=players.front()
	check(leader.act("launch"),"launch")
	var layout=leader.s.layout
	for g in players:
		if g!=leader:
			g.s.layout=layout.duplicate(true)
			g.s.stage="map"
		var occupied={}
		for row in g.s.blue_jobs:
			var i=g.Hunts.target(g,row)
			check(i>=0 and not occupied.has(i),"missing/overlapping post "+key)
			if i<0:continue
			occupied[i]=true
			near=mini(near,layout.rings[i])
			check(layout.rings[i]>=6 and layout.biomes[i]<0 and i not in layout.camp and i not in layout.quest_sites.values(),"distance or quest overlap")
			check(g.roll_encounter(i)==row.enemy and g.encounter_pool(i)[0].ids==[row.enemy],"fixed "+row.enemy)
			targets+=1
	if seed_value!=0:return
	var row=leader.s.blue_jobs.front()
	var pos=leader.Hunts.target(leader,row)
	leader.s.pos=1
	leader.fight(row.enemy,"normal")
	success(leader)
	check(B.active(leader.s,row.plan),"unmarked kill did not count")
	leader.act("pass")
	leader.s.pos=pos
	var start=leader.neighbors()[0]
	leader.s.pos=start
	check(leader.act("move",pos) and leader.s.enemy.id==row.enemy,"marked battle")
	check(leader.restore(JSON.stringify(leader.s)),"resume marked battle")
	success(leader)
	check(not B.active(leader.s,row.plan) and leader.s.floor.front()==row.plan and row.plan not in leader.s.recipes,"guaranteed physical scroll")
	check(leader.act("take",0) and leader.act("pass") and leader.finish(true) and leader.act("camp"),"carry to camp")
	check(row.plan in leader.s.plans and row.plan not in leader.s.recipes and leader.act("study_plan",row.plan),"manual study")

func curses(g):
	g.set_party([])
	init(g,"overgrowth")
	g.s.relics=["darkstone_periapt:0"]
	check(g.act("launch"),"curse expedition")
	var list=[{"id":"Wound"},{"id":"Void"},{"id":"Wound"},{"id":"not-a-status"}]
	for n in 2:
		g.s.pos=1
		g.fight("mawler","normal")
		check(g.engine_request().retained.size()==n*2,"retained")
		success(g,list)
		check(g.s.curse_offers.size()==2 and not g.act("pass"),"status choices")
		check(g.act("keep_curse","Wound") and not g.act("keep_curse","Wound"),"one per type")
		check(g.restore(JSON.stringify(g.s)) and g.act("keep_curse","Void") and g.act("pass"),"restore and retain")
	check(g.s.rest_hp==6,"Darkstone only once")
	check(g.finish(true) and g.s.curse_power==6 and not g.s.has("retained") and g.s.settlement.loot["mat/curse_power/1"]==6,"extraction")
	check(g.act("camp") and g.act("launch"),"next expedition")
	g.s.pos=1
	g.fight("mawler","normal")
	check(g.engine_request().retained.is_empty(),"expedition only")
	success(g,list)
	check(g.act("keep_curse","Void") and g.act("skip_curse") and g.finish(false) and g.s.curse_power==6,"loss clears unbanked")
	init(g,"overgrowth")
	g.s.crew.erase("瓦库")
	g.Vakuu.offer(g,list)
	check(not g.s.get("curse_offers",[]),"requires resident")

func _initialize():
	var group=[]
	for n in 4:
		var g=Model.new()
		check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","init")
		group.append(g)
	for key in group[0].world.maps:
		for seed_value in 12:route(group,key,seed_value)
	curses(group[0])
	print("EXPEDITION_HUNTS targets=",targets," near=",near," battles=",wins," failures=",failures)
	quit(int(failures>0))
