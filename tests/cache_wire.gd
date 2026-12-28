extends SceneTree

const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var clients=[]
var rx=[[],[],[],[]]
var tx=[[],[],[],[]]
var fails=0

func pipe(op,_arg,data,i):
	var dest=int(op.get_slice("@",1)) if "@" in op else 1
	var slot=i if i else dest
	if op.begins_with("send"):
		var buf=rx[slot] if i else tx[slot]
		buf.append(data)
	elif op.begins_with("poll"):
		var buf=tx[slot] if i else rx[slot]
		var packets=buf.duplicate()
		buf.clear()
		return {"state":"connected","chunks":packets}
	return {"name":"test"+str(slot),"token":"key"+str(slot)}

func cycle():
	for n in 6:
		for client in clients:client.tick()

func check(ok,msg):
	if not ok:
		fails+=1
		printerr("CACHE_FAIL ",msg)

func outgoing():
	var bytes=0
	for channel in tx:
		for packet in channel:bytes+=packet.size()
	return bytes

func _initialize():
	for i in 4:
		var g=Model.new()
		g.native_engine=true
		check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
		var net=Link.new(g)
		net.transport=pipe.bind(i)
		clients.append(net)
	var hub=clients[0]
	var a=clients[1]
	var b=clients[2]
	var helper=clients[3]
	for i in [1,2,3]:
		check(hub.connect_friend("player"+str(i)) and clients[i].connect_friend(),"invite")
	cycle()
	for i in [1,2,3]:clients[i].prepare()
	cycle()
	check(hub.action("launch"),"departure")
	cycle()
	# Host and guest at a second cache. A pending pickup must not be unlocked
	# by the other player's stack change (old UI sequence numbers are stale).
	for person in hub.members().values():
		person.s.layout.edges.append([0,3])
		person.s.layout.nodes[3][3]="cache"
	check(hub.action("move",3),"host arrival")
	hub.game.s.floor=["mat/stone/2","mat/herb/3"]
	hub.publish()
	cycle()
	check(helper.action("move",3),"join host")
	cycle()
	check(hub.action("search_cache") and helper.action("search_cache"),"both open")
	cycle()
	check(helper.action("take",0) and hub.action("take",0),"host wins race")
	helper.tick()
	check(helper.pending>0 and helper.cache_wire.request and helper.game.s.floor==["mat/herb/3"],"observer delta cannot confirm a click")
	cycle()
	check(not helper.pending and helper.game.s.bag==hub.peers[3].player.s.bag,"safe stale input")
	check(helper.action("take",0),"helper takes last row")
	cycle()
	check(hub.game.s.floor.is_empty() and not a.at_place(3).any(func(m):return m.cache),"empty marker shared with remote users")
	check(hub.action("pass") and helper.action("pass"),"close host cache")
	cycle()
	check(hub.action("move",0) and helper.action("move",0),"leave host cache")
	cycle()
	# Two looters and an independent pair already in combat.
	check(hub.action("move",1),"owner")
	cycle()
	check(helper.action("move",1),"assist")
	cycle()
	check(helper.game.s.has("assist"),"helper reserved")
	for net in [a,b]:
		check(net.action("move",2),"same node")
		cycle()
	var owner=hub.peers[1].player
	owner.s.floor=["mat/stone/4","plan/relic/anchor","mat/herb/1","mat/water/2","mat/ore/1"]
	owner.share_cache()
	hub.publish()
	var full=outgoing()
	cycle()
	check(a.game.at_cache() and b.game.s.get("cache_copy",false),"one keeper")
	var layout=a.game.s.layout
	a.game.s.known_materials.append("gills")
	for net in [a,b]:check(net.action("search_cache"),"open")
	cycle()
	check(a.game.s.stage=="loot" and b.game.s.stage=="loot","independent opening")
	check(helper.at_place(2).size()==2 and helper.at_place(2).all(func(m):return m.stage=="loot" and m.cache),"public status only")
	for net in clients:
		net.changed=false
		net.dirty=false
	var before=b.game.s.bag.duplicate()
	check(a.action("take",0) and a.action("take",2) and not a.action("take",2),"queue two unique stacks")
	check(rx[1].size()==1,"one in flight")
	hub.tick()
	var delta=outgoing()
	check(delta<full/2,"small pickup")
	cycle()
	check(a.game.s.floor==["plan/relic/anchor","mat/water/2","mat/ore/1"] and a.game.s.floor==b.game.s.floor,"reindexed click")
	check(a.game.s.bag==owner.s.bag and b.game.s.bag==before,"pickup privacy")
	check("gills" in a.game.s.known_materials and "stone" in a.game.s.known_materials and is_same(layout,a.game.s.layout),"local knowledge preserved and layout untouched")
	check(not hub.changed and not hub.dirty and not helper.changed and not helper.dirty and helper.game.s.has("assist"),"unaffected combat")
	check(not b.dirty and b.changed,"observer sees stack change without saving a second pile")
	check(a.action("take",0) and b.action("take",0),"race")
	hub.tick()
	check(tx[3].size()<=1,"stale rejection only resends to requesting player")
	cycle()
	check("plan/relic/anchor" in a.game.s.bag and b.game.s.bag==before and b.pending==0 and not b.cache_wire.request,"only one winner")
	check(a.game.s.floor==b.game.s.floor and b.game.s.floor==["mat/water/2","mat/ore/1"],"same remainder")
	check(a.action("unpack",a.game.s.bag.find("plan/relic/anchor")),"return")
	cycle()
	check(b.game.s.floor.back()=="plan/relic/anchor","return visible")
	# Swallow one guest request, then one host acknowledgement. The first
	# must unlock the panel; the second must not award the same row again.
	check(a.action("take",2),"dropped request")
	rx[1].clear()
	a.pending=0
	a.tick()
	cycle()
	check(not a.cache_wire.request and "plan/relic/anchor" not in a.game.s.bag,"no speculative transfer")
	check(a.action("take",2),"dropped acknowledgement")
	hub.tick()
	tx[1].clear()
	a.pending=0
	a.tick()
	cycle()
	check(not a.cache_wire.request and a.game.s.bag.count("plan/relic/anchor")==1 and not "plan/relic/anchor" in b.game.s.floor,"committed pickup restored once")
	check(a.action("unpack",a.game.s.bag.find("plan/relic/anchor")),"return after timeout")
	cycle()
	check(b.action("take",0) and b.action("pass"),"queued return to map")
	cycle()
	check(b.game.s.stage=="map" and b.game.at_cache() and b.pending==0,"close after confirmed pickup")
	# Drop one update to an observer. Only that observer repairs the gap.
	check(a.action("take",0),"drop first observer delta")
	hub.tick()
	tx[2].clear()
	cycle()
	check(a.action("take_all"),"clear")
	cycle()
	check(b.game.s.floor.is_empty() and a.game.s.floor.is_empty() and b.game.s.serial==hub.peers[2].player.s.serial,"repair gap")
	check(a.action("pass"),"close")
	cycle()
	check(a.action("move",0),"keeper leaves")
	cycle()
	check(not b.game.s.get("cache_copy",false),"keeper transferred")
	check(b.action("move",0),"last leaves")
	cycle()
	check(a.action("move",2),"revisit")
	cycle()
	check(not a.game.at_cache(),"no reroll")
	print("CACHE_WIRE_DONE full_bytes=",full," pickup_bytes=",delta," failures=",fails)
	quit(int(fails>0))
