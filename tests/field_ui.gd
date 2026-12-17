extends SceneTree
var ui
var out
var failures=0
func _initialize():call_deferred("test")
func verify(ok,msg):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func snap(n):
	await create_timer(.53).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n+".png"))
	print("SNAP ",n)
func mouse(pos,down=null):
	var a
	if down==null:
		a=InputEventMouseMotion.new()
	else:
		a=InputEventMouseButton.new()
		a.pressed=down
		a.button_index=MOUSE_BUTTON_LEFT
	a.position=ui.book.get_global_transform_with_canvas()*pos
	root.push_input(a,true)
func click(pos):
	mouse(pos)
	mouse(pos,true)
	mouse(pos,false)
func test():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	for z in 5:
		ui.change_zone(z)
		await snap("zone"+str(z))
	click(Vector2(226,405))
	await create_timer(.5).timeout
	verify(ui.district==0,"overview entry")
	click(Vector2(300,355))
	verify(ui.tab=="shop" and ui.building==0,"workshop hit")
	ui.go("")
	await create_timer(.28).timeout
	click(Vector2(720,391))
	verify(ui.tab=="repair","repair hotspot")
	ui.go("")
	ui.go("deck")
	await create_timer(.32).timeout
	click(Vector2(268,305))
	await process_frame
	verify(ui.s.deck.size()==9 and ui.s.stash.size()==5,"direct camp store")
	ui.go("stash")
	await create_timer(.32).timeout
	click(Vector2(268,305))
	await process_frame
	verify(ui.s.deck.size()==10 and ui.s.stash.size()==4,"direct camp add")
	ui.go("")
	ui.s.crew.append_array(ui.g.region().npc)
	ui.change_zone(1)
	await create_timer(.4).timeout
	click(Vector2(217,398))
	verify(ui.resident=="药师·芦苇","herbalist")
	click(Vector2(1223,415))
	verify(ui.resident=="巡林人·萨因","scout")
	click(Vector2(519,316))
	verify(ui.tab=="shop" and ui.building==3,"brewing")
	ui.go("")
	ui.change_zone(2)
	await snap("zonefull")
	click(Vector2(720,237))
	verify(ui.resident=="观者","pilgrim")
	ui.change_zone(3)
	await create_timer(.25).timeout
	click(Vector2(177,176))
	verify(ui.resident=="达弗","ancient avatar")
	ui.g.fresh()
	ui.g.rng.seed=307
	ui.act("launch")
	await snap("routes")
	var atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	verify(atlas.known.size()==19,"fog")
	atlas.frame(true)
	verify(atlas.locate(atlas.screen(8))==-1,"hidden hit test")
	atlas.select(8)
	verify(atlas.hover==-1 and not is_instance_valid(atlas.scout),"no hidden scout")
	atlas.frame(false)
	mouse(atlas.screen(1)+atlas.position)
	verify(atlas.hover==1 and is_instance_valid(atlas.scout),"pool hover")
	mouse(Vector2(800,420),true)
	mouse(Vector2(873,479))
	mouse(Vector2(873,479),false)
	var pan=ui.camera
	verify(pan!=Vector2(720,405),"pan")
	ui.zoom=1.23
	ui.act("move",2)
	ui.s.floor=["PommelStrike:0+","vajra:2","anchor:1","block_potion"]
	ui.render()
	await snap("capacity")
	click(Vector2(391,319))
	verify(ui.s.floor.size()==3 and ui.g.occupied()==4,"one click")
	for j in 3:
		await process_frame
		click(Vector2(412,317))
	verify(ui.s.floor.is_empty() and ui.g.occupied()==13,"direct reward clicks")
	ui.s.floor=["mat/stone/4","mat/stone/3","mat/essence/1"]
	ui.render()
	await process_frame
	for j in 3:
		click(Vector2(402,311))
		await process_frame
	verify(ui.s.floor.is_empty() and ui.g.occupied()==15 and ui.s.bag[6]=="mat/stone/7","merged material")
	click(Vector2(787,374))
	mouse(Vector2(858,375))
	verify(ui.pack_ui.active==6 and ui.pack_ui.pinned,"stable item selection")
	click(Vector2(1100,532))
	await process_frame
	verify(ui.s.floor==["mat/stone/7"] and ui.g.occupied()==14,"pinned discard")
	for n in ui.book.find_children("*","Button",true,false):
		verify(n.text not in ["拾取","放下","使用","全部收下","携带","带上"],"legacy inventory button")
	ui.act("pass")
	await snap("steady")
	verify(ui.camera==pan and ui.zoom==1.23,"no recenter after pickup")
	ui.go("field_deck")
	await create_timer(.35).timeout
	click(Vector2(332,302))
	await process_frame
	verify(ui.s.deck.size()==9,"field store click")
	click(Vector2(1166,296))
	await process_frame
	verify(ui.swap_from==2,"select swap")
	click(Vector2(332,305))
	await process_frame
	verify(ui.s.deck[0]=="PommelStrike:0+" and ui.g.restriction()=="","swap respects caps")
	ui.go("")
	verify(ui.camera==pan and ui.zoom==1.23,"no recenter after deck")
	ui.act("move",3)
	ui.s.enemy.hp=1
	ui.act("use",1)
	ui.act("pass")
	verify(ui.s.stage=="map" and ui.camera==pan and ui.zoom==1.23,"no recenter after battle")
	ui.g.fresh()
	ui.act("launch")
	ui.act("move",14)
	await create_timer(.35).timeout
	verify(ui.s.stage=="event","event page")
	click(Vector2(583,452))
	await process_frame
	verify(ui.s.stage in ["map","loot"],"event choice")
	print("FIELD_UI_DONE failures=",failures)
	fixture.release()
	quit(1 if failures else 0)
