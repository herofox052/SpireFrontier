extends SceneTree
var ui
var out
var errors=0
func _initialize():call_deferred("test")
func verify(ok,msg):
	if not ok:
		errors+=1
		printerr("FAIL ",msg)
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
	g.s.stash=["PommelStrike:0+","Backflip:1","Aggression:2","FeralBite:3","WanderDefend:1~i","InfiniteBlades:1","Malaise:2","Corruption:3"]
	g.s.deck[2]="PommelStrike:0~17+"
	g.s.deck[1]="Backflip:1~10"
	g.s.deck[3]="Anger:0~0"
	g.s.crew.append("铁匠·烬锤")
	g.s.rep["铁匠·烬锤"]=20
	g.s.bench[2]=4
	for id in g.world.materials:g.s[g.world.materials[id].stock]=12
	ui.go("deck")
	await snap("camp-deck")
	ui.go("relics")
	await snap("forge")
	# Since 0.25.2 the relic detail opens the cauldron. Its second button
	# performs smelting and must not receive the upgrade click.
	for page in ["relics","shop"]:
		verify(ui.tab==page,"relic upgrade page "+page)
		var actions=ui.book.find_children("*","Button",true,false).filter(func(b):return b.text=="炼金升阶" and not b.disabled)
		verify(actions.size()==1,"one upgrade target on "+page)
		if actions:
			var b=actions[0]
			click(ui.book.get_global_transform_with_canvas().affine_inverse()*(b.get_global_transform_with_canvas()*(b.size*.5)))
			await process_frame
			await process_frame
	verify(ui.building==4 and g.s.relics==["anchor:1"],"upgrade selected relic at cauldron")
	g.rng.seed=426
	ui.act("launch")
	ui.act("move",4)
	g.s.bag.append_array(["Backflip:2~0","vajra:1","FeralBite:3","Anger:0","ShrugItOff:0","anchor:2","mat/stone/10","mat/water/3","mat/herb/5","mat/energy/1"])
	ui.go("field_deck")
	await snap("fire")
	click(Vector2(285,414))
	await process_frame
	verify(g.fires_left()==1 and g.carried("stone")==6 and g.carried("water")==1 and g.uses(g.s.deck[1])==60,"repair from deck")
	ui.go("stores")
	await snap("materials")
	ui.go("relics")
	await snap("wear")
	click(Vector2(166,530))
	await process_frame
	verify(g.s.relics==["anchor:1","vajra:1"],"equip spare using bag index")
	ui.go("")
	var m=g.region()
	g.s.charted=range(m.nodes.size())
	g.s.quest="done"
	g.s.seen=["nibbit","shrinker_beetle","breeze_wisp","oak_walker","flyconid","assassin_ruby_raider","brute_ruby_raider"]
	g.s.pos=m.biomes.find(3)
	ui.render()
	await process_frame
	var atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	atlas.frame(true)
	verify(atlas.paintings.size()==7,"six biomes plus camp")
	await snap("map")
	for z in [3,6,-1,4]:
		var pick=-1
		for i in m.nodes.size():
			if z==3 and g.fixed_encounter(i):continue
			if atlas.zone_id(i)==z and m.nodes[i][3]==("weak" if z<0 else "normal") and (pick<0 or m.fringe[i]<m.fringe[pick]):pick=i
		if z==3:verify(pick>=0,"retained random forest encounter")
		if pick<0:continue
		g.s.pos=pick
		ui.camera=atlas.coords[pick]
		ui.zoom=.87
		ui.render()
		await process_frame
		atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
		if z!=4:atlas.select(pick)
		if z!=4:
			var names=atlas.scout.find_children("*","Label",true,false).map(func(n):return n.text)
			verify(not names.any(func(n):return "%" in n),"no odds")
			if z==3:
				verify("未知" in names and "风精灵" in names and not "熊怪" in names,"partial discovery")
				var pair=int(m.fixed.find_key("wisp_bear"))
				atlas.select(pair)
				var members=atlas.scout.find_children("*","Label",true,false).map(func(n):return n.text)
				verify("固定遭遇" in members and "风精灵" in members and "未知" in members and "熊怪" not in atlas.summary.text,"fixed scout respects discovery")
				atlas.select(pick)
		await snap("area"+str(z))
	for id in g.world.scout_names.keys()+g.world.monsters.keys():
		if not g.world.wildlife.has(id) and not g.world.scouts.has(id) or id=="leaf_slime_s" or id=="kin_priest":
			verify(ResourceLoader.exists("res://scenes/creature_visuals/"+id+".tscn"),"model "+id)
	g.s.stage="event"
	g.s.event_id=6
	ui.render()
	await snap("event")
	g.fresh()
	g.s.map="underdocks"
	g.s.quest="done"
	g.s.relics=["gate_gauge:0","steam_gun:1","tide_fork:2","rotor_heart:3"]
	ui.go("relics")
	await snap("harbor-relics")
	ui.go("")
	ui.act("launch")
	m=g.region()
	g.s.charted=range(m.nodes.size())
	g.s.seen=g.world.scout_names.keys()
	g.s.pos=m.biomes.find(4)
	ui.render()
	await process_frame
	atlas=ui.book.get_children().filter(func(n):return n.has_method("locate"))[0]
	atlas.frame(true)
	verify(atlas.paintings.size()==6,"harbor paintings")
	await snap("harbor-map")
	for z in 6:
		for i in m.nodes.size():
			if m.biomes[i]!=z or m.nodes[i][3]!="normal":continue
			atlas.select(i)
			verify(atlas.scout!=null,"harbor pool "+str(z))
			break
	for item in m.relics+m.potions:
		if item in g.world.active:continue
		var path="relic" if item in m.relics else "potion"
		verify(ui.texture("res://images/atlases/"+path+"_atlas.sprites/"+item+".tres") is Texture2D,"item art "+item)
	g.s.stage="event"
	g.s.event_id=19
	ui.render()
	await snap("harbor-event")
	print("ATLAS_UI_DONE failures=",errors)
	fixture.release()
	quit(errors)
