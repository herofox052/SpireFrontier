extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const TAGS=["力量","敏捷","初始格挡","首轮抽牌","首轮回能","第2回合抽牌","前2回合每回合能量"]
var failures=0
var clients=[]
var rx=[[],[],[],[]]
var tx=[[],[],[],[]]

func check(ok,label):
	if not ok:
		failures+=1
		printerr("CREW_FAIL ",label)

func recruit(g,npc,rank):
	g.s.crew.append(npc)
	g.s.rep[npc]=C.XP[rank]
	if npc==C.I:g.s.quest="done"

func verify_request(req,expected,tanx,label):
	var actual=TAGS.slice(0,expected.size()).map(func(tag):return req.get("crew",{}).get(tag,0))
	check(actual==expected,label+" expected "+str(expected)+" got "+str(actual))
	check(not req.has("oath") and req.retained.is_empty(),label+" no old curse loan")
	var expected_tanx={"TanxVigor":8,"TanxStretch":8,"TanxDexterity":1,"TanxStrength":1} if tanx else {}
	var actual_tanx={}
	for row in req.bonds:
		if row.id.begins_with("Tanx"):actual_tanx[row.id]=row.n
	check(actual_tanx==expected_tanx,label+" Tanx "+str(actual_tanx))
	# A passive must not be paid twice via a second virtual equipment slot.
	check(req.get("relics",[]).size()==1 and req.relics[0].id=="anchor" and req.relics[0].amount==6,label+" actual gear")

func check_tanx(g):
	recruit(g,"坦克斯",0)
	var totals={}
	for rank in 29:
		g.s.rep["坦克斯"]=C.XP[rank]
		if rank in [4,8,12,16,20,24,28]:totals.TanxVigor=totals.get("TanxVigor",0)+(2 if rank==24 else 1)
		if rank in [9,12,15,18,21,24,27]:totals.TanxStretch=totals.get("TanxStretch",0)+(2 if rank==24 else 1)
		if rank==27:totals.TanxDexterity=1
		if rank==28:totals.TanxStrength=1
		var actual={}
		for row in g.Bonds.combat(g):
			check(not actual.has(row.id),"duplicate "+row.id)
			actual[row.id]=row.n
		check(actual==totals,"Tanx rank "+str(rank)+" "+str(actual))
	g.fresh()

func charm(g):
	check(not g.act("charm"),"requires recruitment")
	recruit(g,C.I,0)
	check(not g.act("charm"),"requires rank 1")
	var invalid=C.pack(g.s)
	invalid.charm=true
	check(not C.load_party(g,invalid),"reject locked guest charm")
	g.s.rep[C.I]=C.XP[1]
	check(g.act("charm") and g.restore(JSON.stringify(g.s)) and g.s.charm,"wear and reload")
	# This is the charm alone. The resident's permanent +1 is added in engine_request.
	for rank in range(1,29):
		g.s.rep[C.I]=C.XP[rank]
		check(C.grants(g.s).get("力量",0)==1+int(rank/4),"rank "+str(rank))
	var equipped=JSON.stringify(g.s)
	check(g.act("charm") and g.restore(JSON.stringify(g.s)) and not g.s.charm,"remove and reload")
	check(g.act("launch") and g.act("move",1) and g.in_engine(),"unworn combat")
	verify_request(g.engine_request(),[1,0,0,0,0],false,"unworn rank 28")
	check(g.restore(equipped) and g.act("launch") and g.act("move",1) and g.in_engine(),"equipped combat")
	check(not g.act("charm") and g.restore(JSON.stringify(g.s)) and g.s.charm,"battle reload")
	verify_request(g.engine_request(),[9,0,0,0,0],false,"equipped rank 28")
	check(g.tide_request("intro").crew.is_empty(),"no camp bonuses in prologue")
	g.fresh()

# Use the same transport boundary as relay.gd, including JSON and seat routing.
func pipe(op,_arg,data,i):
	var dest=int(op.get_slice("@",1)) if "@" in op else 1
	var channel=i if i else dest
	if op.begins_with("send"):
		var outbox=rx[channel] if i else tx[channel]
		outbox.append(data)
	elif op.begins_with("poll"):
		var inbox=tx[channel] if i else rx[channel]
		var packets=inbox.duplicate()
		inbox.clear()
		return {"state":"connected","chunks":packets}
	return {"name":"test"+str(channel),"token":"key"+str(channel)}

