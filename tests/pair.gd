extends SceneTree
var g=preload("res://SpireFrontier/demo/expedition.gd").new()
var net
var host
var phase=0
var marker=0
var shared=false
func _initialize():
	var args=OS.get_cmdline_user_args()
	host=args[0]=="host"
	shared="shared" in args
	var err=g.setup(FileAccess.get_file_as_string(args[1]))
	if err!="":
		printerr(err)
		quit(1)
		return
	g.s.potions=["fire_potion","fire_potion","fire_potion"]
	net=preload("res://SpireFrontier/demo/link.gd").new(g)
	net.transport=bridge
	if not host:
		g.s.metal=29
		g.s.stash.append("PommelStrike:2")
	if not net.connect_friend("test" if host else ""):quit(1)

# Isolated two-process transport fixture. No TCP code is in the game package.
var socket
var listener
func bridge(op,_arg,bytes):
	match op:
		"invite":
			listener=TCPServer.new()
			if listener.listen(38853,"127.0.0.1")!=OK:return {"error":"bind"}
		"join":
			socket=StreamPeerTCP.new()
			if socket.connect_to_host("127.0.0.1",38853)!=OK:return {"error":"connect"}
		"poll":
			if not socket:
				if not listener.is_connection_available():return {"state":"waiting"}
				socket=listener.take_connection()
			socket.poll()
			if socket.get_status()!=StreamPeerTCP.STATUS_CONNECTED:return {"state":"connecting"}
			var chunks=[]
			var n=socket.get_available_bytes()
			if n>0:chunks.append(socket.get_data(n)[1])
			return {"state":"connected","chunks":chunks}
		"send":
			if socket.put_data(bytes)!=OK:return {"error":"send"}
		"close":
			if socket:socket.disconnect_from_host()
			if listener:listener.stop()
	return {"name":"Fixture","token":"loopback"}
func step():
	print("phase ",phase," ",g.s.stage," ",g.s.get("pos",-1)," mate ",net.ally)
	phase+=1
func _process(_delta):
	if Time.get_ticks_msec()>15500:
		printerr("timeout phase ",phase,"  ",net.note," ",g.s.stage," ",net.ally)
		return true
	net.tick()
	if not net.live:return false
	if shared:return cache_trial()
	if host:
		match phase:
			0:
				if net.peer_ready and net.action("launch"):step()
			1:
				if net.action("move",1):step()
			2:
				if net.ally.get("pos")==2 and g.s.stage=="battle":
					net.action("end")
					if g.s.enemy.turn==2:step()
			3:
				if g.together() and net.action("end") and g.s.enemy.turn==2:step()
			4:
				if g.s.stage=="battle" and g.s.enemy.turn==3:step()
			5:
				if g.s.stage=="loot":
					net.action("take",0)
					net.action("pass")
					net.action("move",0)
					net.action("exit")
					if net.ally.stage=="loot":step()
			6:
				if net.ally.stage=="report":
					net.action("camp")
					step()
			7:
				if not net.running:
					print("PAIR_OK host")
					return true
	else:
		if net.pending>net.now():return false
		match phase:
			0:
				net.prepare()
				step()
			1:
				if g.s.stage=="map" and net.ally.pos==1 and net.action("move",2):step()
			2:
				if g.s.stage=="map" and g.at_cache():net.action("search_cache")
				elif g.s.stage=="loot" and net.action("take",0):step()
			3:
				if g.s.stage=="loot" and net.action("pass"):step()
			4:
				if g.s.stage=="map" and net.action("move",0):step()
			5:
				if g.s.pos==0 and net.action("move",1):step()
			6:
				if g.s.stage=="battle" and net.ally.done and net.action("end"):step()
			7:
				if g.s.stage=="battle" and g.s.enemy.turn==3:net.action("use",0)
				elif g.s.stage=="loot" and net.ally.stage=="report":step()
			8:
				if net.action("pass"):step()
			9:
				if g.s.stage=="map" and net.action("move",0):step()
			10:
				if g.s.pos==0 and net.action("exit"):step()
			11:
				if g.s.stage=="report" and net.ally.stage=="camp" and g.s.metal>29 and g.s.stash.has("PommelStrike:2") and net.action("camp"):step()
			12:
				if g.s.stage=="camp" and not net.running:
					print("PAIR_OK guest")
					return true
	return false

# Host and guest inspect the same chest, share mutations, then depart in turn.
func cache_trial():
	if net.pending>net.now():return false
	if host:
		match phase:
			0:
				if net.peer_ready and net.action("launch"):step()
			1:
				if net.action("move",2):
					g.s.floor=["mat/stone/2","plan/relic/anchor","mat/energy/1"]
					if net.action("search_cache"):step()
			2:
				if net.ally.stage=="loot" and g.s.floor==["plan/relic/anchor","mat/energy/1"]:
					if net.action("take",0) and g.s.bag.has("plan/relic/anchor"):step()
			3:
				if net.ally.pos==0 and net.action("pass"):step()
			4:
				if net.ally.stage=="loot" and g.s.floor.is_empty() and net.action("move",0):step()
			5:
				if net.ally.stage=="report" and net.action("exit") and g.s.plans==["plan/relic/anchor"] and net.action("camp"):step()
			6:
				if not net.running:
					print("PAIR_SHARED_OK host")
					return true
	else:
		match phase:
			0:
				net.prepare()
				step()
			1:
				if g.s.stage=="map" and net.ally.stage=="loot" and net.action("move",2):step()
			2:
				if g.s.pos==2 and g.s.floor.size()==3 and net.action("search_cache"):step()
			3:
				if g.s.stage=="loot" and net.action("take",0):step()
			4:
				if g.s.floor==["mat/energy/1"] and g.s.bag.has("mat/stone/2") and net.action("pass"):step()
			5:
				if g.s.stage=="map" and net.action("move",0):step()
			6:
				if g.s.pos==0 and net.ally.stage=="map" and net.action("move",2):step()
			7:
				if g.s.pos==2 and g.s.floor==["mat/energy/1"] and net.action("search_cache"):step()
			8:
				if g.s.stage=="loot" and net.action("take",0):step()
			9:
				if net.ally.pos==0 and g.s.floor.is_empty() and net.action("pass"):step()
			10:
				if g.s.stage=="map" and net.action("move",0):step()
			11:
				if g.s.pos==0 and net.action("move",2):step()
			12:
				if g.s.pos==2 and not g.at_cache() and net.action("move",0):step()
			13:
				if g.s.pos==0 and net.action("exit"):step()
			14:
				if g.s.stage=="report" and net.ally.stage=="camp" and g.s.plans.is_empty() and g.s.metal==31 and net.action("camp"):step()
			15:
				if not net.running:
					print("PAIR_SHARED_OK guest")
					return true
	return false
