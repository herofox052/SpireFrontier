extends CanvasLayer

const PackView=preload("res://SpireFrontier/demo/pack_view.gd")
const MaterialCodex=preload("res://SpireFrontier/demo/material_codex.gd")
var codex
const Wanderer=preload("res://SpireFrontier/demo/wanderer.gd")
const UpgradeReveal=preload("res://SpireFrontier/demo/upgrade_reveal.gd")
var reveal
const ArrivalReveal=preload("res://SpireFrontier/demo/arrival_reveal.gd")
var arrival
const Motion=preload("res://SpireFrontier/demo/motion.gd")
var sound:Callable
var last_hover=-100
var travel=false
var camera=Vector2.ZERO
var zoom=1.
var camera_ready=false
var swap_from=-1
var shown=""
var district=4
var assist_tick:Callable
var sync_mirror:Callable
var bottle_page=0
var replica=""
var replica_failed=""
var mirror_frame=""
var mirror_picks=""
var mirror_started=0
var assisting={}
var next_frame=0
var squad_note:Label
var aim=-1
var last_foe_motion=""
var impact_fight=""
var impact_seq=0
var last_hero_motion={}
var resident=""
var wanted=""
var show_locked=false
var fusion=[]
var fusion_from=""
var focus_item=-1
var pack_page=0
var pack_ui
var camp_ui
var region_menu=preload("res://SpireFrontier/demo/region_menu.gd").new(self)
var camp_names=false
var label_switch
const Native=preload("res://SpireFrontier/demo/native.gd")
var finale=preload("res://SpireFrontier/demo/finale_view.gd").new(self)
var finale_dev=preload("res://SpireFrontier/demo/finale_dev.gd").new(self)
var leave_lamp:Callable
var lantern=preload("res://SpireFrontier/demo/lantern_trial.gd").new(self)
var tide=preload("res://SpireFrontier/demo/prologue.gd").new(self)
var tutorial=preload("res://SpireFrontier/demo/tutorial.gd").new(self)
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
const Camp=preload("res://SpireFrontier/demo/camp.gd")
const Halo=preload("res://SpireFrontier/demo/rarity.gd")
const C=Halo.COLORS
const CARD_COLORS=Native.CARD_COLORS
const GOLD="ffdb92"
const IVORY="f3ecdc"
const TEAL="88e5cf"
const DIM="a1b9bd"
const RED="ff9983"
var g=Model.new()
var net
var s:
	get:return g.s
var embedded=false
var launch_engine:Callable
var menu_shield:Control
var native_transition=false:
	set(value):
		native_transition=value
		sync_menu_shield()
var inside_engine=false:
	set(value):
		inside_engine=value
		sync_menu_shield()
var battle_chart
var tip_relic:Callable
var inspect_relic:Callable
var use_gear:Callable
var gear_state:Callable
var gear_left:Callable
var gear_locked:Callable
var card_trail:Callable
var pending_origin=null
var diary=preload("res://SpireFrontier/demo/forest_menu.gd").new(self)
var gear_ui=preload("res://SpireFrontier/demo/relic_ui.gd").new(self)
var keepsakes=preload("res://SpireFrontier/demo/keepsake_ui.gd").new(self)
var start_error=""
var engine_queued=false
var sheet=""
var read_save:Callable
var write_save:Callable
var backup_save:Callable
var can_open:Callable
var field
var book
var launcher
var font
var tab=""
var page=0
var chosen=0
var building=0
var tier=0
var card_scroll={}
var category=0
var steam_api:Callable
var invitation=""
var auto_join=false
var next_identity=0
var squad=preload("res://SpireFrontier/demo/party_ui.gd").new(self)
var search=""
var current=""
var notice=""
var save_error=""
var fatal=""
var confirming=false
var last_size=Vector2.ZERO
var tex_cache={}
var portrait_dir=OS.get_executable_path().get_base_dir().path_join("mods/SpireFrontier/portraits")
var last_serial=-1
var opened=false:
	set(value):
		opened=value
		sync_menu_shield()
var refreshing=false
var demo_test=false
var drag_card=-1
var drag_piece
const V=Vector2(1440,810)
const MAP="res://images/atlases/ui_atlas.sprites/map/icons/map_"

func sync_menu_shield():
	if not is_instance_valid(menu_shield):return
	menu_shield.visible=native_transition or (opened and not inside_engine)

func _ready():
	# Remain behind the mod's UI, including during the fade to/from a native run.
	# A viewport-sized panel also intercepts clicks in letterbox margins.
	menu_shield=Control.new()
	menu_shield.name="FrontierMenuShield"
	menu_shield.mouse_filter=Control.MOUSE_FILTER_STOP
	menu_shield.mouse_force_pass_scroll_events=false
	add_child(menu_shield)
	menu_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sync_menu_shield()
	font=SystemFont.new()
	font.oversampling=2.0
	font.multichannel_signed_distance_field=false
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	field=Control.new()
	add_child(field)
	field.size=V
	field.mouse_filter=Control.MOUSE_FILTER_IGNORE
	book=field
	launcher=button(g.MOD_TITLE+"   F8",1170,663,232,54,open_game,1,21)
	launcher.tooltip_text="SpireFrontier   /   搜索、战斗、撤离"
	var from_disk=""
	if embedded:
		if not lantern.active() and not finale_dev.active() and read_save.is_valid():from_disk=read_save.call()
	else:
		var args=OS.get_cmdline_user_args()
		var master=ProjectSettings.globalize_path("res://").path_join("../data/cards.csv").simplify_path()
		if args.size() and args[0].ends_with(".csv"):master=args[0]
		if sheet.is_empty():sheet=FileAccess.get_file_as_string(master)
		if not lantern.active() and not finale_dev.active() and not demo_test and FileAccess.file_exists("user://expedition-v2.json"):from_disk=FileAccess.get_file_as_string("user://expedition-v2.json")
	g.native_engine=embedded and launch_engine.is_valid()
	fatal=g.setup(sheet)
	if fatal=="" and from_disk=="" and not demo_test:g.fresh(true)
	if fatal=="" and from_disk!="":
		if not g.restore(from_disk):fatal="营地记录格式不匹配，已暂停写入以保护存档。"
		elif g.in_engine() and s.has("receipt"):
			if not g.settle(s.receipt):fatal="战斗结算记录无效，已停止写入"
		elif s.stage=="battle":g.depart_battle()
	if fatal=="" and s.has("local_camera"):
		var saved=s.local_camera
		s.erase("local_camera")
		if s.stage not in ["camp","report"] and saved is Array and saved.size()==3 and saved.all(func(n):return n is int):
			camera=Vector2(saved[0],saved[1])/1000.
			zoom=clampf(saved[2]/1000000.,.1,1.6)
			camera_ready=true
	net=Link.new(g)
	net.transport=steam_api
	if finale_dev.active():
		net.transport=Callable()
		reframe()
		launcher.text="终章试炼   F8"
		finale_dev.pending=fatal==""
		return
	refresh_account()
	reframe()
	if not embedded:open_game()
	elif lantern.active() and fatal=="":
		lantern.pending=true
		launcher.text="沉钟之门    F8"

func reframe():
	last_size=get_viewport().get_visible_rect().size
	var factor=minf(last_size.x/V.x,last_size.y/V.y)
	field.scale=Vector2.ONE*factor
	field.position=(last_size-V*factor)*.5
func checkpoint():
	if finale_dev.active() or lantern.active() or fatal!="" or demo_test:return
	# Camera state is local even when the host replaces the guest snapshot.
	var save=s.duplicate()
	save.erase("assist")
	save.erase("reinforcement")
	# A live shared cache has exactly one persistent copy on disconnect.
	if save.get("cache_copy",false):
		save.erase("cache_copy")
		save.erase("cache_node")
		save.floor=[]
		if save.stage=="loot":save.stage="map"
	if camera_ready and s.stage not in ["camp","report"]:
		save.local_camera=[roundi(camera.x*1000),roundi(camera.y*1000),roundi(zoom*1000000)]
	var text=JSON.stringify(save)
	var ok=false
	if embedded:
		if write_save.is_valid():ok=write_save.call(text)
	else:
		var f=FileAccess.open("user://expedition-v2.json",FileAccess.WRITE)
		if f:
			f.store_string(text)
			f.close()
			ok=true
	save_error="" if ok else "存档写入失败，请勿关闭"
func open_game():
	if opened:return
	if finale_dev.active() and fatal=="":
		finale_dev.begin()
		return
	if lantern.pending or (embedded and lantern.active()):
		lantern.begin()
		return
	if embedded and can_open.is_valid() and not can_open.call():return
	if embedded:get_viewport().gui_release_focus()
	opened=true
	launcher.hide()
	tutorial.resume()
	tide.resume()
	if tutorial.step<0 and invitation!="" and s.get("stage")=="camp":tab="net"
	render()
func show_upgrades(keys,source,temporary=false):
	if keys.is_empty():return
	if is_instance_valid(reveal):reveal.dismiss()
	reveal=UpgradeReveal.new()
	reveal.present(self,keys,source,temporary)

func close_game():
	keepsakes.close()
	if is_instance_valid(arrival):arrival.dismiss()
	if is_instance_valid(codex):codex.dismiss()
	region_menu.dismiss()
	net.cancel_intro()
	finale.sharing=false
	finale.following=false
	finale.mode=""
	if is_instance_valid(reveal):reveal.dismiss()
	if (net.hosting or net.guest) and tab!="leave":
		go("leave")
		return
	net.stop()
	checkpoint()
	if not embedded:
		get_tree().quit()
		return
	opened=false
	tab=""
	if is_instance_valid(book) and book!=field:book.queue_free()
	book=field
	launcher.show()
func _exit_tree():
	if net:net.stop()
func begin_card(index,piece):
	drag_card=index
	drag_piece=piece
func mount_relics(inventory):
	gear_ui.mount(inventory)

func close_chart():
	if is_instance_valid(battle_chart):
		battle_chart.hide()
		battle_chart.queue_free()
	battle_chart=null

func biome_backdrop(region,zone):
	return preload("res://SpireFrontier/demo/biome_art.gd").backdrop(self,region,zone)

func battle_map():
	if keepsakes.active():return
	if s.has("door") or not inside_engine or tide.mode!="" or mirror_picks!="":return
	if is_instance_valid(battle_chart):
		close_chart()
		return
	var prev=book
	battle_chart=Control.new()
	battle_chart.name="BattleChart"
	field.add_child(battle_chart)
	book=battle_chart
	book.size=V
	var block=ColorRect.new()
	block.color=Color("101e28")
	block.mouse_filter=Control.MOUSE_FILTER_STOP
	put(block,-3000,-3000,7440,6810)
	if not Native.new(self).map_view(true):close_chart()
	else:Motion.appear(book,0.,5)
	book=prev

func battle_wear():
	if not is_instance_valid(battle_chart):return
	var prev=book
	var cover=ColorRect.new()
	cover.name="BattleWear"
	cover.color=Color("081621f7")
	cover.mouse_filter=Control.MOUSE_FILTER_STOP
	cover.size=V
	battle_chart.add_child(cover)
	book=cover
	read_pile(true)
	button("返回地图",1188,92,176,45,cover.queue_free,3,17)
	book=prev

func _input(event):
	if keepsakes.active():
		if event is InputEventKey:
			if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_F8]:keepsakes.close()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(arrival) and arrival.visible and event is InputEventKey:
		if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER,KEY_F8]:arrival.dismiss()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(codex) and codex.visible:
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_F8]:
			codex.dismiss()
			get_viewport().set_input_as_handled()
		return
	if gear_ui.inspecting():return
	if region_menu.keys(event):
		get_viewport().set_input_as_handled()
		return
	if opened and not inside_engine and finale.keys(event):
		get_viewport().set_input_as_handled()
		return
	if opened and finale_dev.menu and event is InputEventKey:
		if event.pressed and event.keycode==KEY_ESCAPE:close_game()
		get_viewport().set_input_as_handled()
		return
	if lantern.mode!="" and lantern.developer and lantern.keys(event):
		get_viewport().set_input_as_handled()
		return
	if lantern.mode!="" and not inside_engine and event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode==KEY_ESCAPE:lantern.leave()
			elif event.keycode in [KEY_SPACE,KEY_ENTER]:lantern.light()
		get_viewport().set_input_as_handled()
		return
	if opened and not inside_engine and s.get("stage") in ["camp","report"] and g.advances and event is InputEventKey:
		if event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_ESCAPE,KEY_SPACE]:accept_advances()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(reveal) and reveal.visible and event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER]:
		reveal.dismiss()
		get_viewport().set_input_as_handled()
		return
	if inside_engine:
		if event is InputEventKey and is_instance_valid(battle_chart):
			if event.pressed and not event.echo and event.keycode in [KEY_M,KEY_ESCAPE]:
				var panel_wear=battle_chart.get_node_or_null("BattleWear")
				if panel_wear and event.keycode==KEY_ESCAPE:panel_wear.queue_free()
				else:close_chart()
			get_viewport().set_input_as_handled()
		return
	if opened and (tutorial.step>=0 or tide.mode!="") and event is InputEventKey and event.pressed:
		if not event.echo:
			if event.keycode==KEY_ESCAPE:
				if tide.mode!="":tide.cancel()
				else:tutorial.cancel()
			elif event.keycode==KEY_F8:close_game()
		get_viewport().set_input_as_handled()
		return
	if opened and drag_card>=0 and is_instance_valid(drag_piece):
		var point=field.get_local_mouse_position()
		if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			drag_piece.position=point
			drag_piece.scale=Vector2.ONE*.68
			drag_piece.z_index=9
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			var index=drag_card
			drag_card=-1
			if point.y<510:
				get_viewport().set_input_as_handled()
				act("play",index)
			else:call_deferred("render")
	if event is InputEventKey and event.pressed and not event.echo:
		if opened and s.stage=="camp" and tab=="" and event.keycode==KEY_TAB:
			if camp_ui and is_instance_valid(label_switch) and not g.Jobs.present(s,resident):toggle_marks()
			get_viewport().set_input_as_handled()
		elif opened and s.stage=="camp" and tab=="" and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			change_zone(posmod(district+(-1 if event.keycode in [KEY_LEFT,KEY_A] else 1),5))
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_F8:
			if embedded and not opened and can_open.is_valid() and not can_open.call():return
			if opened:close_game()
			else:open_game()
			get_viewport().set_input_as_handled()
		elif opened and event.keycode==KEY_SPACE and s.get("stage")=="battle" and not g.in_engine() and tab=="":
			get_viewport().set_input_as_handled()
			act("end")
		elif opened and event.keycode==KEY_ESCAPE:
			if tab=="fusion":go(fusion_from)
			elif tab!="":go("")
			elif s.stage=="camp" and resident!="" and camp_ui:camp_ui.dismiss()
			elif s.stage=="camp" and district!=4:change_zone(4)
			elif s.stage=="loot" and g.at_cache():act("pass")
			elif s.stage in ["loot","event"]:go("pause")
			else:close_game()
			get_viewport().set_input_as_handled()
