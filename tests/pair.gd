extends SceneTree
var g=preload("res://SpireFrontier/demo/expedition.gd").new()
var net
var host
var phase=0
var marker=0
func _initialize():
	var args=OS.get_cmdline_user_args()
	host=args[0]=="host"
	var err=g.setup(FileAccess.get_file_as_string(args[1]))
	if err!="":
		printerr(err)
		quit(1)
		return
	g.s.potions=["fire_potion","fire_potion","fire_potion"]
	g.Pack.arrange(g,g.s.potions)
	net=preload("res://SpireFrontier/demo/link.gd").new(g)
	if host:
		net.host("127.0.0.1",38853)
		net.code="41842294"
	else:
		g.s.metal=29
		g.s.stash.append("PommelStrike:2")
		net.join("127.0.0.1","41842294",38853)
func step():
	print("phase ",phase," ",g.s.stage," ",g.s.get("pos",-1)," mate ",net.ally)
	phase+=1
func _process(_delta):
	if Time.get_ticks_msec()>15500:
		printerr("timeout phase ",phase,"  ",net.note," ",g.s.stage," ",net.ally)
		return true
	net.tick()
	if not net.live:return false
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
				if g.s.stage=="loot" and net.action("take",0):step()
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
