extends SceneTree
var launches=[]
var failed=0
var writes=0
var reads=0
func check(ok,label):
	if not ok:
		failed+=1
		printerr("FAIL ",label)
func _initialize():call_deferred("test")
func test():
	var args=OS.get_cmdline_user_args()
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	var ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.sheet=FileAccess.get_file_as_string(args[0])
	ui.embedded=true
	# Exercise the real read/write gates, including a corrupt campaign file.
	ui.demo_test=false
	ui.lantern.developer=true
	ui.read_save=func():
		reads+=1
		return "{invalid"
	ui.write_save=func(data):
		writes+=1
		return true
	ui.launch_engine=func(payload):launches.append(JSON.parse_string(payload))
	root.add_child(ui)
	var before=ui.s.duplicate(true)
	var l=ui.lantern
	l.begin()
	check(l.mode=="index" and reads==0 and ui.fatal=="","isolated menu despite corrupt campaign")
	var path=ui.book.get_node_or_null("CapturePath")
	check(path is LineEdit and not path.editable and path.selecting_enabled and path.text==ProjectSettings.globalize_path(l.CAPTURES),"copyable capture path without external launch")
	ui.checkpoint()
	check(writes==0,"no save during developer session")
	for i in 5:
		l.segment(l.CLIPS[i])
		var old=l.stage
		check(is_equal_approx(old.t,l.CLIPS[i]),"clip %s"%i)
		l.segment(l.CLIPS[i])
		old.reached.emit()
		old.finished.emit()
		check(l.mode=="intro" and not is_instance_valid(l.pick) and launches.is_empty(),"stale signals")
		l.pause_clip()
		l.rate()
		l.rate()
		l.step(.041667)
		var t=l.stage.t
		l.stage._process(.1)
		check(is_equal_approx(l.stage.t,t) and l.stage.rate==.25,"pause and step")
		old=l.stage
		l.index()
		old.finished.emit()
		check(l.mode=="index" and launches.is_empty(),"return on last frame")
		await process_frame
	l.developer=false
	l.segment(0.)
	await process_frame
	var s=l.stage
	if args.size()>4:
		s.manual=true
		var movie=args[4]=="movie"
		var video
		if movie:
			s.reached.emit()
			video=FileAccess.open(args[1].path_join("frames.rgba"),FileAccess.WRITE)
		var frames=range(529) if movie else [1.66,4.25,6.,8.79,9.4,10.23,13.8,16.65,18.5,20.]
		for i in frames:
			s.t=i/24. if movie else i
			s.wind=s.t
			if movie:l.pick.visible=s.t>=8.55 and s.t<=9.
			s.queue_redraw()
			await RenderingServer.frame_post_draw
			var frame=root.get_texture().get_image()
			if movie:
				frame.convert(Image.FORMAT_RGBA8)
				video.store_buffer(frame.get_data())
			else:frame.save_png(args[1].path_join("take%s.png"%str(i)))
		if movie:video.close()
		s.manual=false
	s.t=8.79
	s._process(.02)
	s._process(1.)
	check(s.waiting and s.t==8.8 and launches.is_empty(),"wait at the lantern")
	l.light()
	check(not s.waiting,"light")
	s.t=21.99
	s._process(.05)
	await process_frame
	check(launches.size()==1 and launches[0].encounter=="SfLampFight" and launches[0].deck.size()==22,"native request")
	l.board(0,0,0)
	l.buttons[3].pressed.emit()
	check(l.read_order()==1,"crash")
	l.board(1,1,1)
	l.board(2,1,2)
	l.swallow()
	l.board(3,1,0)
	l.choose(3)
	check(l.order==0,"low water")
	l.choose(1)
	check(l.read_order()==1,"guns")
	l.board(3,0,3)
	l.choose(1)
	check(l.order==0,"empty")
	l.choose(3)
	check(l.read_order()==3,"reverse")
	ui.engine_return(JSON.stringify({"win":true,"hp":45,"key":l.key}))
	check(l.mode=="result" and l.win,"victory")
	l.fight()
	ui.engine_return(JSON.stringify({"retry":true}))
	check(l.mode=="result" and not l.win,"abandon")
	l.leave()
	check(ui.s==before and not ui.opened and reads==0 and writes==0,"no campaign edits")
	ui.queue_free()
	await process_frame
	await process_frame
	print("LANTERN completed failures=",failed)
	quit(failed)
