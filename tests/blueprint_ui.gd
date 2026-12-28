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

func click(where):
	for pressed in [null,true,false]:
		var e=InputEventMouseMotion.new() if pressed==null else InputEventMouseButton.new()
		if pressed!=null:
			e.pressed=pressed
			e.button_index=MOUSE_BUTTON_LEFT
		e.position=ui.book.get_global_transform_with_canvas()*where
		root.push_input(e,true)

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
	var c=g.Chronicle
	var b=c.Blueprints
	var d=ui.diary
	g.s.quest="done"
	d.open(0)
	check(not ui.book.has_node("JournalTab4"),"unknown patrons stay hidden")
	for owner in b.OWNERS:g.s.crew.append(owner)
	ui.visit(b.OWNERS[0])
	await snap("patron")
	click(Vector2(1118,540))
	await process_frame
	check(ui.tab=="journal" and d.section==d.BLUE and d.person==b.OWNERS[0],"NPC opens own blueprints")
	check(d.entry_list().size()==1,"first slot at recruitment")
	await snap("one")
	click(Vector2(1190,656))
	await process_frame
	check(b.active(g.s,d.selected) and g.s.contracts.is_empty(),"accept separately")
	check(ui.book.has_node("CancelBlueprint"),"cancel available")
	click(Vector2(1190,656))
	await process_frame
	check(not b.active(g.s,d.selected) and ui.book.has_node("TakeBlueprint"),"release slot")
	d.open(2,c.N)
	await process_frame
	click(ui.book.get_node("JournalTab4").get_rect().get_center())
	await process_frame
	check(d.section==d.BLUE,"journal entry")
	click(Vector2(446,219))
	await process_frame
	check(d.person==b.OWNERS[1],"switch blueprints patron")
	for owner in b.OWNERS:
		for rank in [14,28]:
			g.s.rep[owner]=c.XP[rank]
			d.open(d.BLUE,owner)
			check(d.entry_list().size()==b.capacity(g,owner),"slots "+owner+str(rank))
			check("蓝图委托" in d.unlocks(owner,rank)[1],"unlock note "+owner)
		for row in b.offers(g,owner):
			d.choose(row.plan)
			await process_frame
			var goal=ui.book.get_node("PlanObjective").text
			check(g.world.maps[row.map].title in goal and ui.display_name_of(g.world.monsters[row.enemy][0]) in goal,"target shown "+row.plan)
			check(ui.display_name_of(g.plan_name(row.plan)) in ui.book.get_node("PlanReward").text,"drop shown "+row.plan)
			for region in b.maps(owner):check(g.world.maps[region].title in ui.book.get_node("PlanRegions").text,"territory "+region)
			for tag in ["PlanObjective","PlanEffect","PlanRegions","Speech"]:
				var label=ui.book.get_node(tag)
				check(label.get_line_count()<=label.get_visible_line_count(),"overflow "+tag+" "+label.text)
		if owner=="佩尔":
			g.s.recipes.append(d.selected)
			ui.render()
			check(ui.book.get_node("PlanKnown").text=="已研习","duplicate known")
			await snap("potion")
		if owner=="欧洛巴斯":
			ui.book.get_node("TakeBlueprint").pressed.emit()
			await snap("accepted")
	for level in [1,14,28]:check("非基础材料" in d.unlocks(c.EYE,level)[1],"material bonus")
	d.open(2,b.OWNERS[2])
	check(d.entry_list().keys()==g.s.boards[b.OWNERS[2]],"ordinary board unchanged")
	ui.go("")
	ui.act("launch")
	d.open(d.BLUE,b.OWNERS[1])
	check(g.s.stage!="camp" and not ui.book.has_node("TakeBlueprint") and not ui.book.has_node("CancelBlueprint"),"read only in field")
	print("BLUEPRINT_UI_DONE failures=",failures)
	fixture.release()
	quit(int(failures>0))
