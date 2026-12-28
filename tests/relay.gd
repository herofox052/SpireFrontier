extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var clients=[]
var rx=[[],[],[],[]]
var tx=[[],[],[],[]]
var fails=0

func pipe(op,arg,data,i):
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
	for n in 8:
		for client in clients:client.tick()

func check(ok,msg):
	if not ok:
		fails+=1
		printerr("WIRE_FAIL ",msg)

func _initialize():
	for i in 4:
		var g=Model.new()
		g.native_engine=true
		g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
		g.s.rep[g.Chronicle.N]=230
		for k in 9:g.equip("lantern:0")
		check(g.act("bless","booming_conch"),"select independent blessing")
		if i==3:
			# 108 from level, 6 from the Regent, 4 reputation, 2 from a belt.
			g.s.lv=42
			g.s.crew.append_array(["储君","巡林人·萨因"])
			g.s.rep["巡林人·萨因"]=g.Chronicle.XP[20]
			g.s.relics[-1]="potion_belt:0"
			g.s.potions.resize(32)
			g.s.potions.fill("block_potion")
		var net=Link.new(g)
		net.transport=pipe.bind(i)
		clients.append(net)
	var hub=clients[0]
	for i in [1,2,3]:
		check(hub.connect_friend("player"+str(i)),"invite")
		check(clients[i].connect_friend(),"join")
	cycle()
	check(hub.roster.size()==4,"four in lobby")
	var scout=clients[2]
	scout.game.s.lv=6
	for i in 6:check(scout.action("store",0),"edit guest deck")
	scout.prepare()
	cycle()
	check(not scout.ready and not hub.peers[2].ready and not hub.can_start(),"short guest cannot ready")
	check(scout.action("add",0) and scout.game.s.deck.size()==17,"guest refills to personal minimum")
	for i in [3,2,1]:
		clients[i].prepare()
		cycle()
		check(hub.peer_ready==(i==1),"all ready")
	check(hub.action("launch"),"launch")
	cycle()
	check(clients.all(func(c):return c.roster.size()==4 and c.game.s.stage=="map"),"map all")
	check(clients.all(func(c):return c.game.s.relics.size()==10 and c.game.s.loan=="booming_conch:3"),"full equipment plus blessing on every client")
	var initial=scout.game.s.deck.duplicate()
	scout.action("field_store",0)
	cycle()
	check(initial.size()==17 and scout.game.s.deck==initial and hub.peers[2].player.s.deck==initial,"host enforces guest minimum in field")
	var porter=clients[3]
	check(porter.game.capacity()==120 and hub.peers[3].player.capacity()==120 and hub.game.capacity()==24,"personal bag sizes")
	for i in 86:
		porter.game.s.bag.append("block_potion")
		hub.peers[3].player.s.bag.append("block_potion")
	var first=porter.game.s.deck[0]
	var other=porter.game.s.deck[10]
	porter.action("field_store",0)
	cycle()
	check(porter.game.occupied()==120 and porter.game.s.bag.back()==first,"guest filled last two spaces")
	porter.action("swap","9/118")
	cycle()
	check(porter.game.s.deck[9]==first and porter.game.s.bag.back()==other and hub.peers[3].player.s.bag==porter.game.s.bag,"guest exchanged high slot")
	clients[1].action("move",1)
	cycle()
	for i in [0,2,3]:clients[i].action("move",1)
	cycle()
	check(clients[1].game.s.get("reinforcement",{}).size()==3,"relay")
	for i in [0,2,3]:
		var guest=clients[i]
		check(guest.game.s.get("assist",{}).get("leader")==1,"correct combat owner")
	# Route three private, compressed frames through a non-host leader.
	var owner=clients[1]
	var key=owner.game.s.battle_key
	var player={"done":false,"hp":20,"max":30,"powers":"","block":0}
	var body={"spentRelics":[],"relicUses":[0,0,0,0,0,0,0,0,0,0],"key":key,"scene":owner.game.world.native_encounters.values()[0],"turn":1,"round":2,"energy":3,
		"done":false,"active":true,"enemy":false,"team":[player,player,player,player],"foes":[],"hand":[],
		"potions":[],"pick":[],"min":0,"max":0,"count":0,"choice":0,"ack":0,"rng":{},"draw":0,"discard":0,
		"piles":[],"fx":[{"seq":1,"kind":"anim","layer":0,"args":[1,"Attack",""]}],"impacts":[],"padding":"x".repeat(2048)}
	for p in ["Draw","Hand","Discard","Play","Exhaust"]:
		body.piles.append({"name":p,"cards":[]})
	for i in [0,2,3]:
		body.energy=i+1
		owner.send_snapshot(key,i,JSON.stringify(body))
	cycle()
	for i in [0,2,3]:
		check(clients[i].frame.get("energy")==i+1,"private snapshot "+str(i))
		check(clients[i].send_order("play",20+i,1),"personal order "+str(i))
	cycle()
	for i in [0,2,3]:
		var q=owner.inbox.get(i,[])
		check(q.size()==1 and JSON.parse_string(q[0]).id==20+i,"private input "+str(i))
	# Lose one input after receipt but before the native room accepted it.
	var stalled=clients[2]
	var missed=owner.inbox[2].pop_front()
	stalled.order_due=0
	cycle()
	check(owner.inbox[2].size()==1 and owner.inbox[2][0]==missed,"same order retried through relay")
	stalled.order_due=0
	cycle()
	check(owner.inbox[2].size()==1,"pending retransmit coalesced")
	body.ack=1
	owner.send_snapshot(key,2,JSON.stringify(body))
	cycle()
	check(stalled.pending_order.is_empty() and stalled.frame.ack==1,"ack stops retries")
	body.ack=0
	body.fx.append(body.fx[0])
	owner.send_snapshot(key,3,JSON.stringify(body))
	cycle()
	check(clients[3].revision==1,"duplicate cue rejected")
	print("WIRE_DONE failures=",fails)
	quit(1 if fails else 0)
