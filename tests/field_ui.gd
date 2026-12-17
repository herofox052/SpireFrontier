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
	ui.act("move",2)
	ui.s.floor=["PommelStrike:3+","vajra:2","anchor:1","block_potion"]
	ui.render()
	await snap("pack0")
	var start=Vector2(189,297)
	var o=ui.pack_ui.origin
	var u=ui.pack_ui.cell
	mouse(start,true)
	mouse(o+Vector2(.5,1)*u)
	await snap("packBad")
	mouse(o+Vector2(.5,1)*u,false)
	verify(ui.s.floor.size()==4,"conflict")
	mouse(start,true)
	mouse(o+Vector2(2.5,1)*u)
	var key=InputEventKey.new()
	key.keycode=KEY_R
	key.pressed=true
	root.push_input(key,true)
	mouse(o+Vector2(3,.5)*u)
	await snap("packDrag")
	mouse(o+Vector2(3,.5)*u,false)
	verify(ui.s.floor.size()==3 and ui.s.slots.has(5),"rotate and stow")
	await process_frame
	for xy in [Vector2(1,2),Vector2(5,2),Vector2(5.5,3.5)]:
		mouse(start,true)
		mouse(o+xy*u)
		mouse(o+xy*u,false)
		await process_frame
	verify(ui.g.occupied()==13 and ui.s.floor.is_empty(),"stow all")
	mouse(o+Vector2(.5,.5)*u,true)
	mouse(o+Vector2(2.5,2.5)*u)
	mouse(o+Vector2(2.5,2.5)*u,false)
	verify(ui.s.slots[0]==28,"reposition")
	mouse(o+Vector2(4.5,1.5)*u)
	await snap("packFull")
	mouse(o+Vector2(4.5,1.5)*u,true)
	mouse(start)
	mouse(start,false)
	verify(ui.s.floor.size()==1,"return to floor")
	print("FIELD_UI_DONE failures=",failures)
	fixture.release()
	quit(1 if failures else 0)