func _process(_delta):
	if not net:return
	if get_viewport().get_visible_rect().size!=last_size:reframe()
	if lantern.mode!="":
		lantern.tick()
		return
	if finale_dev.active():
		if finale_dev.pending and can_open.is_valid() and can_open.call():finale_dev.begin()
		if inside_engine:gear_ui.refresh()
		return
	if lantern.pending and can_open.is_valid() and can_open.call():
		lantern.begin()
		return
	if net.now()>=next_identity:refresh_account()
	if auto_join:try_invitation()
	if not opened:
		if embedded and can_open.is_valid():launcher.visible=can_open.call()
		return
	if tide.mode!="":return
	var waiting=net.guest and net.running and not inside_engine and s.stage in ["map","loot"]
	var before=s.bag if waiting else []
	net.tick()
	if waiting and not is_same(before,s.bag) and s.stage in ["map","loot"]:
		fly_gains(before,s.bag,false)
	if inside_engine:gear_ui.refresh()
	if replica!="":
		pump_replica()
	elif inside_engine and assist_tick.is_valid():
		var reserved=s.get("reinforcement",{})
		for seat in assisting.keys():
			if not reserved.has(str(seat)) and net.now()>=next_frame:
				assist_tick.call(seat,"leave","")
				if net.now()>=next_frame:squad_note.text="同伴已离线"
				net.streams.erase(seat)
				net.inbox.erase(seat)
				assisting.erase(seat)
		if net.now()>=next_frame or reserved.size()>assisting.size() or net.inbox.values().any(func(q):return not q.is_empty()):
			next_frame=net.now()+70
			var statuses=[]
			for slot in reserved:
				var seat=int(slot)
				var first=not assisting.has(seat)
				var orders=net.inbox.get(seat,[])
				var payload=assist_tick.call(seat,JSON.stringify(reserved[slot]) if not net.streams.has(seat) else "",orders.pop_front() if orders else "")
				if first:assisting[seat]="赶来中"
				if payload!="":
					var body=JSON.parse_string(payload)
					var mate=body.team[1]
					var status="选牌" if body.pick.size() else "已结束" if body.done else "行动中"
					assisting[seat]="%d/%d %s"%[mate.hp,mate.max,"" if body.enemy else status]
					net.send_snapshot(s.battle_key,seat,payload)
				statuses.append(party_label(seat).left(9)+"  "+assisting[seat])
			if statuses and is_instance_valid(squad_note):
				squad_note.text="\n".join(statuses)
				squad_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
				squad_note.size=Vector2(395,27*statuses.size())
				squad_note.position=Vector2(1012,86)
	if net.dirty:
		net.dirty=false
		checkpoint()
	if net.changed:
		net.changed=false
		finale.follow()
		if not (finale.mode=="climb" and s.stage=="camp" or finale.mode=="ending" and s.stage=="report"):render()
	if s.has("arrivals") and s.stage=="camp":show_arrival()

func show_arrival():
	if keepsakes.active():return
	# Wait for the player's report and closing dialogue, even if a network
	# refresh or a reputation award landed on the same frame as the invite.
	if is_instance_valid(arrival) or not s.arrivals or fatal or inside_engine or refreshing:return
	if tutorial.step>=0 or finale.active() or g.advances or region_menu.active():return
	if is_instance_valid(reveal) and reveal.visible or is_instance_valid(codex) and codex.visible:return
	if tab not in ["","journal"] or (diary.closing if tab=="journal" else resident!=""):return
	arrival=ArrivalReveal.new()
	arrival.present(self,s.arrivals.front())

func box(fill,border="45616a",radius=7):
	var st=StyleBoxFlat.new()
	st.bg_color=Color(fill)
	st.border_color=Color(border)
	st.set_border_width_all(1)
	st.set_corner_radius_all(radius)
	return st
func put(n,x,y,w,h):
	n.position=Vector2(x,y)
	n.size=Vector2(w,h)
	book.add_child(n)
	return n
func panel(x,y,w,h,fill="102532ed",border="415663",radius=10):
	var p=Panel.new()
	p.add_theme_stylebox_override("panel",box(fill,border,radius))
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return put(p,x,y,w,h)
# Display names are independent of legacy save, quest and co-op identifiers.
func display_name_of(value):
	return str(value).replace("捏奥","涅奥").replace("特兹卡塔拉","特兹塔卡拉")
func tx(message,x,y,w,h,px=20,ink=IVORY,align=0,wrap=false):
	var n=Label.new()
	n.add_theme_font_override("font",font)
	n.add_theme_font_size_override("font_size",px)
	n.add_theme_color_override("font_color",Color(ink))
	n.text=display_name_of(message)
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.horizontal_alignment=align
	n.clip_text=true
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if wrap:n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return put(n,x,y,w,h)
func button(message,x,y,w,h,cb,kind=0,px=18):
	var n=Button.new()
	n.text=display_name_of(message)
	n.focus_mode=Control.FOCUS_NONE
	n.clip_text=true
	n.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	n.add_theme_font_override("font",font)
	n.add_theme_font_size_override("font_size",px)
	n.pressed.connect(cb)
	Motion.skin(n,kind)
	put(n,x,y,w,h)
	Motion.bind(n,n,minf(1.07,1.+10./w))
	sound_button(n)
	return n
func sfx(event):
	if not sound.is_valid():return
	if event=="hover":
		if Time.get_ticks_msec()-last_hover<85:return
		last_hover=Time.get_ticks_msec()
	sound.call(event)

func sound_button(b):
	b.mouse_entered.connect(func():
		if not b.disabled:sfx("hover"))
	b.button_down.connect(func():
		if b.disabled:return
		sfx("click")
		Motion.burst(self,field.get_local_mouse_position(),Color(GOLD),5))

func walk(i,target,origin):
	if travel or net.pending>net.now():return
	travel=true
	sfx("move")
	var marker=Motion.sprite(field,Wanderer.portrait(),origin,Vector2(56,56))
	marker.z_index=20
	Motion.burst(self,origin)
	var t=marker.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(marker,"position",(origin+target)*.5-Vector2(28,49),.13)
	t.tween_property(marker,"position",target-Vector2(28,28),.13)
	t.tween_callback(func():
		marker.queue_free()
		travel=false
		if opened and s.stage=="map" and tab=="":
			Motion.burst(self,target)
			act("move",i))

func edit(value,placeholder,x,y,w):
	var a=LineEdit.new()
	a.text=value
	a.placeholder_text=placeholder
	a.add_theme_font_override("font",font)
	a.add_theme_font_size_override("font_size",22)
	a.add_theme_stylebox_override("normal",box("091820","53737f"))
	a.add_theme_color_override("font_color",Color(IVORY))
	a.max_length=32
	return put(a,x,y,w,50)
func texture(path):
	if not tex_cache.has(path):
		var source=path
		# Some native relics ship outside the packed atlas.
		if path.begins_with("res://images/atlases/relic_atlas.sprites/") and not ResourceLoader.exists(path):
			var png=path.get_file().get_basename()+".png"
			for dir in ["res://images/relics/","res://images/relics/beta/"]:
				if ResourceLoader.exists(dir+png):
					source=dir+png
					break
		tex_cache[path]=load(source) if ResourceLoader.exists(source) else null
	return tex_cache[path]
func image(path,x,y,w,h):
	var res=texture(path)
	if not res:return false
	var n=TextureRect.new()
	n.texture=res
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	put(n,x,y,w,h)
	return true
func material_icon(id,x,y,sz):
	return image("res://SpireFrontier/demo/art/"+g.world.materials[id].art,x,y,sz,sz)
func stock_line(x,y,values=[],step=102):
	var j=0
	for id in ["stone","herb","ore","water","essence","energy"]:
		var mat=g.world.materials[id]
		var n=s[mat.stock] if values.is_empty() else values[j] if j<values.size() else 0
		j+=1
		if not values.is_empty() and n==0:continue
		material_icon(id,x,y+1,28)
		var label=tx(str(n),x+29,y,step-29,31,13 if step<70 and n>=100 else 16,IVORY)
		label.tooltip_text=mat.name
		var area=Control.new()
		area.tooltip_text=mat.name
		put(area,x,y,step-3,31)
		x+=step
func item_tone(key):
	var t=g.grade(key)
	return CARD_COLORS[t] if g.is_card(key) else C[t]

func icon(key,x,y,sz,quiet=false):
	if g.is_plan(key):
		panel(x+sz*.09,y+sz*.03,sz*.82,sz*.94,"173758","87caca",4)
		panel(x+sz*.03,y,sz*.94,sz*.09,"e6c78b","976737",3)
		panel(x+sz*.03,y+sz*.91,sz*.94,sz*.09,"e6c78b","976737",3)
		icon(g.plan_target(key),x+sz*.16,y+sz*.13,sz*.68)
		panel(x+sz*.19,y+sz*.82,sz*.62,2,"a6e1dc","a6e1dc",1)
		return
	if g.material_id(key)!="":
		material_icon(g.material_id(key),x,y,sz)
		return
	var is_card=g.is_card(key)
	var is_potion=g.world.potions.has(key)
	var t=g.grade(key)
	var file=""
	if is_card:
		if image(g.card_art(key),x,y,sz,sz):return
	elif is_potion:
		if t>0:
			var glow=Halo.new()
			glow.tier=t
			put(glow,x-6,y-6,sz+12,sz+12)
		file="potion_atlas.sprites/"+key.get_slice(":",0)
	elif g.active_item(key):
		gear_ui.icon(key,x,y,sz)
		return
	else:
		if not quiet or t>0:
			var glow=Halo.new()
			glow.tier=t
			put(glow,x-6,y-6,sz+12,sz+12)
		if key.get_slice(":",0) in g.Pael.RELICS:
			image("res://SpireFrontier/demo/art/harvest/"+key.get_slice(":",0)+".tres",x,y,sz,sz)
			return
		file="relic_atlas.sprites/"+g.relic_model(key.get_slice(":",0))
	if not image("res://images/atlases/"+file+".tres",x,y,sz,sz):
		tx(g.item_title(key).split(" · ")[-1].left(1),x,y,sz,sz,int(sz*.54),item_tone(key),1)

const INK="352422"
func ink_title(text,x,y,w,h,sz=20):
	var n=tx(text,x,y,w,h,sz,INK,1)
	n.add_theme_color_override("font_shadow_color",Color("ffe8b578"))
	n.add_theme_constant_override("shadow_offset_y",1)
	n.add_theme_constant_override("shadow_offset_x",0)
	return n
func sheet_bg(x,y,w,h):
	var plate=Motion.sprite(book,texture(Motion.UI+"submenu_panel.tres"),Vector2(x+w*.5,y+h*.5),Vector2(w,h))
	plate.stretch_mode=TextureRect.STRETCH_SCALE
	plate.self_modulate=Color(1.14,1.13,1.11)
	if not plate.texture:panel(x,y,w,h,"d4b78d","917655",16)
func ornament(cx,y,w,paper=false):
	var line=Line2D.new()
	line.width=1.3
	line.points=PackedVector2Array([Vector2(cx-w*.5,y),Vector2(cx,y),Vector2(cx+w*.5,y)])
	var ramp=Gradient.new()
	ramp.offsets=PackedFloat32Array([0,.5,1])
	ramp.colors=PackedColorArray([Color("dcc18100"),Color("efcc8fbd"),Color("dcc18100")])
	if paper:ramp.colors=PackedColorArray([Color("61402100"),Color("614021bd"),Color("61402100")])
	line.gradient=ramp
	book.add_child(line)
	var gem=Polygon2D.new()
	gem.polygon=PackedVector2Array([Vector2(cx-5,y),Vector2(cx,y-3),Vector2(cx+5,y),Vector2(cx,y+3)])
	gem.color=Color("624326" if paper else "e9bf75")
	book.add_child(gem)
func ribbon(name,x,y,w,h,cb,tip="",tone="91b1ba"):
	var base=Motion.sprite(book,texture(Motion.UI+"event_button.tres"),Vector2(x+w*.5,y+h*.5),Vector2(w,h))
	base.stretch_mode=TextureRect.STRETCH_SCALE
	base.self_modulate=Color(tone)
	var b=Native.new(self).hit(name,x,y,w,h,cb,tip)
	Motion.bind(b,base,1.032)
	return b
var imprint_area=""
func go(name,initial_category=0,query=""):
	if name=="imprint":imprint_area=""
	if name!=tab or name=="shop":
		search=query
		category=initial_category
		if name=="study":
			tier=0
			show_locked=false
		card_scroll.clear()
	swap_from=-1
	focus_item=-1
	pack_page=0
	tab=name
	page=0
	chosen=0
	confirming=false
	notice=""
	net.note=""
	render()
