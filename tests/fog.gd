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
	g.s.steps=10000
	var m=g.region()
	var mapped={}
	var sample={}
	for i in m.nodes.size():
		var groups=g.encounter_pool(i)
		var kind=m.nodes[i][3]
		if kind not in g.BATTLES:
			check(groups.is_empty(),"noncombat pool")
			continue
		check(groups.size()==(1 if kind=="boss" or m.biomes[i]<0 else 6),"group count")
		if kind=="normal" and m.biomes[i]==0:sample.index=i
		for group in groups:
			check(group.weight>0 and not group.ids.is_empty(),"positive weight")
			for id in group.ids:
				check(id in g.world.monsters and id in g.world.native_encounters,"native mapping")
				mapped[id]=true
	check(mapped.size()==g.world.native_encounters.size(),"all encounters reachable")
	var normal=g.encounter_pool(sample.index)
	check(normal[0].ids.count("inklet")==2,"weighted local pool")
	var counts={}
	for trial in 12000:
		var id=g.roll_encounter(sample.index)
		counts[id]=counts.get(id,0)+1
	var intruders=12000-counts.inklet-counts.fogmog
	check(abs(intruders-960)<125 and abs(counts.inklet-7360)<200,"weighted rolls")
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
	check(g.s.cleared==240 and g.s.bosses==80,"repeat rewards")
	check(g.ally_place(0)!="迷雾中" and g.ally_place(12)=="迷雾中","visited and remote names")
	print("FOG_DONE fights=",keys.size()," variants=",seen," mapped=",mapped.size()," incursions=",intruders,"/12000 failures=",failures)
	quit(1 if failures else 0)
