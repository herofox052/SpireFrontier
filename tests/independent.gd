extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var failures=0
var sheet=""

func check(ok,msg):
	if not ok:
		printerr("NATIVE_FAIL ",msg)
		failures+=1

func model(native=true):
	var game=Model.new()
	game.native_engine=native
	check(game.setup(sheet)=="","table")
	return game

func _initialize():
	sheet=FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	var a=model()
	var b=model()
	check(a.fingerprint!=model(false).fingerprint,"separate preview and embedded modes")
	b.s.deck[0]="Blaze:0"
	check(b.restriction()!="","exclude same-room allies")
	b.fresh()
	a.s.crew.append("亡灵契约师")
	a.s.relics.append("blood_vial:1")
	a.pair(b)
	b.pair(a)
	check(a.act("launch") and b.act("launch"),"launch")
	check(a.act("move",1) and a.in_engine(),"native host")
	var entry=a.engine_request()
	check(entry.encounter!="" and entry.potions.size()==2 and entry.deck.size()==10,"loadout")
	check(not a.act("end") and not a.act("use",1) and not a.act("play",0),"vanilla owns combat")
	check(b.act("move",1) and b.in_engine() and a.in_engine() and not a.together(),"same point independent")
	check(b.s.battle_key!=a.s.battle_key and b.settle({"key":b.s.battle_key,"win":true,"used":[],"hp":52,"growth":0,"hunt":0}),"guest win")
	check(a.in_engine() and b.act("pass"),"winner leaves first")
	check(b.act("move",3) and b.in_engine() and a.in_engine(),"split")
	check(b.engine_request().key!=entry.key,"unique battles")
	var result={"key":entry.key,"hp":35,"win":true,"growth":3,"used":[1],"hunt":1}
	check(not b.can_settle(result),"wrong player")
	for bad in [[1,1],[-1],[2],["1"]]:
		var d=result.duplicate()
		d.used=bad
		check(not a.can_settle(d),"invalid spent slots")
	var lost={"key":b.s.battle_key,"hp":0,"win":false,"growth":0,"used":[],"hunt":0}
	check(b.settle(lost) and b.s.stage=="report" and a.in_engine(),"only one defeated")
	check(not a.s.claimed.has(3),"failed encounter reopens")
	check(a.settle(result) and not a.settle(result) and a.s.cleared==1,"one reward only")
	check(a.s.bag==["blood_potion"] and a.my().hp==37 and a.maxhp()==63,"spent, health, crew without double vial")
	check(a.act("pass") and a.act("use",0) and a.my().hp==49,"field potion percentage")
	check(a.act("move",3) and a.in_engine(),"retry ally encounter")
	var restored=model()
	check(restored.restore(JSON.stringify(a.s)) and restored.in_engine(),"restore")
	check(restored.engine_request()==a.engine_request(),"entry data preserved")
	var link=Link.new(restored)
	link.guest=true
	link.live=true
	link.running=true
	result.key=restored.s.battle_key
	result.used=[]
	result.growth=0
	check(link.engine_result(result) and restored.s.has("receipt"),"waiting for host")
	var saved=JSON.stringify(restored.s)
	link.disconnect_peer("test")
	check(restored.s.stage=="loot" and not restored.settle(result),"disconnect after result")
	var reload=model()
	check(reload.restore(saved) and reload.settle(reload.s.receipt),"reload pending result")
	check(reload.s.cleared==2 and not reload.s.has("receipt"),"no duplicate")
	var solo=model()
	solo.act("launch")
	solo.act("move",1)
	var key=solo.s.battle_key
	solo.depart()
	check(solo.in_engine() and solo.s.battle_key==key,"disconnect mid-combat")
	print("INDEPENDENT_DONE failures=",failures)
	quit(1 if failures else 0)
