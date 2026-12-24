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
	check_frame(a,0,1,0,[243,216,0,0],[0,1])
	check_frame(a,0,1,1,[243,188,0,0],[0,1])
	test(a.meters.rows[1].hp==188 and a.meters.rows[1].trail==216 and a.meters.rows[0].hp==243,"right antler only")
	check_frame(a,0,1,1,[243,0,0,0],[0])
	check_frame(a,0,2,0,[0,0,1,1],[])
	check_frame(a,0,3,0,[243,216,0,2],[0,1])
	a.free()
	a=setup(2)
	check_frame(a,2,1,0,[276,202,251,0,0,0,0],[0,1,2])
	check_frame(a,2,1,0,[92,202,251,0,0,0,0],[0,1,2])
	test(a.meters.rows[0].hp==92 and a.meters.rows[0].max==276,"one surviving skeleton")
	check_frame(a,2,2,0,[0,202,251,3,0,3,1],[1,2])
	check_frame(a,2,4,0,[92,202,251,2,2,4,3],[2])
	a.free()
	a=setup(3)
	check_frame(a,3,2,4,[0,0,207,0,1,82,64,315],[0,1,2])
	test(a.meters.active==1 and a.meters.rows[1].hp==64 and a.meters.rows[1].max==108 and a.meters.rows[0].name!=a.meters.rows[1].name,"distinct ruins and blue star")
	check_frame(a,3,3,0,[0,0,207,1,2,0,64,315],[1,2])
	check_frame(a,3,4,0,[0,0,0,7,0,0,0,0],[])
	a.free()
	a=setup(4)
	check_frame(a,4,2,0,[189,126,0,1,1,0],[1])
	test(a.meters.rows[0].hp==126 and a.meters.rows[0].max==189,"surviving organ")
	check_frame(a,4,4,0,[189,126,0,3,-1,0],[])
	a.free()
	a=setup(5)
	check_frame(a,5,1,0,[176,176,238,0,0,0],[0,1,2])
	test(a.meters.rows[0].max==176 and a.meters.rows[2].max==238,"mirror and hourglass")
	check_frame(a,5,1,0,[176,176,0,0,0,1],[])
	check_frame(a,5,2,1,[176,176,238,1,1,0],[0,1])
	a.free()
	a=setup(6)
	check_frame(a,6,1,0,[364,364,364,364,0,0],[0,1,2,3])
	check_frame(a,6,2,0,[0,364,352,364,1,0],[1,2,3])
	test(a.meters.rows[1].hp==352 and a.meters.rows[1].max==364,"production line")
	check_frame(a,6,3,0,[0,364,352,364,1,1],[])
	a.free()
	a=setup(8)
	check_frame(a,8,2,1,[0,0,1,1,2,1,-1],[1])
	test(a.meters.rows[0].hp==1 and a.meters.rows[0].max==2,"hunter flag counts hits")
	a.free()
	a=setup(11)
	for j in 3:
		var hp=[504,617,729][j]
		check_frame(a,11,j+1,2,[0,j,hp-1,hp,0,0,0,j+3,-1],[2])
		test(a.meters.rows[0].hp==1 and a.meters.rows[0].max==hp,"rivet threshold "+str(j))
		check_frame(a,11,j+1,2,[0,j,hp,hp,0,1,0,j+3,-1],[])
	a.free()
	a=setup(13)
	check_frame(a,13,1,0,[4,1,0,0,0,4,0,-1],[0,1])
	test(a.meters.rows[0].hp==2 and a.meters.rows[1].hp==1,"swordsman counts hits")
	a.free()
	a=setup(14)
	check_frame(a,14,2,1,[0,1,1,0,0,0,396,-1,423,531],[1])
	test(a.meters.rows[0].hp==396 and a.meters.rows[0].max==423,"real block")
	check_frame(a,14,2,1,[0,1,1,0,1,1,0,-1,423,531],[])
	check_frame(a,14,4,1,[2,2,1,530,0,0,0,-1,423,531],[1])
	test(a.meters.rows[0].hp==1 and a.meters.rows[0].max==531,"prototype")
	check_frame(a,14,4,1,[2,2,1,531,0,1,0,-1,423,531],[])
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
		fx.durability=PackedInt32Array([156,377,377])
		fx.present("风暴图纸","",["攻击建筑师","撕毁"+a+"图纸","撕毁"+b+"图纸"],1,2+i*2,16)
		test(fx.plan_at(fx.ORIGIN+Vector2(-89,-18))==1 and fx.plan_at(fx.ORIGIN+Vector2(89,-18))==2,"page targets")
		await paint(fx,"plans"+str(i))
		fx.present("风暴图纸",b+"图纸已固定，无法撕毁。",["攻击建筑师"],0,2+i*2,16)
		test(fx.plan_at(fx.ORIGIN+Vector2(89,-18))==-1,"pinned diagram")
	fx.durability=PackedInt32Array([330,330])
	fx.present("施工 · 孵化","",["攻击建筑师","攻击虫茧"],1,9,16)
	await paint(fx,"hatch")
	fx.durability=PackedInt32Array([221,304])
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
