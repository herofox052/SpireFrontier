extends "relay.gd"
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const LINE="寻·达弗"
const IDX=5

func seed_model():
	var model=Model.new()
	model.native_engine=true
	check(model.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	model.s.quest="done"
	model.s.crew.append(C.I)
	model.s.tales[LINE]=IDX
	check(model.act("begin_story",LINE),"contract")
	return model

func legacy():
	var m=seed_model()
	var slot=C.LINES.find(LINE)
	for key in ["story_rev","leads","shortcut"]:m.s.erase(key)
	m.s.tales[LINE]=2
	m.s.tales[C.N]=8
	m.s.crew.append(C.H)
	m.s.proven=[LINE]
	var old=m.s.duplicate(true)
	check(m.restore(JSON.stringify(old)) and m.s.tales[C.N]==9 and m.s.tales[LINE]==8 and LINE in m.s.shortcut,"legacy accepted finale")
	check(m.act("story_done",LINE) and "达弗" in m.s.crew and m.restore(JSON.stringify(m.s)) and not m.act("story_done",LINE),"legacy payout once")
	old.proven=[]
	old.taking=[]
	check(m.restore(JSON.stringify(old)) and m.s.tales[LINE]==2 and LINE not in m.s.shortcut,"legacy unaccepted gets new journey")
	for abandon in [true,false]:
		m=seed_model()
		check(m.act("launch"),"solo departure")
		m.s.pos=5
		check(not m.act("inspect_site",slot) and m.s.leads.is_empty(),"cannot inspect future point")
		m.s.pos=3
		check(m.act("inspect_site",slot) and C.story(m,LINE).step==2 and not C.ready(m,LINE),"progress one")
		var valid=JSON.stringify(m.s)
		for index in [0,-1,3,"1"]:
			var invalid=m.s.duplicate(true)
			invalid.leads[LINE]=index
			check(not m.restore(JSON.stringify(invalid)) and m.restore(valid),"reject invalid cursor")
		m.s.pos=0
		m.s.visited.append(3)
		check(m.act("abandon" if abandon else "exit") and m.act("camp"),"return")
		check(LINE in m.s.taking and not C.ready(m,LINE) and C.story(m,LINE).step==1 and m.act("launch") and m.s.leads.is_empty(),"partial trail reset")
		m.s.pos=3
		check(m.act("inspect_site",slot),"restart")
		m.fight(C.story(m,LINE).enemy,"elite")
		check(m.settle({"key":m.s.battle_key,"win":false,"hp":0,"growth":0,"hunt":0,"used":[]}),"loss")
		check(m.s.stage=="report" and LINE in m.s.taking and not m.s.leads and not m.s.proven,"loss reset")

func send(i,op,arg=""):
	clients[i].action(op,arg)
	cycle()

func _initialize():
	legacy()
	var slot=C.LINES.find(LINE)
	for i in 4:
		var m=seed_model()
		m.s.rep[C.N]=i*16
		var n=Link.new(m)
		n.transport=pipe.bind(i)
		clients.append(n)
	var host=clients[0]
	for i in [1,2,3]:
		check(host.connect_friend("p"+str(i)) and clients[i].connect_friend(),"connect")
	cycle()
	for i in [1,2,3]:
		clients[i].prepare()
		cycle()
	check(host.can_start() and host.action("launch"),"launch")
	cycle()
	# Shorten walks without altering the encounter, packet or reward logic.
	var probe=host.game
	probe.s.leads[LINE]=1
	var combat=C.target(probe,LINE)
	probe.s.leads.clear()
	check(combat>0,"elite")
	for m in host.members().values():
		m.s.layout.nodes[3][3]="plain"
		m.s.layout.nodes[5][3]="plain"
		m.s.layout.edges.append_array([[0,3],[0,combat],[3,combat],[combat,5],[0,5]])
	host.publish()
	cycle()
	for i in [0,1,2]:
		send(i,"move",3)
		send(i,"inspect_site",slot)
		var m=clients[i].game
		check(C.target(m,LINE)==combat and C.story(m,LINE).step==2,"step two on seat "+str(i))
	check(C.target(clients[3].game,LINE)==3,"fourth does not see second step")
	for i in [1,0,2,3]:send(i,"move",combat)
	var owner=clients[1]
	check(owner.game.in_engine() and owner.game.s.reinforcement.size()==3,"non-host leads encounter")
	var result={"key":owner.game.s.battle_key,"win":true,"hp":38,"growth":0,"hunt":0,"used":[]}
	var receipts={}
	for i in [0,2,3]:receipts[str(i)]=result.duplicate(true)
	result.supports=receipts
	check(owner.engine_result(result),"owner victory")
	cycle()
	for i in 4:
		var m=clients[i].game
		check(m.s.stage=="loot" and C.target(m,LINE)==(3 if i==3 else 5),"actual participants only")
		send(i,"pass")
		if i in [0,1]:
			send(i,"move",5)
			send(i,"inspect_site",slot)
			check(LINE in m.s.found and not C.ready(m,LINE),"requires extraction")
	for i in [2,0,1,3]:
		send(i,"move",0)
		send(i,"exit")
		var m=clients[i].game
		check(m.s.stage=="report" and C.ready(m,LINE)==(i<2) and m.s.leads.is_empty(),"private extraction "+str(i))
		send(i,"camp")
	for i in 4:
		var m=clients[i].game
		check(not clients[i].running and clients[i].live and m.s.rep[C.N]==i*16,"return to lobby")
		check(m.restore(JSON.stringify(m.s)),"account reload")
		check(clients[i].action("story_done",LINE)==(i<2),"individual hand in "+str(i))
		check(not m.act("story_done",LINE),"no duplicate")
	for i in [1,2,3]:
		clients[i].prepare()
		cycle()
	check(host.can_start() and host.action("launch"),"launch again")
	cycle()
	for i in 4:
		var m=clients[i].game
		check(m.s.tales[LINE]==IDX+int(i<2) and (LINE in m.s.taking)==(i>=2) and not m.s.leads,"keep personal progress")
	print("TRAIL_WIRE_DONE failures=",fails)
	quit(int(fails>0))
