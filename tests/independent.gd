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
	check(entry.encounter!="" and entry.potions.size()==2 and entry.deck.size()==22,"loadout")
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
	for mode in ["win","loss","early","abort","disconnect"]:
		cooperative(mode)
	check_frames()
	print("INDEPENDENT_DONE failures=",failures)
	quit(1 if failures else 0)

func cooperative(mode):
	var first=model()
	var late=model()
	var room=Link.new(first)
	room.peers[1]=room.connection(1,"mock","late","")
	room.peers[1].live=true
	room.peers[1].player=late
	room.running=true
	first.pair(late)
	late.pair(first)
	late.s.deck[0]="DaggerThrow:0"
	check(first.act("launch") and late.act("launch"),"pair launch")
	late.s.layout=first.s.layout.duplicate(true)
	check(room.route(0,"move",1),"first enter")
	late.my().hp=1 if mode=="early" else 36
	var start=late.s.duplicate(true)
	check(room.route(1,"move",1),"reserve "+mode)
	check(not late.in_engine() and late.s.assist.key==first.s.battle_key,"no second encounter")
	check(first.s.reinforcement["1"].hp==late.my().hp and first.s.reinforcement["1"].deck[0].id=="DaggerThrow","arrival hp and loadout")
	check(not room.route(1,"move",1) and not room.route(1,"field_store",0),"lock while waiting")
	var receipt={"key":first.s.battle_key,"hp":50,"used":[],"growth":0,"hunt":0,"win":true}
	match mode:
		"disconnect":
			late.depart()
			first.depart()
		"abort":
			room.release(first)
		"early":
			check(room.settle_team(first,receipt),"early finish")
		_:
			var r=receipt.duplicate(true)
			r.used=[1]
			r.hp=23 if mode=="win" else 0
			r.win=mode=="win"
			receipt.supports={"1":r}
			r.key="stale"
			check(not room.settle_team(first,receipt) and first.in_engine() and late.s.pos==0,"invalid receipt")
			r.key=receipt.key
			check(room.settle_team(first,receipt) and not room.settle_team(first,receipt),"exactly once")
			check(first.s.stage=="loot" and first.s.bag.size()==2,"leader keeps bottles")
			if r.win:
				check(late.s.pos==1 and not late.s.has("steps") and late.my().hp==23,"committed arrival")
				check(late.s.stage=="loot" and late.s.bag==["blood_potion"] and late.uses(late.s.deck[0])==79,"separate reward and wear")
			else:check(late.s.stage=="report" and late.s.deck.size()==21 and first.s.deck.size()==22 and not "DaggerThrow:0" in late.s.deck,"only fallen ally loses ordinary card")
	check(not late.s.has("assist") and not first.s.has("reinforcement"),"remove reservation")
	if mode in ["early","abort","disconnect"]:
		for k in ["pos","deck","bag","visited","party","stage"]:
			check(late.s[k]==start[k],"no charge "+mode+" "+k)

func check_frames():
	var g=model()
	g.launch()
	g.s.assist={"key":"active","to":1,"leader":0}
	var link=Link.new(g)
	link.guest=true
	link.live=true
	link.running=true
	var player={"done":false,"hp":20,"max":30,"powers":"","block":0}
	var body={"key":"active","spentRelics":[],"relicUses":[0,0,0,0,0,0,0,0,0,0],"scene":g.world.native_encounters.values()[0],"turn":1,"round":2,"energy":3,"done":false,"active":true,"enemy":false,"team":[player,player],"foes":[],"hand":[],"potions":[],"pick":[],"min":0,"max":0,"count":0,"choice":0,"ack":0,"rng":{},"draw":0,"discard":0,"piles":[],"fx":[],"impacts":[{"seq":1,"target":2,"damage":1,"blocked":false}]}
	for p in ["Draw","Hand","Discard","Play","Exhaust"]:
		body.piles.append({"name":p,"cards":[]})
	body.relicUses[9]=1
	check(not link.usable_frame(body),"reject charge use in empty slot")
	body.relicUses[9]=0
	var raw=JSON.stringify(body)
	var packet={"key":"active","dest":0,"t":"coframe","rev":3,"body":raw,"hash":raw.sha256_text()}
	link.combat_packet(packet,0)
	check(link.frame.get("energy")==3 and link.revision==3,"complete snapshot")
	body.energy=1
	packet.body=JSON.stringify(body)
	packet.rev=4
	link.combat_packet(packet,0)
	check(link.frame.get("energy")==3 and link.revision==3,"corrupt snapshot ignored")
	packet.hash=packet.body.sha256_text()
	packet.rev=2
	link.combat_packet(packet,0)
	check(link.frame.get("energy")==3 and link.revision==3,"stale snapshot ignored")
	packet.rev=5
	packet.key="other"
	link.combat_packet(packet,0)
	check(link.frame.get("energy")==3 and link.revision==3,"unrelated encounter")
	packet.key="active"
	link.combat_packet(packet,0)
	check(link.frame.get("energy")==1 and link.revision==5,"recover on complete state")
	body.impacts.append(body.impacts[0])
	packet.rev=6
	packet.body=JSON.stringify(body)
	packet.hash=packet.body.sha256_text()
	link.combat_packet(packet,0)
	check(link.revision==5,"duplicate impact sequence")
	link.stop()
	check(link.frame.is_empty() and link.frame_text=="" and link.revision==0 and not g.s.has("assist"),"no leaked snapshot")
