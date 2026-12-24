extends SceneTree

# Two real overlays and click targets. Only Steam's callback and transport are
# replaced, so this test neither sends invitations nor accesses the clipboard.
var views=[]
var queue=[[],[]]
var accounts=["白桦","雨夜守灯人"]
var linked=false
var online=true
var permitted=false
var failures=0
var out
var copied=false

func _initialize():call_deferred("scenario")
func verify(ok,msg):
	if not ok:
		failures+=1
		printerr("LOBBY_FAIL ",msg)
func transport(op,_arg,data,who):
	match op:
		"identity":return {"name":accounts[who],"online":true} if online else {"error":"offline"}
		"friends":return {"friends":[{"name":accounts[1-who],"id":"fake","playing":true}]}
		"invite","join","paste":
			if op!="invite":linked=true
			return {"name":accounts[1-who],"token":"fixture"}
		"copy":copied=true
		"poll":
			if not online:return {"error":"Steam 未连接"}
			if not linked:return {"state":"waiting"}
			var messages=queue[who]
			queue[who]=[]
			return {"state":"connected","chunks":messages}
		"send":queue[1-who].append(data)
		"close":
			# Steam sockets have independent receive queues per connection.
			linked=false
			queue=[[],[]]
	return {}
func settle():
	for i in 10:await process_frame
func snap(person,file):
	for u in views:u.visible=u==person
	if DisplayServer.get_name()=="headless":return
	await create_timer(.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file+".png"))
func button(person,id):
	for b in person.book.find_children("*","Button",true,false):
		if b.name==id or b.text==id:return b
	return null
func press(person,id):
	for u in views:u.visible=u==person
	await process_frame
	var b=button(person,id)
	verify(b!=null and not b.disabled,"button "+id)
	if not b:return
	var pos=b.get_global_transform_with_canvas()*(b.size*.5)
	var move=InputEventMouseMotion.new()
	move.position=pos
	root.push_input(move,true)
	for down in [true,false]:
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=pos
		click.pressed=down
		root.push_input(click,true)

