extends SceneTree

const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var fails=0
var room
var users=[]

func check(ok,msg):
	if not ok:
		fails+=1
		printerr("PARTY_FAIL ",msg)

func make_room():
	users=[]
	for i in 4:
		var m=Model.new()
		m.native_engine=true
		check(m.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","model")
		users.append(m)
	room=Link.new(users[0])
	room.hosting=true
	room.live=true
	for i in range(1,4):
		var c=room.connection(i,str(i),"player"+str(i),"")
		c.live=true
		c.player=users[i]
		c.ready=true
		room.peers[i]=c
	room.publish()
	check(room.peer_ready and room.action("launch"),"ready")
	for m in users:
		m.s.layout.edges.append([0,3])
		m.s.layout.nodes[3][3]="normal"
		check(m.s.layout.nodes==users[0].s.layout.nodes,"same map")

func receipt(m):
	return {"key":m.s.battle_key,"win":true,"used":[],"hp":40,"growth":0,"hunt":0}

func _initialize():
	make_room()
	check(room.route(0,"move",1) and room.route(1,"move",3),"split")
	check(room.route(3,"move",1) and room.route(2,"move",3),"two pairs")
	check(users[3].s.assist.leader==0 and users[2].s.assist.leader==1,"correct owners")
	var a=receipt(users[0])
	var b=receipt(users[1])
	a.supports={"3":receipt(users[0])}
	b.supports={"2":receipt(users[1])}
	var bogus=a.duplicate(true)
	bogus.supports["2"]=receipt(users[0])
	check(not room.settle_team(users[0],bogus) and users[3].s.pos==0,"cross fight injection")
	check(room.settle_team(users[1],b),"guest pair settles")
	check(users[0].in_engine() and users[3].s.has("assist"),"host battle intact")
	check(room.settle_team(users[0],a) and users.all(func(m):return m.s.stage=="loot"),"all settled")
	make_room()
	check(room.route(3,"move",2) and users.all(func(m):return 2 in m.s.claimed),"one cache")
	make_room()
	for i in [1,0,2,3]:check(room.route(i,"move",1),"four join")
	check(users[1].s.reinforcement.size()==3,"three reservations")
	room.disconnect_peer("fixture",2)
	check(users[1].s.reinforcement.size()==2 and room.live and users[0].s.has("assist"),"only one ally lost")
	var win=receipt(users[1])
	win.supports={"0":receipt(users[1]),"3":receipt(users[1])}
	win.supports["3"].used=[99]
	check(not room.settle_team(users[1],win) and users[0].s.pos==0 and users[1].in_engine(),"atomic reject")
	win.supports["3"].used=[1]
	check(room.settle_team(users[1],win),"three rewards")
	check(users[0].s.bag.size()==2 and users[3].s.bag.size()==1 and users[2].s.pos==0,"private consumables")
	make_room()
	for i in [2,0,1,3]:check(room.route(i,"move",1),"rejoin")
	room.disconnect_peer("fixture",2)
	check(room.running and room.live and room.members().size()==3,"survive owner loss")
	for i in [0,1,3]:check(not users[i].s.has("assist") and users[i].s.pos==0,"return before combat")
	print("PARTY_DONE failures=",fails)
	quit(1 if fails else 0)
