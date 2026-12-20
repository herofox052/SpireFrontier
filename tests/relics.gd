extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var failures=0
func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	var g=Model.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=52349
	check(g.world.active.size()==141 and g.world.local_pools.size()==47,"47 sets")
	for zone in g.world.local_pools:
		var pool=g.world.local_pools[zone]
		var harbor=g.world.active[pool[0]].get("harbor",false)
		var atlas=g.world.active[pool[0]].get("atlas","")
		var region=g.world.maps[atlas] if atlas!="" else g.world.maps.astral if g.world.active[pool[0]].get("astral",false) else g.world.maps.underdocks if harbor else g.world.maps.wastes if g.world.active[pool[0]].get("waste",false) else g.region()
		check(pool.size()==3 and region.events.filter(func(e):return e.get("biome","")==zone and not e.choices[0].has("duel") and (not harbor or e.choices[0].has("relic"))).size()==(3 if harbor else 1),zone)
		for id in pool:
			for t in 4:
				var k=id+":"+str(t)
				check(g.active_item(k) and g.is_relic(k) and str(g.relic_power(k)) in g.describe(k),k)
				var n=2+t
				g.s.vault=[]
				g.s.relics=[k]
				for i in n-2:g.s.vault.append(k)
				check(not g.act("smelt",k),"too few "+k)
				g.s.vault.append(k)
				if t==3:check(not g.act("smelt",k),"max")
				else:check(g.act("smelt",k) and g.s.vault.is_empty() and g.s.relics==[id+":"+str(t+1)],"upgrade "+k)
	g.fresh()
	g.s.vault=["anchor:0","anchor:0","anchor:1","ink_shell:3"]
	check(g.act("smelt","anchor:0") and g.s.vault.count("anchor:1")==2 and g.s.relics==["anchor:0"],"vault first")
	check(g.act("launch") and not g.act("smelt","anchor:1"),"not in field")
	var grades=[0,0,0,0]
	var elite=0
	var boss=0
	var events=0
	var local=0
	var zone="墨灵沼泽"
	for i in 10000:
		grades[g.relic_tier()]+=1
		if g.trophy_relic(zone,"elite"):elite+=1
		if g.trophy_relic(zone,"boss"):boss+=1
		var story=g.region().events[g.roll_story(zone)]
		if story.has("biome"):
			check(story.biome==zone,"event leaked")
			local+=1
		elif story.choices.any(func(c):return c.has("relic")):events+=1
	for t in 4:check(abs(grades[t]-g.RELIC_RATES[t]*100)<180,"rates")
	check(abs(3500-elite)<200 and abs(7500-boss)<200 and abs(events+local-3300)<200 and abs(local-1500)<200,"drop odds")
	print("GRADES ",grades," ELITE ",elite," BOSS ",boss," STORIES ",events," LOCAL ",local)
	for z in g.region().cache_materials:
		var ids=[]
		for i in g.region().nodes.size():
			if g.locale_at(i)==z:ids.append(i)
		check(ids.any(func(i):return g.region().nodes[i][3]=="event"),z+" event tile")
		check(g.trophy_relic(z,"normal")=="","no ordinary trophy")
	g.s.bag.append("bog_cap:3")
	g.s.relics.append("gale_rotor:0")
	g.s.stage="battle"
	g.s.battle_key="defeat"
	g.s.enemy={"kind":"elite"}
	check(g.settle({"key":"defeat","win":false,"used":[],"hp":0,"growth":0,"hunt":0}) and g.s.bag.is_empty() and g.s.relics.is_empty() and g.s.vault.size()==3 and "遗物 3 件" in g.s.report,"defeat")
	print("RELICS_DONE failures=",failures)
	quit(failures)
