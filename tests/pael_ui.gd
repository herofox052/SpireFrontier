extends SceneTree

var ui
var out
var failures=0

func _initialize():call_deferred("test")

func check(ok,msg):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)

func snap(tag):
	await create_timer(.42).timeout
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(tag+".png"))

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
	var p=g.Pael
	g.s.quest="done"
	g.s.crew.append(p.OWNER)
	ui.diary.open(3,p.OWNER,"",3)
	check(not ui.book.has_node("Choose_pael_hide") and ui.diary.reward_page==0,"only at Pael, no handbook shortcut")
	ui.visit(p.OWNER)
	await snap("pael")
	ui.book.get_node("ChooseLarva").pressed.emit()
	check(ui.tab=="journal" and ui.diary.person==p.OWNER,"direct access")
	await snap("choice")
	var key="pael_heart"
	for id in ["pael_gore","pael_hide",key]:
		ui.book.get_node("Choose_"+id).pressed.emit()
		check(p.id(g.s)==id,"selected "+id)
	check(ui.book.get_node("HatchLarva").disabled,"unripe")
	for rank in p.THRESHOLDS.size():
		g.s.pael.saved=p.THRESHOLDS[rank]
		ui.render()
		check(not ui.book.get_node("HatchLarva").disabled and g.TIERS[rank] in ui.book.get_node("HatchLarva").text,"hatch "+str(rank))
		check(ui.book.get_node("Choose_pael_gore").disabled,"no change after growth")
		if rank==1:await snap("mature")
	ui.book.get_node("HatchLarva").pressed.emit()
	check(not p.id(g.s) and key+":3" in g.s.vault,"one real relic")
	ui.book.get_node("Choose_pael_hide").pressed.emit()
	g.s.pael.saved=18
	ui.go("")
	ui.act("launch")
	p.win(g,"elite")
	ui.go("bag")
	await snap("travel")
	check(not ui.book.has_node("HatchLarva") and not ui.book.has_node("Choose_pael_hide"),"read-only bag")
	check(ui.book.has_node("PaelBag") and "20 / 24" in ui.book.get_node("PaelProgress").text,"growth includes this expedition")
	var size=0
	for item in g.s.bag:size+=g.volume(item)
	check(g.occupied()==size+1,"reserves one slot")
	ui.diary.open(3,p.OWNER,"",3)
	check(not ui.book.has_node("HatchLarva") and not ui.book.has_node("Choose_pael_hide"),"field read only")
	print("PAEL_UI_DONE failures=",failures)
	fixture.release()
	quit(int(failures>0))
