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
	g.rng.seed=812
	check(g.act("launch") and g.act("move",15),"plain")
	check(not g.s.has("steps") and g.s.stage=="map" and g.my().hp==60 and g.s.floor.is_empty(),"no event on plain")
	g.s.steps=-3
	g.s.layout.steps=36
	g.my().hp=1
	check(g.restore(JSON.stringify(g.s)) and not g.s.has("steps") and not g.region().has("steps"),"remove obsolete fields")
	for i in 100:
		check(g.act("move",0) and g.act("move",15) and g.my().hp==1 and g.s.stage=="map","unlimited travel")
	check(not g.act("move",15),"adjacency still required")
	g.my().hp=60
	check(g.act("move",0) and g.act("move",14) and g.s.stage=="event","story")
	var idx=g.s.event_id
	check(g.restore(JSON.stringify(g.s)) and g.s.event_id==idx,"save pending choice")
	check(not g.act("event",3) and not g.act("event",-1),"no invented choices")
	var state=JSON.stringify(g.s)
	var event_test=load(get_script().resource_path.get_base_dir()+"/event_choices.gd")
	for event in g.region().events.size():
		for option in 3:
			g.restore(state)
			g.s.event_id=event
			g.my().hp=40
			var def=g.region().events[event].choices[option] if option<2 else {}
			event_test.prepare(g,def)
			if def.get("mentor")=="观者" and not g.watcher:
				event_test.denied(g,option,check,"optional Watcher")
				continue
			check(g.act("event",option) and not g.act("event",option),"one choice")
			check(g.my().hp==mini(g.maxhp(),40+def.get("hp",0)) and not def.has("steps") and not g.s.has("steps"),"choice costs")
			if def.has("mentor"):
				check(g.s.stage=="loot" and g.s.offers[0].size()==3 and g.s.offers[0].all(func(k):return g.card(k).who==def.mentor),"memory lesson")
				check(g.act("pass"),"leave after memory")
			if def.has("relic"):
				check(g.s.stage=="loot" and g.s.floor.size()==1 and g.s.floor[0].get_slice(":",0)==def.relic and g.act("pass"),"story relic")
			if def.has("local_relic"):
				check(g.s.stage=="loot" and g.s.floor.size()==1 and g.s.floor[0].get_slice(":",0) in g.local_relic_pool(def.local_relic) and g.act("pass"),"local prize")
			if def.has("material"):
				var expected=[]
				g.merge_material(expected,def.material,def.count,-1)
				check(g.s.stage=="loot" and g.s.floor==expected and g.act("pass"),"story reward")
			check(g.act("move",0) and g.act("move",14) and g.s.stage=="map","no repeat event")
	g.restore(state)
	g.s.event_id=1
	g.my().hp=4
	check(not g.act("event",0) and g.my().hp==4,"no fatal trade")
	check(g.act("event",2) and g.act("move",0) and g.act("move",2) and g.act("search_cache"),"cache")
	# Host sends an unrelated state update before confirming the pickup.
	var link=preload("res://SpireFrontier/demo/link.gd").new(g)
	link.running=true
	link.guest=true
	link.live=true
	link.action("take",0)
	var reply=g.s.duplicate(true)
	link.receive_state({"s":reply})
	check(link.pending>0 and not link.action("pass"),"unrelated publish does not clear pending")
	reply=g.s.duplicate(true)
	reply.serial+=1
	link.receive_state({"s":reply})
	check(link.pending==0,"new revision confirms pickup")
	var neutral=0
	for attempt in 1000:
		g.loot("cache")
		check(g.material_id(g.s.floor[0])=="stone","guaranteed material")
		for key in g.s.floor:
			check(g.material_id(key) in g.region().basic_cache and g.amount(key)<=g.region().basic_cache[g.material_id(key)][2],"small basic bundles only")
			neutral+=g.amount(key)
	var totals=[0,0,0,0]
	var map=g.region()
	for zone in map.cache_materials:
		for attempt in 2000:
			g.s.floor=[]
			g.cache_loot(map,zone)
			var local_items={}
			var special=0
			for key in g.s.floor:
				var id=g.material_id(key)
				if g.is_plan(key):totals[2]+=1
				elif g.is_relic(key):
					check(key.get_slice(":",0) in g.local_relic_pool(zone),"regional relic "+zone)
					totals[1]+=1
					special+=1
				elif id in map.basic_cache:totals[3]+=g.amount(key)
				else:
					check(id in map.cache_materials[zone] and g.amount(key) in [1,2,3,4],"regional material "+zone)
					local_items[id]=local_items.get(id,0)+g.amount(key)
			# Items like eggs and wind cores can span several stacks.
			if local_items:
				totals[0]+=1
				special+=1
				check(local_items.size()==1 and local_items.values()[0] in [1,2,3,4],"one special pile")
			check(special<=1,"one special roll")
	var tiers=[0,0,0,0]
	for roll in range(1,1001):tiers[g.cache_tier(roll)]+=1
	check(tiers==[750,235,10,5],"cache tiers")
	check(abs(totals[0]-4800)<220 and abs(totals[1]-1200)<160 and abs(totals[2]-1200)<160,"regional rolls")
	check(totals[3]>neutral*18,"richer biome supplies")
	g.s.floor=["mat/stone/9","mat/stone/3","mat/herb/1","mat/essence/5","mat/essence/1"]
	check(g.act("take_all") and g.occupied()==7 and g.s.bag.slice(2)==["mat/stone/10","mat/stone/2","mat/herb/1","mat/essence/5","mat/essence/1"],"automatic stacks")
	for j in 17:g.s.bag.append("blood_potion")
	g.s.floor=["mat/stone/10"]
	check(not g.act("take_all") and g.s.bag[3]=="mat/stone/2" and g.s.floor[0]=="mat/stone/10","atomic")
	check(g.act("take",0) and g.s.floor==["mat/stone/2"] and g.s.bag[3]=="mat/stone/10","partial with full pack")
	check(not g.act("take",0) and g.occupied()==24,"no overflow")
	for i in 17:g.act("drop",7)
	check(g.act("unpack",2) and g.act("pass") and g.act("move",0),"leave excess")
	check(g.s.bag==["blood_potion","fire_potion","mat/stone/10","mat/herb/1","mat/essence/5","mat/essence/1"],"post discard")
	var old=g.s.duplicate(true)
	old.goods=[25,4,7]
	check(g.restore(JSON.stringify(old)) and g.occupied()==10 and not g.s.has("goods"),"weightless migration")
	check(g.s.bag.slice(6)==["mat/stone/10","mat/stone/10","mat/stone/5","mat/essence/3"],"partial legacy merge")
	check(g.restore(JSON.stringify(g.s)) and g.occupied()==10,"idempotent")
	var backup=JSON.stringify(g.s)
	check(g.act("exit") and g.s.metal==41 and g.s.herb==10 and g.s.dust==15,"bank once")
	check(g.restore(backup) and g.act("abandon") and g.s.metal==6 and g.s.herb==5 and g.s.dust==2,"loss")
	g.fresh()
	g.world.materials.amber={"stock":"amber","name":"Amber","stack":3,"chance":100,"amount":[4,4],"art":"stone.svg"}
	g.fresh()
	check(g.act("launch") and g.act("move",2) and g.act("search_cache") and g.s.floor.has("mat/amber/3") and g.s.floor.has("mat/amber/1"),"new material")
	check(g.act("take_all") and g.act("pass") and g.act("move",0) and g.act("exit") and g.s.amber==4,"dynamic deposit")
	print("MATERIALS_DONE caches=13000 regional=",totals," per_mille=",tiers," failures=",failures)
	quit(1 if failures else 0)