func cycle():
	for n in 8:
		for client in clients:client.tick()

func configure(g,i):
	match i:
		0:
			recruit(g,C.I,4)
			check(g.act("charm"),"host charm")
		1:
			recruit(g,C.I,28)
			for npc in [C.H,"愚者","观者","故障机器人"]:recruit(g,npc,0)
		2,3:
			recruit(g,C.COOK,28)
			recruit(g,C.WITCH,24)
			for mat in g.world.materials.values():g.s[mat.stock]=100
			if i==2:
				g.s.lv=30
				recruit(g,C.I,28)
				recruit(g,"坦克斯",28)
				recruit(g,"铁匠·烬锤",24)
				check(g.act("charm") and g.act("cook","炉心辣汤"),"stacked guest")
			else:
				check(g.act("cook","星火全席"),"draw and energy guest")

func party():
	var hub=clients[0]
	for i in [1,2,3]:
		check(hub.connect_friend("player"+str(i)) and clients[i].connect_friend(),"connect "+str(i))
	cycle()
	for i in [1,2,3]:
		clients[i].prepare()
		cycle()
	check(hub.can_start() and hub.action("launch"),"party launch")
	if failures:return
	cycle()
	# A guest owns combat. The host and two other guests all join it.
	check(clients[1].action("move",1),"owner move")
	cycle()
	for i in [0,2,3]:check(clients[i].action("move",1),"support move "+str(i))
	cycle()
	var owner=clients[1].game
	var seats=owner.s.get("reinforcement",{})
	check(owner.in_engine() and seats.size()==3,"three reservations on guest")
	if failures:return
	# Seat 2 strength = resident 1, charm 8, level 3, meal 2.
	# Its guard = level 6, smith 8. Other seats must receive none of it.
	var expected=[[3,0,0,0,0,0,0],[1,1,5,0,0,1,1],[14,0,14,0,0,0,0],[0,0,0,3,0,0,0]]
	for i in 4:
		var local=clients[i].game
		var worn=i in [0,2]
		check(hub.members()[i].s.charm==worn and local.s.charm==worn,"charm round trip "+str(i))
		var req=owner.engine_request() if i==1 else seats.get(str(i),{})
		verify_request(req,expected[i],i==2,"owner payload seat "+str(i))
		if i==1:continue
		var replica=local.engine_request({"enemy":{"id":owner.s.enemy.id},"pos":owner.s.pos,"battle_key":owner.s.battle_key})
		verify_request(replica,expected[i],i==2,"local replica seat "+str(i))

func resident_bonuses(sheet):
	var g=Model.new()
	check(g.setup(sheet)=="","resident setup")
	g.s.relics=[] # Remove the starter Anchor to isolate the Watcher.
	var base=g.capacity()
	recruit(g,"储君",0)
	check(g.capacity()==base+6,"Regent pack")
	for who in ["愚者","故障机器人","亡灵契约师","观者"]:recruit(g,who,0)
	check(g.act("launch"),"launch with residents")
	g.fight("oak_walker","normal")
	var h=g.my()
	check(h.energy==4 and h.hand.size()==5 and h.block==5,"opening energy %d hand %d block %d"%[h.energy,h.hand.size(),h.block])
	for turn in [2,3]:
		h.hand.clear()
		g.new_turn()
		check(h.block==0 and h.energy==(4 if turn==2 else 3) and h.hand.size()==(6 if turn==2 else 5),"traveler timing "+str(turn))
	h.hp=30
	g.victory()
	check(g.my().hp==32,"necrobinder after combat")
	g.fight("oak_walker","normal")
	g.my().hp=g.maxhp()-1
	g.victory()
	check(g.my().hp==g.maxhp(),"necrobinder healing cap")

func _initialize():
	var sheet=FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	resident_bonuses(sheet)
	for i in 4:
		var g=Model.new()
		g.native_engine=true
		check(g.setup(sheet)=="","setup")
		if i==0:
			check_tanx(g)
			charm(g)
		configure(g,i)
		var net=Link.new(g)
		net.transport=pipe.bind(i)
		clients.append(net)
	if not failures:party()
	print("CREW_BONUSES_DONE failures=",failures)
	quit(1 if failures else 0)
