extends SceneTree

var failures=0
var ui
var out
func _initialize():call_deferred("run")
func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func open():
	return is_instance_valid(ui.arrival) and ui.arrival.visible
func settle():
	await process_frame
	await process_frame
func snapshot(label):
	if DisplayServer.get_name()=="headless":return
	await create_timer(.7).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("welcome-"+label+".png"))

func run():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	var g=ui.g
	var old=g.s.duplicate(true)
	old.crew.append_array(["铁甲战士","静默猎手"])
	check(g.restore(JSON.stringify(old)) and not g.s.has("arrivals"),"legacy roster")
	g.fresh()
	check(g.act("launch"),"start rescue")
	g.s.stage="rescue"
	g.s.stranger="铁甲战士"
	g.s.quest="talk"
	check(g.act("recruit") and g.s.arrivals==["铁甲战士"],"real recruitment")
	await settle()
	check(not open(),"no field reveal")
	check(g.restore(JSON.stringify(g.s)) and g.act("abandon"),"rescue persisted")
	ui.render()
	await settle()
	check(not open(),"no reveal on report")
	ui.act("camp")
	await settle()
	check(open() and ui.arrival.person=="铁甲战士","homecoming")
	if open():
		await snapshot("hero")
		ui.arrival.dismiss(true)
		await settle()
		check(ui.resident=="铁甲战士" and ui.district==2,"visit")
	ui.resident=""
	g.welcome("铁甲战士")
	check(not g.s.has("arrivals") and g.restore(JSON.stringify(g.s)) and not g.s.has("arrivals"),"shown once")
	ui.diary.open()
	ui.diary.closing=ui.diary.INTRO
	ui.diary.closing_for="捏奥"
	g.advances.append(["",1,2])
	g.welcome("达弗")
	ui.render()
	await settle()
	check(not open(),"level first")
	ui.accept_advances()
	await settle()
	check(not open(),"closing dialogue first")
	ui.diary.done()
	await settle()
	check(open() and ui.arrival.person=="达弗","close-out reveal")
	if open():
		await snapshot("ancient")
		ui.arrival.dismiss()
		await settle()
	for k in g.Chronicle.PEOPLE:
		if k not in g.s.crew:g.welcome(k)
	var names=g.s.arrivals.duplicate()
	for k in names:
		await settle()
		check(open() and ui.arrival.person==k,"reveal "+k)
		if not open():break
		var frame=ui.arrival.get_node("ArrivalPortrait")
		check(frame.get_child_count()>0 and frame.get_child(0).texture!=null,"portrait "+k)
		if k==ui.Camp.SMITH:await snapshot("smith")
		ui.arrival.dismiss()
	await settle()
	check(not open() and not g.s.has("arrivals") and names.size()==15,"queue drained")
	print("ARRIVAL_UI roster=",g.s.crew.size()," failures=",failures)
	fixture.release()
	quit(int(failures>0))