func act(op,arg=""):
	notice=""
	confirming=false
	net.note=""
	# Wait for the host's row update instead of rebuilding the old reward list
	# after every click. The early redraw used to reset scrolling and hover.
	if net.guest and net.running and net.cache_wire.handles(g,op):
		if net.action(op,arg) and op in ["take","take_all"]:
			sfx("gain")
			Motion.burst(self,field.get_local_mouse_position(),Color(TEAL),6)
		return
	var home=op in ["story_done","lesson","learn","store","camp_swap"]
	var track=home or op in ["reward","take","take_all","field_store","swap"]
	var before=(s.stash if home else s.bag).duplicate() if track else []
	var upgrading=op=="upgrade" or (op in ["tide_buy","tide_forge"] and arg==UpgradeReveal.TALISMAN)
	var previous=s.deck.duplicate() if upgrading else []
	var ok=net.action(op,arg)
	if ok and track:fly_gains(before,s.stash if home else s.bag,home)
	focus_item=-1
	if op in ["field_add","field_store","swap","camp_swap","add","store","equip_kit","salvage","sort","fire_repair"]:swap_from=-1

	if net.dirty:
		net.dirty=false
		checkpoint()
	# We redraw below. Avoid rebuilding the entire card collection next frame.
	net.changed=false
	if ok and (not net.guest or not net.running) and op in ["begin_story","story_done","sign","turn_in","resign","blue_take","blue_cancel","curse_trade","curse_relic","pael_choose","pael_harvest","cook","enchant","charm","bless","keepsake","tide_buy","tide_forge","seek","invite","cancel_seek","fuse","errand","deliver","report_job","trade","lesson","learn","upgrade","bench","armor","brew","print","forge","transmute","study_plan","sell_plan","smelt","alchemy","refine_energy","repair","fire_repair"]:notice=s.news
	if ok and op=="equip_kit":page=0
	if ok and op=="fuse":
		tab=fusion_from
		fusion=[]
	if ok and op in ["seek","invite","cancel_seek"]:
		wanted=""
		card_scroll.erase("journal")
	if ok and op in ["secure","unseal","inspect_site","story_done","turn_in","blue_take","curse_trade","curse_relic","pael_choose","pael_harvest","cook","enchant","bless","charm","keepsake","tide_buy","tide_forge","invite","fuse","deliver","report_job","trade","lesson","learn","equip_kit","upgrade","armor","bench","print","forge","transmute","study_plan","sell_plan","smelt","brew","alchemy","refine_energy","recruit","take","take_all","repair","reward","field_add","swap","field_store","camp_swap","field_wear","field_stow","fire_repair","add","store"]:
		if not upgrading:sfx("gain")
		Motion.burst(self,field.get_local_mouse_position(),Color(TEAL),12)
	if op=="camp":district=4
	if op in ["abandon","camp","gate","hidden","launch","exit","skip","recruit","pass","event"] and ok:tab=""
	render()
	if ok and upgrading:
		var changed=[]
		for i in previous.size():
			if s.deck[i]==previous[i]+"+":changed.append(s.deck[i])
		show_upgrades(changed,op if op=="upgrade" else arg)
func card_action(op,arg,piece):
	pending_origin=field.get_global_transform().affine_inverse()*piece.global_position
	act(op,arg)
	if not net.guest or not net.running:pending_origin=null

