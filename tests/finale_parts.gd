extends SceneTree
# Same state shape that the native fight and its replicas send to a portrait.
const Actor=preload("res://SpireFrontier/demo/finale_actor.gd")
var failures=0

func test(ok,note):
	if not ok:
		failures+=1
		printerr("PARTS_FAIL ",note)

func check_frame(actor,id,turn,choice,data,slots):
	actor.form(id)
	actor.sync(turn,choice,data)
	actor.show_meters(null,turn,choice)
	var meters=actor.meters
	test(meters.boxes.keys()==slots,"bars on "+str(id)+" turn "+str(turn))
	test(meters.rows.size()==slots.size(),"removed health cannot reappear")
	test(actor.zones().keys()==slots,"bars and hit regions match")
	for slot in slots:
		if meters.boxes.has(slot):
			var position=meters.get_global_transform_with_canvas()*meters.boxes[slot].get_center()
			test(actor.aim_at(position)==slot,"meter targets part "+str(id)+"/"+str(slot))

func setup(id):
	var actor=Actor.new()
	root.add_child(actor)
	actor.form(id)
	return actor

func _initialize():
	call_deferred("run")
func run():
	var a=setup(0)
	check_frame(a,0,1,0,[54,48,0,0],[0,1])
	check_frame(a,0,1,1,[54,42,0,0],[0,1])
	test(a.meters.rows[1].hp==42 and a.meters.rows[1].trail==48 and a.meters.rows[0].hp==54,"right antler only")
	check_frame(a,0,1,1,[54,0,0,0],[0])
	check_frame(a,0,2,0,[0,0,1,1],[])
	check_frame(a,0,3,0,[54,48,0,2],[0,1])
	a.free()
	a=setup(2)
	check_frame(a,2,1,0,[63,46,57,0,0,0,0],[0,1,2])
	check_frame(a,2,2,0,[0,46,57,3,0,3,1],[1,2])
	check_frame(a,2,4,0,[21,46,57,2,2,4,3],[2])
	a.free()
	a=setup(3)
	check_frame(a,3,2,4,[0,0,46,0,1,17,13,70],[0,1,2])
	test(a.meters.active==1 and a.meters.rows[1].hp==13 and a.meters.rows[0].name!=a.meters.rows[1].name,"distinct ruins and blue star")
	check_frame(a,3,3,0,[0,0,46,1,2,0,13,70],[1,2])
	check_frame(a,3,4,0,[0,0,0,7,0,0,0,0],[])
	a.free()
	a=setup(4)
	check_frame(a,4,2,0,[45,30,0,1,1,0],[1])
	check_frame(a,4,4,0,[45,30,0,3,-1,0],[])
	a.free()
	a=setup(5)
	check_frame(a,5,1,0,[40,40,0,0,0,1],[])
	check_frame(a,5,2,1,[40,40,54,1,1,0],[0,1])
	a.free()
	a=setup(6)
	check_frame(a,6,1,0,[91,91,91,91,0,0],[0,1,2,3])
	check_frame(a,6,2,0,[0,91,88,91,1,0],[1,2,3])
	check_frame(a,6,3,0,[0,91,88,91,1,1],[])
	a.free()
	a=setup(11)
	check_frame(a,11,1,2,[0,0,18,112,0],[2])
	test(a.meters.rows[0].hp==94,"rivet")
	check_frame(a,11,2,0,[1,0,112,112,0],[])
	a.free()
	a=setup(14)
	check_frame(a,14,1,1,[0,1,1,0,0,0,109],[1])
	test(a.meters.rows[0].hp==109,"real block")
	check_frame(a,14,2,1,[2,2,1,13,0,0,0],[1])
	test(a.meters.rows[0].hp==105,"prototype")
	a.free()
	await artwork()
	print("FINALE_PARTS_DONE failures=",failures)
	quit(1 if failures else 0)

func artwork():
	var fx=preload("res://SpireFrontier/demo/finale_fx.gd").new()
	root.add_child(fx)
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei"])
	fx.font=font
	fx.set_process(false)
	var ids=[3,1,4,0,6,7,2,5]
	for i in 4:
		var a=fx.DOORS[ids[i*2]]
		var b=fx.DOORS[ids[i*2+1]]
		fx.durability=PackedInt32Array([34,82,82])
		fx.present("风暴图纸","",["攻击建筑师","撕毁"+a+"图纸","撕毁"+b+"图纸"],1,2+i*2,16)
		test(fx.plan_at(Vector2(615,411))==1 and fx.plan_at(Vector2(793,411))==2,"page targets")
		await paint(fx,"plans"+str(i))
		fx.present("风暴图纸",b+"图纸已固定，无法撕毁。",["攻击建筑师"],0,2+i*2,16)
		test(fx.plan_at(Vector2(793,411))==-1,"pinned diagram")
	fx.durability=PackedInt32Array([72,72])
	fx.present("施工 · 孵化","",["攻击建筑师","攻击虫茧"],1,9,16)
	await paint(fx,"hatch")
	fx.durability=PackedInt32Array([48,66])
	fx.present("校订 · 砌墙","",["继续攻击建筑师"],0,10,16)
	await paint(fx,"prison")
	fx.durability=PackedInt32Array(ids)
	var options=ids.map(func(i):return "抹去"+fx.DOORS[i]+"之门")
	fx.present("拆除","",options,0,11,17)
	await paint(fx,"doors")
	test(fx.original[0]=="星界坟场" and fx.door_at(fx.door_center(0))==0,"captain order")
	options.remove_at(0)
	fx.present("拆除","",options,0,12,17)
	test(fx.door_at(fx.door_center(0))==-1 and fx.door_at(fx.door_center(1))==0,"erasure preserves positions")
	fx.reset()
	fx.present("拆除","",options,0,12,17)
	test(fx.original[0]=="星界坟场" and fx.door_at(fx.door_center(1))==0,"join in progress")
	fx.free()

func paint(fx,mark):
	fx.t+=1.25
	fx.queue_redraw()
	await process_frame
	var args=OS.get_cmdline_user_args()
	if args.size()>4 and args[4]=="image":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[1].path_join("props-"+mark+".png"))
