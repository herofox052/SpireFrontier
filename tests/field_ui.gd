extends SceneTree
var ui
var out
var failures=0
func _initialize():call_deferred("test")
func verify(ok,msg):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func snap(n):
	await create_timer(.53).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n+".png"))
	print("SNAP ",n)
func mouse(pos,down=null):
	var a
	if down==null:
		a=InputEventMouseMotion.new()
	else:
		a=InputEventMouseButton.new()
		a.pressed=down
		a.button_index=MOUSE_BUTTON_LEFT
	a.position=ui.book.get_global_transform_with_canvas()*pos
	root.push_input(a,true)
func click(pos):
	mouse(pos)
	mouse(pos,true)
	mouse(pos,false)
func test():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	for z in 4:
		ui.change_zone(z)
		await snap("zone"+str(z))
	ui.change_zone(0)
	await create_timer(.5).timeout
	click(Vector2(260,260))
	verify(ui.tab=="shop" and ui.building==0,"workshop hit")
	ui.go("")
	await create_timer(.28).timeout
	click(Vector2(750,442))
	verify(ui.tab=="repair","repair hotspot")
	ui.go("")
	ui.s.crew.append_array(ui.g.region().npc)
	ui.change_zone(2)
	await snap("zonefull")
	ui.g.fresh()
	ui.g.rng.seed=307
	ui.act("launch")
	await snap("routes")
	var atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	verify(atlas.known.size()==19,"fog")
	atlas.frame(true)
	verify(atlas.locate(atlas.screen(8))==-1,"hidden hit test")
	atlas.select(8)
	verify(atlas.hover==-1 and not is_instance_valid(atlas.scout),"no hidden scout")
	atlas.frame(false)
	mouse(atlas.screen(1)+atlas.position)
	verify(atlas.hover==1 and is_instance_valid(atlas.scout),"pool hover")
	mouse(Vector2(800,420),true)
	mouse(Vector2(873,479))
	mouse(Vector2(873,479),false)
	var pan=ui.camera
	verify(pan!=Vector2(720,405),"pan")
	ui.zoom=1.23
	ui.act("move",2)
	ui.s.floor=["PommelStrike:3+","vajra:2","anchor:1","block_potion"]
	ui.render()
	await snap("capacity")
	click(Vector2(610,286))
	verify(ui.s.floor.size()==3 and ui.g.occupied()==4,"one click")
	await process_frame
	click(Vector2(884,679))
	verify(ui.s.floor.is_empty() and ui.g.occupied()==13,"take all")
	ui.act("pass")
	await snap("steady")
	verify(ui.camera==pan and ui.zoom==1.23,"no recenter after pickup")
	ui.go("field_deck")
	ui.go("")
	verify(ui.camera==pan and ui.zoom==1.23,"no recenter after deck")
	ui.act("move",3)
	ui.s.enemy.hp=1
	ui.act("use",1)
	ui.act("pass")
	verify(ui.s.stage=="map" and ui.camera==pan and ui.zoom==1.23,"no recenter after battle")
	print("FIELD_UI_DONE failures=",failures)
	fixture.release()
	quit(1 if failures else 0)
