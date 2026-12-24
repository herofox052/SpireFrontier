extends SceneTree

# Supply the same arguments as tests/lantern.gd. The game pack provides only
# interface scenes. Save reads/writes and the native engine are memory fakes.
const F=preload("res://SpireFrontier/demo/finale.gd")
const Model=preload("res://SpireFrontier/demo/expedition.gd")
var v
var save=""
var sheet=""
var failures=0
var pending={}
var launches=0
var fixture
var output=""
var pictures=false

func _initialize():call_deferred("test")
func check(ok,why):
	if ok:return true
	printerr("FINALE_UI_FAIL ",why)
	failures+=1
	return false
func snapshot(name):
	await process_frame
	if pictures and DisplayServer.get_name()!="headless":
		await create_timer(1.9 if name=="climb" else .26).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("finale-"+name+".png"))

func attach():
	v=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	v.sheet=sheet
	v.embedded=true
	v.can_open=func():return true
	v.read_save=func():return save
	v.write_save=func(data):
		save=data
		return true
	v.launch_engine=func(data):
		launches+=1
		pending=v.g.integers(JSON.parse_string(data))
	root.add_child(v)
	check(v.fatal=="" and not v.finale_dev.active() and not v.demo_test,"campaign entry")
	v.open_game()

func node(id):
	return v.book.find_child(id,true,false)

func button(method,arg=null):
	for b in v.book.find_children("*","BaseButton",true,false):
		if not b.is_visible_in_tree():continue
		for connection in b.pressed.get_connections():
			var cb=connection.callable
			if cb.get_method()!=method:continue
			var bound=cb.get_bound_arguments()
			if arg==null or (bound.size() and bound[0]==arg):return b
	return null

func tap(control,label,point=null):
	if not check(is_instance_valid(control) and control.is_visible_in_tree(),"visible "+label):return false
	if control is BaseButton and not check(not control.disabled,"enabled "+label):return false
	var xy=control.get_global_transform_with_canvas()*(point if point else control.size*.5)
	for pressed in [null,true,false]:
		var event=InputEventMouseMotion.new() if pressed==null else InputEventMouseButton.new()
		if pressed!=null:
			event.pressed=pressed
			event.button_index=MOUSE_BUTTON_LEFT
		event.position=xy
		root.push_input(event,true)
	return true

func ledger():
	var b=node("FinaleLedger")
	if not check(b!=null,"ledger at district "+str(v.district)):return false
	for name in ["ResetCamp","PartyStatus"]:
		var other=node(name)
		if other:check(not b.get_global_rect().intersects(other.get_global_rect()),"ledger overlaps "+name)
	tap(b,"open ledger")
	return check(v.finale.mode=="hall","ledger reachable by mouse")

func battle(expected):
	await process_frame
	await process_frame
	if not check(v.inside_engine and pending.get("encounter")==expected,"request "+expected):return false
	check(pending.percent==100,"fixed difficulty")
	var key=pending.key
	pending={}
	v.engine_return(JSON.stringify({"key":key,"hp":41,"growth":0,"win":true,"used":[],"hunt":0}))
	return true

