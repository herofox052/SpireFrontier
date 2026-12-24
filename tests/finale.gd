extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
const F=preload("res://SpireFrontier/demo/finale.gd")
const ORDER=[7,1,4,2,5,3,0,6]
var failures=0
var base=Model.new()
var clients=[]
var rx=[[],[],[],[]]
var tx=[[],[],[],[]]

func check(ok,msg):
	if ok:return
	failures+=1
	printerr("FINALE_FAIL ",msg)

func model():
	var g=Model.new()
	g.native_engine=true
	g.world=base.world
	g.cards=base.cards
	g.fingerprint=base.fingerprint
	g.rng.seed=507
	g.fresh()
	return g

func receipt(g,win=true):
	return {"key":g.s.battle_key,"hp":32 if win else 0,"win":win,"growth":0,"used":[],"hunt":0}

func solo():
	var g=model()
	check(not g.act("hear_finale") and not g.act("gate","0"),"no early entry")
	var previous=g.s.duplicate(true)
	previous.erase("finale")
	check(g.restore(JSON.stringify(previous)) and g.s.finale.keys==[],"legacy camp")
	var count=0
	for i in 8:
		var id=F.MAPS[i]
		check(g.act("region",id) and g.act("launch"),"depart "+id)
		check(not g.act("hidden"),"no bypass "+id)
		var first=true
		for p in g.s.layout.nodes.size():
			if g.s.layout.nodes[p][3]!="boss":continue
			var zone=g.s.layout.biomes[p]
			if zone<0:continue
			var source=g.s.layout.edges.filter(func(e):return p in e)[0]
			g.s.pos=source[0] if source[0]!=p else source[1]
			check(g.act("move",str(p)) and g.in_engine(),"engage "+id)
			check(g.settle(receipt(g)) and g.act("pass"),"claim "+id)
			check(F.trace_boss(g,p)=="","one trace per region")
			if i==0 and first:
				previous=g.s.duplicate(true)
				previous.erase("finale")
				check(g.restore(JSON.stringify(previous)) and F.lines(g,i).size()==1,"legacy active expedition")
				first=false
			count+=1
		check(F.lines(g,i).size()==F.total(g,i),"all sites "+id)
		check(g.s.finale.get("notice")==id and g.restore(JSON.stringify(g.s)) and g.s.finale.get("notice")==id,"Neow's unlock dialogue survives save "+id)
		check(g.act("read_trace") and not g.s.finale.has("notice") and not g.act("read_trace"),"dismiss unlock exactly once "+id)
		check(not g.act("hidden"),"only original exit")
		g.s.pos=0
		check(F.can_wild(g) and g.act("hidden"),"wild "+id)
		var req=g.engine_request()
		check(req.encounter==F.wild_id(i) and req.percent==100,"native "+id)
		check(g.restore(JSON.stringify(g.s)) and req==g.engine_request(),"preserve wild "+id)
		var win=receipt(g)
		check(g.settle(win) and not g.settle(win),"single award "+id)
		check(g.s.stage=="map" and id in g.s.finale.keys and not g.act("hidden"),"key "+id)
		if i==0:
			check(g.act("abandon") and g.act("camp"),"die after key")
			check(id in g.s.finale.keys and g.act("hear_finale") and not g.act("hear_finale"),"permanent first key")
			check(not g.act("gate","0"),"need all keys")
		else:check(g.act("exit") and g.act("camp"),"extract "+id)
	check(count==47 and g.s.finale.keys.size()==8,"47 sites and eight keys")
	check(not g.act("gate","8") and not g.act("gate","-1"),"no shortcut")
	g.s.relics=["anchor:0","cauldron:0"]
	g.s.potions=["fire_potion","block_potion"]
	g.s.deck[0]="WanderStrike:0~9"
	var equipped=g.s.deck.duplicate()
	var gear=g.s.relics.duplicate()
	var old_map=g.s.map
	check(g.act("gate","3"),"first attempt")
	var defeat=receipt(g,false)
	defeat.used=[0]
	check(g.settle(defeat) and g.act("camp"),"survive loss")
	check(g.s.finale.gates==[] and g.s.deck==equipped and g.s.relics==gear and g.s.potions==["block_potion"],"retry same kit minus used bottle")
	g.s.potions.push_front("fire_potion")
	for i in ORDER:
		check(g.act("gate",str(i)),"open "+str(i))
		var req=g.engine_request()
		check(req.encounter==F.gate_id(i) and req.percent==100 and req.map==F.MAPS[i],"guard request")
		check(g.restore(JSON.stringify(g.s)) and req==g.engine_request(),"restore guard")
		var win=receipt(g)
		if i==7:win.used=[1,3]
		check(g.settle(win) and g.s.stage=="report" and g.act("camp"),"guard settlement")
		check(g.s.map==old_map and g.s.potions==["fire_potion"],"no bonus bottle duplication")
		check(g.s.finale.gates.back()==F.MAPS[i],"light next door")
	check(g.uses(g.s.deck[0])==1,"wear on successful attempts")
	check(g.act("gate","8") and g.engine_request().gate_order==ORDER,"order reaches summit")
	check(g.settle(receipt(g)) and g.s.finale.won and g.act("camp"),"defeat architect")
	check(g.restore(JSON.stringify(g.s)) and g.s.finale.won and g.s.finale.keys.size()==8,"permanent ending")
	var corrupt=g.s.duplicate(true)
	corrupt.finale.gates[2]=corrupt.finale.gates[1]
	check(not g.restore(JSON.stringify(corrupt)),"reject duplicate gate order")

