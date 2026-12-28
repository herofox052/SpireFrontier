extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
const P=preload("res://SpireFrontier/demo/pael.gd")
var g=Game.new()
var failures=0

func check(ok,msg):
	if ok:return
	failures+=1
	if failures<15:printerr("FAIL ",msg)

func home():
	g.fresh()
	g.s.crew.append(P.OWNER)

func grow(kind):
	g.s.cleared+=1
	if kind=="boss":g.s.bosses+=1
	P.win(g,kind)

func test_ranks():
	for key in P.NAMES:
		for tier in 4:
			var reward=key+":"+str(tier)
			home()
			check(g.valid_relic(reward) and g.relic_power(reward)==P.RELICS[key][2][tier],"registered "+reward)
			check(g.act("pael_choose",key),"choose "+key)
			g.s.stage="map"
			g.s.cleared=0
			g.s.bosses=0
			for n in P.THRESHOLDS[tier]-1:grow("normal")
			check(P.grade(g.s)==tier-1,"below "+reward)
			grow("weak")
			check(P.grade(g.s)==tier and not P.harvest(g),"field "+reward)
			P.finish(g.s,true)
			g.s.stage="camp"
			check(P.gained(g.s)==0 and P.points(g.s)==P.THRESHOLDS[tier],"deposit "+reward)
			check(g.act("pael_harvest") and g.s.vault==[reward] and not P.id(g.s),"harvest "+reward)
			check(not g.act("pael_harvest") and g.restore(JSON.stringify(g.s)) and g.s.vault==[reward],"single harvest "+reward)

func trips():
	home()
	check(g.act("pael_choose","pael_hide") and g.act("pael_choose",""),"return unstarted")
	check(g.act("pael_choose","pael_heart") and g.act("launch"),"launch")
	check(g.occupied()==g.s.bag.size()+1 and not g.act("pael_choose",""),"reserved slot")
	check(g.act("move",1) and g.in_engine(),"native encounter")
	var receipt={"key":g.s.battle_key,"win":true,"used":[],"hp":44,"growth":0,"hunt":0}
	check(g.settle(receipt) and not g.settle(receipt) and P.gained(g.s)==1,"one award per battle")
	check(g.act("pass"),"return to map")
	grow("elite")
	grow("boss")
	check(P.gained(g.s)==6 and P.grade(g.s)==-1,"weighted progress")
	check(g.restore(JSON.stringify(g.s)) and P.gained(g.s)==6,"restore in field")
	check(g.finish(true) and g.act("camp") and P.points(g.s)==6 and P.gained(g.s)==0,"safe return")
	check(not g.act("pael_choose","pael_gore") and not g.act("pael_choose","") and not g.act("pael_harvest"),"protect growing creature")
	check(g.restore(JSON.stringify(g.s)) and P.points(g.s)==6,"restore in camp")
	check(g.act("launch"),"second trip")
	for n in 2:grow("elite")
	check(P.grade(g.s)==0 and P.points(g.s)==10 and P.gained(g.s)==4,"continued growth")
	check(g.finish(true) and g.act("camp") and P.can_harvest(g.s),"ready")
	check(g.act("launch"),"risk mature creature")
	for n in 33:grow("boss")
	check(P.grade(g.s)==3 and P.points(g.s)==95 and P.gained(g.s)==85,"cap")
	check(g.finish(false) and not P.id(g.s) and not g.s.vault and g.act("camp"),"loss")
	check(g.act("pael_choose","pael_gore") and P.points(g.s)==0,"start again")
	g.s.door=0
	g.s.stage="battle"
	P.win(g,"boss")
	check(P.slots(g.s)==0 and P.points(g.s)==0,"outside expeditions")

func validate():
	g.fresh()
	g.s.erase("pael")
	check(g.restore(JSON.stringify(g.s)) and not P.id(g.s),"older save")
	check(not g.act("pael_choose","pael_heart"),"recruit first")
	var value={"id":"pael_heart","saved":31,"gained":0}
	check(not P.load_party(g,{"pael":value}),"missing owner")
	home()
	check(P.load_party(g,{"pael":value}) and P.grade(g.s)==1,"carry saved points into party")
	value.saved=16
	check(P.points(g.s)==31,"no shared reference")
	for bad in ["bad",[],{"id":"pael_heart"},{"id":"bad","saved":0,"gained":0},{"id":"pael_gore","saved":96,"gained":0},{"id":"pael_heart","saved":0,"gained":5},{"id":"pael_hide","saved":-2,"gained":0}]:
		check(not P.load_party(g,{"pael":bad}),"invalid party payload")
		g.s.pael=bad
		check(not P.restore(g),"invalid save")
	check(P.load_party(g,{}) and not P.id(g.s),"legacy payload clears old choice")

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=812
	test_ranks()
	trips()
	validate()
	print("PAEL_DONE failures=",failures)
	quit(int(failures>0))