func run():
	attach()
	await process_frame
	for i in 8:
		if i:v.act("region",F.MAPS[i])
		if not tap(node("PartyLaunch"),"depart "+str(i)):return
		if not check(v.s.stage=="map" and v.s.pos==0,"expedition origin"):return
		if not i:
			if not check(node("TraceUnlocked")!=null and node("SpeakerIcon")!=null,"neow marks the hidden boss"):return
			await snapshot("unlocked")
			if not tap(button("acknowledge"),"acknowledge hidden boss"):return
			await snapshot("trace")
		if not tap(node("TraceBeyond"),"hidden encounter"):return
		if not check(v.finale.mode=="story" and node("HiddenStory")!=null and not v.inside_engine,"readable history"):return
		if i==7:
			check(v.book.find_children("*","Label",true,false).any(func(n):return "八位先古之民" in n.text),"the lost traveller's history")
			await snapshot("history")
		if not tap(button("fight_hidden"),"challenge hidden"):return
		if not await battle(F.wild_id(i)):return
		if not check(v.s.stage=="map" and v.s.visited==[0] and v.s.finale.keys.size()==i+1,"immediate extraction after hidden boss"):return
		if i in [3,7]:
			if not check(v.finale.mode=="farewell" and node("FarewellWords")!=null,"dedicated hidden boss dialogue"):return
			check(("满员准备接引" if i==3 else "第一次见到我的时候，我长什么样？") in node("FarewellWords").text,"original farewell text")
			await snapshot("letter" if i==3 else "farewell")
			if not tap(node("CloseMemory"),"read personal story"):return
			check(not v.s.has("key_story") and not v.finale.active(),"story closed")
		if i==3:await snapshot("key")
		if not tap(node("SafeExit"),"safe extraction"):return
		if not tap(button("act","camp"),"return to camp"):return
		if not i:
			check(v.finale.mode=="hear","Neow introduces the keys")
			await snapshot("hearing")
			if not tap(button("accept"),"accept commission"):return
			if not check(v.s.finale.heard and v.district==3,"return to sanctuary"):return
			if not ledger():return
			check(button("enter")==null,"no early gate")
			tap(button("back"),"leave ledger")
			tap(node("BackToCamp"),"camp overview")
		await process_frame
	check(v.s.stage=="camp" and v.s.finale.keys==F.MAPS and v.district==4,"eight keys")
	await snapshot("overview")
	if not ledger():return
	tap(button("back"),"back to overview")
	if not tap(v.camp_ui.stage,"temple hotspot",Vector2(1062,211)):return
	if not check(v.district==3 and node("Ancient_neow")!=null,"Neow appears in the hall"):return
	await snapshot("sanctuary")
	if not tap(button("select","捏奥"),"Neow portrait"):return
	if not check(v.resident=="捏奥" and node("FinaleLedger")==null,"no overlay covering dialogue"):return
	tap(button("dismiss"),"dismiss portrait")
	if not check(node("FinaleLedger")!=null,"restore hall after dialogue"):return
	for i in 8:
		if not ledger():return
		if i==0:
			await snapshot("hall")
			if not tap(button("read_memory",7),"reread the lucky traveller"):return
			check(v.finale.mode=="memory" and node("FarewellWords")!=null,"replay on demand")
			if not tap(node("CloseMemory"),"close memory"):return
		if not tap(button("pick",i),"gate "+str(i)):return
		if not check(v.finale.mode=="preview" and v.finale.at==i,"preview "+str(i)):return
		if i==1:await snapshot("gate")
		if not tap(button("enter",i),"enter gate "+str(i)):return
		check(v.finale.mode=="climb","gate interlude "+str(i))
		if i==1:await snapshot("climb")
		tap(button("skip"),"skip interlude "+str(i))
		if not await battle(F.gate_id(i)):return
		if not check(v.s.stage=="report" and v.s.finale.gates.size()==i+1,"settle gate"):return
		if i==3:await snapshot("reward")
		if not tap(button("act","camp"),"re-equip"):return
		await process_frame
	v.queue_free()
	await process_frame
	attach()
	check(v.s.finale.gates==F.MAPS and v.s.finale.heard and not v.finale.active(),"restore with no repeat briefing")
	if not ledger():return
	tap(button("pick",8),"visit summit")
	tap(button("enter",8),"architect")
	if not check(v.finale.mode=="climb" and v.finale.stage.idx==8,"summit intro"):return
	if not tap(button("skip"),"skip summit intro"):return
	if not await battle(F.LAST):return
	if not check(v.finale.mode=="ending" and v.s.finale.won,"draw the ninth door"):return
	await snapshot("ending")
	var door=v.finale.door
	var transform=door.get_global_transform_with_canvas()
	for n in 43:
		var event
		if n==0 or n==42:
			event=InputEventMouseButton.new()
			event.pressed=n==0
			event.button_index=MOUSE_BUTTON_LEFT
		else:
			event=InputEventMouseMotion.new()
			event.button_mask=MOUSE_BUTTON_MASK_LEFT
		event.position=transform*door.route[n]
		root.push_input(event,true)
	check(door.progress>40 and not door.sent,"manual drawing follows the drag")
	tap(button("finish"),"auto draw")
	if not check(door.autoplay,"draw button is clickable"):return
	for n in 100:
		door._process(.02)
		if door.sent:break
	check(door.sent,"door opens")
	await snapshot("exit")
	tap(button("extract"),"ultimate safe extraction")
	check(v.s.stage=="camp" and v.s.finale.won and node("FinaleCongratulations")!=null,"return after ending")
	await snapshot("congratulations")
	if not tap(button("resume_camp"),"stay at sanctuary"):return
	check(not v.finale.active() and v.district==3,"return to sanctuary")
	check(F.gate_issue(v.g,8)=="" and F.gate_issue(v.g,0)=="","replay all gates")
	if not ledger():return
	check(button("pick",8)!=null,"replay summit button")
	check(launches==17,"all seventeen encounters exactly once")

func test():
	var args=OS.get_cmdline_user_args()
	sheet=FileAccess.get_file_as_string(args[0])
	output=args[1]
	pictures=args.size()>4 and args[4]=="image"
	fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	var g=Model.new()
	g.native_engine=true
	check(g.setup(sheet)=="","campaign data")
	g.s.quest="done"
	g.s.crew.append("铁甲战士")
	g.s.lv=42
	# tests/finale.gd verifies the 47 individual site wins. Here start with
	# a completed ledger and no keys, then use the actual map buttons.
	for id in F.MAPS:g.s.finale.lines[id]=g.world.maps[id].generator.biomes.map(func(z):return z.name)
	g.s.finale.notice=F.MAPS[0]
	save=JSON.stringify(g.s)
	await run()
	check(launches==17 and v.s.finale.won,"complete story")
	v.queue_free()
	await process_frame
	fixture.release()
	print("FINALE_UI_DONE launches=",launches," failures=",failures)
	quit(1 if failures else 0)
