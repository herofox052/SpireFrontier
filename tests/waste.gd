extends SceneTree

const Game=preload("res://SpireFrontier/demo/expedition.gd")
const Root="res://SpireFrontier/demo/"
var g=Game.new()
var failures=0

func check(ok,what):
	if not ok:
		failures+=1
		if failures<=20:printerr("FAIL ",what)

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","campaign")
	var dock=g.world.maps.wastes
	var keys={}
	for seed_value in 64:
		g.fresh()
		g.rng.seed=seed_value
		check(g.act("region","wastes") and g.act("launch"),"destination")
		var m=g.region()
		check(m.nodes[0][0]=="荒原隘口" and m.nodes.size()==397 and m.camp.is_empty(),"waste map")
		check(m.nodes.any(func(a):return a[0]=="混沌祭圈" and a[3]=="elite"),"outer elite")
		for index in 6:
			var z=m.generator.biomes[index]
			var have={}
			for i in m.nodes.size():
				if m.biomes[i]!=index:continue
				have[m.nodes[i][3]]=true
				for group in g.encounter_pool(i):
					for id in group.ids:
						keys[id]=true
						check(id in z.normal+z.weak+z.elite+z.boss,"crossed biome "+id)
			for site in ["weak","normal","elite","boss","event","cache"]:check(site in have,z.name+" "+site)
		if seed_value==0:
			check(g.act("move",1) and g.engine_request().map=="wastes" and g.engine_request().encounter=="SfRotPairFight","native request")
			check(g.restore(JSON.stringify(g.s)) and g.s.map=="wastes","in combat persistence")
	for tier in dock.pools:
		for id in dock.pools[tier]:keys[id]=true
	check(keys.size()==49,"encounters "+str(keys.size()))
	var drops={}
	for id in keys:
		check(id in g.world.native_encounters and id in dock.trophies,"mapping "+id)
		check(dock.trophies[id].size()==dock.trophies[id].filter(func(x):return dock.trophies[id].count(x)==1).size(),"one roll per material")
		for mat in dock.trophies[id]:
			drops[mat]=true
			check(load(Root+"art/"+g.world.materials[mat].art) is Texture2D,"icon "+mat)
	check(drops.size()==28,"all drops")
	for art in ["building","malleable","immune","surge"]:check(load(Root+"art/waste/"+art+".tres") is AtlasTexture,art)
	for zone in dock.generator.biomes:
		var relics=g.world.local_pools[zone.name]
		check(relics.size()==3 and relics.filter(g.passive_item).size()==2,"two automatic relics per region")
		var event=dock.events.filter(func(e):return e.get("biome","")==zone.name)
		check(event.size()==1 and event[0].choices[0].original_only,"local relic event")
		for char_id in g.world.wildlife:
			var unit=g.world.wildlife[char_id]
			if not unit.sheet.begins_with("waste"):continue
			var tex=load(Root+"art/wildlife/"+unit.sheet+".png")
			check(tex and unit.boxes.size()==3,"poses "+char_id)
			for frame in unit.boxes:
				check(frame[0]+frame[2]<=tex.get_width() and frame[1]+frame[3]<=tex.get_height(),"bounds "+char_id)
	for i in dock.events.size():
		var event=dock.events[i]
		if not event.has("biome"):continue
		for action in 2:
			g.s.stage="event"
			g.s.event_id=i
			g.my().hp=8
			check(not g.act("event",0),"no lethal option")
			g.my().hp=9
			check(g.act("event",action),"select")
			if action==0:
				check(g.my().hp==1 and g.s.floor[0].get_slice(":",0) in g.world.local_pools[event.biome],"local relic")
				g.act("pass")
			else:check(g.my().hp==9 and g.s.stage=="map","leave safely")
	check(dock.relics.size()==42 and dock.potions.size()==12,"items")
	var used={}
	for cat in ["relic","potion"]:
		for id in dock[cat+"s"]:
			g.fresh()
			g.s.bench.fill(4)
			g.s.potions=[]
			var plan="plan/"+cat+"/"+id
			var potion=cat=="potion"
			var key=id if potion else id+":0"
			for mat in g.world.materials:g.s[g.world.materials[mat].stock]=100
			g.s.plans=[plan,plan]
			check(g.make_block(key,potion)=="未研习蓝图" and g.act("study_plan",plan) and g.s.plans==[plan],"manual "+id)
			check(g.recipe_cost(key).size()>=3 and g.recipe_cost(key).values().all(func(n):return n>0),"cost "+id)
			check(g.act("brew" if potion else "forge",key),"create across maps "+id)
			for tier in range(1,4):
				var next=id+":"+str(tier)
				if potion:check(next in g.world.potions,"ascended potion "+next)
				for mat in g.recipe_cost(next):used[mat]=true
				check(g.act("brew",next) if potion else g.act("transmute","relics/"+str(g.s.relics.find(key))),"upgrade "+next)
				key=next
			for mat in g.recipe_cost(key):used[mat]=true
			check("{n}" not in g.describe(key) and g.restore(JSON.stringify(g.s)),"save "+key)
	for mat in drops:check(mat in used,"unused "+mat)
	g.fresh()
	print("WASTE_DONE seeds=64 encounters=",keys.size()," materials=",drops.size()," recipes=",dock.relics.size()+12," failures=",failures)
	quit(int(failures>0))
