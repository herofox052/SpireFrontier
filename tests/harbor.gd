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
	var dock=g.world.maps.underdocks
	var keys={}
	for seed_value in 64:
		g.fresh()
		g.rng.seed=seed_value
		check(g.act("region","underdocks") and g.act("launch"),"destination")
		var m=g.region()
		check(m.nodes[0][0]=="旧渡口" and m.nodes.size()==397 and m.camp.is_empty(),"harbor map")
		check(m.nodes.any(func(a):return a[0]=="废油泵房" and a[3]=="elite"),"outer elite")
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
			check(g.act("move",1) and g.engine_request().map=="underdocks" and g.engine_request().encounter=="SludgeSpinnerWeak","native request")
			check(g.restore(JSON.stringify(g.s)) and g.s.map=="underdocks","in combat persistence")
	for tier in dock.pools:
		for id in dock.pools[tier]:keys[id]=true
	check(keys.size()==42,"encounters "+str(keys.size()))
	var drops={}
	for id in keys:
		check(id in g.world.native_encounters and id in dock.trophies,"mapping "+id)
		check(dock.trophies[id].size()==dock.trophies[id].filter(func(x):return dock.trophies[id].count(x)==1).size(),"one roll per material")
		for mat in dock.trophies[id]:
			drops[mat]=true
			check(load(Root+"art/"+g.world.materials[mat].art) is Texture2D,"icon "+mat)
	check(drops.size()==33,"32 new materials and construct parts")
	for art in ["blind","wet"]:check(load(Root+"art/harbor/"+art+".tres") is AtlasTexture,art)
	for zone in dock.generator.biomes:
		var relics=g.world.local_pools[zone.name]
		check(relics.size()==3 and relics.filter(g.passive_item).size()==2,"two automatic relics per region")
		var choices={}
		for i in 350:
			var story=dock.events[g.roll_story(zone.name)]
			if not story.has("biome"):continue
			check(story.biome==zone.name,"event leak")
			if not story.choices[0].has("relic"):continue
			choices[story.choices[0].relic]=true
		check(choices.size()==3,"all three events reachable "+zone.name)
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
				check(g.my().hp==1 and g.s.floor[0].get_slice(":",0) in g.local_relic_pool(event.biome),"local relic")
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
	g.native_engine=false
	g.act("region","underdocks")
	g.act("launch")
	g.fight("tide_sprite","weak")
	var h=g.my()
	h.block=3
	g.defend()
	check(h.get("wet",0)==1,"one wet")
	h.wet=2
	g.guard(h,11)
	check(h.block==7 and not h.has("wet"),"floor and consume")
	h.blind=2
	var hp=g.s.enemy.hp
	g.strike(h,5,3)
	check(hp-g.s.enemy.hp==9 and not h.has("blind"),"3 hit reduction")
	print("HARBOR_DONE seeds=64 encounters=",keys.size()," materials=",drops.size()," recipes=",dock.relics.size()+12," failures=",failures)
	quit(int(failures>0))
