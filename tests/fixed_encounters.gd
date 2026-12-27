extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
var failures=0
var checked=0
var visits=0

func check(ok,label):
	if not ok:
		failures+=1
		if failures<=12:printerr("FAIL ",label)

func verify_map(g,m):
	var count={}
	var random_normal={}
	for i in m.nodes.size():
		var id=g.fixed_encounter(i)
		var z=m.biomes[i]
		var kind=m.nodes[i][3]
		if i in m.camp:
			check(id=="ruby_raiders" and g.roll_encounter(i)==id,"raider camp")
			continue
		if id=="":
			if kind=="normal":random_normal[z]=true
			continue
		check(kind in g.BATTLES and not str(i) in m.generator.places and not i in m.quest_sites.values(),"noncombat or story site overwritten")
		var area=m.generator.biomes[z] if z>=0 else m.pools
		check(id in area[kind] and id in g.world.native_encounters,"invalid assignment "+id)
		if not count.has(z):count[z]={}
		count[z][id]=count[z].get(id,0)+1
		var preview=g.encounter_pool(i)
		check(preview.size()==1 and preview[0].ids==[id] and preview[0].weight==100,"preview "+id)
		for attempt in 3:
			check(g.roll_encounter(i)==id,"repeat "+id)
			visits+=1
	for z in range(-1,m.generator.biomes.size()):
		var area=m.generator.biomes[z] if z>=0 else m.pools
		var ids={}
		for kind in g.BATTLES:
			for id in area.get(kind,[]):ids[id]=true
		for id in ids:
			var homes=count.get(z,{}).get(id,0)
			check(homes>=1 and homes<=3,"%s seed %s zone %d %s homes=%d"%[m.title,m.seed,z,id,homes])
			checked+=1
		check(random_normal.has(z),"no remaining random normal "+m.title+" "+str(z))

func verify_replay(g,m,guest):
	var snapshot=g.s.duplicate(true)
	check(g.Route.generate(m.generator,m.seed)==snapshot.layout,"reproducible positions")
	guest.fresh()
	guest.s.map=g.s.map
	check(guest.act("launch"),"guest launch")
	guest.s.layout=snapshot.layout.duplicate(true)
	for key in m.fixed:check(guest.roll_encounter(int(key))==m.fixed[key],"guest differs from host")
	var before=g.s.charted.duplicate()
	for key in m.fixed:
		var i=int(key)
		if m.nodes[i][3]!="normal" or m.biomes[i]<0 or i in before:continue
		check(g.ally_place(i)=="迷雾中","static marker leaked through fog")
		g.s.pos=i
		var start=g.neighbors()[0]
		for entry in 2:
			g.s.pos=start
			check(g.act("move",i) and g.in_engine() and g.s.enemy.id==m.fixed[key],"actual encounter")
			var request=g.engine_request()
			check(g.restore(JSON.stringify(g.s)) and g.engine_request()==request and g.s.layout==snapshot.layout,"resume battle")
			check(g.settle({"key":request.key,"win":true,"hp":36,"growth":0,"used":[],"hunt":0}) and g.act("pass"),"win and return")
		break
	snapshot.layout.erase("fixed")
	check(g.restore(JSON.stringify(snapshot)) and g.s.layout.fixed==m.fixed and g.s.charted==before,"migrate without rolling or revealing")

func _initialize():
	var g=Game.new()
	var guest=Game.new()
	for player in [g,guest]:
		player.native_engine=true
		check(player.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	var maps=0
	for key in g.world.maps:
		for seed_value in 64:
			g.fresh()
			g.s.map=key
			g.rng.seed=seed_value
			check(g.act("launch"),"launch "+key)
			var m=g.region()
			verify_map(g,m)
			if seed_value==0:verify_replay(g,m,guest)
			maps+=1
	print("FIXED_ENCOUNTERS maps=",maps," combinations=",checked," rolls=",visits," failures=",failures)
	quit(int(failures>0))
