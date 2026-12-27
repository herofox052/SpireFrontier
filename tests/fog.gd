extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
var failures=0

func check(ok,msg):
	if not ok:
		failures+=1
		if failures<10:printerr("FAIL ",msg)

func _initialize():
	var g=Game.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=307
	check(g.act("launch"),"start")
	var m=g.region()
	var start=g.Route.sight(m,0)
	var mate=Game.new()
	mate.native_engine=true
	mate.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	mate.rng.seed=307
	mate.launch()
	check(g.s.charted.size()==19 and mate.s.charted==g.s.charted,"same initial terrain")
	check(g.act("move",2) and g.act("search_cache"),"move to cache")
	var lit=g.Route.sight(m,g.s.pos)
	var hidden=start.keys().filter(func(i):return not lit.has(i) and not i in g.s.visited)[0]
	var fresh=lit.keys().filter(func(i):return not start.has(i))[0]
	check(hidden in g.s.charted and fresh in g.s.charted and not fresh in mate.s.charted,"memory and private vision")
	check(g.ally_place(hidden)!="迷雾中" and not g.s.claimed.has(hidden),"unvisited remembered landmark")
	g.s.roaming=[{"node":hidden,"name":"moving-foe"},{"node":hidden,"name":"moving-event"},{"node":fresh,"name":"in-sight"}]
	check(g.visible_roamers(lit)=={fresh:["in-sight"]},"both kinds hidden outside vision")
	var remembered=g.s.charted.duplicate()
	check(g.restore(JSON.stringify(g.s)) and g.s.charted==remembered,"save map memory")
	g.s.erase("charted")
	check(g.restore(JSON.stringify(g.s)) and g.s.charted==remembered,"reconstruct old history")
	check(g.act("pass") and g.act("move",0) and g.visible_roamers(start)=={hidden:["moving-foe","moving-event"]},"restore live visibility")
	check(g.act("exit") and g.act("camp") and g.act("launch") and g.s.charted.size()==19 and not g.s.has("roaming"),"fresh map reset")
	g.rng.seed=307
	g.fresh()
	g.act("launch")
	m=g.region()
	var mapped={}
	var sample={}
	for i in m.nodes.size():
		var groups=g.encounter_pool(i)
		var kind=m.nodes[i][3]
		if kind not in g.BATTLES:
			check(groups.is_empty(),"noncombat pool")
			continue
		check(groups.size() in [1,2] and groups.all(func(group):return group.name==groups[0].name),"local rolls only")
		if kind=="normal" and m.biomes[i]==0 and not g.fixed_encounter(i):sample.index=i
		for group in groups:
			check(group.weight>0 and not group.ids.is_empty(),"positive weight")
			for id in group.ids:
				check(id in g.world.monsters and id in g.world.native_encounters,"native mapping")
				mapped[id]=true
	check(mapped.size()==m.trophies.size(),"all encounters reachable")
	var normal=g.encounter_pool(sample.index)
	check(normal[0].ids.count("inklet")==2,"weighted local pool")
	var counts={}
	for trial in 12000:
		var id=g.roll_encounter(sample.index)
		counts[id]=counts.get(id,0)+1
	var intruders=12000-counts.get("inklet",0)-counts.get("leaf_slime_s",0)
	var odds=g.encounter_rates(normal)
	check(intruders==0 and abs(counts.inklet-120*odds.inklet)<210,"combined local weights")
	var weak_count=0
	for trial in 10000:
		if g.roll_encounter(3) in m.pools.weak:weak_count+=1
	check(abs(weak_count-7000)<180,"second ring has 70 percent weak rolls")
	var old=g.s.duplicate(true)
	old.layout.erase("fringe")
	check(g.restore(JSON.stringify(old)) and g.s.layout.fringe==m.fringe,"old layout rim reconstruction")
	check(g.world.reserved_encounters.size()==6 and mapped.size()==38,"active roster")
	g.s.pos=1
	g.fight("nibbit","weak")
	g.s.enemy.id="thieving_hopper"
	check(g.restore(JSON.stringify(g.s)) and g.engine_request().encounter=="ThievingHopperWeak","legacy battle only")
	check(g.restore(JSON.stringify(old)),"back to field")
	g.native_engine=false
	g.s.pos=1
	g.fight("nibbit","weak")
	g.s.enemy.id="thieving_hopper"
	check(g.restore(JSON.stringify(g.s)) and g.intent()==6,"legacy preview battle")
	g.native_engine=true
	check(g.restore(JSON.stringify(old)),"back from legacy preview")
	print("WEAK second=",weak_count,"/10000 combined=",odds)
	var keys={}
	var seen={}
	for index in [1,3,8]:
		var valid=[]
		for group in g.encounter_pool(index):valid.append_array(group.ids)
		var variants={}
		g.s.pos=index
		var source=g.neighbors()[0]
		for entry in 80:
			g.s.pos=source
			check(g.act("move",index) and g.in_engine(),"entry starts a battle")
			var req=g.engine_request()
			check(not keys.has(req.key),"unique fight")
			keys[req.key]=true
			var id=g.s.enemy.id
			variants[id]=true
			check(id in valid and req.encounter==g.world.native_encounters[id],"roll from advertised pool")
			if entry==1:check(g.restore(JSON.stringify(g.s)) and g.engine_request()==req,"retry same battle")
			var win={"key":req.key,"win":true,"hp":37,"growth":0,"used":[],"hunt":0}
			check(g.settle(win) and not g.settle(win) and g.act("pass"),"settle once")
		seen[index]=variants.size()
		check(variants.size()>1 and g.s.visited.count(index)==1 and index not in g.s.claimed,"repeat battles")
	check(g.s.cleared==240 and g.s.bosses==0,"repeat rewards")
	check(g.ally_place(0)!="迷雾中" and g.ally_place(12)=="迷雾中","visited and remote names")
	print("FOG_DONE fights=",keys.size()," variants=",seen," mapped=",mapped.size()," incursions=",intruders,"/12000 failures=",failures)
	quit(1 if failures else 0)
