extends SceneTree

const Game=preload("res://SpireFrontier/demo/expedition.gd")
const Root="res://SpireFrontier/demo/"
var g=Game.new()
var failures=0

func check(ok,what):
	if not ok:
		failures+=1
		if failures<=20:printerr("FAIL ",what)

func is_astral(unit):
	return unit.sheet.begins_with("astral") or unit.sheet in ["flagship","frigate"]

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","campaign")
	var dock=g.world.maps.astral
	var keys={}
	for seed_value in 64:
		g.fresh()
		g.rng.seed=seed_value
		check(g.act("region","astral") and g.act("launch"),"destination")
		var m=g.region()
		check(m.nodes[0][0]=="归航锚点" and m.nodes.size()==397 and m.camp.is_empty(),"astral map")
		check(m.nodes.any(func(a):return a[0]=="白昼裂口" and a[3]=="elite"),"outer elite")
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
			check(g.act("move",1) and g.engine_request().map=="astral" and g.engine_request().encounter=="SfLightFaeFight","native request")
			check(g.restore(JSON.stringify(g.s)) and g.s.map=="astral","in combat persistence")
	for tier in dock.pools:
		for id in dock.pools[tier]:keys[id]=true
	check(keys.size()==45,"encounters "+str(keys.size()))
	var drops={}
	for id in keys:
		check(id in g.world.native_encounters and id in dock.trophies,"mapping "+id)
		check(dock.trophies[id].size()==dock.trophies[id].filter(func(x):return dock.trophies[id].count(x)==1).size(),"one roll per material")
		for mat in dock.trophies[id]:
			drops[mat]=true
			check(load(Root+"art/"+g.world.materials[mat].art) is Texture2D,"icon "+mat)
	check(drops.size()==26,"all drops")
	for art in ["overflow","attached","glare","drift","searing","farewell"]:check(load(Root+"art/astral/"+art+".tres") is AtlasTexture,art)
	var changes=[0,0,0,0,0,0]
	var handled={}
	for idx in 6:
		var site=dock.generator.biomes[idx]
		for encounter in site.weak+site.normal+site.elite+site.boss:
			for key in g.world.scouts[encounter]:
				if key in handled:continue
				handled[key]=true
				for move in g.world.wildlife[key].moves:
					if move.has("disrupt"):changes[idx]+=1
					if move.has("damage"):
						check(move.element in ["light","dust","light+dust"],"typed "+key)
						if idx==0:check(move.element=="dust","meteor "+key)
						if idx==1:check(move.element=="light","sun "+key)
						if key in ["divine_attendant","star_saint","reflection","crew_ghost","frigate_deck","homesick","molten_iron","star_smith","forge_core","mail_gull","bridge_guard","lighthouse"]:check(move.element=="light+dust","dual attack "+key)
		check(changes[idx] in [1,2],"restrained "+site.name)
	for zone in dock.generator.biomes:
		var relics=g.world.local_pools[zone.name]
		check(relics.size()==3 and relics.filter(g.passive_item).size()==2,"two automatic relics per region")
		var event=dock.events.filter(func(e):return e.get("biome","")==zone.name)
		check(event.size()==1 and event[0].choices[0].original_only,"local relic event")
		for char_id in g.world.wildlife:
			var unit=g.world.wildlife[char_id]
			if not is_astral(unit):continue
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
	check(dock.relics.size()==40 and dock.potions.size()==12,"items")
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
	print("ASTRAL_DONE seeds=64 encounters=",keys.size()," materials=",drops.size()," recipes=",dock.relics.size()+12," failures=",failures)
	quit(int(failures>0))
