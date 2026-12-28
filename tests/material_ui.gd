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
	click(Vector2(987,25))
	await snap("catalog")
	var c=ui.codex
	check(c and c.visible,"open from camp")
	if not c:quit(1);return
	for id in g.world.materials:
		var row=c.records.rows[id]
		check(row.sources and row.uses,"missing source or use for "+id)
	c.select("skin")
	await snap("hidden")
	check(not c.use_area and not "skin" in c.records.matching("墨影幻灵") and not "wind" in c.records.matching("强风吹击"),"spoiler protection")
	check("skin" in c.records.matching("墨灵沼泽"),"unknown hint")
	g.s.known_materials.append_array(["skin","wind","gills","calibration","coil","ore"])
	c.dismiss()
	await process_frame
	ui.open_codex()
	c=ui.codex
	check("calibration" in c.records.matching("战斗好伙伴","factory"),"event-only material")
	check("skin" in c.records.matching("墨影幻灵","overgrowth"),"boss trophy")
	check("wind" in c.records.matching("强风吹击 精灵之森"),"recipe and biome")
	check(not "wind" in c.records.matching("强风构造体","ruins"),"search respects selected map")
	check(c.records.rows.coil.sources.any(func(row):return row[0]=="factory" and "电击机器人"==row[2]),"conditional trophy")
	c.search.text="深潜者"
	c.filter_search(c.search.text)
	await snap("search")
	check("gills" in c.visible_ids,"search by monster")
	c.filter_map("hive")
	check(not c.visible_ids,"map filter")
	c.filter_map("underdocks")
	check("gills" in c.visible_ids,"map and monster")
	c.search.text=""
	c.filter_map("")
	c.select("wind")
	await snap("wind")
	check(c.selection=="兽印台学习","card recipes")
	c.show_card(c.records.rows.wind.entries[c.selection][0].key)
	await snap("card")
	c.clear_preview()
	c.select("ore")
	c.show_uses("")
	await snap("groups")
	c.show_uses("普通遗物打造")
	await snap("relic-uses")
	check(c.use_area.find_child("Amount_0",true,false)!=null,"visible quantities")
	var n=c.records.rows.ore.entries[c.selection].size()
	c.recipe_scroll.scroll_vertical=100000
	await process_frame
	check(c.recipe_scroll.get_child(0).get_child_count()<=8 and c.use_area.find_child("Amount_"+str(n-1),true,false)!=null,"long recipe list")
	c.select("water")
	c.show_uses("普通药水酿造")
	await snap("brew-uses")
	c.select("energy")
	c.show_uses("向静默猎手学习")
	await snap("lessons")
	c.select("calibration")
	await snap("core")
	c.select("stone")
	await snap("stone")
	c.toggle_known()
	check(not "slime" in c.visible_ids and "calibration" in c.visible_ids,"known filter")
	c.toggle_known()
	check(c.visible_ids.size()==g.world.materials.size(),"complete index")
	c.dismiss()
	await process_frame
	ui.go("stores")
	await process_frame
	click(Vector2(995,106))
	await process_frame
	check(is_instance_valid(ui.codex) and ui.codex.visible and ui.tab=="stores","open from supplies")
	var escape=InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape,true)
	await process_frame
	check(ui.tab=="stores" and not is_instance_valid(ui.codex),"close codex without changing tab")
	g.fresh()
	g.s.quest="done"
	g.s.crew.append(g.Chronicle.COOK)
	g.s.rep[g.Chronicle.COOK]=1500
	g.s.bench[4]=4
	g.s.relics=["grove_bow:1!seal_NeowRune"]
	g.s.vault=[]
	for key in g.world.craft.relic:
		if g.choices(key).has(2) and g.choices(key).has(3):g.s.vault.append(key+":2")
	g.s.vault.sort_custom(func(a,b):return g.compact_text(a).length()>g.compact_text(b).length())
	ui.open_cauldron("vault/0")
	await snap("retort-long")
	var before=ui.book.find_child("CurrentEffect0",true,false)
	var after=ui.book.find_child("NextEffect0",true,false)
	var second=ui.book.find_child("CurrentEffect1",true,false)
	check(before.text==g.compact_text(g.s.vault[0]) and after.text==g.compact_text(g.next_relic(g.s.vault[0])),"full effect text")
	check(before.get_rect().end.y<=after.position.y and after.get_rect().end.y<second.position.y,"no overlapping upgrade text")
	check(before.get_visible_line_count()==before.get_line_count() and after.get_visible_line_count()==after.get_line_count(),"no clipped lines")
	var effects=ui.book.find_child("Scroll_retort",true,false).find_children("*","Label",true,false)
	check(effects.any(func(row):return "保留附魔" in row.text),"retained enchantment shown")
	for row in effects:
		if row.name.begins_with("CurrentEffect") or row.name.begins_with("NextEffect"):
			check(row.get_visible_line_count()==row.get_line_count(),"all lines visible in "+row.text)
	ui.production_tab(3)
	await snap("cooking")
	g.fresh()
	ui.go("")
	ui.act("launch")
	ui.inside_engine=true
	ui.battle_map()
	ui.battle_wear()
	await snap("during-battle")
	check(is_instance_valid(ui.battle_chart) and ui.battle_chart.has_node("BattleWear"),"read-only card durability above battle")
	ui.close_chart()
	ui.inside_engine=false
	print("MATERIAL_UI_DONE failures=",failures)
	fixture.release()
	quit(failures)
