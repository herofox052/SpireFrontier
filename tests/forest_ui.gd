extends SceneTree
var ui
var out
var failures=0
func _initialize():call_deferred("test")
func snap(n):
	await create_timer(.67).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n+".png"))
	print("SNAP ",n)
func atlas():
	return ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
func test():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	ui.g.rng.seed=307
	ui.act("launch")
	await snap("forest-start")
	var layout=ui.s.layout
	var idx=0
	for i in layout.nodes.size():
		if layout.biomes[i]==4 and layout.nodes[i][3]=="normal":idx=i
	ui.s.pos=idx
	ui.render()
	var m=atlas()
	m.frame(false)
	m.select(idx)
	await snap("forest-pool")
	ui.s.pos=3
	ui.render()
	m=atlas()
	m.frame(false)
	m.select(3)
	var center=ui.g.encounter_rates(ui.g.encounter_pool(3))
	var expected=ui.g.region().pools.weak+ui.g.region().pools.normal
	if center.size()!=6 or not expected.all(func(id):return center.has(id)):failures+=1
	await snap("forest-center")
	for i in layout.nodes.size():
		if layout.surges[i]>0:idx=i
	if layout.surges[idx]==0:
		# Stable marker fixture, including on maps without a natural outlier.
		layout.surges[idx]=60
	ui.s.pos=ui.g.Route.sight(layout,idx).keys()[1]
	ui.render()
	m=atlas()
	m.frame(false)
	m.select(idx)
	if "倍" in m.summary.text or "强敌" not in m.summary.text:failures+=1
	await snap("forest-surge")
	ui.s.pos=0
	layout.sight=100
	ui.render()
	m=atlas()
	m.frame(true)
	for i in layout.nodes.size():
		var p=m.screen(i)
		if not Rect2(0,0,1440,660).has_point(p):
			failures+=1
			printerr("FAIL ",i)
	await snap("forest-revealed")
	var echo=layout.nodes.find_custom(func(n):return n[3]=="echo")
	ui.s.pos=echo
	ui.s.pos=ui.g.neighbors()[0]
	ui.act("move",echo)
	var original=ui.s.event_id
	for i in ui.g.region().events.size():
		ui.s.event_id=i
		ui.render()
		await snap("story17-"+str(i))
		var display=ui.book.find_child("DefaultEventLayout",true,false)
		if not display or not display.get_node("Portrait").texture or display.get_node("VBoxContainer/OptionsContainer").get_child_count()!=2:failures+=1
		for j in 2:
			var b=ui.book.find_child("EventChoice"+str(j),true,false)
			if not b or not b.text.contains(ui.g.region().events[i].choices[j].label):failures+=1
	ui.s.event_id=original
	ui.render()
	await snap("mentor-event")
	ui.book.find_child("EventChoice0",true,false).pressed.emit()
	if ui.s.offers[0].size()!=3:failures+=1
	await snap("mentor-offer")
	ui.act("pass")
	ui.s.pos=0
	ui.g.fight("widow","normal")
	ui.render()
	await snap("forest-preview")
	fixture.release()
	print("FOREST_UI_DONE failures=",failures)
	quit(1 if failures else 0)
