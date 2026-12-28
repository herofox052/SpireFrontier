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
	var d=ui.diary
	var shop=g.Vakuu
	g.s.quest="done"
	g.s.crew.append(c.WITCH)
	g.s.curse_power=200
	ui.visit(c.WITCH)
	await snap("vakuu")
	click(Vector2(1110,543))
	await process_frame
	check(ui.tab=="journal" and d.person==c.WITCH and ui.book.has_node("CurseBalance"),"direct shop")
	check("干扰牌" in d.unlocks(c.WITCH,0)[1],"rank zero explains shop")
	for id in g.world.materials:
		if id not in g.s.known_materials:g.s.known_materials.append(id)
	ui.render()
	await snap("materials")
	var available=shop.materials(g)
	check(ui.book.find_children("Exchange_*","Button",true,false).size()==available.size(),"all discovered materials initially visible")
	var item=available[0]
	var mat=g.world.materials[item]
	var name_used=ui.display_name_of(mat.name)
	var search=ui.book.get_node("SearchBarter")
	search.text="找不到的东西"
	search.text_changed.emit(search.text)
	check(ui.book.find_child("NoBarterResults",true,false)!=null,"empty search")
	search.text=name_used
	search.text_changed.emit(name_used)
	await process_frame
	check(ui.book.get_node("SearchBarter")==search,"editing keeps focus")
	var stock=g.s[mat.stock]
	var amount=shop.yield_for(g,item)
	ui.book.find_child("Exchange_"+item,true,false).pressed.emit()
	await process_frame
	check(g.s[mat.stock]==stock+amount and g.s.curse_power==199,"material grant and cost")
	check(ui.book.get_node("SearchBarter").text==name_used,"keep filter after trade")
	await snap("filtered")
	ui.book.get_node("CurseRelics").pressed.emit()
	await process_frame
	var prices=shop.prices()
	for id in prices:
		check(ui.book.find_child("Exchange_"+id,true,false).disabled==(shop.rank_for(id)>0),"locked "+id)
	await snap("relics-locked")
	g.s.rep[c.WITCH]=c.XP[-1]
	ui.render()
	await snap("relics")
	var relic=prices.keys()[0]
	var before=g.s.vault.size()
	ui.book.find_child("Exchange_"+relic,true,false).pressed.emit()
	await process_frame
	check(g.s.vault.size()==before+1 and g.s.curse_power==199-prices[relic],"relic trade")
	g.s.curse_power=0
	ui.render()
	check(ui.book.find_child("Exchange_"+relic,true,false).disabled,"insufficient balance")
	for lv in [4,8,12,16,20,24,28]:check("活力" in d.unlocks("坦克斯",lv)[1],"vigor note")
	for lv in [9,12,15,18,21,24,27]:check("拉伸" in d.unlocks("坦克斯",lv)[1],"stretch note")
	var double_gain=d.unlocks("坦克斯",24)[1]
	check("活力从 5 点增至 7 点" in double_gain and "拉伸从 5 点增至 7 点" in double_gain,"double gain note")
	check("1 点敏捷" in d.unlocks("坦克斯",27)[1] and "1 点力量" in d.unlocks("坦克斯",28)[1],"late bonuses")
	ui.go("")
	ui.act("launch")
	g.s.stage="loot"
	g.s.floor=["blood_potion"]
	g.s.curse_offers=[{"id":"SfDrowning","name":"溺水","value":1},{"id":"SfEclipse","name":"噬光","value":1},{"id":"SfGlare","name":"残照","value":1},{"id":"Wound","name":"伤口","value":1}]
	g.s.retained=[]
	ui.render()
	await snap("offers")
	check(ui.book.has_node("VakuuChoice") and ui.book.has_node("SkipCurses"),"choice before loot")
	for i in 2:
		var first=ui.book.find_child("KeepCurse_0",true,false)
		first.pressed.emit()
		await process_frame
		check(g.s.retained.size()==i+1 and g.s.curse_offers.size()==3-i,"keep multiple kinds")
	await snap("retained")
	check(ui.book.get_node("RetainedValue").text=="×2","combined extraction value")
	ui.book.get_node("SkipCurses").pressed.emit()
	check(g.s.curse_offers.is_empty() and g.s.retained.size()==2 and ui.book.has_node("LootDeck"),"skip remainder, keep loot")
	print("VAKUU_UI_DONE failures=",failures)
	fixture.release()
	quit(int(failures>0))
