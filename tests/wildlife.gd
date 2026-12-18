extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
var failures=0

func check(ok,msg):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)

func _initialize():
	var g=Game.new()
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	var spec=g.world.wildlife
	check(spec.size()==14,"14 unique enemies")
	var moves=0
	g.rng.seed=307
	g.act("launch")
	var original=g.s.duplicate(true)
	for id in spec:
		g.s=original.duplicate(true)
		var unit=spec[id]
		g.fight(id,unit.kind)
		var e=g.s.enemy
		check(e.hp==unit.hp and e.name==unit.name,"spawn "+id)
		for pattern in ["moves","phase"]:
			if not unit.has(pattern):continue
			if pattern=="phase":
				e.hp=1
				g.my().block=200
				g.enemy_turn()
			for step in unit[pattern]:
				moves+=1
				check(g.current_move().name==step.name,"move "+id+" "+step.name)
				var tag=step.get("element","")
				if id in ["viper","widow","bog_toad","husk_centipede","scorpion_regent"] and step.get("damage",0):check(tag=="poison","toxic attack")
				if id in ["breeze_wisp","air_elemental","gale_sentinel","cyclone_engine","sylph_crown"] and step.get("damage",0):check(tag=="wind","wind attack")
				g.my().block=200
				var base=e.str
				g.enemy_turn()
				check(e.block==(step.block+e.get("dex",0) if step.has("block") else 0) and e.str-base==step.get("strength",0),"buff "+id)
				check(g.my().hp==g.maxhp() and g.my().tempdex==0 and g.my().poison==0,"full block")
	for id in ["breeze_wisp","widow"]:
		for block in [6,4,0]:
			g.s=original.duplicate(true)
			g.fight(id,"normal")
			var h=g.my()
			h.block=block
			g.defend()
			var expected={6:0,4:1,0:2}[block]
			check(h.wind+h.poison==expected and g.maxhp()-h.hp==6-block,"per hit "+id)
			g.new_turn()
			if id=="widow":
				check(h.poison==maxi(0,expected-1) and h.hp==g.maxhp()-6+block-expected,"toxin tick")
			else:
				check(h.tempdex==-expected,"temporary wind")
				g.new_turn()
				check(h.tempdex==0,"wind recovery")
	g.s=original.duplicate(true)
	g.fight("oak_walker","normal")
	g.enemy_turn()
	g.strike(g.my(),5,2)
	check(g.s.enemy.hp==43 and g.s.enemy.block==0,"enemy block decay")
	g.s=original.duplicate(true)
	g.native_engine=true
	# Search for an actual surge instead of assuming any one seed contains one.
	for seed_value in 24:
		if g.s.layout.surges.max()>0:break
		g.fresh()
		g.rng.seed=seed_value
		g.act("launch")
	var n=0
	for i in g.region().nodes.size():
		if g.surge(i)<=0:continue
		g.s.pos=i
		g.fight("viper","normal")
		check(g.engine_request().percent==g.danger(i) and g.danger(i)>g.base_danger(i),"surge preview equals engine")
		n+=1
	check(n>0,"surge fixture")
	print("WILDLIFE_DONE actors=",spec.size()," moves=",moves," surges=",n," failures=",failures)
	quit(1 if failures else 0)
