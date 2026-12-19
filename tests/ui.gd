extends SceneTree
var ui
var out=""
var fixture
func _initialize():
	call_deferred("test")

func snap(label):
	await create_timer(.43).timeout
	if out!="" and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(label+".png"))
	print("UI ",label," ",ui.s.stage)

func press(part):
	for node in ui.book.find_children("*","Button",true,false):
		if node is Button and node.text.contains(part) and not node.disabled:
			node.pressed.emit()
			return
	printerr("UI button not found ",part)
	quit(1)

func travel(index):
	for n in ui.book.get_children():
		if not n.has_method("locate"):continue
		var pos=n.get_global_transform_with_canvas()*n.screen(index)
		var motion=InputEventMouseMotion.new()
		motion.position=pos
		root.push_input(motion,true)
		for flag in [true,false]:
			var ev=InputEventMouseButton.new()
			ev.position=pos
			ev.button_index=MOUSE_BUTTON_LEFT
			ev.pressed=flag
			root.push_input(ev,true)
		return
	quit(1)
func pointer_click(part):
	for n in ui.book.get_children():
		if n is Button and n.text.contains(part):
			var pos=n.get_global_transform_with_canvas()*(n.size*.5)
			var motion=InputEventMouseMotion.new()
			motion.position=pos
			root.push_input(motion,true)
			for flag in [true,false]:
				var ev=InputEventMouseButton.new()
				ev.position=pos
				ev.button_index=MOUSE_BUTTON_LEFT
				ev.pressed=flag
				root.push_input(ev,true)
			return
	printerr("Missing click target ",part)
	quit(1)

func test():
	var args=OS.get_cmdline_user_args()
	if args.size()>1:out=args[1]
	if args.size()>2:
		fixture=load(get_script().resource_path.get_base_dir().path_join("installed.gd")).new()
		if not fixture.mount(args[2],args[3] if args.size()>3 else ""):
			printerr("Cannot mount installed game")
			quit(1)
			return
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	if args.size()>2:
		print("Mounted resources ",ui.texture(ui.MAP+"chest.tres")!=null," ",ui.texture(ui.g.region().paper)!=null," ",ui.texture(ui.g.region().back)!=null)
	if ui.fatal:
		printerr(ui.fatal)
		quit(1)
		return
	ui.g.rng.seed=21
	await snap("camp")
	for tab in ["deck","stash","crew","help","net","bag"]:
		ui.go(tab)
		await snap(tab)
	for i in 5:
		ui.open_work(i)
		if i==1 and ui.g.act("print","PommelStrike:0"):
			printerr("obsolete card crafting")
			quit(1)
			return
		await snap("shop"+str(i))
	ui.visit("捏奥")
	press("学习力量")
	await snap("lessons")
	press("打击")
	if ui.s.stash.size()!=13:
		printerr("no lesson")
		quit(1)
		return
	ui.go("")
	ui.change_zone(4)
	press("进入密林")
	await snap("map")
	travel(1)
	await create_timer(.64).timeout
	if ui.s.stage!="battle":
		printerr("Map node did not accept the click")
		quit(1)
		return
	await snap("battle")
	var h=ui.s.party[0]
	ui.go("route")
	await snap("route")
	press("返回战斗")
	await process_frame
	h.hand.push_front("Neutralize:0")
	ui.render()
	await create_timer(.34).timeout
	pointer_click("中和")
	await process_frame
	if ui.s.enemy.weak==0:
		printerr("Hand input failed")
		quit(1)
		return
	h.hand.push_front("DaggerThrow:1")
	ui.act("play",0)
	await snap("choose")
	ui.act("choose",0)
	ui.act("end")
	ui.go("bag")
	if h.hp<ui.g.maxhp():ui.act("use",0)
	ui.go("")
	if ui.s.stage=="battle":
		ui.s.enemy.hp=1
		ui.act("use",ui.s.bag.find("fire_potion"))
	await snap("loot")
	if ui.s.offers.size():ui.act("reward",0)
	ui.act("take",0)
	ui.act("pass")
	travel(0)
	await create_timer(.4).timeout
	travel(2)
	await create_timer(.4).timeout
	ui.act("search_cache")
	ui.act("pass")
	travel(5)
	await create_timer(.4).timeout
	await snap("outpost")
	if ui.s.stage!="map":quit(1);return
	travel(2)
	await create_timer(.4).timeout
	travel(0)
	await create_timer(.4).timeout
	await snap("evac")
	press("安全撤离")
	await snap("report")
	press("回到月栖营地")
	if ui.s.crew.size()!=1 or ui.s.stage!="camp":
		quit(1)
		return
	ui.act("launch")
	ui.s.pos=8
	ui.g.fight("kin_priest","boss")
	ui.s.party[0].hand=["Aggression:3+","DemonForm:2","BladeDance:1","PommelStrike:0","DeadlyPoison:0"]
	ui.render()
	await snap("kin")
	ui.s.pos=12
	ui.g.fight("ceremonial_beast","boss")
	ui.render()
	await snap("ritual")
	if fixture:fixture.release()
	print("UI_OK")
	quit()
