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
	check(spec.size()==232,"232 unique enemies")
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
			if pattern=="phase" and not unit.get("syncPhase",false):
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
				if pattern=="moves" and unit.get("syncPhase",false) and step==unit.moves.back():e.hp=1
				var base=e.str
				g.enemy_turn()
				check(e.block==((step.block+e.get("dex",0))*step.get("blockHits",1) if step.has("block") else 0) and e.str-base==step.get("strength",0),"buff "+id)
				check(g.my().hp==g.maxhp() and g.my().tempdex==0 and g.my().poison==0,"full block")
		if unit.moves.any(func(m):return m.get("element")=="wind"):
			check_wind(g,original,id,unit)
	for id in ["breeze_wisp","widow"]:
		var first=spec[id].moves[0]
		var total=first.damage*first.hits
		for block in range(total+1):
			g.s=original.duplicate(true)
			g.fight(id,"normal")
			var h=g.my()
			h.block=block
			g.defend()
			var expected=first.hits-floori(block/float(first.damage))
			check(h.wind+h.poison==expected and g.maxhp()-h.hp==total-block,"per hit "+id)
			g.new_turn()
			if id=="widow":
				check(h.poison==maxi(0,expected-1) and h.hp==g.maxhp()-total+block-expected,"toxin tick")
			else:
				check(h.tempdex==-expected,"temporary wind")
				g.guard(h,5)
				check(h.block==5-expected,"wind reduces card block")
				g.new_turn()
				check(h.tempdex==0,"wind recovery")
	g.s=original.duplicate(true)
	g.fight("oak_walker","normal")
	g.enemy_turn()
	g.strike(g.my(),5,2)
	var guard=spec.oak_walker.moves[0].block
	check(g.s.enemy.hp==spec.oak_walker.hp-maxi(0,10-guard) and g.s.enemy.block==maxi(0,guard-10),"enemy block decay")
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

func check_wind(g,original,id,unit):
	var start=int(unit.moves[0].has("summon"))
	var base=unit.moves.slice(start)
	for moveset in [base,unit.get("phase",base)]:
		check(moveset.size()==3,"wind cycle "+id)
		var volley=moveset[0]
		var heavy=moveset[1]
		var buff=moveset[2]
		check(volley.element=="wind" and volley.hits>=3 and volley.damage<=4,"wind volley "+id)
		check(heavy.get("hits",1)==1 and heavy.damage>volley.damage*volley.hits,"wind heavy "+id)
		check(not buff.get("damage",0) and (buff.has("strength") or buff.has("dexterity")),"wind buff "+id)
	# Cross on each beat of a later cycle, and during the warden's opening summon.
	var switches=[-1]
	if unit.has("phase"):
		switches.append_array([start+3,start+4,start+5])
		if start:switches.append(0)
	for switch in switches:
		g.s=original.duplicate(true)
		g.fight(id,unit.kind)
		for i in range(start+10):
			var pool=unit.phase if switch>=0 and i>switch else base
			var step=unit.moves[0] if i<start else pool[(i-start)%3]
			check(g.current_move()==step,"wind order %s turn %d switch %d"%[id,i,switch])
			if i==switch:g.s.enemy.hp=1
			g.my().block=200
			g.enemy_turn()
