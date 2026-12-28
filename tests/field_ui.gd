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
func point(x,y):
	return Vector2(x,y)*ui.V/Vector2(1672,941)
func camp_click(x,y):
	await process_frame
	click(point(x,y))
	await process_frame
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
		for k in ui.camp_ui.names:
			verify(k not in ui.g.Jobs.WORK or k in ui.s.crew,"new camp "+k)
		if z==3:verify(ui.camp_ui.portraits.keys()==["捏奥"],"only Neow")
		await snap("zone"+str(z))
	var doors=[[365,483,0],[1485,414,1],[1090,635,2],[1094,189,3]]
	for item in doors:
		ui.change_zone(4)
		await camp_click(item[0],item[1])
		verify(ui.district==item[2],"overview entry "+str(item))
	ui.change_zone(4)
	await camp_click(795,266)
	verify(ui.district==4 and ui.tab=="","blank sky")
	ui.toggle_marks()
	verify(ui.camp_names and ui.camp_ui.names["temple"].visible,"show markers")
	ui.toggle_marks()
	await camp_click(1162,746)
	verify(ui.district==2,"fire entrance")
	ui.change_zone(0)
	await camp_click(619,362)
	verify(ui.tab=="" and ui.resident=="" and not ui.camp_ui.names.has("铁匠·烬锤"),"hidden smith")
	ui.go("")
	ui.s.crew.append("铁匠·烬锤")
	ui.render()
	await camp_click(619,362)
	verify(ui.resident=="铁匠·烬锤" and ui.book.has_node("Speaker") and ui.book.has_node("Dialogue"),"smith dialogue")
	await snap("smith-talk")
	ui.camp_ui.dismiss()
	await process_frame
	await camp_click(339,695)
	verify(ui.tab=="imprint" and not ui.g.can_learn("FeralBite"),"imprint table")
	ui.go("")
	for item in [[275,373,0],[1400,320,2]]:
		await camp_click(item[0],item[1])
		verify(ui.tab=="shop" and ui.building==item[2],"workshop "+str(item))
		ui.go("")
	await camp_click(1221,680)
	verify(ui.tab=="repair","cards to repair")
	ui.go("")
	await camp_click(905,389)
	verify(ui.district==4,"forge door")
	ui.go("deck")
	await create_timer(.32).timeout
	click(Vector2(123,252))
	await process_frame
	verify(ui.s.deck.size()==21 and ui.s.stash.size()==13,"direct camp store")
	verify(ui.book.has_node("Scroll_compare_stash") and ui.book.has_node("Scroll_compare_deck"),"two independent lists")
	await create_timer(.32).timeout
	click(Vector2(820,282))
	await process_frame
	verify(ui.s.deck.size()==22 and ui.s.stash.size()==12,"direct camp add")
	for i in 21:verify(ui.g.act("store",0),"store down to last card")
	ui.render()
	await create_timer(.32).timeout
	click(Vector2(123,252))
	await process_frame
	verify(ui.s.deck.is_empty() and ui.s.stash.size()==34,"empty camp deck by click")
	await create_timer(.32).timeout
	click(Vector2(820,282))
	await process_frame
	verify(ui.s.deck.size()==1 and ui.s.stash.size()==33,"add from empty camp deck")
	ui.act("equip_kit")
	verify(ui.s.deck.size()==22 and ui.s.stash.size()==12,"recover starter")
	ui.go("")
	ui.s.crew.append("药师·芦苇")
	ui.change_zone(1)
	verify(ui.camp_ui.names.has("药师·芦苇") and not ui.camp_ui.names.has("巡林人·萨因"),"apothecary alone")
	await snap("oneherb")
	ui.s.crew.erase("药师·芦苇")
	ui.s.crew.append("巡林人·萨因")
	ui.render()
	verify(not ui.camp_ui.names.has("药师·芦苇") and ui.camp_ui.names.has("巡林人·萨因"),"scout alone")
	await snap("onescout")
	ui.s.crew.append_array(ui.g.Jobs.INVITES.keys().filter(func(k):return k not in ui.s.crew))
	ui.s.crew.append("铁甲战士")
	ui.render()
	await camp_click(624,436)
	verify(ui.resident=="药师·芦苇","herbalist")
	ui.camp_ui.dismiss()
	await process_frame
	await camp_click(1468,435)
	verify(ui.resident=="巡林人·萨因","ranger")
	ui.camp_ui.dismiss()
	await process_frame
	await camp_click(1291,210)
	verify(ui.tab=="shop" and ui.building==3,"brewing")
	ui.go("")
	await camp_click(261,439)
	verify(ui.tab=="shop" and ui.building==4,"alchemy")
	ui.go("")
	ui.change_zone(2)
	ui.s.rep["铁甲战士"]=ui.g.Chronicle.XP[-1]
	await snap("zonefull")
	await camp_click(540,441)
	click(Vector2(1117,553))
	await create_timer(.36).timeout
	verify(ui.tab=="study","open lessons")
	mouse(Vector2(122,258))
	await process_frame
	verify(ui.book.has_node("Magnified"),"hover enlarges card")
	var wheel=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	wheel.position=ui.book.get_global_transform_with_canvas()*Vector2(122,258)
	root.push_input(wheel,true)
	await process_frame
	var offset=ui.book.get_node("Scroll_study").scroll_vertical
	verify(offset>0,"mouse wheel over a card")
	ui.go("")
	ui.camp_ui.dismiss()
	await process_frame
	for item in [[390,354,"静默猎手"],[1111,382,"愚者"],[749,413,"储君"],[1259,489,"亡灵契约师"],[540,441,"铁甲战士"],[712,603,"观者"],[1420,570,"故障机器人"]]:
		await camp_click(item[0],item[1])
		verify(ui.resident==item[2],"traveller "+item[2])
		ui.camp_ui.dismiss()
		await process_frame
	for item in [[154,673,"shop"],[995,539,"deck"],[224,260,"stash"],[1599,517,"bag"]]:
		await camp_click(item[0],item[1])
		verify(ui.tab==item[2],"camp tool "+item[2])
		if item[2]=="shop":verify(ui.building==1,"printing")
		ui.go("")
	# Test an independent portrait override using an original, temporary
	# image. No host content or player files are written to the mod.
	var home=ui.portrait_dir
	ui.portrait_dir=out.path_join("portrait-fixture-"+str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(ui.portrait_dir)
	var path=ui.portrait_dir.path_join("orobas.png")
	var placeholder=Image.create(100,55,false,Image.FORMAT_RGBA8)
	placeholder.fill(Color("f2b825"))
	verify(placeholder.save_png(path)==OK,"save fixture")
	ui.s.crew.append_array(ui.g.Jobs.INVITES.keys().filter(func(k):return k not in ui.s.crew))
	ui.change_zone(3)
	verify(ui.tex_cache.get(path) is ImageTexture,"standalone local portrait")
	verify(ui.camp_ui.ancient_art("darv").resource_path.ends_with("ancients/darv.png"),"per-seat bundled fallback")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(ui.portrait_dir)
	ui.portrait_dir=home
	ui.render()
	await snap("ancients-all")
	for npc in ui.Camp.ANCIENTS:
		var texture=ui.camp_ui.portraits[npc].texture
		verify(texture.resource_path=="res://SpireFrontier/demo/art/ancients/"+ui.Camp.ANCIENTS[npc]+".png","assigned portrait "+npc)
	for item in [[280,355,"欧洛巴斯"],[1084,375,"瓦库"],[1399,489,"坦克斯"],[480,493,"特兹卡塔拉"],[867,509,"捏奥"],[1122,591,"诺奴佩普"],[229,621,"达弗"],[1420,708,"佩尔"]]:
		await camp_click(item[0],item[1])
		verify(ui.resident==item[2],"shrine "+item[2])
		var avatar=ui.book.find_child("Portrait_"+ui.Camp.ANCIENTS[item[2]],true,false)
		verify(avatar and avatar.texture==ui.camp_ui.portraits[item[2]].texture,"speaker "+item[2])
		click(Vector2(1153,628))
		await process_frame
		verify(ui.resident=="","shrine back")
	await camp_click(681,372)
	verify(ui.resident=="" and ui.camp_ui.portraits.size()==8,"eight residents and clear stairway")
	await camp_click(840,612)
	verify(ui.tab=="crew","pool ledger")
	ui.go("")
	ui.g.fresh()
	ui.s.relics=["gale_rotor:1"]
	ui.s.vault=["gale_rotor:1","gale_rotor:1","ink_lotus:0","ink_lotus:0","grove_lamp:1","bog_spider:2","bone_horn:0","seed_heart:1"]
	ui.s.vault.append_array(["grove_bow:3","bone_drum:3","thorn_coil:2","gale_conch:1","ink_mask:0","bark_gate:0","bog_cap:2","bog_sting:3"])
	ui.go("relics")
	await snap("armory")
	ui.s.relics.append_array(["ink_shell:2:3","bone_drum:0:6"])
	ui.s.vault.append_array(["ink_shell:2:1","ink_shell:2","ink_shell:2:6"])
	ui.render()
	ui.pack_ui.inspect(1)
	await snap("charges")
	ui.gear_ui.open("ink_shell:2:3")
	await snap("charge_smelt")
	ui.act("smelt","ink_shell:2")
	verify(ui.s.relics==["gale_rotor:1","ink_shell:3","bone_drum:0:6"],"mixed charges")
	ui.s.relics=["gale_rotor:1"]
	ui.gear_ui.open("gale_rotor:1")
	await snap("smelt")
	ui.act("smelt","gale_rotor:1")
	verify(ui.s.relics==["gale_rotor:2"],"smelt UI")
	ui.g.fresh()
	ui.g.rng.seed=307
	ui.act("launch")
	ui.s.stage="event"
	for i in ui.g.region().events.size():
		var event=ui.g.region().events[i]
		if not event.has("biome"):continue
		ui.s.event_id=i
		ui.render()
		var option=ui.book.find_child("EventChoice0",true,false)
		verify(option!=null and event.biome in option.text and "随机品阶" in option.text,"local event "+event.name)
		if event.biome=="风元素圣所":await snap("wind_event")
	ui.s.erase("event_id")
	ui.s.stage="map"
	ui.render()
	await snap("routes")
	var atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	verify(atlas.known.size()==19,"fog")
	var goal=ui.g.objective()
	var start=ui.s.pos
	click(Vector2(112,190))
	await process_frame
	verify(ui.camera==atlas.coords[goal] and atlas.locate(atlas.screen(goal))==goal,"track hidden camp")
	verify(ui.s.pos==start and not atlas.known.has(goal) and not atlas.lit.has(goal),"no free movement or reveal")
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
	await snap("cache-button")
	atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	var search=ui.book.get_node("SearchCache")
	var marker_pos=atlas.screen(ui.s.pos)+atlas.position
	verify(absf(search.get_rect().get_center().x-marker_pos.x)<1 and search.get_rect().end.y<marker_pos.y,"button anchored over cache")
	var camera=ui.camera
	ui.camera+=Vector2(39,-19)
	atlas.select(-1)
	verify(absf(search.get_rect().get_center().x-atlas.screen(ui.s.pos).x)<1,"follows camera")
	ui.camera=camera
	atlas.select(-1)
	click(ui.book.get_node("SearchCache").get_rect().get_center())
	await process_frame
	verify(ui.s.stage=="loot","open cache")
	ui.s.floor=["plan/relic/anchor","mat/stone/3","plan/potion/blood_potion"]
	ui.render()
	await snap("cache-blueprints")
	var unchanged=ui.s.floor.duplicate()
	click(ui.book.get_node("LootDeck").get_rect().get_center())
	await create_timer(.28).timeout
	verify(ui.tab=="field_deck" and ui.g.at_cache(),"change deck while looting")
	click(Vector2(122,286))
	await process_frame
	verify(ui.s.deck.size()==21,"move card during search")
	ui.act("field_add",ui.s.bag.size()-1)
	verify(ui.s.deck.size()==22,"recover card during search")
	ui.go("")
	await process_frame
	click(ui.book.get_node("LootRelics").get_rect().get_center())
	await process_frame
	verify(ui.tab=="relics" and ui.g.at_cache(),"change relics while looting")
	var worn=ui.s.relics.size()
	ui.act("field_stow",0)
	verify(ui.s.relics.size()==worn-1,"stow relic at cache")
	ui.act("field_wear",ui.s.bag.size()-1)
	verify(ui.s.relics.size()==worn and ui.s.floor==unchanged,"restore relic without losing loot")
	ui.go("")
	await create_timer(.28).timeout
	click(Vector2(1250,618))
	await process_frame
	verify(ui.s.stage=="map" and ui.s.floor.size()==3,"close cache")
	click(ui.book.get_node("SearchCache").get_rect().get_center())
	await process_frame
	verify(ui.s.stage=="loot" and ui.s.floor.size()==3,"reopen")
	ui.s.floor=["PommelStrike:0+","vajra:2","anchor:1","block_potion"]
	ui.render()
	await snap("capacity")
	click(Vector2(662,291))
	verify(ui.s.floor.size()==3 and ui.g.occupied()==4,"one click")
	for j in 3:
		await process_frame
		click(Vector2(662,291))
	verify(ui.s.floor.is_empty() and ui.g.occupied()==13,"direct reward clicks")
	ui.s.floor=["mat/stone/4","mat/stone/3","mat/essence/1"]
	ui.render()
	await process_frame
	for j in 3:
		click(Vector2(662,291))
		await process_frame
	verify(ui.s.floor.is_empty() and ui.g.occupied()==15 and ui.s.bag[6]=="mat/stone/7","merged material")
	click(Vector2(720,701))
	await create_timer(.31).timeout
	click(Vector2(705,303))
	mouse(Vector2(782,297))
	verify(ui.pack_ui.active==6 and ui.pack_ui.pinned,"stable item selection")
	verify(ui.pack_ui.discard.text=="放回搜刮点","solo cache returns to ground")
	click(Vector2(1114,625))
	await process_frame
	verify(ui.s.floor==["mat/stone/7"] and ui.g.occupied()==14,"pinned return")
	ui.net.running=true
	ui.go("bag")
	verify(ui.pack_ui.discard.text=="放回共享列表" and "队友" in ui.pack_ui.discard.tooltip_text,"shared cache handoff")
	ui.net.running=false
	for n in ui.book.find_children("*","Button",true,false):
		verify(n.text not in ["拾取","放下","使用","全部收下","携带","带上"],"legacy inventory button")
	ui.act("pass")
	await snap("steady")
	verify(ui.camera==pan and ui.zoom==1.23,"no recenter after pickup")
	atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	var initial=ui.g.Route.sight(ui.g.region(),0)
	var faded=initial.keys().filter(func(i):return not atlas.lit.has(i) and not i in ui.s.visited)[0]
	verify(atlas.known.has(faded) and atlas.locate(atlas.screen(faded))==faded,"remembered unvisited node")
	atlas.select(faded)
	verify(atlas.summary.text.contains(ui.g.region().nodes[faded][0]) and "视野外" in atlas.hint.text,"remembered type and name")
	atlas.select(-1)
	ui.go("field_deck")
	await create_timer(.35).timeout
	click(Vector2(122,286))
	await process_frame
	verify(ui.s.deck.size()==21,"field store click")
	await create_timer(.2).timeout
	click(Vector2(881,385))
	await process_frame
	verify(ui.swap_from==2,"select swap")
	await create_timer(.2).timeout
	click(Vector2(122,286))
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
	var options=ui.g.region().events[ui.s.event_id].choices
	var option=null
	for j in options.size():
		var button=ui.book.find_child("EventChoice"+str(j),true,false)
		var blocked=ui.g.event_block(options[j])
		verify(button and button.disabled==(blocked!="") and (blocked=="" or blocked in button.text),"native event availability "+str(j))
		if button and not button.disabled and not option:option=button
	verify(option!=null,"at least one playable event choice")
	if option:
		var center=ui.book.get_global_transform_with_canvas().affine_inverse()*(option.get_global_transform_with_canvas()*(option.size/2.))
		click(center)
	await process_frame
	verify(ui.s.stage in ["map","loot"],"event choice")
	ui.g.fresh()
	ui.go("")
	ui.change_zone(0)
	ui.go("imprint")
	await snap("empty-imprint")
	ui.s.nibbit_tooth=1
	ui.render()
	await snap("hidden-ingredient")
	verify(ui.g.imprints()==["FeralBite"],"partial discovery")
	for field in ui.g.stock_keys():ui.s[field]=100
	ui.go("repair")
	await snap("repair-level")
	click(Vector2(1140,159))
	await process_frame
	verify(ui.s.bench[6]==2,"repair upgrade")
	ui.s.plans=["plan/relic/anchor","plan/relic/anchor","plan/potion/fire_potion","plan/relic/lantern"]
	ui.open_work(2)
	await snap("scrolls")
	click(Vector2(1157,370))
	await process_frame
	verify(ui.s.recipes==["plan/relic/anchor"] and ui.s.plans.count("plan/relic/anchor")==1,"manual study")
	ui.production_tab(0)
	await snap("craft-relic")
	click(Vector2(1157,398))
	await process_frame
	verify(ui.s.relics.count("anchor:0")==2,"craft copy")
	ui.open_cauldron("relics/1")
	await snap("retort")
	click(Vector2(1157,399))
	await process_frame
	verify(ui.s.relics==["anchor:0","anchor:1"],"transmute selected copy")
	ui.s.crew.append(ui.Camp.SMITH)
	ui.visit(ui.Camp.SMITH)
	await snap("smith-shop")
	click(Vector2(1065,560))
	await process_frame
	verify(ui.tab=="sell_plans","smith buyback")
	await snap("sell-plans")
	click(Vector2(1131,257))
	await process_frame
	verify(ui.s.plans==["plan/potion/fire_potion","plan/relic/lantern"],"sell one")
	ui.open_work(3)
	await snap("potion-plans")
	click(Vector2(1157,370))
	await process_frame
	verify(ui.s.recipes.has("plan/potion/fire_potion"),"learn potion")
	click(Vector2(1157,398))
	await process_frame
	verify(ui.s.potions.count("fire_potion")==2,"brew potion")
	ui.g.fresh()
	ui.s.metal=6
	ui.s.dust=4
	ui.s.herb=1
	ui.s.wind=2
	ui.s.ore=12
	ui.s.loot_fang=4
	ui.open_work(4)
	await snap("retort-start")
	var change=ui.book.find_children("*","Button",true,false).filter(func(b):return b.text=="能量转化")
	verify(change.size()==1,"conversion tab")
	if change:
		var tab_button=change[0]
		click(ui.book.get_global_transform_with_canvas().affine_inverse()*(tab_button.get_global_transform_with_canvas()*(tab_button.size*.5)))
	await snap("energy")
	var refine=ui.book.find_child("Refine_stone",true,false)
	verify(ui.category==2 and refine!=null and not refine.disabled,"stone option")
	verify(ui.book.find_child("Refine_fang",true,false)!=null and ui.book.find_child("Refine_herb",true,false).disabled,"special and unaffordable")
	if refine:
		click(ui.book.get_global_transform_with_canvas().affine_inverse()*(refine.get_global_transform_with_canvas()*(refine.size*.5)))
		await process_frame
		verify(ui.s.energy==4 and ui.s.metal==0 and ui.book.find_child("Refine_stone",true,false).disabled,"one click energy")
	ui.s.rep[ui.g.Chronicle.N]=230
	for k in ["vajra:1","lantern:0","blood_vial:0","bag_of_preparation:0","ink_shell:0","ink_lotus:2","seed_heart:1","bone_fang:0","anchor:0"]:ui.g.equip(k)
	ui.act("bless","booming_conch")
	ui.go("relics")
	await snap("ten-blessing")
	verify(ui.book.has_node("BlessingSlot") and ui.s.relics.size()==10 and ui.pack_ui.tiles.size()==10,"blessing beyond ten")
	click(Vector2(758,378))
	await process_frame
	verify(ui.s.relics.size()==9 and ui.s.vault==["anchor:0"],"tenth slot clickable")
	ui.go("")
	ui.act("launch")
	for i in 21:
		ui.s.bag.append("bone_drum:0")
		verify(ui.g.act("field_wear",ui.s.bag.size()-1),"equip additional relic")
	ui.render()
	await snap("field-overflow")
	var more=ui.book.find_child("MoreRelics",true,false)
	verify(more!=null,"map overflow control")
	if more:click(more.get_rect().get_center())
	await process_frame
	verify(ui.tab=="relics" and ui.pack_ui.tiles.size()==30,"all items accessible")
	var inventory=ui.book.find_child("Scroll_relics",true,false)
	inventory.scroll_vertical=10000
	await snap("field-many")
	click(Vector2(758,378))
	await process_frame
	verify(ui.s.relics.size()==29 and ui.s.bag.back()=="bone_drum:0","last row clickable")
	ui.s.lv=42
	ui.s.crew.append_array(["储君","巡林人·萨因"])
	ui.s.rep["巡林人·萨因"]=ui.g.Chronicle.XP[28]
	verify("背包容量永久增加 1 格" in ui.diary.unlocks("巡林人·萨因",28)[1],"last ranger reward")
	ui.s.brought.append("potion_belt:3")
	ui.s.bag.resize(126)
	ui.s.bag.fill("fire_potion")
	ui.s.bag[125]="blood_potion"
	ui.g.my().hp=10
	ui.go("bag")
	await process_frame
	await process_frame
	verify(ui.pack_ui.tiles.size()==126 and ui.g.capacity()==126,"entire pack including expedition bonus")
	var bag=ui.book.find_child("Scroll_bag",true,false)
	bag.scroll_vertical=10000
	await snap("full-backpack")
	var last=ui.pack_ui.tiles[125]
	click(ui.book.get_global_transform_with_canvas().affine_inverse()*(last.get_global_transform_with_canvas()*(last.size*.5)))
	await process_frame
	verify(ui.g.my().hp>10 and ui.s.bag.size()==125 and not "blood_potion" in ui.s.bag,"last bag entry clickable")
	print("FIELD_UI_DONE failures=",failures)
	fixture.release()
	quit(1 if failures else 0)
