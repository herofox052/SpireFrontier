extends SceneTree
var ui
var out
var sheet
var saved=""
var backup=""
var failures=0

func _initialize():call_deferred("test")

func check(ok,msg):
	if not ok:
		printerr("FAIL ",msg)
		failures+=1

func show_page(name):
	await create_timer(.40).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(name+".png"))
	print("PAGE ",name," step=",ui.tutorial.step," tab=",ui.tab," stash=",ui.s.stash.size())

func click(x,y,states=[null,true,false]):
	for down in states:
		var e=InputEventMouseMotion.new() if down==null else InputEventMouseButton.new()
		if down!=null:
			e.pressed=down
			e.button_index=MOUSE_BUTTON_LEFT
		e.position=ui.field.get_global_transform_with_canvas()*Vector2(x,y)
		root.push_input(e,true)

func make_ui():
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.sheet=sheet
	ui.embedded=true
	ui.read_save=func():return saved
	ui.write_save=func(data):
		saved=data
		return true
	root.add_child(ui)
	ui.open_game()

func test():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	sheet=FileAccess.get_file_as_string(args[0])
	make_ui()
	await show_page("neow")
	check(ui.s.quest=="offered" and ui.tutorial.step==0,"new game")
	click(1161,666)
	await show_page("intro")
	check(ui.s.quest=="search" and ui.tutorial.step==1,"accepted")
	var pending=saved
	click(175,764)
	await show_page("choose")
	check(ui.tab=="deck" and ui.tutorial.step==2,"choose")
	click(170,411)
	await show_page("fuel")
	check(ui.tab=="fusion" and ui.tutorial.step==3,"fusion")
	click(946,282)
	await create_timer(.28).timeout
	click(968,365)
	await show_page("fuse")
	check(ui.fusion==["deck/0","stash/0","stash/1"] and ui.tutorial.step==4,"materials")
	click(1101,678)
	await show_page("hearth")
	check(ui.s.deck[0]=="WanderStrike:1~i" and ui.s.stash.size()==10 and ui.s.deck.size()==22 and ui.tutorial.step==5,"promoted once")
	ui.close_game()
	ui.queue_free()
	await process_frame
	make_ui()
	await create_timer(.32).timeout
	check(ui.tutorial.step==5 and ui.s.stash.size()==10,"resume after commit")
	click(925,474)
	await create_timer(.32).timeout
	check(ui.tutorial.step==-1 and not ui.s.has("intro"),"finish")
	ui.close_game()
	ui.open_game()
	check(ui.tutorial.step==-1 and ui.s.stash.size()==10,"no repeat")
	var before=ui.s.duplicate(true)
	ui.go("help")
	await create_timer(.28).timeout
	ui.tutorial.review()
	await show_page("review")
	click(925,474)
	await create_timer(.3).timeout
	click(925,474)
	check(ui.tutorial.step==-1 and ui.s==before,"safe review")
	ui.close_game()
	ui.queue_free()
	await process_frame
	saved=pending
	make_ui()
	await create_timer(.35).timeout
	check(ui.tutorial.step==1,"resume before commit")
	click(1327,759)
	await create_timer(.3).timeout
	check(ui.tutorial.step==-1 and ui.s.stash.size()==12 and ui.s.quest=="search","skip")
	ui.change_zone(1)
	await show_page("district")
	click(105,101)
	await show_page("overview")
	check(ui.district==4 and ui.reset_allowed(),"camp corner")
	ui.s.wins=9
	ui.checkpoint()
	var previous=saved
	ui.reset_profile()
	check(ui.s.wins==9 and saved==previous and ui.notice.contains("备份失败"),"backup failure")
	ui.backup_save=func(data):
		backup=data
		return true
	ui.net.running=true
	ui.reset_profile()
	check(saved==previous and backup=="","disabled during network session")
	ui.net.running=false
	var writer=ui.write_save
	ui.write_save=func(data):return false
	ui.reset_profile()
	check(backup==previous and ui.s.wins==9 and saved==previous and ui.save_error!="","write failure")
	backup=""
	ui.write_save=writer
	ui.checkpoint()
	ui.render()
	await create_timer(.4).timeout
	click(1310,100)
	await create_timer(2.15).timeout
	check(saved==previous and backup=="","short click")
	click(1310,100,[null,true])
	await create_timer(2.36).timeout
	click(1310,100,[false])
	check(backup==previous and ui.s.wins==0 and ui.s.deck==ui.g.starter() and ui.s.stash==ui.g.reserve_gifts() and ui.s.quest=="offered" and ui.tutorial.step==0,"hold to reset")
	check(JSON.parse_string(saved).wins==0 and JSON.parse_string(saved).quest=="offered","new save persisted")
	ui.close_game()
	ui.queue_free()
	await process_frame
	make_ui()
	await create_timer(.3).timeout
	check(ui.s.quest=="offered" and ui.tutorial.step==0 and ui.s.wins==0 and ui.s.stash.size()==12,"reopen reset save")
	print("INTRO_DONE failures=",failures)
	fixture.release()
	quit(failures)
