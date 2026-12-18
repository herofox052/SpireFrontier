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
	var a=g.Chronicle
	g.s.quest="done"
	g.s.crew.append(a.I)
	g.s.rep[a.N]=80
	g.s.rep[a.I]=120
	for k in a.PEOPLE:a.draw(g,k)
	ui.visit(a.N)
	await snap("speaker")
	click(Vector2(1120,339))
	await process_frame
	verify(ui.tab=="journal" and ui.diary.section==0,"talk to journal")
	await snap("main")
	click(Vector2(1150,661))
	await process_frame
	verify(a.N in g.s.taking,"sign chapter")
	click(Vector2(761,112))
	await process_frame
	verify(ui.diary.section==1,"side tab")
	await snap("side")
	click(Vector2(1140,655))
	await process_frame
	verify(a.I in g.s.taking,"both stories")
	click(Vector2(969,110))
	await process_frame
	verify(ui.diary.section==2,"commission tab")
	await snap("board")
	click(Vector2(1189,650))
	await process_frame
	verify(g.s.contracts.size()==1,"sign job")
	ui.diary.open(3,a.I)
	await snap("ranks")
	ui.diary.page(1)
	await snap("legion")
	click(Vector2(1241,245))
	await process_frame
	verify(g.s.charm,"amulet")
	ui.diary.select_person(a.N)
	await snap("tides")
	click(Vector2(1207,320))
	await process_frame
	verify(g.s.bless=="neows_talisman","blessing")
	ui.go("")
	ui.act("launch")
	await snap("markers")
	ui.act("move",2)
	ui.act("pass")
	await snap("inspect")
	click(Vector2(696,666))
	await process_frame
	verify(a.N in g.s.found,"collect proof")
	ui.go("bag")
	click(Vector2(1200,101))
	await process_frame
	verify(ui.tab=="locker","safe box")
	click(Vector2(322,305))
	await process_frame
	verify(g.s.safe.size()==1,"deposit")
	await snap("locker")
	ui.go("")
	ui.act("move",0)
	ui.act("exit")
	ui.act("camp")
	ui.diary.open(0)
	click(Vector2(1180,650))
	await process_frame
	verify(g.s.tales[a.N]==1 and ui.diary.closing,"hand in")
	await snap("turnin")
	print("CHRONICLE_UI_DONE failures=",errors)
	fixture.release()
	quit(int(errors>0))
