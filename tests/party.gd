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

func make_room(destination="overgrowth"):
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
	if destination!="overgrowth":check(room.action("region",destination),"switch destination")
	check(room.peer_ready and room.action("launch"),"ready")
	for m in users:
		m.s.layout.edges.append([0,3])
		m.s.layout.nodes[3][3]="normal"
		check(m.s.layout.nodes==users[0].s.layout.nodes,"same map")

func receipt(m):
	return {"key":m.s.battle_key,"win":true,"used":[],"hp":40,"growth":0,"hunt":0}

func terminal_then_receipt(won):
	make_room()
	check(room.route(1,"move",1) and room.route(0,"move",1),"host joins a guest battle")
	var leader=users[1]
	var key=leader.s.battle_key
	var hero={"hp":40 if won else 0,"max":80,"block":0,"powers":"","done":true}
	var frame={"key":key,"scene":leader.engine_request().encounter,"active":false,"done":true,"enemy":false,
		"terminal":true,"victory":won,"team":[hero,hero],"foes":[],"hand":[],"pick":[],"potions":[],
		"relicUses":[0,0,0,0,0,0,0,0,0,0],"spentRelics":[],"choice":0,"ack":0,"turn":2,"round":2,
		"energy":2,"draw":0,"discard":0,"min":0,"max":0,"count":0,"rng":{},"piles":[],
		"fx":[{"seq":9,"kind":"anim","layer":0,"args":[1,"Attack",""]}],
		"impacts":[{"seq":6,"target":2,"damage":9,"blocked":false}]}
	for pile in ["Draw","Discard","Hand","Exhaust","Play"]:frame.piles.append({"name":pile,"cards":[]})
	var raw=JSON.stringify(frame)
	room.combat_packet({"t":"coframe","key":key,"dest":0,"rev":1,"body":raw,"hash":raw.sha256_text()},1)
	check(room.frame_text==raw,"terminal snapshot accepted")
	var result=receipt(leader)
	result.win=won
	if not won:result.hp=0
	result.supports={"0":result.duplicate()}
	check(room.settle_team(leader,result),"same-tick settlement")
	check(room.frame.is_empty() and room.take_terminal("other")=="","no cross-fight replay")
	check(room.take_terminal(key)==raw and room.take_terminal(key)=="","terminal replayed once")

func _initialize():
	terminal_then_receipt(true)
	terminal_then_receipt(false)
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
	users[3].s.floor=["mat/stone/4","plan/relic/anchor","mat/herb/1"]
	for i in [1,0,2]:check(room.route(i,"move",2) and users[i].s.floor==users[3].s.floor,"shared cache")
	for i in 4:check(room.route(i,"search_cache",""),"open "+str(i))
	var pile=users[0].s.floor.duplicate()
	for i in [0,2]:
		var m=users[i].s
		check(room.route(i,"field_store",0) and room.route(i,"field_add",m.bag.size()-1),"party cache deck change")
		check(room.route(i,"field_stow",0) and room.route(i,"field_wear",m.bag.size()-1),"party cache relic change")
		check(users.all(func(p):return p.s.stage=="loot" and p.s.floor==pile),"equipment does not change shared pile")
	var stale=users[2].s.serial
	check(room.route(1,"take",0) and users.all(func(m):return m.s.floor==["plan/relic/anchor","mat/herb/1"]),"shared pickup")
	var before=users[2].s.bag.duplicate()
	room.decode({"t":"act","a":"0","op":"take","seq":stale},2)
	check(users[2].s.bag==before and users[2].s.floor[0]=="plan/relic/anchor","reject stale index after race")
	check(room.route(1,"unpack",2) and users.all(func(m):return m.s.floor.size()==3),"return stack")
	check(room.route(3,"pass","") and room.route(3,"move",0) and not users[3].at_cache(),"first player leaves")
	check(room.route(0,"take",0) and users[0].s.bag.has("plan/relic/anchor"),"owner pickup")
	check(room.route(3,"move",2) and users[3].s.floor==["mat/herb/1","mat/stone/4"],"return while held")
	for i in [0,1,2]:
		check(room.route(i,"pass","") and room.route(i,"move",0),"leave in turn")
	check(room.route(3,"search_cache","") and not users[3].s.has("cache_copy"),"last player owns remaining pile")
	check(room.route(3,"pass","") and room.route(3,"move",0),"last leaves")
	for i in 4:check(room.route(i,"move",2) and not room.route(i,"search_cache","") and users[i].s.floor.is_empty(),"no reroll")
	make_room()
	check(room.route(1,"move",2) and room.route(2,"move",2),"shared before disconnect")
	var left=users[2].s.floor.duplicate()
	room.disconnect_peer("fixture",1)
	check(users[2].at_cache() and users[2].s.floor==left and not users[2].s.has("cache_copy"),"disconnect keeps one pile")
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
	make_room("underdocks")
	for user in users:
		check(user.s.map=="underdocks" and user.s.layout.nodes[0][0]=="旧渡口","harbor launch")
	for seat in [3,1,2,0]:check(room.route(seat,"move",1),"reinforce harbor")
	check(users[3].s.reinforcement.size()==3 and users[3].engine_request().map=="underdocks","harbor owner")
	print("PARTY_DONE failures=",fails)
	quit(1 if fails else 0)
