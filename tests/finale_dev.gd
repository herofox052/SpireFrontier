extends SceneTree
var launched=[]
var reads=0
var writes=0
var failures=0

func check(ok,msg):
	if ok:return
	failures+=1
	printerr("FINAL_DEV_FAIL ",msg)

func _initialize():call_deferred("simulate")
func simulate():
	var args=OS.get_cmdline_user_args()
	var fixture
	if args.size()>3:
		fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
		fixture.mount(args[2],args[3])
	var v=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	v.sheet=FileAccess.get_file_as_string(args[0])
	v.embedded=true
	v.finale_dev.developer=true
	v.can_open=func():return true
	v.read_save=func():
		reads+=1
		return "{invalid"
	v.write_save=func(_data):
		writes+=1
		return true
	v.backup_save=v.write_save
	v.launch_engine=func(payload):launched.append(v.g.integers(JSON.parse_string(payload)))
	root.add_child(v)
	var dev=v.finale_dev
	check(dev.requested(["--sf-fight=0"])==0 and dev.requested(["--sf-fight=16"])==16,"CLI range")
	check(dev.requested(["--sf-fight=17"])==-1 and dev.requested(["--sf-fight=none"])==-1,"reject invalid CLI")
	dev.begin()
	check(dev.menu and reads==0 and v.fatal=="","no campaign read")
	dev.browse_stories()
	check(v.finale.mode=="memory" and v.book.has_node("KeyMemory"),"replay lost traveller")
	v.finale.close_memory()
	if args.size()>4 and args[4]=="image":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[1].path_join("sfFinaleMenu.png"))
	for i in 17:
		var b=v.book.get_node_or_null("FinaleTrial"+str(i))
		check(is_instance_valid(b),"menu entry "+str(i))
		if not b:break
		b.mouse_entered.emit()
		check(dev.title.text==dev.name_for(i) and dev.preview.texture!=null,"portrait")
		b.pressed.emit()
		if i<8:
			var past=v.finale
			check(past.mode=="story" and v.book.get_node_or_null("HiddenStory")!=null,"story "+str(i))
			past.back()
			check(dev.menu,"cancel history")
			dev.choose(i)
			past.fight_hidden()
		else:
			var f=v.finale
			check(f.mode=="climb","gate intro "+str(i))
			f.back()
			check(dev.menu,"cancellation returns to selection")
			dev.choose(i)
			var old=f.stage
			f.replay()
			f.skip(old)
			check(f.stage!=old and f.mode=="climb","replay ignores stale launch")
			var scene=f.stage
			scene.set_process(false)
			for n in 160:
				scene._process(.065)
				if scene.waiting:break
			check(scene.waiting and is_instance_valid(f.point),"wait for gesture "+str(i))
			check(f.point.text==f.PROMPTS[i-8],"unique prompt "+str(i))
			if i==10:check(scene.relics.size()==v.s.relics.size(),"coffin reflects every equipped relic")
			await still(args,scene,i,"before")
			f.point.pressed.emit()
			check(not scene.waiting,"gesture "+str(i))
			for n in 230:
				scene._process(.065)
				if n==17 or n==52 or (i==9 and n in [80,177]) or (i==11 and n in [38,64,89,125]) or (i==16 and n in [38,73]):await still(args,scene,i,str(n))
				if scene.closed:break
			check(scene.closed,"auto-complete "+str(i))
			f.skip(scene)
		await process_frame
		await process_frame
		check(launched.size()==i+1,"native launch "+str(i))
		if launched.size()!=i+1:break
		var req=launched.back()
		check(req.encounter==(dev.F.wild_id(i) if i<8 else dev.F.gate_id(i-8)),"native ID "+str(i))
		check(req.hp==dev.HEALTH and req.deck.size()==18 and req.relics.size()==10 and req.potions.size()==4,"late kit")
		check(v.g.worn_count(3)==3 and v.g.worn_count(2)==4,"late gear limits")
		check(v.s.relics.all(v.g.valid_relic) and v.s.deck.all(v.g.valid_card),"legal deck and equipment")
		check(req.percent==100 and v.inside_engine,"unscaled trial")
		v.checkpoint()
		var win=i%2==0 or i in [3,7]
		v.engine_return(JSON.stringify({"key":req.key,"hp":34 if win else 0,"win":win,"used":[],"growth":0,"hunt":0}))
		if i in [3,7] and win:
			check(v.finale.mode=="farewell" and v.book.has_node("FarewellWords"),"hidden boss farewell")
			v.finale.close_memory()
		if i==16:
			check(v.finale.mode=="ending","ninth door")
			v.finale.extract()
		check(dev.menu and not v.inside_engine,"returned to trial selection")
		await process_frame
	v.checkpoint()
	v.reset_profile()
	check(writes==0 and reads==0,"isolated save")
	v.queue_free()
	await process_frame
	if fixture:fixture.release()
	print("FINALE_DEV_DONE launched=",launched.size()," failures=",failures)
	quit(1 if failures else 0)

func still(args,scene,i,mark):
	scene.queue_redraw()
	await process_frame
	if args.size()>4 and args[4]=="image":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[1].path_join("gate-%d-%s.png"%[i,mark]))
