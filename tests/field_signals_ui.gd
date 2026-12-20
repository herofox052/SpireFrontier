extends SceneTree
var ui
var out
var errors=0
func _initialize():call_deferred("test")
func verify(ok,msg):
	if not ok:
		errors+=1
		printerr("FAIL ",msg)
func snap(n):
	await create_timer(.48).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n+".png"))
	print("SNAP ",n)
func click(where):
	for pressed in [null,true,false]:
		var e=InputEventMouseMotion.new() if pressed==null else InputEventMouseButton.new()
		if pressed!=null:
			e.pressed=pressed
			e.button_index=MOUSE_BUTTON_LEFT
		e.position=ui.book.get_global_transform_with_canvas()*where
		root.push_input(e,true)

func test():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	var g=ui.g
	g.native_engine=true
	g.rng.seed=5334
	g.s.quest="done"
	ui.go("stores")
	verify(ui.pack_ui.items.all(func(it):return g.knows_material(g.material_id(it.key))),"hidden materials have no hover targets")
	await snap("materials334")
	var patron=g.Chronicle.N
	var task=patron+"/6"
	g.s.boards[patron]=[task,patron+"/0",patron+"/1"]
	verify(g.act("sign",task) and g.act("sign",patron+"/0"),"sign real material jobs")
	ui.diary.open(2,patron,task)
	var rows=ui.diary.entry_list()
	verify(rows[task][2]=="已接取" and rows[patron+"/0"][2]=="可交付" and rows[patron+"/1"][2]=="可接取","three commission states")
	await snap("contract-states")
	ui.go("")
	verify(g.act("launch"),"launch")
	var m=g.region()
	ui.go("")
	await process_frame
	var atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	atlas.frame(true)
	verify(atlas.supply_zones.size()>0 and atlas.known.size()<m.nodes.size(),"highlight area through fog")
	await snap("material-target")
	g.s.loot_ink=1
	verify(atlas.material_targets().size()>0,"partial progress")
	g.s.bag.append(g.stack("ink",1))
	verify(not atlas.material_targets(),"warehouse plus backpack")
	g.s.bag.pop_back()
	g.s.loot_ink=0
	g.s.contracts=[patron+"/1"]
	verify(not atlas.material_targets(),"no highlight for basic materials")
	var remote_exit=-1
	for i in m.nodes.size():
		if m.nodes[i][3]=="exit" and i not in atlas.known:
			remote_exit=i
			break
	verify(remote_exit>=0,"undiscovered exit")
	g.remember_sight(remote_exit)
	ui.render()
	await process_frame
	atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	verify(remote_exit in atlas.known and remote_exit not in atlas.lit,"remembered outside vision")
	atlas.frame(true)
	await snap("known-exit")
	var other=preload("res://SpireFrontier/demo/expedition.gd").new()
	other.native_engine=true
	verify(other.setup(ui.sheet)=="" and other.act("launch"),"second player")
	other.s.layout=g.s.layout.duplicate(true)
	g.set_party([other])
	var boss=-1
	for i in m.nodes.size():
		if m.nodes[i][3]=="boss":
			boss=i
			break
	g.s.pos=boss
	var near=g.adjacent()[0]
	g.s.pos=near
	verify(g.act("move",boss) and g.in_engine() and not g.boss_cleared(boss),"boss trigger")
	var request=g.engine_request()
	verify(g.settle({"key":request.key,"hp":40,"win":true,"growth":0,"used":[],"hunt":0}) and g.act("pass"),"boss victory")
	verify(g.s.bosses==1 and g.restore(JSON.stringify(g.s)) and g.boss_cleared(boss),"persist victory")
	for player in [g,other]:
		player.s.pos=near
		verify(player.boss_cleared(boss) and player.act("move",boss) and player.s.stage=="map","safe return for team")
	verify(other.s.bosses==0 and g.s.bosses==1,"no duplicate credit")
	g.set_party([])
	g.s.pos=0
	g.s.visited=[0,1,boss]
	ui.camera_ready=false
	ui.go("")
	await process_frame
	var b=ui.book.find_child("SafeExit",true,false)
	verify(b!=null and not b.disabled,"exit on node")
	await snap("safe-exit")
	if b:
		click(ui.book.get_global_transform_with_canvas().affine_inverse()*(b.get_global_transform_with_canvas()*(b.size*.5)))
		await process_frame
	verify(g.s.stage=="report" and g.act("camp") and g.act("launch") and not g.boss_cleared(boss),"click and restart")
	print("FIELD_SIGNALS_DONE failures=",errors)
	fixture.release()
	quit(errors)
