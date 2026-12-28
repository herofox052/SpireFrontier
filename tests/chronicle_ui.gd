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

func titles():
	if not is_instance_valid(ui.reveal):return []
	var result=[]
	for item in ui.reveal.find_children("TitleLabel","Label",true,false):
		if item.is_visible_in_tree():result.append(item.text)
	return result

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
	var a=g.Chronicle
	g.s.quest="done"
	g.s.crew.append(a.I)
	g.s.rep[a.N]=92
	g.s.rep[a.I]=128
	for k in a.PEOPLE:a.draw(g,k)
	ui.visit(a.N)
	await snap("speaker")
	var greeting=ui.book.find_child("Speech",true,false)
	var former=greeting.text
	click(Vector2(723,555))
	await process_frame
	verify(former!=ui.book.find_child("Speech",true,false).text and ui.book.find_child("SpeakerIcon",true,false)!=null,"chat and speaker")
	click(Vector2(1120,339))
	await process_frame
	verify(ui.tab=="journal" and ui.diary.section==0,"talk to journal")
	await snap("main")
	verify(ui.book.find_child("MissionDescription",true,false).text==a.story(g,a.N).description,"narrative distinct from guide")
	verify(a.story(g,a.N).prompt in ui.book.find_child("Speech",true,false).text,"offer dialogue")
	verify(ui.book.find_child("MissionGuide",true,false)!=null and ui.book.find_child("Dialogue",true,false)!=null,"quote and guidance separated")
	click(Vector2(1150,661))
	await process_frame
	verify(a.N in g.s.taking,"sign chapter")
	click(Vector2(761,112))
	await process_frame
	verify(ui.diary.section==1,"side tab")
	await snap("side")
	click(Vector2(1140,655))
	await process_frame
	verify(ui.resident==a.I and ui.tab=="","visit the issuing traveler")
	click(Vector2(1120,339))
	await process_frame
	click(Vector2(1140,655))
	await process_frame
	verify(a.I in g.s.taking,"both stories")
	click(Vector2(969,110))
	await process_frame
	verify(ui.diary.section==2,"commission tab")
	await snap("board")
	var cost=a.task(g,ui.diary.selected).cost
	var labels=ui.book.find_children("*","Label",true,false)
	for id in cost:
		var mat=g.world.materials[id]
		var count="%d/%d"%[g.s[mat.stock],cost[id]]
		verify(labels.any(func(l):return l.text.begins_with(ui.display_name_of(mat.name)) and l.text.ends_with(count)),"stock/required "+id)
	click(Vector2(1189,650))
	await process_frame
	verify(g.s.contracts.size()==1,"sign job")
	ui.diary.open(3,a.I)
	await snap("ranks")
	ui.diary.page(1)
	await snap("legion")
	click(ui.book.get_node("ResidentKeepsakes").get_rect().get_center())
	await process_frame
	verify(ui.keepsakes.active(),"open keepsakes from NPC")
	ui.keepsakes.toggle()
	ui.keepsakes.close()
	verify(g.s.charm,"amulet")
	await snap("legion-equipped")
	ui.diary.select_person(a.N)
	ui.diary.page(1)
	await snap("tides")
	click(Vector2(1207,320))
	await process_frame
	verify(g.s.bless=="neows_talisman","blessing")
	ui.go("")
	ui.act("launch")
	await create_timer(.53).timeout
	await snap("talisman-loan")
	verify(titles()==["打击+","防御+"],"two actual upgraded faces on launch")
	var overlay=ui.reveal
	ui.render()
	verify(ui.reveal==overlay,"refresh cannot retrigger")
	click(Vector2(728,439))
	await process_frame
	verify(not is_instance_valid(ui.reveal) or not ui.reveal.visible,"skip animation")
	await snap("markers")
	# Advance the fixture to the final edge. A named site is no longer
	# guaranteed to be at its original numeric index on a procedural map.
	var hunter_site=a.target(g,a.N)
	g.s.pos=hunter_site
	g.s.pos=g.neighbors()[0]
	ui.act("move",hunter_site)
	ui.act("search_cache")
	ui.act("pass")
	await snap("inspect")
	click(Vector2(696,666))
	await process_frame
	verify(a.N in g.s.found,"collect proof")
	ui.go("bag")
	var lockers=ui.book.find_children("*","Button",true,false).filter(func(b):return b.text.begins_with("安全箱"))
	verify(lockers.size()==1,"one safety box entry")
	if lockers:click(lockers[0].get_rect().get_center())
	await process_frame
	verify(ui.tab=="locker","safe box")
	click(Vector2(322,305))
	await process_frame
	verify(g.s.safe.size()==1,"deposit")
	await snap("locker")
	ui.go("")
	g.s.pos=0
	g.s.pos=g.neighbors()[0]
	ui.act("move",0)
	ui.act("exit")
	ui.act("camp")
	ui.visit(a.N)
	ui.diary.open(0)
	click(Vector2(1180,650))
	await process_frame
	verify(g.s.tales[a.N]==1 and ui.diary.closing,"hand in")
	verify(ui.book.has_node("LevelRewards") and g.advances[0][0]==a.N,"reputation receipt")
	await snap("rank_rewards")
	ui.accept_advances()
	await snap("turnin")
	verify(ui.diary.closing.end in ui.book.find_child("Speech",true,false).text,"completion dialogue")
	ui.diary.done()
	verify(ui.diary.entry_list().has(a.N) and not ui.diary.entry_list().has("past/"+a.N+"/0"),"hide finished chapters by default")
	click(Vector2(398,213))
	await process_frame
	verify(ui.diary.archive and ui.diary.entry_list().has("past/"+a.N+"/0") and not ui.diary.entry_list().has(a.N),"history only")
	click(Vector2(398,213))
	await process_frame
	verify(not ui.diary.archive,"back to current")
	await create_timer(.68).timeout
	ui.visit(a.I)
	await snap("warrior")
	click(Vector2(968,393))
	await process_frame
	verify(ui.tab=="journal" and ui.diary.person==a.I and ui.diary.section==2,"scroll opens commissions")
	ui.visit(a.N)
	click(Vector2(1223,469))
	await process_frame
	verify(ui.tab=="journal" and ui.diary.person==a.N and ui.diary.section==3,"rewards entry")
	ui.diary.page(1)
	for key in g.stock_keys():g.s[key]=100
	g.s.deck[8]="WanderStrike:1~i"
	ui.render()
	await create_timer(.35).timeout
	click(Vector2(1207,374))
	await create_timer(.50).timeout
	await snap("talisman")
	verify(titles()==["打击+","防御+"] and g.s.deck[8]=="WanderStrike:1~i+" and g.s.deck[17]=="WanderDefend:0~i+","mixed tiers when purchased")
	await create_timer(1.25).timeout
	verify(not is_instance_valid(ui.reveal),"auto dismiss")
	for i in 9:g.s.deck[i]=g.upgrade(g.s.deck[i])
	ui.act("tide_forge","neows_talisman")
	await create_timer(.75).timeout
	verify(titles()==["防御+"],"only the remaining card")
	ui.reveal.dismiss()
	await process_frame
	for i in range(9,18):g.s.deck[i]=g.upgrade(g.s.deck[i])
	ui.act("tide_buy","neows_talisman")
	verify(not is_instance_valid(ui.reveal),"no phantom pair")
	ui.open_work(1)
	await snap("costs")
	g.fresh()
	ui.go("deck")
	await create_timer(.28).timeout
	var plus=ui.book.find_children("*","Button",true,false).filter(func(b):return b.text=="升级")
	verify(plus.size()==22 and not plus[0].disabled and plus[-1].disabled and "刻印台 3 级" in plus[-1].tooltip_text,"deck gates and tooltip")
	plus[0].pressed.emit()
	await create_timer(.75).timeout
	verify(titles()==["打击+"],"workshop reveal")
	ui.reveal.dismiss()
	await process_frame
	ui.act("upgrade",1)
	verify(not is_instance_valid(ui.reveal),"insufficient stock")
	ui.go("")
	g.s.rep[a.N]=32
	g.s.bless="neows_talisman"
	var initial=g.s.duplicate(true)
	verify(g.act("launch"),"guest fixture")
	var packet={"s":g.s}
	g.s=initial
	ui.net.guest=true
	ui.net.ready=true
	ui.net.receive_state(packet.duplicate(true))
	ui.render()
	await create_timer(.77).timeout
	verify(titles()==["打击+","防御+"],"guest confirmed departure")
	ui.reveal.dismiss()
	await process_frame
	ui.net.receive_state(packet.duplicate(true))
	ui.render()
	verify(not is_instance_valid(ui.reveal),"no repeat on sync")
	ui.net.guest=false
	ui.net.ready=false
	g.fresh()
	ui.diary.open(0)
	var first=ui.diary.entry_list()
	verify(first.size()==4 and "寻·观者" not in first and "寻·铁匠·烬锤" in first,"handbook gates")
	g.s.quest="done"
	g.s.crew=a.PEOPLE.duplicate()
	for id in g.stock_keys():g.s[id]=150
	for who in a.PEOPLE:g.s.rep[who]=a.XP[-1]
	for who in [a.WITCH,a.EYE,"佩尔"]:
		ui.diary.open(3,who)
		ui.diary.page(2)
		await process_frame
	ui.act("enchant","relics/0/PaelRune")
	verify(g.Bonds.seal(g.s.relics[0])=="PaelRune","enchant")
	ui.diary.open(3,a.EYE)
	ui.diary.page(2)
	ui.diary.seals.select(ui,"deck/0",g.s.deck[0])
	await snap("enchant")
	ui.diary.seals.apply(ui,false)
	verify(g.Bonds.seal(g.s.deck[0])=="EyeA","ink")
	ui.open_work(4)
	ui.production_tab(3)
	ui.act("cook","素叶卷")
	verify(g.s.meal=="素叶卷","cook")
	ui.visit("愚者")
	ui.go("study")
	ui.choose_tier(3)
	await process_frame
	verify(ui.tier==3,"mythic teaching")
	g.fresh()
	g.s.quest="done"
	g.s.crew.append(a.I)
	g.s.tales[a.I]=6
	ui.visit(a.I)
	verify(not a.unlocked(g,a.I),"next chapter hidden")
	g.s.rep[a.I]=a.XP[5]
	g.s.tales[a.I]=7
	ui.diary.open(1,a.I,a.I)
	var route=g.world.story.lines[a.I][7].trail
	for step in 3:
		if step:g.s.leads[a.I]=step
		ui.render()
		await process_frame
		var visible=PackedStringArray(ui.book.find_children("*","Label",true,false).map(func(item):return item.text))
		for j in [1,2]:
			verify((route[j].prompt in " ".join(visible))==(j==step),"only current lead shown")
	g.fresh()
	g.s.lv=5
	g.notify_levels(1)
	a.gain(g,a.N,32)
	ui.go("deck")
	await process_frame
	verify(g.advances.size()==2 and ui.book.has_node("LevelRewards"),"combined unlock receipt")
	ui.accept_advances()
	verify(g.advances.is_empty() and not ui.book.has_node("LevelRewards"),"receipt dismissed")
	for id in g.world.journey:
		verify(ui.texture("res://images/atlases/relic_atlas.sprites/"+id+".tres") is Texture2D,"native icon "+id)
	for key in g.stock_keys():g.s[key]=200
	g.s.bench[5]=4
	ui.open_work(5)
	ui.cycle_imprints("factory")
	await process_frame
	verify(ui.imprint_area=="factory" and ui.chosen==0,"regional imprint tab")
	ui.diary.open(0)
	verify(not ui.diary.entry_list().has("summit"),"hidden finale before hearing")
	g.s.finale.keys=["overgrowth"]
	g.Finale.hear(g)
	ui.diary.choose("summit")
	verify("1 / 8" in ui.book.get_node("SummitProgress").text,"summit keys counted")
	g.s.finale.keys=g.Finale.MAPS.duplicate()
	g.s.finale.gates=g.Finale.MAPS.duplicate()
	ui.render()
	verify("8 / 8" in ui.book.get_node("SummitProgress").text,"all gates lit")
	g.s.finale.won=true
	ui.diary.toggle_archive()
	ui.diary.choose("past/summit")
	verify(ui.book.find_children("*","Label",true,false).any(func(l):return ui.diary.SUMMIT.end in l.text),"summit closing speech")
	print("CHRONICLE_UI_DONE failures=",errors)
	fixture.release()
	quit(int(errors>0))