func scenario():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	for i in 2:
		var ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
		ui.demo_test=true
		ui.embedded=true
		ui.can_open=func():return permitted
		ui.steam_api=transport.bind(i)
		ui.sheet=FileAccess.get_file_as_string(args[0])
		root.add_child(ui)
		views.append(ui)
	var host=views[0]
	var guest=views[1]
	permitted=true
	host.open_game()
	await settle()
	for i in 5:verify(host.net.action("store",0),"camp allows removing cards")
	host.render()
	await settle()
	verify(button(host,"PartyLaunch").disabled and button(host,"PartyLaunch").text=="牌组还缺 1 张","solo deck warning")
	verify(not host.net.action("launch") and host.s.stage=="camp","short solo deck")
	await press(host,"PartyMenu")
	await snap(host,"party-online")
	await press(host,"邀请")
	await settle()
	verify(host.net.hosting and not host.net.live and host.net.roster.size()==1,"pending not in count")
	verify(not host.net.action("launch") and host.s.stage=="camp","waiting blocks launch")
	await snap(host,"party-pending")
	await press(host,"复制邀请")
	verify(copied,"explicit copy")
	permitted=false
	guest.steam_invited(accounts[0])
	await settle()
	verify(not guest.opened and not guest.net.guest,"main menu not ready")
	permitted=true
	await settle()
	verify(guest.opened and guest.tab=="net" and host.net.live and guest.net.live,"accepted callback joins from menu")
	verify(host.net.roster.size()==2 and guest.net.roster[0].name==accounts[0],"actual leader name")
	for participant in [host,guest]:
		var request={}
		participant.combat_names(request)
		verify(request.get("names",[]).slice(0,2)==accounts and request.slot==participant.net.me,"battle names from party seats")
	verify(not guest.net.ready and not host.net.can_start(),"no implicit ready")
	for i in 5:verify(guest.net.action("store",0),"guest can edit in camp")
	guest.render()
	await settle()
	verify(button(guest,"PartyLaunch").disabled and button(guest,"PartyLaunch").text=="牌组还缺 1 张","guest deck warning")
	guest.net.prepare()
	verify(not guest.net.preparing and not guest.net.ready and not host.net.peers[1].ready,"short deck cannot ready")
	verify(guest.net.action("add",0),"guest refills")
	guest.render()
	await settle()
	await snap(guest,"party-member")
	await press(guest,"准备就绪")
	verify(guest.net.preparing and not guest.net.ready,"await leader confirmation")
	host.net.publish()
	await settle()
	verify(guest.net.ready and not host.net.can_start() and button(host,"PartyLaunch").disabled,"leader short after guest ready")
	verify(not host.net.action("launch") and not host.net.running and host.net.remote.s.stage=="camp","short leader blocks entire party")
	verify(host.net.action("add",0) and host.net.can_start(),"leader refills without resetting guest readiness")
	await press(guest,"取消准备")
	await settle()
	verify(not guest.net.ready and not host.net.can_start(),"cancel ready")
	for member in views:
		member.g.native_engine=true
		member.s.finale.keys=member.g.Finale.MAPS.duplicate()
		member.s.finale.heard=true
	await press(guest,"准备就绪")
	await settle()
	host.finale.enter(3)
	await settle()
	verify(guest.finale.following and guest.finale.mode=="climb" and guest.finale.at==3,"synced rescue call")
	if guest.finale.following:
		var left=host.finale.stage
		var right=guest.finale.stage
		left.t=left.cue_at
		await settle()
		await press(host,"回应救援信号")
		await settle()
		verify(guest.net.triggered,"early gesture received")
		right.t=right.cue_at
		await settle()
		verify(right.r>=0 and not right.waiting and guest.s.stage=="camp","late client catches up")
		host.finale.back()
		await settle()
		verify(not guest.finale.active() and not guest.finale.following and guest.net.ready,"cancel returns both to lobby")
	host.finale.mode=""
	for member in views:member.g.native_engine=false
	host.net.remote.native_engine=false
	host.render()
	host.net.peers[1].last=host.net.now()-13000
	host.net.tick()
	verify(not host.net.can_start(),"heartbeat stale")
	guest.net.send_obj({"t":"ping"})
	await settle()
	verify(host.net.can_start(),"heartbeat recovered")
	await snap(host,"party-ready")
	await press(host,"返回")
	await settle()
	verify(host.book.has_node("PartyStatus") and not button(host,"PartyLaunch").disabled,"camp roster")
	await snap(host,"party-camp")
	host.s.quest="offered"
	verify(not host.net.action("launch") and not host.net.running and host.net.remote.s.stage=="camp","no partial launch")
	host.s.quest="search"
	verify(host.net.action("region","underdocks"),"leader chooses harbor")
	await settle()
	verify(guest.s.map=="underdocks","lobby shares destination")
	host.render()
	await settle()
	await press(host,"队长进入暗港")
	await settle()
	verify(host.s.stage=="map" and guest.s.stage=="map" and host.s.layout.nodes==guest.s.layout.nodes,"leader launches both")
	verify(host.net.peers[1].arrived,"map acknowledgement")
	await snap(guest,"party-map")
	for u in views:
		u.net.stop()
		u.g.fresh()
		u.render()
		u.go("net")
	queue=[[],[]]
	await settle()
	await press(host,"邀请")
	await settle()
	await press(guest,"PasteInvite")
	await settle()
	verify(host.net.live and guest.net.live,"paste fallback")
	online=false
	for u in views:u.refresh_account()
	await settle()
	for u in views:
		verify(not u.net.live and u.net.failure!="" and not u.net.action("launch"),"disconnect guard")
		u.go("")
		verify(button(u,"ReviewParty")!=null,"guard survives tab change")
	await snap(host,"party-disconnected")
	await press(host,"ReviewParty")
	await settle()
	await press(host,"AcknowledgeDisconnect")
	await settle()
	verify(host.net.failure=="" and not host.net.hosting and host.s.stage=="camp","explicit solo fallback")
	online=true
	host.connect_friend("fake")
	host.net.peers[1].created-=301000
	await settle()
	verify(not host.net.hosting and host.net.failure!="" and not host.net.action("launch"),"expired invitation")
	host.disconnect_friend()
	host.connect_friend("fake")
	guest.g.fingerprint="wrong"
	guest.steam_invited(accounts[0])
	await settle()
	verify("v0.35.0" in guest.net.failure and not guest.net.live,"incompatible peer")
	for u in views:u.net.stop()
	print("LOBBY_UI_DONE failures=",failures)
	fixture.release()
	quit(1 if failures else 0)
