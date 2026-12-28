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
	g.s.relics=["anchor:0","grove_bow:1"]
	check(g.act("launch"),"launch")
	g.s.bag.append_array(["mat/stone/8","mat/stone/3","mat/herb/4","mat/ink/1","mat/water/6","fire_potion","plan/relic/anchor","plan/relic/anchor","PommelStrike:1+","grove_crown:1","grove_crown:1:1","mat/wind/3","mat/ore/4"])
	g.s.safe=["mat/energy/7","gamblers_brew"]
	g.s.relics.append("blood_vial:2")
	g.s.deck.append("FeralBite:1")
	g.s.visited=[0,1,5,7]
	g.s.cleared=1
	g.s.bosses=0
	g.finish(true)
	var m=g.s.settlement
	check(m.loot["mat/stone/1"]==11 and m.loot["plan/relic/anchor"]==2 and m.loot["grove_crown:1"]==2,"stack counts")
	check(not m.loot.has("anchor:0") and not m.loot.has("blood_potion") and m.loot.fire_potion==1,"departures excluded")
	check(m.loot.has("blood_vial:2") and m.loot.has("FeralBite:1") and m.loot.has("PommelStrike:1+"),"equipped and bag rewards")
	check(g.restore(JSON.stringify(g.s)) and g.s.settlement==m and m.safe["mat/energy/1"]==7,"reload")
	ui.render()
	await snap("win")
	var scroll=ui.book.get_node("Scroll_ReportGoods")
	scroll.scroll_vertical=1000
	await snap("safe")
	check(g.act("camp") and not g.s.has("settlement"),"cleanup")
	g.fresh()
	g.s.deck.append("FeralBite:0")
	g.act("launch")
	g.s.safe=["mat/water/4","plan/relic/anchor","fire_potion"]
	g.s.bag.append("mat/stone/8")
	g.finish(false)
	check(g.s.settlement.loot.is_empty() and g.s.settlement.safe.size()==3 and g.s.settlement.lost==1,"loss")
	ui.render()
	await snap("loss")
	g.s.erase("settlement")
	ui.render()
	await snap("legacy")
	print("REPORT_DONE failures=",failures)
	fixture.release()
	quit(failures)
