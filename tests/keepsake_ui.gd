extends SceneTree
var ui
var out
var failures=0
func _initialize():call_deferred("test")
func check(ok,what):
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func snap(n):
	await create_timer(.48).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(n+".png"))
	print("SNAP ",n)
func click(where):
	for pressed in [null,true,false]:
		var e=InputEventMouseMotion.new() if pressed==null else InputEventMouseButton.new()
		if pressed!=null:
			e.pressed=pressed
			e.button_index=MOUSE_BUTTON_LEFT
		e.position=ui.field.get_global_transform_with_canvas()*where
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
	await process_frame
	var k=ui.keepsakes
	click(ui.book.get_node("Keepsakes").get_rect().get_center())
	await snap("entry")
	check(k.active() and k.catalog==["NeowI","NeowII"],"only residents visible")
	check(k.surface.get_node("ToggleKeepsake").disabled,"locked")
	k.close()
	g.s.quest="done"
	for row in g.world.bonds.values():
		if row.owner not in g.s.crew:g.s.crew.append(row.owner)
		g.s.rep[row.owner]=g.Chronicle.XP[9]
	ui.go("bag")
	await snap("bag")
	click(ui.book.get_node("Keepsakes").get_rect().get_center())
	await snap("bag-panel")
	check(k.active() and ui.tab=="bag" and k.catalog.size()==36 and k.art.size()==36,"all icons in inventory")
	var relics=g.s.relics.duplicate()
	for id in ["LegionI","NeowII","HuntII"]:
		k.select(id)
		await process_frame
		click(k.surface.get_node("ToggleKeepsake").get_rect().get_center())
		await process_frame
		check(id in g.Bonds.worn(g.s),"wear "+id)
	check(g.s.charm and g.s.relics==relics,"compatible charm without touching relics")
	k.select("ScoutII")
	await snap("full")
	check(k.surface.get_node("ToggleKeepsake").disabled,"fourth blocked")
	k.select("LegionI")
	k.toggle()
	check(not g.s.charm and not "LegionI" in g.Bonds.worn(g.s),"unequip legion")
	k.toggle()
	k.close()
	for mat in ["essence","energy","ore"]:g.s[g.world.materials[mat].stock]=100
	g.s.relics.append("anchor:0")
	check(g.act("enchant","relics/0/NeowRune") and g.act("enchant","relics/1/LegionRune"),"seal duplicate native relics")
	check(g.act("enchant","deck/0/NeowA"),"seal hearth card")
	var inspections=[]
	ui.inspect_relic=func(i,keys,combat):inspections.append(ui.gear_ui.page(i,keys,combat))
	ui.go("relics")
	await snap("sealed-vault")
	check(ui.pack_ui.display.find_children("*","Label",true,false).any(func(n):return "初潮" in n.text),"pack seal")
	ui.go("deck")
	await snap("sealed-deck")
	check(ui.book.find_children("*","RichTextLabel",true,false).any(func(n):return "涟漪" in n.text),"deck seal")
	ui.go("")
	ui.act("launch")
	await snap("map")
	var badge=ui.book.get_node("Keepsake_LegionI")
	check("力量" in badge.tooltip_text and "3" in badge.tooltip_text,"current effect")
	click(badge.get_rect().get_center())
	await snap("field")
	check(k.active() and k.chosen=="LegionI" and not k.surface.has_node("ToggleKeepsake"),"view only after launch")
	k.close()
	ui.inside_engine=true
	ui.battle_map()
	ui.battle_wear()
	await snap("sealed-pile")
	check(ui.battle_chart.find_children("*","Label",true,false).any(func(n):return "涟漪" in n.text),"battle pile seal")
	ui.close_chart()
	var tray=HBoxContainer.new()
	ui.field.add_child(tray)
	tray.position=Vector2(35,256)
	ui.mount_relics(tray)
	await process_frame
	check(tray.get_child_count()==5 and tray.has_node("Keepsake_NeowII"),"battle tray with two read-only native seals")
	tray.get_node("Gear_0").pressed.emit()
	tray.get_node("Gear_1").pressed.emit()
	check("初潮" in inspections[0].text and "战旗" in inspections[1].text and ui.gear_ui.cells.is_empty(),"separate native inspection per physical relic")
	tray.get_node("Keepsake_NeowII").pressed.emit()
	check(k.active() and k.chosen=="NeowII","combat click")
	k.close()
	tray.queue_free()
	ui.inside_engine=false
	ui.s.assist={"key":"frame1"}
	ui.net.frame={"key":"frame1","active":true,"round":4,"impacts":[],"team":[],"foes":[],"enemy":false,"done":false,"hand":[],"pick":[],"potions":[],"energy":3,"draw":9,"discard":1}
	ui.net.frame.hand=[{"id":3,"key":"WanderStrike:0!hearth!seal_NeowA+","playable":true,"aim":true,"fee":1,"sealSpent":true}]
	ui.render()
	await snap("support")
	check(ui.book.find_children("*","RichTextLabel",true,false).any(func(n):return "本场已触发" in n.text),"spent seal on support hand")
	click(Vector2(70,113))
	check(inspections.size()==3 and "初潮" in inspections[2].text,"support inspects, never activates, native seal")
	click(ui.book.get_node("Keepsake_HuntII").get_rect().get_center())
	await process_frame
	check(k.active() and k.chosen=="HuntII","ally tray")
	k.close()
	fixture.release()
	print("KEEPSAKE_UI_DONE failures=",failures)
	quit(failures)