func fly_gains(previous,items,home):
	# Animate confirmed transfers only. A rejected pickup, full bag, or
	# unacknowledged guest action should never send a phantom card away.
	var added=[]
	for k in items:
		if not g.is_card(k):continue
		if k in previous:previous.erase(k)
		else:added.append(k)
	if added.is_empty():
		pending_origin=null
		return
	var origin=pending_origin if pending_origin!=null else field.get_local_mouse_position()
	origin=origin.clamp(Vector2(94,162),Vector2(1346,689))
	pending_origin=null
	var end=Vector2(719,79) if home and tab=="" else Vector2(415,26)
	var old=book
	var label=Control.new()
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.z_index=24
	label.position=end
	field.add_child(label)
	book=label
	panel(-55,-19,110,38,"10222afb","e4b671",17)
	tx("仓库" if home else "背包",-54,-19,108,38,18,GOLD,1)
	book=old
	var remove=label.create_tween()
	remove.tween_interval(.86+.09*added.size())
	remove.tween_property(label,"modulate:a",0.,.2)
	remove.tween_callback(label.queue_free)
	for i in added.size():
		var k=added[i]
		var piece=Native.new(self).card_face(field,k,g.fee_text(k))
		piece.name="StorageCard"+str(i)
		piece.z_index=26
		piece.position=origin
		piece.scale=Vector2.ONE*.44
		if card_trail.is_valid():card_trail.call(piece,g.card(k).who=="猎人")
		var bend=(origin+end)*.5+Vector2(94 if origin.x<end.x else -94,-minf(origin.y*.55,210))
		var t=piece.create_tween()
		t.tween_property(piece,"scale",Vector2.ONE*.57,.13).set_delay(.09*i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_method(func(f):
			piece.position=origin.bezier_interpolate(origin.lerp(bend,.68),bend,end,f)
			piece.rotation=sin(f*PI)*.24
			piece.scale=Vector2.ONE*lerpf(.57,.035,f)
		,0.,1.,.57).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(Motion.burst.bind(self,end,Color(CARD_COLORS[g.grade(k)]),11))
		t.tween_callback(piece.queue_free)

func pager(total,per,x,y):
	var pages=maxi(1,ceili(float(total)/per))
	page=clampi(page,0,pages-1)
	if pages==1:return
	button("上一页",x,y,90,39,turn_page.bind(-1)).disabled=page<=0
	tx("%d / %d"%[page+1,pages],x+91,y,93,39,18,DIM,1)
	button("下一页",x+185,y,90,39,turn_page.bind(1)).disabled=page>=pages-1
func turn_page(n):
	page+=n
	render()
func render():
	if refreshing or not opened or inside_engine:return
	refreshing=true
	var keep_regions=region_menu.active()
	region_menu.dismiss()
	tutorial.targets.clear()
	pack_ui=null
	camp_ui=null
	drag_card=-1
	drag_piece=null
	if is_instance_valid(book) and book!=field:
		book.visible=false
		book.queue_free()
	book=Control.new()
	field.add_child(book)
	# Godot hit testing follows sibling order even when the reveal has a
	# higher draw index. Keep it above any map rebuilt by network updates.
	if is_instance_valid(reveal) and reveal.visible:reveal.move_to_front()
	if is_instance_valid(arrival) and arrival.visible:
		if s.stage!="camp" or arrival.person not in s.get("arrivals",[]):arrival.queue_free()
		else:arrival.move_to_front()
	if is_instance_valid(codex) and codex.visible:
		if current!=s.stage:codex.dismiss()
		else:codex.move_to_front()
	keepsakes.sync()
	book.size=V
	if finale_dev.menu:
		finale_dev.draw()
		refreshing=false
		return
	if lantern.mode!="":
		lantern.draw()
		refreshing=false
		return
	var next=s.get("stage","")+tab+str(district)+str(page)+str(building)+str(tier)+str(category)
	var entering=shown!=next
	if entering:
		shown=next
		if s.get("stage")!="map" or tab!="":Motion.appear(book,0.,8)
	var block=ColorRect.new()
	block.color=Color("0b1720")
	put(block,-3000,-3000,7440,6810)
	if fatal!="":
		tx("远征无法启动",300,200,840,58,36,GOLD,1)
		tx(fatal,120,293,1200,110,23,IVORY,1,true)
		button("关闭",620,500,200,52,close_game)
		refreshing=false
		return
	if s.stage in ["camp","report"]:camera_ready=false
	if current!=s.stage:
		# A guest leaves camp only when the host confirms the launch.
		if current=="camp" and s.stage=="map" and s.get("loan","")==g.Chronicle.tide_key(UpgradeReveal.TALISMAN):
			var keys=[]
			for slot in s.get("loan_upgrades",[]):
				if slot>=0 and slot<s.deck.size() and s.deck[slot].ends_with("+"):keys.append(s.deck[slot])
			show_upgrades(keys,UpgradeReveal.TALISMAN,true)
		resident=""
		if s.stage!="battle":start_error=""
		if s.stage=="camp":district=4
		focus_item=-1
		pack_page=0
		tab=""
		current=s.stage
		page=0
		confirming=false
	if tide.mode=="" and finale.draw():
		refreshing=false
		return
	if s.has("assist") and tab!="leave":
		if sync_mirror.is_valid() and not net.frame.is_empty() and replica_failed!=s.assist.key:
			begin_replica.call_deferred()
		Native.new(self).support_view()
		refreshing=false
		return
	if tide.mode!="":
		tide.draw()
		refreshing=false
		return
	if g.in_engine():
		engine_page()
		refreshing=false
		return
	if tab in ["","route"] and s.stage in ["map","battle","event"]:
		var native=Native.new(self)
		var ok
		if tab=="route" or s.stage=="map":ok=native.map_view(tab=="route")
		elif s.stage=="event":ok=native.event_page(entering)
		else:ok=native.combat()
		if not ok:
			tx("无法加载游戏场景。请在游戏主菜单中启动，或使用工程的原版场景预览。",108,298,1224,80,24,IVORY,1)
			button("保存并退出",594,452,252,58,close_game)
		refreshing=false
		return
	var mode=tab if tab!="" else s.stage
	if mode=="camp":
		camp_ui=Camp.new(self)
		camp_ui.draw()
	else:
		var backdrop=Camp.path(district,s.crew) if s.stage=="camp" else g.region().back
		var plate=Motion.sprite(book,texture(backdrop),Vector2(720,405),V)
		plate.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		var soft=ShaderMaterial.new()
		soft.shader=preload("res://SpireFrontier/demo/backdrop.gdshader")
		plate.material=soft
		plate.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var shade=ColorRect.new()
		shade.color=Color("0b1323b6" if s.stage!="camp" else "081323ce")
		shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
		put(shade,-1,-1,1442,812)
	header()
	var surface=book
	if mode not in ["deck","stash","study","journal","locker","fusion","relics","stores","camp","loot","bag","field_deck","event","rescue","report"]:
		var body=Control.new()
		body.mouse_filter=Control.MOUSE_FILTER_IGNORE
		put(body,0,0,1440,810)
		body.pivot_offset=V*.5
		body.scale=Vector2.ONE*.86
		book=body
	if tab.begins_with("pile_"):read_pile()
	match mode:
		"pause":pause_menu()
		"camp":camp()
		"net":squad.network()
		"deck","stash","field_deck":deck()
		"study":study_cards()
		"journal":diary.board()
		"locker":diary.locker()
		"repair":repair()
		"imprint":imprint()
		"shop":workshop()
		"sell_plans":plan_market()
		"smelt":gear_ui.smelt()
		"crew":residents()
		"bag","relics","stores":bag()
		"fusion":fusion_page()
		"loot":loot()
		"rescue":rescue()
		"report":report()
		"help":guide()
		"leave","abandon":warning()
	book=surface
	footer()
	tutorial.draw()
	if g.advances and s.stage in ["camp","report"]:advancement_receipt()
	if keep_regions and mode=="camp":region_menu.open(false)
	refreshing=false

func accept_advances():
	g.advances.clear()
	card_scroll.erase("advance")
	render()

func reward_height(text,width,px):
	if not text:return 0
	var extent=font.get_multiline_string_size(display_name_of(text),HORIZONTAL_ALIGNMENT_LEFT,width-6,px,-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
	var lines=ceili(extent.y/maxf(1,font.get_height(px)))
	return ceili(extent.y)+lines*5+4

func advancement_receipt():
	var shade=ColorRect.new()
	shade.name="LevelRewards"
	shade.color=Color("050911ce")
	put(shade,-200,-300,1840,1410)
	var rows=[]
	var total=0
	for receipt in g.advances:
		var who=receipt[0]
		for lv in range(receipt[1]+1,receipt[2]+1):
			var rewards=diary.unlocks(who,lv) if who else g.Growth.differences(g,lv)
			var heading=reward_height(rewards[0],621,19)
			var detail=reward_height(rewards[1],621,18)
			var h=maxi(101,heading+detail+30)
			rows.append([lv,rewards,who,heading,detail,h])
			total+=h+10
	var heights=mini(470,total)
	var top=roundi(405-(heights+220)/2.)
	panel(282,top,876,heights+220,"102330","cd985d",18)
	panel(291,top+9,858,heights+202,"0e1d2a","574f43",14)
	var first=g.advances[0]
	var caption=first[0]+"  ·  声望提升" if first[0] else "游荡者  ·  等级提升"
	if g.advances.size()>1:caption="成长与声望"
	tx(caption,318,top+18,804,53,31,GOLD,1)
	ornament(720,top+82,462)
	var prev=begin_scroll("advance",318,top+99,815,heights,total)
	var y=0
	for r in rows:
		var h=r[5]
		panel(1,y+2,789,h,"19343f","40616a",11)
		tx("%d 级"%r[0],9,y+12,119,41,25,GOLD,1)
		tx(r[2] if r[2] else "游荡者",6,y+54,123,34,16,IVORY,1)
		panel(133,y+16,2,h-28,"98774c","98774c",1)
		var start=y+2+int((h-r[3]-r[4])/2)
		tx(r[1][0],154,start,621,r[3],19,IVORY,0,true)
		if r[4]:tx(r[1][1],154,start+r[3],621,r[4],18,TEAL,0,true)
		y+=h+10
	book=prev
	button("继续",597,top+heights+135,246,55,accept_advances,1,21)

func open_codex(initial=""):
	if inside_engine or (is_instance_valid(codex) and codex.visible):return
	region_menu.dismiss()
	codex=MaterialCodex.new()
	codex.present(self,initial)

func header():
	var top=Motion.sprite(book,texture(Motion.UI+"top_bar/top_bar.tres"),Vector2(720,31),Vector2(1440,62))
	top.stretch_mode=TextureRect.STRETCH_SCALE
	if not top.texture:panel(0,0,1440,58,"0c1b25fa","475457",0)
	var native=Native.new(self)
	Motion.sprite(book,Wanderer.portrait(),Vector2(34,27),Vector2(49,49))
	native.caption("游荡者   Lv.%d"%s.lv,52,6,140,39,18,GOLD)
	native.caption("%d / %d"%[s.xp,60*s.lv],194,10,100,32,15,IVORY)
	panel(207,44,74,3,"0e2129","0e2129",1)
	var growth=Control.new()
	growth.tooltip_text=g.Growth.summary(g)
	put(growth,10,3,278,46)
	if s.xp:panel(207,44,74.*s.xp/(60*s.lv),3,"ecc17e","ecc17e",1)
	if s.stage in ["camp","report"]:
		stock_line(505,11,[],69)
	else:
		image(Motion.UI+"top_bar/top_bar_heart.tres",538,12,31,31)
		native.caption("%d / %d"%[s.party[0].hp,g.maxhp()],570,7,96,39,17,RED)
		if tab!="bag" and s.stage!="loot":
			image("res://images/relics/bag_of_preparation.png",709,10,34,34)
			native.caption("%d / %d"%[g.occupied(),g.capacity()],747,7,108,39,17,TEAL)
	if s.stage=="camp" and tab=="":
		native.caption(Camp.ZONES[district],319,5,198,40,21,GOLD)
	if tab not in ["bag","relics","stores"]:
		button("材料图鉴",931,9,100,36,open_codex,4,16).name="OpenCodex"

	var mode="查看队伍" if net.failure else "队伍 %d/4"%net.roster.size() if net.live else "等待入队" if net.hosting else "连接中" if net.guest else "好友邀请" if invitation!="" else "多人联机"
	button(mode,1040,9,114,36,go.bind("net"),2 if net.failure else 3 if net.live else 0,16).name="PartyMenu"
	button("玩法",1162,9,78,36,go.bind("help"),0,16)
	if tab!="":button("返回交谈" if tab=="study" else "返回",1248,9,137,36,go.bind(fusion_from if tab=="fusion" else ""),0,16)
	elif s.stage=="camp":button("返回主菜单" if embedded else "保存并退出",1248,9,137,36,close_game,0,16)
	else:button("保存并离开",1248,9,137,36,close_game,0,16)

func footer():
	var msg=save_error if save_error else (net.note if net.note else notice)
	if msg=="" and net.failure!="":msg=net.failure
	if msg=="" and s.stage=="loot" and s.news.begins_with("背包"):msg=s.news
	var in_camp=s.stage=="camp" and tab==""
	var y=697 if in_camp else 754
	if msg!="":Native.new(self).caption(msg,36,y,820,38,16,RED if save_error or net.failure else TEAL if net.note else GOLD)
	if in_camp and camp_ui and is_instance_valid(camp_ui.hint):
		camp_ui.hint.visible=msg==""
	# Party details have a dedicated panel. Keep transient notices clear of
	# the bottom row of actions, including the launch button.

func toggle_marks():
	camp_names=not camp_names
	camp_ui.refresh_names()
	if is_instance_valid(label_switch):label_switch.text=mark_title()
func mark_title():return ("隐藏名称" if camp_names else "显示名称")+"   Tab"
func reset_allowed():
	return opened and not inside_engine and not net.live and not net.guest and not net.hosting and not net.running and tutorial.step<0 and tab=="" and district==4 and s.stage=="camp" and fatal==""

func reset_profile():
	if finale_dev.active() or not reset_allowed():return
	var previous=g.s
	var old_text=JSON.stringify(previous)
	var backed=false
	if embedded:
		if backup_save.is_valid() and write_save.is_valid():backed=backup_save.call(old_text)
	else:
		var file=FileAccess.open("user://expedition-before-reset.json",FileAccess.WRITE)
		if file:
			file.store_string(old_text)
			file.close()
			backed=FileAccess.get_file_as_string("user://expedition-before-reset.json")==old_text
	if not backed:
		notice="备份失败，已取消清档"
		render()
		return
	g.fresh(true)
	checkpoint()
	if save_error!="":
		g.s=previous
		render()
		return
	net.note=""
	fusion=[]
	card_scroll.clear()
	search=""
	resident=""
	notice=""
	wanted=""
	last_serial=-1
	invitation=""
	auto_join=false
	net.failure=""
	camera_ready=false
	tutorial.resume()
	tide.resume()
	render()

func reset_control():
	var b=button("长按清档",1249,83,134,39,func():pass,5,16)
	b.name="ResetCamp"
	b.tooltip_text="按住 2 秒，备份并重开当前远征档。不会影响原版存档。"
	b.disabled=not reset_allowed()
	if b.disabled:
		b.tooltip_text="离开联机房间后可清档"
		return
	var meter=panel(10,34,0,3,"ffd580","ffd580",1)
	meter.reparent(b,false)
	meter.position=Vector2(10,34)
	meter.hide()
	var timer=[null]
	var cancel=func():
		if timer[0]!=null:timer[0].kill()
		timer[0]=null
		b.text="长按清档"
		meter.hide()
	var window=get_window()
	window.focus_exited.connect(cancel)
	b.tree_exiting.connect(func():window.focus_exited.disconnect(cancel))
	b.mouse_exited.connect(cancel)
	b.button_up.connect(cancel)
	b.button_down.connect(func():
		if finale_dev.active() or not reset_allowed():return
		b.text="松开取消"
		meter.size.x=0
		meter.show()
		timer[0]=b.create_tween()
		timer[0].tween_property(meter,"size:x",114.,2.)
		timer[0].tween_callback(func():
			if is_instance_valid(b) and b.is_visible_in_tree():reset_profile()))

func camp():
	finale.camp()
	if district!=4 and not g.Jobs.present(s,resident):
		button("‹ 返回营地总览",37,78,185,45,change_zone.bind(4),0,17).name="BackToCamp"
	elif district==4 and tutorial.step<0:reset_control()
	var y=748
	tutorial.remember("manage",button("整备牌组    %d 张"%s.deck.size(),42,y,272,40,go.bind("deck"),0,17))
	button("行囊",318,y,106,40,go.bind("bag"),0,17)
	button("居民",428,y,106,40,go.bind("crew"),0,17)
	button("任务",538,y,106,40,diary.open,1 if s.clue or s.quest=="return" else 0,17)
	if not g.Jobs.present(s,resident):label_switch=button(mark_title(),650,y,152,40,toggle_marks,5,16)
	if district==4 and s.quest!="done":
		var pending=s.quest=="return"
		button("向捏奥复命" if pending else "捏奥的委托  ·  寻找铁甲战士",45,84,309,44,visit.bind("捏奥") if pending else diary.open,1,17)
	elif district==4 and s.invite!="":
		button(("邀请入营  ·  " if s.clue else "正在寻访  ·  ")+s.invite,45,84,309,44,diary.open.bind(1,"","invite/"+s.invite),1 if s.clue else 3,17)
	if g.Chronicle.level(s,"捏奥")>=2:
		button("出发赐福",811,y,102,40,diary.departure,3,16).tooltip_text=diary.loadout()
		keepsakes.shortcut(919,y,79,40)
	else:keepsakes.shortcut(819,y,174,40)
	region_menu.draw(1009,y)
	if not g.Jobs.present(s,resident):squad.ribbon()
	squad.launch_button(1144,y-3,246,46)

func visit(name):
	if not g.Jobs.present(s,name):
		wanted=name
		diary.open(1,"","invite/"+name)
		return
	district=3 if name in Camp.ANCIENTS else 0 if name==Camp.SMITH else 2 if name in Camp.HEROES else 1
	resident=name
	diary.greet(name)
	go("")

func contact():
	diary.talk()

func journal():
	diary.board()

func change_zone(i):
	if district==i:return
	district=i
	notice=""
	resident=""
	sfx("move")
	render()

func open_work(i,ref=""):
	building=i
	tier=0
	go("shop",int(ref!=""),ref)


func title(name,detail):
	tx(name,65,87,1280,58,30,GOLD)
	if detail:tx(detail,67,147,1310,38,18,DIM)
func refresh_account():
	next_identity=net.now()+1300
	if not steam_api.is_valid():return
	var status=steam_api.call("identity","",PackedByteArray())
	var online=status.get("online",false)
	var name=status.get("name","")
	if net.online==online and net.account==name:return
	net.online=online
	net.account=name
	net.trace_step("Steam online="+str(online))
	if net.hosting and online:net.publish()
	if opened and s.get("stage")=="camp":net.changed=true

func steam_invite_error(msg):
	if finale_dev.active():return
	net.trace_step("invitation unavailable")
	if not net.hosting and not net.guest:
		invitation=""
		auto_join=false
		net.failure=msg
		net.inform(msg)
		launcher.text="邀请失效   F8"

func steam_invited(friend_name):
	if finale_dev.active():return
	invitation=friend_name if friend_name!="" else "Steam 好友"
	launcher.text="远征邀请   F8"
	# Never replace an existing room, interrupt a run or skip the prologue.
	auto_join=not (inside_engine or net.live or net.hosting or net.guest or net.running)
	if not try_invitation() and opened and not inside_engine:
		notice="已收到 Steam 邀请，回营后可查看。"
		net.changed=true

func try_invitation():
	if not auto_join or fatal!="" or s.get("stage")!="camp" or inside_engine or net.hosting or net.guest:return false
	if not opened:
		if not embedded or not can_open.is_valid() or not can_open.call():return false
		open_game()
	if tide.mode!="" or tutorial.step>=0 or is_instance_valid(reveal):return false
	if tab not in ["","net"] or resident!="":return false
	auto_join=false
	tab="net"
	connect_friend("")
	return true

func connect_friend(id,paste=false):
	auto_join=false
	notice=""
	if net.connect_friend(id,paste) or id=="":
		invitation=""
		launcher.text=g.MOD_TITLE+"   F8"
	render()

func disconnect_friend():
	auto_join=false
	net.stop()
	tab=""
	render()
func begin_scroll(id,x,y,width,height,content_height):
	var root=book
	var scroll=ScrollContainer.new()
	scroll.name="Scroll_"+id
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	put(scroll,x,y,width,height)
	var rail=scroll.get_v_scroll_bar()
	rail.custom_minimum_size.x=13
	rail.add_theme_stylebox_override("scroll",box("091621","233941",5))
	rail.add_theme_stylebox_override("grabber",box("ac8850","e3c27b",5))
	rail.add_theme_stylebox_override("grabber_highlight",box("f2c369","ffdfaf",5))
	book=Control.new()
	book.custom_minimum_size=Vector2(width-21,maxi(height,content_height))
	book.mouse_filter=Control.MOUSE_FILTER_PASS
	scroll.add_child(book)
	scroll.set_deferred("scroll_vertical",card_scroll.get(id,0))
	rail.value_changed.connect(func(value):
		if scroll.is_visible_in_tree():card_scroll[id]=int(value))
	return root

func card_filter(i):
	category=i
	card_scroll.clear()
	render()

func wear_ink(k):
	var n=g.uses(k)
	return GOLD if n<0 else RED if n<=2 else "ffc467" if n*4<=g.durability(k) else TEAL

func wear_bar(k,x,y,w):
	var n=g.uses(k)
	var ink=wear_ink(k)
	panel(x,y,w,4,"402426" if n==0 else "213845","5e3838" if n==0 else "213845",2)
	if n:panel(x,y,w if n<0 else maxf(3,w*float(n)/g.durability(k)),4,ink,ink,2)

func preview_card(b,k,container,preview):
	if not is_instance_valid(container) or not container.is_visible_in_tree():return
	var center=field.get_global_transform().affine_inverse()*(b.get_global_transform()*b.size*.5)
	var piece=Native.new(self).card_face(preview,k,g.fee_text(k))
	piece.scale=Vector2.ONE*.89
	piece.position=Vector2(center.x+(237 if center.x<720 else -237),clampf(center.y,279,546))
	piece.z_index=30
	piece.name="Magnified"
	if s.stage!="camp":
		var old=book
		book=piece
		panel(-126,215,252,48,"0a1926f8","776649",10)
		tx(g.label_wear(k),-121,215,242,48,21,wear_ink(k),1)
		book=old
	b.mouse_exited.connect(piece.queue_free,CONNECT_ONE_SHOT)

func deck():
	var field_mode=s.stage!="camp"
	var right="bag" if field_mode else "stash"
	var types=["全部","攻击","技能","能力"]
	var healing=field_mode and g.fires_left()>0
	if swap_from>=s[right].size() or (swap_from>=0 and not g.is_card(s[right][swap_from])):swap_from=-1
	for i in types.size():button(types[i],39+i*84,78,78,37,card_filter.bind(i),3 if category==i else 0,16)
	var f=edit(search,"牌名或效果",394,72,210)
	f.text_submitted.connect(func(_q):find_card(f))
	button("检索",615,78,78,37,find_card.bind(f),0,16)
	if field_mode:
		if healing:tx("营火   剩余 %d 次    石材 %d    水 %d"%[g.fires_left(),g.carried("stone"),g.carried("water")],753,75,407,43,17,GOLD)
		else:tx("背包空间   %d / %d"%[g.occupied(),g.capacity()],755,75,350,43,17,TEAL)
		button(("返回搜刮" if g.at_cache() else "返回奖励") if s.stage=="loot" else "继续探索",1221,77,163,39,go.bind(""),1,17)
	else:
		button("装备初始牌组",1039,78,176,37,act.bind("equip_kit"),4,16).tooltip_text="其余卡牌存回仓库"
		button("整理仓库",1224,78,162,37,act.bind("sort"),0,16)
	var native=Native.new(self)
	for side in 2:
		var zone=right if side else "deck"
		var list=s[zone]
		var x=30+side*698
		var found=[]
		var total=0
		for i in list.size():
			var key=list[i]
			if not g.is_card(key):continue
			total+=1
			if category and g.card(key).kind!=types[category]:continue
			if search!="" and search not in g.cname(key) and search not in g.effect_text(key):continue
			found.append(i)
		panel(x,134,682,582,"0c1d29df","9a825d" if not side else "477479",16)
		var heading="出战牌组" if not side else "随身卡牌" if field_mode else "卡牌仓库"
		tx(heading,x+22,141,180,46,22,GOLD if not side else TEAL)
		var count="%d / %d 张"%[found.size(),total] if total!=found.size() else "%d 张"%total
		tx(count,x+164,144,126,42,16,IVORY)
		if side:
			var tip="选择左侧要替换的牌" if swap_from>=0 else "点击加入牌组    ·    ⇄ 交换"
			tx(tip,x+286,142,360,45,16,GOLD if swap_from>=0 else DIM,2)
		else:
			tx("至少 %d 张    ·    总数不限"%g.minimum(),x+345,142,306,45,16,DIM,2)
		panel(x+18,188,644,1,"6b604e","6b604e",0)
		var root=begin_scroll("compare_"+zone,x+10,194,664,510,ceili(found.size()/4.)*249+6)
		var container=book
		if found.is_empty():tx("没有匹配的卡牌" if total else "暂无卡牌",0,194,635,60,20,DIM,1)
		for j in found.size():
			var i=found[j]
			var k=list[i]
			var cx=82+(j%4)*160
			var cy=92+int(j/4)*249
			var ref=zone+"/"+str(i)
			var picked=side and i==swap_from
			if picked:panel(cx-77,cy-90,154,243,"b38a4226","ffd378",14)
			var face=native.card_face(book,k,g.fee_text(k))
			face.scale=Vector2.ONE*.405
			face.position=Vector2(cx,cy)
			var cb=act.bind("field_add" if field_mode else "add",i) if side else act.bind("field_store" if field_mode else "store",i)
			if swap_from>=0 and not side:
				cb=act.bind("swap" if field_mode else "camp_swap",str(i)+"/"+str(swap_from))
			var hit=native.hit(g.cname(k),cx-69,cy-86,138,174,cb)
			hit.mouse_filter=Control.MOUSE_FILTER_PASS
			hit.mouse_entered.connect(preview_card.bind(hit,k,container,root))
			Motion.bind(hit,face,1.035)
			if g.Bonds.seal(k):
				gear_ui.seal_badge(k,cx+44,cy-83)
				hit.tooltip_text=g.Bonds.note(g,k)
			tx(g.cname(k),cx-76,cy+86,122 if side else 152,25,15,CARD_COLORS[g.grade(k)],1)
			var n=g.uses(k)
			if side:
				button("×" if picked else "⇄",cx+48,cy+87,28,24,select_bag.bind(i),1 if picked else 0,16).tooltip_text="取消交换" if picked else "再点左侧一张牌交换"
			if field_mode:
				var repairable=healing and n>=0 and n<g.durability(k)
				var width=59 if repairable else 142
				var label=("%d/%d"%[n,g.durability(k)]) if repairable else g.label_wear(k)
				tx(label,cx-71,cy+111,width,26,15,wear_ink(k),1)
				wear_bar(k,cx-71,cy+138,width)
				if not n:face.modulate=Color("8e8995")
				if repairable:
					var cost=g.repair_cost(k)
					var fix=button("石%d 水%d"%[cost,g.repair_water(k)],cx-6,cy+115,80,27,act.bind("fire_repair",ref),3,14)
					fix.disabled=g.carried("stone")<cost or g.carried("water")<g.repair_water(k)
					fix.tooltip_text="修至满耐久    石材 ×%d    水 ×%d"%[cost,g.repair_water(k)]
				continue
			tx("归火" if n<0 else "%d/%d"%[n,g.durability(k)],cx-77,cy+114,50,29,14,wear_ink(k),1)
			var t=g.grade(k)
			var can_plus=not side and not k.ends_with("+") and not g.pending_upgrade(k)
			var can_break=side and n>=0
			var can_rank=g.promoted(k)!=""
			var left=cx-26
			if can_plus:
				var plus=button("升级",left,cy+114,47,28,act.bind("upgrade",i),4,14)
				var lock=g.upgrade_block(k)
				plus.disabled=lock!=""
				plus.tooltip_text=g.TIERS[t]+"    ·    刻印台 "+str(t+1)+" 级"+("    "+lock if lock else "")+"\n"+diary.cost_tip(g.upgrade_cost(k))
			elif can_break:
				button("分解",left,cy+114,47,28,act.bind("salvage",i),2,14).tooltip_text="石材 +%d"%(1+t)
			if can_rank:
				var rank=button("升阶",left+(50 if can_plus or can_break else 0),cy+114,47,28,begin_fusion.bind(ref),4,13)
				rank.tooltip_text="消耗两张同名同品质的牌"
				if ref=="deck/0":tutorial.remember("rank",rank)
		book=root
	for t in 4:
		var count=g.count_tier(t)
		var label="普通卡 %d 张，不限"%count if not t else "%s卡 %d / %d 张"%[g.TIERS[t],count,g.limit(t)]
		tx(label,57+t*163,720,158,34,16,CARD_COLORS[t] if not t or count<=g.limit(t) else RED)
	var issue=g.restriction()
	var help="出战牌每战消耗 1 点耐久，耐久为零时无法打出" if field_mode else "悬停放大卡牌    ·    点击在两侧移动"
	tx(issue if issue else help,746,720,630,34,16,RED if issue else DIM,2)

func study_cards():
	if resident not in g.Jobs.MENTORS or not g.Jobs.present(s,resident):return
	var rep=s.rep.get(resident,0)
	tx(resident+"   ·   学习力量",59,73,416,53,27,GOLD)
	var list=g.cards.keys()
	var found=[]
	var types=["全部","攻击","技能","能力"]
	var hidden=0
	var learnable=0
	for i in list.size():
		var key=list[i]
		if (g.card(key).who!=g.Jobs.MENTORS[resident] or g.grade(key)!=tier or g.requires_ally(key)):continue
		if g.Jobs.need(g.card(key))==g.Jobs.FUTURE:continue
		if category and g.card(key).kind!=types[category]:continue
		if search!="" and search not in g.cname(key) and search not in g.effect_text(key):continue
		if rep<g.Jobs.need(g.card(key)):
			hidden+=1
			if not show_locked:continue
		else:learnable+=1
		found.append(i)
	found.sort_custom(func(a,b):return g.Jobs.need(g.card(list[a]))<g.Jobs.need(g.card(list[b])))
	for i in types.size():button(types[i],444+i*88,81,80,38,card_filter.bind(i),3 if i==category else 0,16)
	var f=edit(search,"牌名或效果",814,75,205)
	f.text_submitted.connect(func(_q):find_card(f))
	button("检索",1028,81,79,38,find_card.bind(f),0,16)
	button("只看已开放" if show_locked else "查看未开放   %d"%hidden,1132,81,216,38,toggle_locked,3 if show_locked else 0,16)
	for t in 4:
		var need=g.Jobs.tier_start(resident,t)
		button(g.TIERS[t]+"卡"+(" · 声望 %d 点"%need if rep<need else ""),61+t*166,135,156,38,choose_tier.bind(t),1 if tier==t else 0,15)
	tx("声望 %d 点"%rep,779,132,150,42,17,TEAL)
	tx("学费",927,131,65,42,16,DIM)
	stock_line(993,134,[0,0,0,0,g.Jobs.FEES[tier][0],g.Jobs.FEES[tier][1]],85)
	var root=begin_scroll(tab,48,183,1344,535,ceili(found.size()/9.)*177+3)
	var container=book
	var native=Native.new(self)
	for j in found.size():
		var i=found[j]
		var k=list[i]
		var x=74+(j%9)*147
		var y=76+int(j/9)*177
		var piece=native.card_face(book,k,g.fee_text(k))
		piece.position=Vector2(x,y)
		piece.scale=Vector2.ONE*.33
		var need=g.Jobs.need(g.card(k))
		var locked=rep<need
		if locked:piece.modulate=Color(.68,.68,.68)
		var cb=card_action.bind("lesson",resident+"/"+k,piece)
		var hit=native.hit(g.cname(k),x-59,y-74,118,148,cb)
		hit.mouse_filter=Control.MOUSE_FILTER_PASS
		hit.mouse_entered.connect(preview_card.bind(hit,k,container,root))
		Motion.bind(hit,piece,1.04)
		tx("需 %d 点声望"%need if locked else g.cname(k),x-69,y+71,138,28,15,DIM if locked else CARD_COLORS[tier],1)
		if g.Jobs.lesson_cost(g.card(k)).has("wind"):material_icon("wind",x+29,y+44,28)
		hit.tooltip_text=display_name_of("与%s的声望达到 %d 点后，可学习「%s」。"%[resident,need,g.cname(k)]) if locked else fee_label(k)
	if found.is_empty():tx("声望不足，完成委托可解锁更多力量" if hidden else "没有匹配的卡牌",222,180,880,82,25,DIM,1)
	book=root
	var info="开放 %d 张    ·    未开放 %d 张"%[learnable,hidden]
	tx(info,68,721,1253,32,16,DIM)

func toggle_locked():
	show_locked=not show_locked
	card_scroll.clear()
	render()

func fee_label(k):
	var items=[]
	var cost=g.Jobs.lesson_cost(g.card(k))
	for id in cost:items.append("%s ×%d"%[g.world.materials[id].name,cost[id]])
	return "    ".join(items)

func begin_fusion(ref):
	fusion_from=tab
	fusion=[ref]
	tab="fusion"
	card_scroll.erase("fuel")
	notice=""
	net.note=""
	render()

func toggle_fuel(ref):
	if ref in fusion:fusion.erase(ref)
	elif fusion.size()<3:fusion.append(ref)
	net.note=""
	render()

func fusion_page():
	var native=Native.new(self)
	var main=g.copy_at(fusion[0])
	var result=g.promoted(main)
	if result=="":return
	native.caption("卡牌升阶",477,81,486,55,29,GOLD)
	ornament(720,145,393)
	panel(74,179,653,487,"0d202dda","846c49",18)
	for j in 2:
		var key=main if j==0 else result
		var x=255+292*j
		var piece=native.card_face(book,key,g.fee_text(key))
		piece.position=Vector2(x,404)
		piece.scale=Vector2.ONE*.79
		native.caption(g.TIERS[g.grade(key)],x-96,585,192,37,21,CARD_COLORS[g.grade(key)])
	native.caption("→",365,373,72,59,42,GOLD)
	native.caption("保留升级与词条，耐久不超过新上限",104,672,604,56,17,DIM)
	var extras=[]
	for zone in ["stash","deck"]:
		for i in s[zone].size():
			var ref=zone+"/"+str(i)
			if ref!=fusion[0] and g.simple(s[zone][i])==g.simple(main):extras.append(ref)
	tx("选择消耗的副本",795,179,362,55,23,GOLD)
	tx("%d / 2"%(fusion.size()-1),1160,180,158,52,20,TEAL,2)
	var saved=begin_scroll("fuel",787,248,554,329,extras.size()*78)
	for j in extras.size():
		var ref=extras[j]
		var selected=ref in fusion
		var k=g.copy_at(ref)
		var y=j*78+3
		var base=panel(6,y,514,69,"174143" if selected else "152b39","e8ca85" if selected else "41636a",10)
		icon(k,17,y+7,56)
		tx(g.cname(k),94,y+3,288,33,18,CARD_COLORS[g.grade(k)])
		tx(("牌组" if ref.begins_with("deck") else "仓库")+"    "+("初始赠牌" if g.uses(k)<0 else ("归火    " if g.has_keyword(k,g.HEARTH) else "")+g.label_wear(k)),94,y+34,328,31,15,DIM)
		tx("已选" if selected else "选择",412,y+14,86,42,17,GOLD if selected else IVORY,1)
		var hit=Native.new(self).hit(ref,6,y,514,69,toggle_fuel.bind(ref),g.describe(k))
		tutorial.remember(ref,hit)
		Motion.bind(hit,base,1.018)
	if extras.size()<2:tx("还缺 %d 张同名、同品质的卡牌"%(2-extras.size()),18,extras.size()*78+22,500,74,19,DIM,1)
	book=saved
	tx("所选副本将永久消耗。",788,589,532,40,17,IVORY,1)
	button("取消",791,650,162,54,go.bind(fusion_from),0,17)
	tutorial.remember("commit",button("消耗两张并升阶",975,650,343,54,act.bind("fuse",",".join(fusion)),1,18)).disabled=fusion.size()!=3

func inspect_power(index,quality=0):
	chosen=index
	tier=quality
	render()

func bench_header(index,perk):
	var level=s.bench[index]
	title("%s   ·   %d 级"%[g.world.benches[index][0],level],"")
	tx(perk,342,99,404,39,17,TEAL)
	if level==4:
		tx("已满级",1130,93,205,51,19,GOLD,2)
		return
	var x=737
	var allowed=true
	for id in g.bench_cost(index):
		var price=g.bench_cost(index)[id]
		var mat=g.world.materials[id]
		var has=s[mat.stock]>=price
		allowed=allowed and has
		material_icon(id,x,100,34)
		tx("×%d"%price,x+38,98,53,38,17,IVORY if has else RED)
		var area=Control.new()
		area.tooltip_text=mat.name+"   %d / %d"%[s[mat.stock],price]
		put(area,x,94,91,45)
		x+=105
	var action=button("升至 %d 级"%(level+1),1066,94,295,48,act.bind("bench",index),1,18)
	action.disabled=not allowed
	action.tooltip_text="解锁更复杂的兽印" if index==5 else "营地修复少用 1 石材，最低 1 石材"

func cycle_imprints(area):
	imprint_area=area
	card_scroll.erase("monster")
	inspect_power(0)

func imprint_group(id):
	var spec=g.world.monster_cards[id]
	return "imbues" if spec.name in g.IMBUE_ELEMENTS else spec.get("region","overgrowth")

func imprint_title(group):
	if group=="imbues":return "属性附魔"
	return g.world.maps[group].title if group else "全部地图"

func imprint():
	var ids=g.imprints()
	var areas=[""]
	for key in ids:
		var area=imprint_group(key)
		if area not in areas:areas.append(area)
	if imprint_area not in areas:imprint_area=""
	if imprint_area:ids=ids.filter(func(key):return imprint_group(key)==imprint_area)
	bench_header(5,"已辨认   %d 种力量"%ids.size())
	if ids.is_empty():
		panel(248,244,944,354,"10212cf1","97714b",16)
		ornament(720,311,355)
		tx("尚未辨认出兽印",326,349,788,56,28,GOLD,1)
		tx("在远征中收集怪物掉落的材料，兽印便会显现。",316,420,808,45,19,IVORY,1)
		ornament(720,524,355)
		return
	chosen=clampi(chosen,0,ids.size()-1)
	var id=ids[chosen]
	var data=g.world.monster_cards[id]
	tier=clampi(tier,0,g.TIERS.size()-1)
	var key=id+":"+str(tier)
	var native=Native.new(self)
	panel(78,184,373,535,"10212cf1","97714b")
	var pos=areas.find(imprint_area)
	button("‹",92,195,47,41,cycle_imprints.bind(areas[pos-1]),0,23).disabled=areas.size()==1
	button("›",389,195,47,41,cycle_imprints.bind(areas[(pos+1)%areas.size()]),0,23).disabled=areas.size()==1
	tx(imprint_title(imprint_area),144,193,240,45,20,GOLD,1)
	var previous=begin_scroll("monster",88,245,350,459,ids.size()*59+6)
	for i in ids.size():
		var k=ids[i]+":0"
		var def=g.world.monster_cards[ids[i]]
		var y=4+59*i
		var selected=i==chosen
		var tone={"wind":"89e7ed","poison":"b6df72"}.get(def.get("element",""),GOLD)
		var line=panel(4,y,319,53,"34474b" if selected else "1b313e",GOLD if selected else "425769",9)
		image(g.card_art(k),10,y+6,63,41)
		tx(def.name,84,y+1,144,29,18,GOLD if selected else IVORY)
		tx(imprint_title(imprint_group(ids[i])),84,y+28,145,22,14,DIM)
		tx(g.card(k).kind,224,y+3,62,45,15,tone,1)
		if g.can_learn(ids[i]):tx("◆",286,y+3,31,44,15,TEAL,1)
		var area=native.hit(def.name,4,y,319,53,inspect_power.bind(i))
		area.mouse_filter=Control.MOUSE_FILTER_PASS
		Motion.bind(area,line,1.02)
	book=previous
	for t in g.TIERS.size():
		button(g.TIERS[t],482+99*t,195,93,40,inspect_power.bind(chosen,t),3 if tier==t else 0,16)
	var piece=native.card_face(book,key,g.fee_text(key))
	piece.position=Vector2(675,462)
	piece.scale=Vector2.ONE*.85
	Motion.bind(native.hit(g.cname(key),540,264,270,389,func():pass,g.describe(key)),piece,1.055)
	if data.has("boost"):
		tx("升级后  ·  "+g.describe(key+"+").replace("\n","  "),456,654,443,72,16,TEAL,1,true)
	else:tx("普通牌由材料学习，升阶消耗两张同名同品质牌",452,674,449,44,16,DIM,1)
	panel(914,184,449,535,"10212cf1","97714b")
	tx("学习材料",940,203,391,44,23,GOLD,1)
	ornament(1138,259,316)
	var row=0
	for mat in data.recipe:
		var y=275+row*83
		if not g.knows_material(mat):
			panel(946,y+4,55,55,"162430","657578",10)
			tx("?",946,y+3,55,55,26,DIM,1)
			tx("未知材料",1014,y+4,282,51,19,DIM)
			row+=1
			continue
		var info=g.world.materials[mat]
		var count=s[info.stock]
		material_icon(mat,946,y+4,55)
		tx(info.name,1014,y,218,33,19,IVORY)
		tx("%d / %d"%[count,data.recipe[mat]],1221,y,109,33,18,TEAL if count>=data.recipe[mat] else RED,2)
		var source=info.get("source","密林")
		var list=source.split("、",false)
		var summary=source
		while summary.length()>20 and list.size()>1:
			list.resize(list.size()-1)
			summary="、".join(list)+"等"
		var origin=tx(summary,1014,y+30,315,40,15,DIM,0,true)
		if summary!=source:
			origin.mouse_filter=Control.MOUSE_FILTER_PASS
			origin.tooltip_text=source
		row+=1
	var tips={"SfGust":"摇曳每层提高 15% 风伤，目标回合结束时减少 1 层。","SfDust":"摇曳每层提高 15% 风伤，目标回合结束时减少 1 层。","SfGale":"摇曳每层提高 15% 风伤，目标回合结束时减少 1 层。","SfBarrier":"防护持续到自己的下回合开始。"}
	if data.name in g.IMBUE_ELEMENTS:
		var element=data.name.trim_suffix("附魔")
		tips[id]="每段未被完全格挡的伤害都会追加一次%s属性攻击。追加攻击不会再次触发附魔。"%element
		if id=="SfPoisonImbue":tips[id]="每层追加 1 点毒属性伤害，穿透格挡后施加中毒。中毒结算不触发毒附魔。"
	var copies=(s.stash+s.deck).filter(func(k):return g.simple(k)==key).size()
	tx(tips.get(id,"已拥有 %d 张%s牌"%[copies,g.TIERS[tier]]),945,518,389,62,17,DIM,1,true)
	var need=g.imprint_level(id)
	var action="需要 %d 级兽印台"%need if need>s.bench[5] else "学习普通版" if g.can_learn(id) else "材料不足"
	button(action,963,596,351,57,act.bind("learn",id),3,20).disabled=not g.can_learn(id)
	button("查看仓库",963,662,165,40,go.bind("stash"),4,16)
	var reference=""
	for zone in ["stash","deck"]:
		for idx in s[zone].size():
			if g.simple(s[zone][idx])==key and g.promoted(key)!="":
				reference=zone+"/"+str(idx)
				break
		if reference:break
	button("卡牌升阶",1147,662,165,40,begin_fusion.bind(reference),4,16).disabled=reference==""

func repair():
	bench_header(6,"按品阶消耗石材和水" if s.bench[6]==1 else "每张节省 %d 石材，最低 1 石材"%(s.bench[6]-1))
	var damaged=[]
	for id in [0,1]:
		var list=s.deck if id==0 else s.stash
		for i in list.size():
			var n=g.uses(list[i])
			if n>=0 and n<g.durability(list[i]):damaged.append([list[i],id,i])
	var saved=begin_scroll("repairs",49,173,1350,527,ceili(damaged.size()/2.)*111)
	if damaged.is_empty():tx("目前没有受损的卡牌。",200,306,1040,95,29,TEAL,1)
	for j in damaged.size():
		var data=damaged[j]
		var k=data[0]
		var x=8+j%2*658
		var y=2+int(j/2)*111
		panel(x,y,645,106,"142d38",CARD_COLORS[g.grade(k)])
		icon(k,x+15,y+12,82)
		tx(g.item_title(k),x+118,y+9,301,40,21,CARD_COLORS[g.grade(k)])
		tx(("出战" if data[1]==0 else "仓库")+"    "+g.label_wear(k),x+118,y+54,300,36,18,TEAL if g.uses(k) else RED)
		var cost=g.camp_repair_cost(k)
		button("修复   石材 %d   水 %d"%[cost,g.repair_water(k)],x+416,y+28,207,51,act.bind("repair",["deck","stash"][data[1]]+"/"+str(data[2])),3,17).disabled=s.metal<cost or s.water<g.repair_water(k)
	book=saved
func select_bag(i):
	swap_from=i if i!=swap_from else -1
	render()
func choose_tier(t):
	card_scroll.clear()
	tier=t
	page=0
	render()
func find_card(input):
	card_scroll.clear()
	search=input.text.strip_edges()
	page=0
	render()
func workshop():
	var b=building
	var n=s.bench[b]
	title(g.world.benches[b][0],"")
	var options=[0,2] if b in [0,2] else [3,4] if b in [3,4] else [1]
	for i in options.size():
		var idx=options[i]
		button(g.world.benches[idx][0],65+i*260,173,240,46,open_work.bind(idx),1 if idx==b else 0,19)
	if b in [0,2]:button("遗物熔铸",585,173,240,46,gear_ui.open,1,19)
	panel(64,265,364,438)
	tx("Lv. "+str(n),91,290,305,56,27,GOLD)
	tx(g.world.benches[b][1],91,350,304,83,19,IVORY,0,true)
	tx("下一级",91,468,300,47,18,TEAL)
	if n<4:
		var cost=g.bench_cost(b)
		var cx=91
		for id in cost:
			var mat=g.world.materials[id]
			material_icon(id,cx,517,37)
			tx(str(cost[id]),cx+43,515,52,41,19,IVORY if s[mat.stock]>=cost[id] else RED)
			var area=Control.new()
			area.tooltip_text=mat.name+"   %d / %d"%[s[mat.stock],cost[id]]
			put(area,cx,512,93,48)
			cx+=99
	else:tx("已满级",91,515,320,45,18,IVORY)
	button("升级工作台",90,603,307,59,act.bind("bench",b),1).disabled=n>=4
	if b==0:
		panel(453,265,912,438)
		tx("远征胸甲    +"+str(s.armor),510,325,785,59,29,GOLD)
		tx("生命上限  %d  →  %d"%[g.maxhp(),g.maxhp()+5],510,406,740,90,21,IVORY,0,true)
		button("锻造    3 石材 + 1 精华",510,557,385,64,act.bind("armor"),3)
		return
	if b==1:
		panel(453,265,912,438)
		tx("升级消耗",509,283,305,52,27,GOLD)
		tx("按当前品阶升级",885,286,413,46,17,DIM,2)
		for t in 4:
			var y=347+55*t
			var available=t<n
			panel(506,y,798,48,"193840" if available else "0b1e29","496363" if available else "243843",6)
			tx(g.TIERS[t],529,y,103,48,19,CARD_COLORS[t])
			var x=665
			for mat in g.UPGRADE_COSTS[t]:
				material_icon(mat,x,y+8,32)
				tx(g.world.materials[mat].name+" ×"+str(g.UPGRADE_COSTS[t][mat]),x+38,y,108,48,17,IVORY if available else DIM)
				x+=150
			tx("已开放" if available else "%d 级开放"%(t+1),1104,y,175,48,16,TEAL if available else DIM,2)
		button("查看牌组",510,606,298,54,go.bind("deck"),3)
		button("拜访旅人",848,606,298,54,change_hearth,0)
		return
	if b==4:
		cauldron(n)
	else:
		recipe_book(b==3,n)

func plan_market():
	if not g.Jobs.present(s,Camp.SMITH):return
	title("烬锤   ·   蓝图收购","")
	panel(75,184,406,514,"112531ed","8e754e",16)
	tx("收购价",118,215,318,48,26,GOLD,1)
	ornament(278,284,260)
	for i in 2:
		var y=310+i*106
		var kind=["relic","potion"][i]
		tx("遗物蓝图" if i==0 else "药水蓝图",117,y,322,37,19,IVORY)
		var j=0
		for id in g.PLAN_EXCHANGE[kind]:
			var x=115+j*167
			material_icon(id,x,y+43,34)
			tx(g.world.materials[id].name+" ×"+str(g.PLAN_EXCHANGE[kind][id]),x+42,y+41,119,39,17,TEAL)
			j+=1
	tx("还没学会的，我会给你留一张。",112,562,341,69,18,DIM,1,true)
	var list=g.plan_sales()
	if list.is_empty():
		tx("没有多余的蓝图",510,339,828,78,26,GOLD,1)
		tx("已掌握的配方不会因出售而遗忘。",513,424,822,53,18,IVORY,1)
		return
	var old=begin_scroll("sales",501,182,864,516,list.size()*103)
	for i in list.size():
		var key=list[i]
		var y=103*i
		panel(5,y+3,819,92,"152c39","58717d",13)
		icon(key,21,y+14,66)
		tx(g.item_title(key),107,y+6,368,41,21,GOLD)
		tx(("遗物" if key.get_slice("/",1)=="relic" else "药水")+"    ·    可出售 %d 张"%g.spare_plans(key),109,y+46,471,34,16,TEAL)
		button("出售一张",608,y+23,183,52,act.bind("sell_plan",key),1,18)
	book=old

func production_tab(i):
	card_scroll.clear()
	category=i
	render()

func recipe_book(potion,n):
	var family="potion" if potion else "relic"
	var prefix="plan/"+family+"/"
	var learned=s.recipes.filter(func(k):return k.begins_with(prefix))
	var scrolls=[]
	var pending=0
	for key in s.plans:
		if not key.begins_with(prefix) or key in scrolls:continue
		scrolls.append(key)
		if key not in learned:pending+=1
	var study=category==1 or learned.is_empty()
	var x0=604 if potion else 845
	button("酿制药水" if potion else "打造遗物",x0,173,201,46,production_tab.bind(0),0 if study else 1).disabled=learned.is_empty()
	button("研习蓝图"+("   ·   %d"%pending if pending else ""),x0+214,173,222,46,production_tab.bind(1),1 if study else 0)
	tx("已掌握  %d / %d"%[learned.size(),g.world.craft[family].size()],842,261,504,41,17,TEAL,2)
	if study:
		tx("研习消耗一张。多余蓝图可卖给铁匠。",464,263,416,40,17,DIM)
		if not scrolls:
			panel(453,333,912,319)
			ornament(909,394,327)
			tx("尚未带回"+("药水" if potion else "遗物")+"蓝图",500,424,818,60,26,GOLD,1)
			tx("搜刮群落内的补给，或挑战精英和首领。",500,504,818,41,19,IVORY,1)
			ornament(909,598,327)
			return
		var old=begin_scroll("blueprints",448,320,933,385,scrolls.size()*97)
		for j in scrolls.size():
			var plan=scrolls[j]
			var y=j*97
			panel(5,y+2,893,87,"162d3b","4b6479",11)
			icon(plan,17,y+11,68)
			tx(g.plan_name(plan)+"   ×"+str(s.plans.count(plan)),103,y+6,516,39,20,GOLD)
			tx(g.compact_text(g.plan_target(plan)),104,y+43,582,35,16,IVORY)
			var known=plan in learned
			button("已掌握" if known else "研习",694,y+19,179,51,act.bind("study_plan",plan),0 if known else 1,18).disabled=known
		book=old
		return
	if potion:
		for t in 4:
			button(g.TIERS[t],454+t*116,261,106,41,choose_tier.bind(t),3 if tier==t else 0).disabled=t>=n
	else:
		tx("每件额外消耗 %d 精华"%(4-n) if n<4 else "打造无需精华",465,264,720,40,17,TEAL)
	var old=begin_scroll("craft",448,316,933,398,learned.size()*126)
	for j in learned.size():
		var key=g.plan_target(learned[j])+(":"+str(tier) if potion and tier else "")
		var y=j*126
		var blocked=g.make_block(key,potion)
		panel(5,y+2,893,117,"16303e","527181" if blocked else "b29455",12)
		icon(key,17,y+19,73)
		if not potion and inspect_relic.is_valid():
			var preview=Native.new(self).hit("查看遗物",14,y+16,79,79,gear_ui.inspect_slot.bind(0,[key]))
			preview.mouse_filter=Control.MOUSE_FILTER_PASS
			gear_ui.attach(preview,key,0,[key])
		tx(g.item_title(key),106,y+7,324,35,19,C[g.grade(key)])
		tx(g.compact_text(key),428,y+7,434,35,16,IVORY,2)
		cost_row(g.recipe_cost(key),106,y+59,190)
		var op="升阶" if potion and tier else "酿制" if potion else "打造"
		var make=button(blocked if blocked else op,690,y+53,185,49,act.bind("brew" if potion else "forge",key),1,16)
		make.disabled=blocked!=""
		var prior=g.previous_item(key)
		if prior:make.tooltip_text="消耗一瓶"+g.item_title(prior)
	book=old

func cost_row(cost,x,y,step):
	step=mini(step,int(574/maxi(1,cost.size())))
	for id in cost:
		var mat=g.world.materials[id]
		var owned=s[mat.stock]
		material_icon(id,x,y,32)
		var label="%d / %d"%[owned,cost[id]]
		tx(mat.name,x+37,y-4,step-38,21,14,IVORY)
		tx(label,x+37,y+15,step-38,20,14,TEAL if owned>=cost[id] else RED)
		var area=Control.new()
		area.tooltip_text=mat.name+"    "+label
		put(area,x,y-3,step,40)
		area.mouse_filter=Control.MOUSE_FILTER_PASS
		x+=step

func open_cauldron(ref):
	district=1
	open_work(4,ref)

func energy_table():
	var ids=g.ENERGY_RATES.keys().filter(func(id):return id!="wind" or g.knows_material(id))
	for id in g.world.materials:
		if id!="energy" and id not in g.ENERGY_RATES and g.knows_material(id):ids.append(id)
	panel(453,265,912,438)
	tx("能量转化",489,280,294,48,24,GOLD)
	material_icon("energy",1080,284,38)
	tx("库存   "+str(s.energy),1128,280,191,48,19,TEAL)
	var previous=begin_scroll("energy",473,341,878,346,ids.size()*68)
	for j in ids.size():
		var id=ids[j]
		var mat=g.world.materials[id]
		var recipe=g.energy_recipe(id)
		var owned=s[mat.stock]
		var enough=owned>=recipe.cost
		var y=j*68
		panel(1,y+1,849,61,"193944" if enough else "122831","4d686a" if enough else "263d46",9)
		material_icon(id,16,y+10,43)
		tx(mat.name,71,y+2,218,57,17,IVORY if enough else DIM)
		tx("库存 "+str(owned),294,y+2,133,57,16,DIM if enough else RED)
		tx("消耗 %d   →"%recipe.cost,423,y+2,110,57,17,IVORY if enough else DIM)
		material_icon("energy",537,y+14,35)
		tx("× %d"%recipe["yield"],580,y+2,66,57,18,GOLD)
		var b=button("转化" if enough else "材料不足",666,y+8,160,45,act.bind("refine_energy",id),3,17)
		b.name="Refine_"+id
		b.mouse_filter=Control.MOUSE_FILTER_PASS
		b.disabled=not enough
	book=previous

func cauldron(n):
	var cook_rank=g.Chronicle.level(s,g.Chronicle.COOK)
	var tabs=["精华萃取","遗物炼金","能量转化"]
	if cook_rank>=2:tabs.append("烹饪")
	# Reserve the left side for the two workshop selectors, even after cooking unlocks.
	var step=int(768/tabs.size())
	for i in tabs.size():
		button(tabs[i],604+step*i,173,step-14,46,production_tab.bind(i),1 if category==i else 0)
	if category==3 and cook_rank>=2:
		tx("已备好"+s.meal if s.meal else "一餐的效果持续下次远征",475,231,820,43,19,GOLD)
		var i=0
		for dish in g.Chronicle.RECIPES:
			var r=g.Chronicle.RECIPES[dish]
			var y=288+66*i
			tx(dish+"    ·    "+r[2]+" +"+str(r[3]),474,y,306,50,17,TEAL)
			tx(diary.materials(r[1]),790,y,368,50,16,IVORY)
			button("烹饪" if cook_rank>=r[0] else "%d 级解锁"%r[0],1173,y,151,46,act.bind("cook",dish),3,17).disabled=s.meal!="" or cook_rank<r[0]
			i+=1
		return
	if category==2:
		energy_table()
		return
	if category==0:
		panel(453,265,912,438)
		tx("精华萃取",510,325,785,59,29,GOLD)
		for i in 2:button("%d %s    换 1 精华"%[6-n,["石材","药草"][i]],510+i*386,557,347,64,act.bind("alchemy",i),3)
		return
	var list=[]
	for zone in ["relics","vault"]:
		for i in s[zone].size():
			var key=s[zone][i]
			if not g.world.craft.relic.has(key.get_slice(":",0)) or not g.next_relic(key):continue
			var ref=zone+"/"+str(i)
			if ref==search:list.push_front(ref)
			else:list.append(ref)
	tx("最高可炼至"+g.TIERS[mini(n,3)]+("   ·   催化材料减 1，最低 1 份" if n==4 else ""),460,254,885,47,19,TEAL)
	if not list:
		panel(453,323,911,345)
		tx("没有可炼金的遗物",500,423,810,52,23,GOLD,1)
		tx("群落主动遗物可在铁匠铺熔铸。",500,496,810,42,18,DIM,1)
		return
	var old=begin_scroll("retort",448,307,933,405,405)
	var y=0
	for j in list.size():
		var ref=list[j]
		var zone=ref.get_slice("/",0)
		var i=int(ref.get_slice("/",1))
		var key=s[zone][i]
		var next=g.next_relic(key)
		var blocked=g.make_block(next,false)
		# Long effects need separate rows. Measure the actual Chinese font
		# and let this scroll entry grow, keeping the next item's input clear.
		var before=g.compact_text(key)
		var after=g.compact_text(next)
		var h1=effect_height(before,490)
		var h2=effect_height(after,490)
		var seal=g.Bonds.note(g,key)
		var h3=effect_height(seal,690) if seal else 0
		var costs_y=56+h1+h2+h3
		panel(5,y+3,893,costs_y+59,"183342","deb764" if ref==search else "506e76",13)
		icon(next,16,y+28,73)
		tx(g.item_title(key)+"   →   "+g.TIERS[g.grade(next)],103,y+7,447,38,20,C[g.grade(next)])
		tx(("已装备" if zone=="relics" else "藏品库")+"  ·  "+str(i+1),573,y+7,298,37,16,DIM,2)
		tx("当前",104,y+42,70,31,16,DIM)
		tx(before,174,y+42,490,h1,17,IVORY,0,true).name="CurrentEffect"+str(j)
		tx("升阶后",104,y+42+h1,70,31,16,TEAL)
		tx(after,174,y+42+h1,490,h2,17,TEAL,0,true).name="NextEffect"+str(j)
		if seal:tx("保留附魔  "+seal,104,y+42+h1+h2,759,h3,17,"e2baff",0,true)
		cost_row(g.recipe_cost(next),104,y+costs_y,192)
		var action=button(blocked if blocked else "炼金升阶",687,y+62,183,52,act.bind("transmute",ref),1,16)
		action.disabled=blocked!=""
		action.mouse_filter=Control.MOUSE_FILTER_PASS
		action.tooltip_text="当前  "+before+"\n升阶后  "+after+("\n保留附魔  "+seal if seal else "")
		y+=costs_y+70
	book.custom_minimum_size.y=maxi(405,y)
	book=old

func effect_height(text,w):
	var h=font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,w-12,17).y
	return maxi(31,ceili(h)+ceili(h/maxf(1,font.get_height(17)))*5+3)

func change_hearth():
	district=2
	resident=""
	go("")

func residents():
	title("营地居民","")
	var names=g.Jobs.WORK.keys().filter(func(k):return g.Jobs.present(s,k))
	var saved=begin_scroll("crew",58,151,1320,551,ceili(names.size()/3.)*98)
	for i in names.size():
		var k=names[i]
		var x=8+i%3*426
		var y=6+int(i/3)*98
		var base=panel(x,y,408,87,"173638","508780")
		tx(k,x+20,y+8,237,37,20,GOLD)
		tx("声望 %d 点"%s.rep.get(k,0),x+244,y+7,140,37,16,TEAL,2)
		var data=g.world.npc[k]
		tx(data[1]+(" +"+str(data[2]) if data[2] else ""),x+21,y+46,358,32,16,IVORY)
		Motion.bind(Native.new(self).hit(k,x,y,408,87,visit.bind(k)),base,1.03)
	book=saved
func bag():
	pack_ui=PackView.new()
	pack_ui.attach(self)

const VakuuChoice=preload("res://SpireFrontier/demo/vakuu_choice.gd")
func loot():
	if s.get("curse_offers",[]):
		VakuuChoice.draw(self)
		return
	if s.offers.is_empty():
		if not Native.new(self).rewards():
			panel(465,129,510,486)
			tx("搜刮所得" if g.at_cache() else "战斗奖励",489,145,460,52,24,GOLD,1)
			var parent=begin_scroll("loot",488,204,464,392,58*s.floor.size())
			for j in s.floor.size():
				var k=s.floor[j]
				var action=button(g.item_title(k),19,58*j+1,409,52,act.bind("take",j))
				action.disabled=not g.fits(k)
				action.mouse_filter=Control.MOUSE_FILTER_PASS
			if not s.floor:tx("已收齐",0,147,437,61,22,GOLD,1)
			book=parent
			button("返回地图" if g.at_cache() else "继续",1155,589,209,57,act.bind("pass"),1)
		if g.at_cache() and s.floor:
			var hint="队伍共享，最后一人离开后，剩余物品消失" if net.running else "离开此地后，剩余物品将消失"
			Native.new(self).caption(hint,410,647,620,34,16,GOLD)
		loot_actions(692)
		return
	var native=Native.new(self)
	native.caption("选择一张卡牌",486,130,468,55,28,GOLD)
	ornament(720,193,344)
	var candidates=s.offers[0]
	for j in candidates.size():
		var k=candidates[j]
		var x=720+(j-(candidates.size()-1)*.5)*326
		var piece=native.card_face(book,k,g.fee_text(k))
		piece.position=Vector2(x,405)
		piece.scale=Vector2.ONE*.77
		var b=native.hit(g.cname(k),x-127,222,254,365,card_action.bind("reward",j,piece),g.describe(k))
		Motion.bind(b,piece,1.11)
		native.caption(g.TIERS[g.grade(k)],x-90,587,180,37,17,CARD_COLORS[g.grade(k)])
	var wing=g.Chronicle.count(s,"paels_wing") and s.has("gift")
	button("献祭  %d / 2"%(s.gift.skips%2) if wing else "跳过",641,635,158,40,act.bind("reward",3),4 if wing else 5,17)
	if s.has("gift") and g.Chronicle.count(s,"driftwood"):
		button("已重掷" if s.gift.rerolled else "浮木 · 重掷",828,635,160,40,act.bind("reroll"),3,17).disabled=s.gift.rerolled
	loot_actions(692)

func loot_actions(y):
	button("调整牌组   %d 张"%s.deck.size(),390,y,209,45,go.bind("field_deck"),3,17).name="LootDeck"
	button("行囊   %d / %d"%[g.occupied(),g.capacity()],611,y,218,45,go.bind("bag"),0,17).name="LootBag"
	button("调整遗物   %d 件"%s.relics.size(),841,y,209,45,go.bind("relics"),4,17).name="LootRelics"

func rescue():
	if s.quest=="talk":
		var stage=Camp.new(self)
		stage.portrait("铁甲战士","你也听见了那头鲸的声音？那就好。把营火的位置告诉我，我会在那里等你。")
		Native.new(self).caption("强盗营地",897,238,440,61,28,GOLD)
		ornament(1117,317,310)
		button("告诉他回营的路",963,407,308,55,act.bind("recruit"),1)
		return
	Native.new(self).caption("林间相遇",470,150,500,47,26,GOLD)
	var person=g.world.npc[s.stranger]
	sheet_bg(365,213,710,412)
	tx(s.stranger,277,265,886,62,31,INK,1)
	tx("「"+person[0]+"」",421,334,598,72,19,INK,1,true)
	tx("常驻效果    "+person[1]+" +"+str(person[2]),277,421,886,53,21,"155247",1)
	button("独自离开",496,507,202,47,act.bind("skip"))
	button("护送回营",744,507,202,47,act.bind("recruit"),1)

func report():
	g.Report.draw(self)

func guide():
	title(g.MOD_TITLE+"    /    玩法","涅奥在迷雾里找到了你。作为游荡者，你可以自由搭配不同旅人的卡牌。")
	if s.stage=="camp":
		button("重看升阶教学",1109,113,207,46,tutorial.review,3,18)
		if g.native_engine and not (net.live or net.hosting or net.guest or net.running):
			button("重温序章",902,113,187,46,tide.review,3,18)
	var help=[
	["准备","先向涅奥复命，打开任务簿追踪猎人。普通委托同时可接三份，安全撤离会刷新未接取的委托。"],
	["探索","周围两圈为当前视野，见过的地点和道路会留在地图上。拖动地图或滚轮缩放，点击金圈移动。越远离起点越危险。在青色的力量回响处可以学习旅人的卡牌。"],
	["战斗",("悬停查看可能出现的敌人，未见过的敌人显示为未知。固定遭遇的敌人不变，其他地点会重新抽取。已击败的首领不会重生。非赠牌每战扣 1 点耐久。" if g.native_engine else "点击或拖动出牌。点背包使用药水，空格结束回合。")],
	["带回物资","点击奖励收入行囊。材料撤离后入库。行囊可对照库存。出发可装备十件遗物，赐福另计。野外装备不限数量。"],
	["失败代价","阵亡或放弃会失去随身遗物、行囊物品和无归火的牌。安全箱内的物品照常送回营地。涅奥声望 1 级解锁安全箱。"],
	["多人远征",("各自探索。进入同伴正在战斗的地点，在下个常规回合加入。点敌人选目标，全员结束回合后敌人行动。" if g.native_engine else "旧版预览支持进入队友的战斗节点增援。")]]
	for i in help.size():
		var x=68+int(i%2)*665
		var y=202+int(i/2)*164
		panel(x,y,636,148)
		tx(help[i][0],x+22,y+9,584,40,22,GOLD)
		tx(help[i][1],x+22,y+49,584,82,18,IVORY,0,true)
func warning():
	var abandon=tab=="abandon"
	panel(263,245,914,315)
	tx("放弃这次远征？" if abandon else "断开并保存？",293,274,854,66,31,GOLD,1)
	tx("将失去 %d 张无归火的牌、%d 件随身遗物及其余行囊物品。\n未护送的同伴也将离开。此操作无法撤销。"%[g.at_risk(),g.relics_at_risk()] if abandon else "其余同伴可继续探索。回到营地后可重新组队。",297,350,846,62,20,IVORY,1,true)
	button("继续游戏",434,451,259,54,go.bind(""))
	button("放弃远征" if abandon else "断开并离开",736,451,259,54,act.bind("abandon") if abandon else close_game,2)


func pause_menu():
	title("远征菜单","")
	button("继续远征",490,238,460,63,go.bind(""),1)
	button("玩法",490,329,460,63,go.bind("help"))
	button("保存并离开",490,420,460,63,close_game)
	button("放弃本次远征",490,511,460,63,go.bind("abandon"),2)
	if s.stage=="event":button("略过此事件",490,602,460,58,act.bind("event",g.region().events[s.event_id].choices.size()))

func read_pile(in_battle=false):
	var list=s.deck
	var text="出战牌组与耐久"
	var h=g.my()
	var show_wear=in_battle or tab=="pile_deck"
	if not show_wear:
		text=tab.trim_prefix("pile_")
		list={"抽牌堆":h.draw,"弃牌堆":h.trash,"消耗堆":h.spent}[text].duplicate()
		if text=="抽牌堆":list.sort()
	title(text,"共 %d 张牌"%list.size())
	var saved=begin_scroll("pile",55,198,1331,500,500)
	var step=117
	var y=3
	for i in list.size():
		var k=list[i]
		var x=6+(i%3)*434
		if i%3==0:step=165 if list.slice(i,i+3).any(func(key):return g.Bonds.seal(key)!="") else 117
		var tile=panel(x,y,428,step-9)
		tile.tooltip_text=g.describe(k)
		tile.mouse_filter=Control.MOUSE_FILTER_PASS
		icon(k,x+13,y+20,65)
		var star=g.star_price(k,g.native_text(k))
		var right=x+(295 if show_wear else 415)
		if star!="":
			right-=40
			image("res://images/ui/combat/energy_star.png",right,y+6,34,34)
			var price=tx(star,right,y+5,34,36,16,"fff6e2",1)
			price.add_theme_color_override("font_outline_color",Color("175561"))
			price.add_theme_constant_override("outline_size",5)
		if g.card(k).id!="WatcherDeusExMachina":
			right-=42
			tx(g.fee_text(k)+" 费",right,y+5,40,36,16,IVORY,1)
		tx(g.cname(k),x+91,y+5,right-x-91,36,17,CARD_COLORS[g.grade(k)])
		if show_wear:tx(g.label_wear(k),x+295,y+5,120,36,15,wear_ink(k),2)
		tx(g.compact_text(k),x+91,y+40,324,62,15,IVORY,0,true)
		var note=g.Bonds.note(g,k)
		if note:tx(note,x+13,y+100,400,50,15,"e2baff",0,true)
		if i%3==2 or i==list.size()-1:y+=step
	book.custom_minimum_size.y=maxi(500,y)
	book=saved

func engine_page():
	if tab in ["abandon","leave"]:
		warning()
		return
	if s.has("receipt"):
		tx("正在同步战斗结果",240,338,960,72,27,GOLD,1)
		return
	if start_error!="":
		tx("战斗已暂停" if start_error.begins_with("已保留") else "暂时无法进入原版战斗",250,210,940,64,32,GOLD,1)
		tx(start_error,198,287,1044,119,20,IVORY,1,true)
		button("重试",325,461,240,60,retry_native,1)
		button("保存并离开",600,461,240,60,close_game)
		button("放弃远征",875,461,240,60,go.bind("abandon"),2)
		return
	tx("进入原版战斗   /   "+s.enemy.name,204,338,1032,74,29,GOLD,1)
	if not engine_queued:
		engine_queued=true
		begin_native.call_deferred()

func party_label(seat):
	for m in net.roster:
		if m.slot==seat and not str(m.name).strip_edges().is_empty():return str(m.name)
	if seat==net.me and net.account!="":return net.account
	return "%dP"%[seat+1]

func combat_names(req):
	req.slot=net.me
	if net.live and net.roster.size()>1:
		req.names=range(4).map(party_label)

func begin_replica():
	if inside_engine or not s.has("assist") or net.frame.is_empty() or replica_failed==s.assist.key:return
	var f=net.frame
	var enemy=g.world.native_encounters.find_key(f.scene)
	if enemy==null:return
	var req=g.engine_request({"enemy":{"id":enemy},"pos":s.assist.to,"battle_key":s.assist.key})
	req.companions=f.team.map(func(member):return member.get("story","")).filter(func(k):return k in Camp.HEROES)
	combat_names(req)
	req.replica=true
	req.round=f.round
	replica=f.key
	mirror_frame=""
	mirror_picks=""
	mirror_started=net.now()
	inside_engine=true
	book.hide()
	squad_note=Label.new()
	squad_note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	squad_note.add_theme_font_override("font",font)
	squad_note.add_theme_font_size_override("font_size",18)
	squad_note.add_theme_constant_override("outline_size",5)
	squad_note.add_theme_color_override("font_color",Color(GOLD))
	squad_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	squad_note.position=Vector2(908,66) if g.Finale.boss_name(enemy)!="" else Vector2(466,77)
	squad_note.size=Vector2(508,38)
	squad_note.text="正在同步战斗"
	field.add_child(squad_note)
	launch_engine.call(JSON.stringify(req))

# Flush new hits and cues on the next presentation frame instead of waiting
# for the idle poll. Multiple native callbacks in one frame share one snapshot.
func combat_visual_dirty():
	next_frame=0

func pump_replica():
	if not s.has("assist") or s.assist.key!=replica or net.frame.is_empty() or not net.live:
		var terminal=net.take_terminal(replica)
		if terminal!="" and terminal!=mirror_frame:sync_mirror.call(terminal)
		sync_mirror.call("leave")
		return
	var f=net.frame
	var changed=net.frame_text!=mirror_frame
	mirror_frame=net.frame_text
	if not sync_mirror.call(mirror_frame if changed else ""):
		if net.now()-mirror_started>25000:sync_mirror.call("leave")
		return
	squad_note.text="第 %d 回合   ·   "%f.round+("敌方行动" if f.enemy else "等待同伴" if f.done else "同伴已结束回合" if f.team.filter(func(m):return not m.escort and m.hp>0).all(func(m):return m.id==f.team[1].id or m.done) else "协同作战")
	if net.pending_order and net.now()-net.order_started>600:squad_note.text="等待战斗主机确认操作…"
	var picking=not f.pick.is_empty()
	if picking:close_chart()
	var signature=str(f.choice)+"/"+str(f.ack)+"/"+str(page) if picking else ""
	if mirror_picks==signature:return
	if mirror_picks=="" or page*7>=f.pick.size():page=0
	mirror_picks=signature
	if is_instance_valid(book) and book!=field:book.queue_free()
	book=Control.new()
	book.size=V
	field.add_child(book)
	if not picking:
		book.hide()
		return
	panel(0,0,1440,810,"071825da","071825da",0)
	var blocker=book.get_child(-1)
	blocker.mouse_filter=Control.MOUSE_FILTER_STOP
	tx("选择卡牌    %d / %d"%[f.count,f.max],430,98,580,57,26,GOLD,1)
	var count=mini(7,f.pick.size()-page*7)
	for i in count:
		var c=f.pick[page*7+i]
		var x=720+(i-(count-1)*.5)*183
		var cb=net.send_order.bind("choose",c.id)
		if g.valid_card(c.key):
			var piece=Native.new(self).card_face(book,c.key,str(c.fee),c.get("sealSpent",false))
			piece.position=Vector2(x,376 if c.chosen else 410)
			piece.scale=Vector2.ONE*.62
			Motion.bind(Native.new(self).hit(c.title,x-88,225,176,360,cb,g.describe(c.key)+("（本场已触发）" if c.get("sealSpent",false) else "")),piece,1.12)
		else:button(c.title,x-87,363,174,68,cb,1 if c.chosen else 0)
	if page>0:button("上一页",290,658,154,49,turn_page.bind(-1))
	if f.pick.size()>(page+1)*7:button("下一页",994,658,154,49,turn_page.bind(1))
	button("确认选择",610,651,220,60,net.send_order.bind("choose"),1,20).disabled=f.count<f.min

func replica_order(op,id,target):
	if replica!="" and s.has("assist") and s.assist.key==replica:return net.send_order(op,id,target)
	return false

func replica_return():
	if s.has("assist"):replica_failed=replica
	replica=""
	mirror_picks=""
	close_chart()
	keepsakes.close()
	gear_ui.dismiss()
	gear_ui.cells.clear()
	inside_engine=false
	if is_instance_valid(squad_note):squad_note.queue_free()
	tab=""
	page=0
	checkpoint()
	render()

func retry_native():
	start_error=""
	render()
func begin_native():
	engine_queued=false
	if inside_engine or not opened or not g.in_engine() or s.has("receipt"):return
	checkpoint()
	if save_error:
		start_error=save_error
		render()
		return
	inside_engine=true
	book.hide()
	squad_note=Label.new()
	squad_note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	squad_note.add_theme_font_override("font",font)
	squad_note.add_theme_font_size_override("font_size",18)
	squad_note.add_theme_constant_override("outline_size",5)
	squad_note.add_theme_color_override("font_outline_color",Color("172229"))
	squad_note.add_theme_color_override("font_color",Color(GOLD))
	squad_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	squad_note.position=Vector2(923,70) if g.Finale.boss_name(s.enemy.id)!="" else Vector2(489,82)
	squad_note.size=Vector2(462,38)
	field.add_child(squad_note)
	var req=g.engine_request()
	req.partySize=maxi(1,net.roster.size())
	combat_names(req)
	launch_engine.call(JSON.stringify(req))

func tide_fallen():
	tide.line(0)

func tide_speaking():
	return tide.page>=0

func engine_return(payload):
	close_chart()
	keepsakes.close()
	gear_ui.dismiss()
	gear_ui.cells.clear()
	inside_engine=false
	assisting.clear()
	if is_instance_valid(squad_note):squad_note.queue_free()
	var response=g.integers(JSON.parse_string(payload))
	if finale_dev.active():
		finale_dev.result(response)
		return
	if lantern.mode=="duel":
		lantern.result(response)
		return
	if tide.mode=="duel":
		tide.result(response)
		return
	start_error=response.get("error","")
	if start_error=="" and not response.get("retry",false):
		if not net.engine_result(response):
			start_error="结算信息与当前战斗不符。进度保留在开战前。"
	if response.get("retry",false) or start_error!="":net.cancel_join()
	if response.get("retry",false):start_error="已保留开战前的状态，重试将从同一遭遇开始。"
	checkpoint()
	tab=""
	render()