# Four game models exchange the real lobby, ready, launch, action and victory
# packets. The transport is in memory and only native combat receipts are mocked.
func pipe(op,_arg,data,i):
	var dest=int(op.get_slice("@",1)) if "@" in op else 1
	var channel=i if i else dest
	if op.begins_with("send"):
		var buf=rx[channel] if i else tx[channel]
		buf.append(data)
	elif op.begins_with("poll"):
		var buf=tx[channel] if i else rx[channel]
		var packets=buf.duplicate()
		buf.clear()
		return {"state":"connected","chunks":packets}
	return {"name":"test"+str(channel),"token":"key"+str(channel)}

func cycle():
	for n in 6:
		for client in clients:client.tick()

func ready():
	for i in [1,2,3]:clients[i].prepare()
	cycle()
	check(clients[0].can_start(),"all prepared")

func camp():
	for c in clients:check(c.action("camp"),"return to camp")
	cycle()
	check(clients.all(func(c):return not c.running and c.game.s.stage=="camp"),"all camp")

func coop():
	for i in 4:
		var net=Link.new(model())
		net.transport=pipe.bind(i)
		clients.append(net)
	var host=clients[0]
	var captain=clients[1]
	for i in [1,2,3]:
		check(host.connect_friend("player"+str(i)) and clients[i].connect_friend(),"invite")
	cycle()
	captain.game.s.finale.lines.overgrowth=base.world.maps.overgrowth.generator.biomes.map(func(z):return z.name)
	ready()
	check(host.action("launch"),"launch party")
	cycle()
	var scout=clients[2]
	check(scout.action("move","1"),"scout moves independently")
	cycle()
	check(scout.game.in_engine() and scout.engine_result(receipt(scout.game)),"scout wins field battle")
	cycle()
	check(scout.action("pass"),"leave loot")
	cycle()
	check(captain.action("hidden"),"guest starts hidden")
	cycle()
	check(captain.game.in_engine() and host.has_battle(0),"visible at origin")
	check(host.action("hidden") and scout.action("move","0"),"join on spot and from adjacent node")
	cycle()
	check(captain.game.s.reinforcement.size()==2 and host.game.s.assist.leader==1,"guest owns battle")
	check(scout.game.s.assist.to==0 and scout.game.s.pos==1,"reserve at target before moving")
	var win=receipt(captain.game)
	win.supports={"0":receipt(captain.game),"2":receipt(captain.game)}
	check(captain.engine_result(win),"guest victory sent")
	cycle()
	for i in 4:
		check(("overgrowth" in clients[i].game.s.finale.keys)==(i!=3),"attendees only")
		check(clients[i].game.s.pos==0,"joiner reaches original exit")
		check(clients[i].action("exit" if i!=3 else "abandon"),"finish field")
	cycle()
	camp()
	for i in 4:
		var f=clients[i].game.s.finale
		f.keys=F.MAPS.duplicate()
		f.heard=i!=3
	ready()
	check(not host.start_intro(3),"locked gate cannot start a party interlude")
	check(not host.action("gate","3") and clients.all(func(c):return c.game.s.stage=="camp"),"wait for last dialogue")
	clients[3].prepare()
	cycle()
	check(clients[3].action("hear_finale"),"last dialogue")
	clients[3].prepare()
	cycle()
	for i in 8:
		check(host.start_intro(i),"show interlude "+str(i))
		cycle()
		check(clients.all(func(c):return c.intro==i and not c.triggered and not c.running),"four enter the same interlude")
		clients[2].cue_intro()
		cycle()
		check(clients.all(func(c):return not c.triggered),"guest cannot choose")
		host.cue_intro()
		cycle()
		check(clients.all(func(c):return c.triggered and c.game.s.stage=="camp"),"gesture without consuming gear")
		if i!=7:
			host.cancel_intro()
			cycle()
			check(clients.all(func(c):return c.intro==-1 and not c.triggered),"cancelled by host")
	host.cancel_intro()
	cycle()
	check(host.start_intro(3),"re-enter before skip")
	cycle()
	check(host.action("gate","3"),"depart as four")
	cycle()
	check(clients.all(func(c):return c.intro==-1),"no stale animation in combat")
	check(host.game.in_engine() and host.game.s.reinforcement.size()==3,"three reserved")
	var saved=clients[2].game.s.duplicate(true)
	saved.erase("assist")
	var reload=model()
	check(reload.restore(JSON.stringify(saved)) and reload.s.stage=="report" and reload.s.finale.gates.is_empty(),"disconnected support safe")
	win=receipt(host.game)
	win.supports={"1":receipt(host.game),"2":receipt(host.game,false)}
	check(host.engine_result(win),"gate receipts")
	cycle()
	for i in 4:
		var s=clients[i].game.s
		check(s.stage=="report" and ("astral" in s.finale.gates)==(i<2),"only winning participants")
	camp()
	for i in 4:clients[i].game.s.finale.gates=ORDER.map(func(j):return F.MAPS[j]) if i==0 else F.MAPS.duplicate()
	ready()
	check(host.start_intro(8),"architecture interlude")
	cycle()
	check(clients.all(func(c):return c.intro==8),"summit intro visible to four players")
	host.cue_intro()
	cycle()
	check(clients.all(func(c):return c.triggered),"summit prompt synchronized")
	check(host.action("gate","8"),"summit")
	cycle()
	win=receipt(host.game)
	win.supports={}
	for i in [1,2,3]:
		check(host.game.s.reinforcement[str(i)].gate_order==ORDER,"captain order sent")
		var a=clients[i].game
		var replica=a.engine_request({"enemy":{"id":F.LAST},"pos":0,"battle_key":a.s.assist.key})
		check(replica.gate_order==ORDER and replica.percent==100,"mirror order")
		win.supports[str(i)]=receipt(host.game)
	check(host.engine_result(win),"team summit receipts")
	cycle()
	check(clients.all(func(c):return c.game.s.finale.won),"all four finish")
	camp()
	for c in clients:
		c.stop()
		c.transport=Callable()
	clients.clear()

func _initialize():
	base.native_engine=true
	check(base.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	solo()
	coop()
	print("FINALE_DONE failures=",failures)
	quit(1 if failures else 0)
