extends CanvasLayer

const PackView=preload("res://SpireFrontier/demo/pack_view.gd")
const Wanderer=preload("res://SpireFrontier/demo/wanderer.gd")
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
var camp_names=false
var label_switch
const Native=preload("res://SpireFrontier/demo/native.gd")
var tide=preload("res://SpireFrontier/demo/prologue.gd").new(self)
var tutorial=preload("res://SpireFrontier/demo/tutorial.gd").new(self)
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
const Camp=preload("res://SpireFrontier/demo/camp.gd")
const Halo=preload("res://SpireFrontier/demo/rarity.gd")
const C=Halo.COLORS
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
var inside_engine=false
var battle_chart
var use_gear:Callable
var gear_state:Callable
var gear_left:Callable
var card_trail:Callable
var pending_origin=null
var gear_ui=preload("res://SpireFrontier/demo/relic_ui.gd").new(self)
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
var opened=false
var refreshing=false
var demo_test=false
var drag_card=-1
var drag_piece
const V=Vector2(1440,810)
const MAP="res://images/atlases/ui_atlas.sprites/map/icons/map_"

func _ready():
	font=SystemFont.new()
	font.oversampling=2.0
	font.multichannel_signed_distance_field=false
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	field=Control.new()
	add_child(field)
	field.size=V
	field.mouse_filter=Control.MOUSE_FILTER_IGNORE
	book=field
	launcher=button("雾境远征   F8",1170,663,232,54,open_game,1,21)
	launcher.tooltip_text="SpireFrontier   /   搜索、战斗、撤离"
	var from_disk=""
	if embedded:
		if read_save.is_valid():from_disk=read_save.call()
	else:
		var args=OS.get_cmdline_user_args()
		var master=ProjectSettings.globalize_path("res://").path_join("../data/cards.csv").simplify_path()
		if args.size() and args[0].ends_with(".csv"):master=args[0]
		if sheet.is_empty():sheet=FileAccess.get_file_as_string(master)
		if not demo_test and FileAccess.file_exists("user://expedition-v2.json"):from_disk=FileAccess.get_file_as_string("user://expedition-v2.json")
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
	reframe()
	if not embedded:open_game()

func reframe():
	last_size=get_viewport().get_visible_rect().size
	var factor=minf(last_size.x/V.x,last_size.y/V.y)
	field.scale=Vector2.ONE*factor
	field.position=(last_size-V*factor)*.5
func checkpoint():
	if fatal!="" or demo_test:return
	# Camera state is local even when the host replaces the guest snapshot.
	var save=s.duplicate()
	save.erase("assist")
	save.erase("reinforcement")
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
	if embedded and can_open.is_valid() and not can_open.call():return
	opened=true
	launcher.hide()
	tutorial.resume()
	tide.resume()
	if tutorial.step<0 and invitation!="" and s.get("stage")=="camp":tab="net"
	render()
func close_game():
	if net.live and tab!="leave":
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

func battle_map():
	if not inside_engine or tide.mode!="" or mirror_picks!="":return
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

func _input(event):
	if inside_engine:
		if event is InputEventKey and is_instance_valid(battle_chart):
			if event.pressed and not event.echo and event.keycode in [KEY_M,KEY_ESCAPE]:close_chart()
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
			elif s.stage in ["loot","event"]:go("pause")
			else:close_game()
			get_viewport().set_input_as_handled()
func _process(_delta):
	if not net:return
	if get_viewport().get_visible_rect().size!=last_size:reframe()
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
				statuses.append("%dP  "%(seat+1)+assisting[seat])
			if statuses and is_instance_valid(squad_note):squad_note.text="    ·    ".join(statuses)
	if net.dirty:
		net.dirty=false
		checkpoint()
	if net.changed:
		net.changed=false
		if tab=="net" and net.guest and net.live and not net.running:tab=""
		render()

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
	var fills=["193340","d5a158","683936","29564f","382a24","15252f"]
	var edges=["50717a","ffe29a","d28a68","7acabd","9d7548","35454b"]
	var text_col=Color("251f17" if kind==1 else "fff0d2" if kind==4 else IVORY)
	n.add_theme_color_override("font_color",text_col)
	n.add_theme_color_override("font_hover_color",text_col)
	n.add_theme_color_override("font_pressed_color",text_col)
	n.add_theme_stylebox_override("normal",box(fills[kind],edges[kind]))
	n.add_theme_stylebox_override("hover",box(Color(fills[kind]).lightened(.14),GOLD))
	n.add_theme_stylebox_override("pressed",box(Color(fills[kind]).darkened(.15),TEAL))
	n.add_theme_stylebox_override("disabled",box("233039","384b53"))
	n.add_theme_color_override("font_disabled_color",Color("779198"))
	n.pressed.connect(cb)
	Motion.skin(self,n,kind)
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
		tex_cache[path]=load(path) if ResourceLoader.exists(path) else null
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
	for id in ["stone","herb","essence","ore","energy","wind"]:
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
func icon(key,x,y,sz):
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
		var glow=Halo.new()
		glow.tier=t
		put(glow,x-6,y-6,sz+12,sz+12)
		file="relic_atlas.sprites/"+key.get_slice(":",0)
	if not image("res://images/atlases/"+file+".tres",x,y,sz,sz):
		tx(g.item_title(key).split(" · ")[-1].left(1),x,y,sz,sz,int(sz*.54),C[t],1)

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
func go(name):
	if name!=tab:
		search=""
		category=0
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
	var home=op in ["lesson","learn","store","camp_swap"]
	var track=home or op in ["reward","take","take_all","field_store","swap"]
	var before=(s.stash if home else s.bag).duplicate() if track else []
	var ok=net.action(op,arg)
	if ok and track:fly_gains(before,s.stash if home else s.bag,home)
	focus_item=-1
	if op in ["field_add","field_store","swap","camp_swap","add","store","equip_kit","salvage","sort","fire_repair"]:swap_from=-1

	if net.dirty:
		net.dirty=false
		checkpoint()
	# We redraw below. Avoid rebuilding the entire card collection next frame.
	net.changed=false
	if ok and (not net.guest or not net.running) and op in ["seek","invite","cancel_seek","fuse","errand","deliver","report_job","trade","lesson","learn","upgrade","bench","armor","brew","print","forge","forge_at","smelt","alchemy","repair","fire_repair"]:notice=s.news
	if ok and op=="equip_kit":page=0
	if ok and op=="fuse":
		tab=fusion_from
		fusion=[]
	if ok and op in ["seek","invite","cancel_seek"]:
		wanted=""
		card_scroll.erase("journal")
	if ok and op in ["invite","fuse","deliver","report_job","trade","lesson","learn","equip_kit","upgrade","armor","bench","print","forge","forge_at","smelt","brew","alchemy","recruit","take","take_all","repair","reward","field_add","swap","field_store","camp_swap","field_wear","field_stow","fire_repair","add","store"]:
		sfx("gain")
		Motion.burst(self,field.get_local_mouse_position(),Color(TEAL),12)
	if op=="camp":district=4
	if op in ["abandon","camp","launch","exit","skip","recruit","pass","event"] and ok:tab=""
	render()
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
	var end=Vector2(380,26) if home else Vector2(728,31)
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
		t.tween_callback(Motion.burst.bind(self,end,Color(C[g.grade(k)]),11))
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
	book.size=V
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
		resident=""
		if s.stage!="battle":start_error=""
		if s.stage=="camp":district=4
		focus_item=-1
		pack_page=0
		tab=""
		current=s.stage
		page=0
		confirming=false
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
	if mode not in ["deck","stash","study","journal","fusion","relics","stores","camp","loot","bag","field_deck","event","rescue","report"]:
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
		"net":network()
		"deck","stash","field_deck":deck()
		"study":study_cards()
		"journal":journal()
		"repair":repair()
		"imprint":imprint()
		"shop":workshop()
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
	refreshing=false

func header():
	var top=Motion.sprite(book,texture(Motion.UI+"top_bar/top_bar.tres"),Vector2(720,31),Vector2(1440,62))
	top.stretch_mode=TextureRect.STRETCH_SCALE
	if not top.texture:panel(0,0,1440,58,"0c1b25fa","475457",0)
	var native=Native.new(self)
	Motion.sprite(book,Wanderer.portrait(),Vector2(34,27),Vector2(49,49))
	native.caption("游荡者   Lv.%d"%s.lv,52,6,140,39,18,GOLD)
	native.caption("%d / %d"%[s.xp,60*s.lv],194,10,100,32,15,IVORY)
	panel(207,44,74,3,"0e2129","0e2129",1)
	if s.xp:panel(207,44,74.*s.xp/(60*s.lv),3,"ecc17e","ecc17e",1)
	if s.stage in ["camp","report"]:
		stock_line(500 if tab=="" and district!=4 else 515,11,[],62 if tab=="" and district!=4 else 81)
	else:
		image(Motion.UI+"top_bar/top_bar_heart.tres",538,12,31,31)
		native.caption("%d / %d"%[s.party[0].hp,g.maxhp()],570,7,96,39,17,RED)
		if tab!="bag" and s.stage!="loot":
			image("res://images/relics/bag_of_preparation.png",709,10,34,34)
			native.caption("%d / %d"%[g.occupied(),g.capacity()],747,7,89,39,17,TEAL)
	if s.stage=="camp" and tab=="":
		native.caption(Camp.ZONES[district],319,5,198,40,21,GOLD)

	var mode="已联机" if net.live else "等待加入" if net.hosting else "连接中" if net.guest else "好友邀请" if invitation!="" else "多人联机"
	button(mode,1040,9,114,36,go.bind("net"),3 if net.live else 0,16)
	button("玩法",1162,9,78,36,go.bind("help"),0,16)
	if tab!="":button("返回交谈" if tab=="study" else "返回",1248,9,137,36,go.bind(fusion_from if tab=="fusion" else ""),0,16)
	elif s.stage=="camp":button("返回主菜单" if embedded else "保存并退出",1248,9,137,36,close_game,0,16)
	else:button("保存并离开",1248,9,137,36,close_game,0,16)

func footer():
	var msg=save_error if save_error else (net.note if net.note else notice)
	if msg=="" and s.stage=="loot" and s.news.begins_with("背包"):msg=s.news
	var in_camp=s.stage=="camp" and tab==""
	var y=697 if in_camp else 754
	if msg!="":Native.new(self).caption(msg,36,y,820,38,16,RED if save_error or net.note else GOLD)
	if in_camp and camp_ui and is_instance_valid(camp_ui.hint):
		camp_ui.hint.visible=msg==""
		if net.live or net.hosting:
			camp_ui.hint.position.x=23
			camp_ui.hint.size.x=850
	var info=""
	if net.live and net.others().size()>1:
		info="队伍 %d / 4    已准备 %d 人"%[net.roster.size(),net.roster.filter(func(m):return m.prepared).size()]
	elif net.live and net.ally.size():
		var mate=net.ally
		var pos=mate.get("pos",-1)
		var zone=g.ally_place(pos)
		info="同伴   "+zone+"   "+{"battle":"战斗","loot":"搜刮","report":"已结算","camp":"整备","map":"探索","rescue":"营救","event":"事件"}.get(mate.stage,"")+"   "+("开战时生命 %d / %d"%[mate.hp,mate.max] if g.native_engine and mate.stage=="battle" else "生命 %d / %d"%[mate.hp,mate.max] if pos>=0 else ("已准备" if net.peer_ready else ""))
	elif net.hosting:info="等待 "+net.endpoint+" 加入"
	tx(info,910,y-5,482,48,17,TEAL,2)

func toggle_marks():
	camp_names=not camp_names
	camp_ui.refresh_names()
	if is_instance_valid(label_switch):label_switch.text=mark_title()
func mark_title():return ("隐藏名称" if camp_names else "显示名称")+"   Tab"
func reset_allowed():
	return opened and not inside_engine and not net.live and not net.guest and not net.hosting and not net.running and tutorial.step<0 and tab=="" and district==4 and s.stage=="camp" and fatal==""

func reset_profile():
	if not reset_allowed():return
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
		if not reset_allowed():return
		b.text="松开取消"
		meter.size.x=0
		meter.show()
		timer[0]=b.create_tween()
		timer[0].tween_property(meter,"size:x",114.,2.)
		timer[0].tween_callback(func():
			if is_instance_valid(b) and b.is_visible_in_tree():reset_profile()))

func camp():
	if district!=4:
		button("‹ 返回营地总览",37,78,185,45,change_zone.bind(4),0,17).name="BackToCamp"
	elif tutorial.step<0:reset_control()
	var y=748
	tutorial.remember("manage",button("整备牌组    %d  /  %d"%[s.deck.size(),g.region().max],42,y,272,40,go.bind("deck"),0,17))
	button("行囊",318,y,106,40,go.bind("bag"),0,17)
	button("居民",428,y,106,40,go.bind("crew"),0,17)
	button("任务",538,y,106,40,go.bind("journal"),1 if s.clue or s.quest=="return" else 0,17)
	if not g.Jobs.present(s,resident):label_switch=button(mark_title(),650,y,152,40,toggle_marks,5,16)
	if district==4 and s.quest!="done":
		var pending=s.quest=="return"
		button("向捏奥复命" if pending else "捏奥的委托  ·  寻找铁甲战士",45,84,309,44,visit.bind("捏奥") if pending else go.bind("journal"),1,17)
	elif district==4 and s.invite!="":
		button(("邀请入营  ·  " if s.clue else "正在寻访  ·  ")+s.invite,45,84,309,44,go.bind("journal"),1 if s.clue else 3,17)
	button(g.region().title,1009,y,129,40,next_region,0,17)
	var title="进入"+g.region().title if not net.hosting else "队伍出发"
	if net.guest:title="取消准备" if net.ready else "准备出发"
	if net.running:title="等候同伴撤离"
	button(title,1144,y-3,246,46,act.bind("launch"),1,20).disabled=net.running

func visit(name):
	if not g.Jobs.present(s,name):
		wanted=name
		go("journal")
		return
	district=3 if name in Camp.ANCIENTS else 0 if name==Camp.SMITH else 2 if name in Camp.HEROES else 1
	resident=name
	go("")

func contact():
	var k=resident
	var rep=s.rep.get(k,0)
	var duty=g.Jobs.WORK[k]
	var mat=g.world.materials[duty[1]]
	var relic=duty[3]
	var t=g.grade(relic)
	var accessible=rep>=10
	var x=965
	var scrim=ColorRect.new()
	scrim.color=Color("070e19d8")
	put(scrim,0,59,1440,677)
	scrim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:camp_ui.dismiss())
	var speech=g.world.npc[k][0]
	if k=="捏奥" and s.quest=="search":speech="去密林的强盗营地。他一个人撑不了太久。跟他一起杀出重围，带他回来。"
	elif k=="捏奥" and s.quest=="return":speech="我听见铠甲碰撞的声音了。谢谢你把他带回来，游荡者。"
	elif k==Camp.SMITH:speech=camp_ui.detail(k).get_slice("「",1).trim_suffix("」")
	camp_ui.portrait(k,speech)
	panel(x-26,92,461,582,"0e202af9","a38a5b",17).mouse_filter=Control.MOUSE_FILTER_STOP
	tx(k,x,106,253,48,27,GOLD)
	tx("声望   %d"%rep,x+241,109,160,42,18,TEAL,2)
	ornament(x+200,168,386)
	if k=="捏奥" and s.quest!="done":
		tx("寻找铁甲战士",x,181,390,32,21,GOLD)
		if s.quest=="return":button("提交任务    声望 +10   精华 +2",x,223,398,49,act.bind("report_job",k),1,17)
		else:button("查看任务",x,223,398,49,go.bind("journal"),3,17)
	else:
		tx("营地委托",x,186,397,37,21,GOLD)
		var benefit=g.world.npc[k]
		tx(benefit[1]+("   +"+str(benefit[2]) if benefit[2]>0 else ""),x,225,395,42,18,TEAL)
	var active=s.errands.has(k)
	material_icon(duty[1],x,290,42)
	tx(duty[0],x+54,287,213,44,19,GOLD)
	tx("%s   %d / %d"%[mat.name,s[mat.stock],duty[2]],x+225,287,177,44,17,IVORY,2)
	button("交付    声望 +10" if active else "接取委托    声望 +10",x,345,400,43,act.bind("deliver" if active else "errand",k),3,17).disabled=active and s[mat.stock]<duty[2]
	icon(relic,x,406,50)
	tx(g.item_title(relic),x+60,399,342,32,17,C[t])
	tx(g.compact_text(relic),x+60,428,342,32,16,DIM)
	var cost="购买    石材 ×%d    精华 ×%d"%[2+t,1+2*t]
	button(cost if accessible else "声望达到 10 解锁购买",x,470,400,42,act.bind("trade",k),4,16).disabled=not accessible
	if k in g.Jobs.MENTORS:button("学习力量   ·   "+g.Jobs.MENTORS[k],x,531,400,48,go.bind("study"),1,19)
	button("结束交谈",x+99,607,200,40,camp_ui.dismiss,0,17)

func journal():
	title("任务簿","")
	tx("营地居民   %d / %d"%[s.crew.size(),g.Jobs.WORK.size()],971,98,335,42,18,TEAL,2)
	var names=g.Jobs.INVITES.keys().filter(func(k):return k not in s.crew)
	for k in [wanted,s.invite]:
		if k in names:
			names.erase(k)
			names.push_front(k)
	var total=150+96*s.errands.size()+117*names.size()
	var body=begin_scroll("journal",83,156,1270,540,total)
	panel(0,0,1225,125,"112b34ef","986e41")
	tx("寻找铁甲战士     ·     捏奥",30,12,841,45,22,GOLD)
	var text="进入密林，在标记处击败劫掠者，战后与铁甲战士交谈。"
	if s.quest=="return":text="铁甲战士已回营，去先古圣所向捏奥复命。"
	if s.quest=="done":text="已完成   ·   可向其他旅人与先古之民发出邀请"
	tx(text,30,61,856,44,18,IVORY)
	button("拜访捏奥",942,37,236,46,visit.bind("捏奥"),1 if s.quest=="return" else 0)
	var y=143
	for k in s.errands:
		var duty=g.Jobs.WORK[k]
		var mat=g.world.materials[duty[1]]
		panel(0,y,1225,85)
		material_icon(duty[1],27,y+18,48)
		tx(duty[0]+"    ·    "+k,99,y+18,423,48,20,GOLD)
		tx("%s   %d / %d     声望 +10"%[mat.name,s[mat.stock],duty[2]],575,y+18,340,48,17,IVORY)
		button("拜访"+k,942,y+20,236,44,visit.bind(k),3 if s[mat.stock]>=duty[2] else 0)
		y+=96
	for k in names:
		var job=g.Jobs.INVITES[k]
		var mat=g.world.materials[job[2]]
		var active=s.invite==k
		panel(0,y,1225,106,"163739" if active else "112534ee","d2a255" if active or k==wanted else "405e69")
		material_icon(job[2],25,y+29,50)
		tx(k+"   ·   "+job[0],100,y+8,509,42,21,GOLD)
		var place="猎人回响" if job[1]=="silent" else preload("res://SpireFrontier/demo/atlas.gd").LEGEND[job[1]]
		var hint="走访密林 · "+place+"，带回线索" if not (active and s.clue) else "线索已带回"
		tx(hint,100,y+52,505,39,17,TEAL if active else DIM)
		tx("%s    %d / %d"%[mat.name,s[mat.stock],job[3]],570,y+29,236,46,18,IVORY)
		if active and s.clue:
			button("邀请入营",942,y+30,236,46,act.bind("invite",k),1,18).disabled=s[mat.stock]<job[3]
		elif active:
			button("放弃寻访",942,y+30,236,46,act.bind("cancel_seek",k),4,17)
		else:
			var locked=s.quest!="done" or s.invite!=""
			button("完成开篇后解锁" if s.quest!="done" else "已有寻访" if locked else "接取寻访",942,y+30,236,46,act.bind("seek",k),3,17).disabled=locked
		y+=117
	book=body
	tx("循金色标记到达目标，安全撤离后在这里交付物资。",91,706,1130,36,17,DIM)

func change_zone(i):
	if district==i:return
	district=i
	notice=""
	resident=""
	sfx("move")
	render()
func next_region():
	if net.guest or net.running:return
	var keys=g.world.maps.keys()
	if keys.size()==1:
		notice="每次进入密林都会生成新路线。注意寻找散落在雾中的撤离点。"
		render()
		return
	act("region",keys[(keys.find(s.map)+1)%keys.size()])
func open_work(i):
	building=i
	tier=0
	search=""
	go("shop")


func title(name,detail):
	tx(name,65,87,1280,58,30,GOLD)
	if detail:tx(detail,67,147,1310,38,18,DIM)
func steam_invited(friend_name):
	invitation=friend_name
	launcher.text="远征邀请   F8"
	if not opened or inside_engine or tide.mode!="" or net.live or net.hosting or net.guest:return
	if s.get("stage")=="camp" and tab in ["","net"]:go("net")
	else:
		notice="收到 Steam 好友邀请，回营后可加入。"
		render()

func connect_friend(id):
	if net.connect_friend(id):
		invitation=""
		launcher.text="雾境远征   F8"
	render()

func network():
	title("多人远征","Steam 好友")
	if net.guest or net.running:
		panel(317,192,806,476,"10232ff2","987c54",15)
		tx("远征队  %d / 4"%net.roster.size() if net.live else "正在连接",365,221,710,50,28,GOLD,1)
		for j in net.roster.size():
			var m=net.roster[j]
			var place=g.ally_place(m.pos) if m.pos>=0 else "营地"
			var state={"battle":"交战","assist":"增援","loot":"搜刮","camp":"整备","report":"结算","event":"事件","map":"探索"}.get(m.stage,"")
			var label=(place+"  ·  "+state) if net.running else "房主" if m.slot==0 else "已准备" if m.prepared else "整备中"
			tx("%dP   "%(m.slot+1)+("你" if m.slot==net.me else m.name),387,290+j*60,345,52,21,TEAL if m.slot==net.me else IVORY)
			tx(label,730,290+j*60,320,52,19,GOLD,2)
		button("离开队伍" if net.live else "取消连接",535,570,370,51,disconnect_friend,2,20)
		return
	if s.stage!="camp":
		tx("请先回到营地，再邀请或加入好友。",163,346,1110,66,26,GOLD,1)
		return
	var result=net.steam("friends")
	var friends=result.get("friends",[])
	friends.sort_custom(func(a,b):return a.playing if a.playing!=b.playing else a.name.naturalnocasecmp_to(b.name)<0)
	panel(72,201,767,486,"10232ff2","537176",14)
	tx("在线好友    %d"%friends.size(),106,216,416,53,24,TEAL)
	button("刷新",680,225,123,37,render,0,16)
	if friends.is_empty():
		tx(result.get("error","暂无在线好友"),120,343,661,144,20,IVORY,1,true)
	else:
		var previous=begin_scroll("friends",98,284,721,375,friends.size()*76)
		for i in friends.size():
			var f=friends[i]
			var y=76*i
			panel(3,y+1,688,67,"183644" if f.playing else "132b38","486462",9)
			tx(f.name,22,y+4,479,33,19,IVORY)
			tx("正在玩杀戮尖塔 2" if f.playing else "在线",23,y+34,477,26,15,TEAL if f.playing else DIM)
			var invite_button=button("邀请",532,y+12,136,45,connect_friend.bind(f.id),1,18)
			invite_button.mouse_filter=Control.MOUSE_FILTER_PASS
			invite_button.disabled=net.invited(f.id) or net.peers.size()>=3
			if net.invited(f.id):invite_button.text="已邀请"
		book=previous
	panel(865,201,503,486,"10232ff2","987c54",14)
	if net.hosting:
		tx("远征队    %d / 4"%net.roster.size(),898,218,414,48,24,GOLD)
		var row=0
		for i in net.peers:
			var c=net.peers[i]
			var y=286+row*91
			tx("%dP   "%(i+1)+c.name,907,y,318,36,21,IVORY)
			tx("已准备" if c.ready else "整备中" if c.live else "等待接受",907,y+36,300,29,16,TEAL if c.ready else DIM)
			if not c.live:button("取消",1202,y+5,118,41,cancel_invitation.bind(i),0,16)
			row+=1
		button("关闭房间",951,590,338,50,disconnect_friend,2,19)
		tx("房主留在营地，可以继续邀请其他好友。",126,700,1188,38,17,DIM,1)
		return
	tx("收到的邀请",898,220,428,46,24,GOLD)
	ornament(1115,299,299)
	if invitation!="":
		tx(invitation,890,339,454,66,25,TEAL,1)
		tx("邀请你加入多人远征",890,407,454,51,20,IVORY,1)
		button("加入远征",955,525,322,57,connect_friend.bind(""),1,21)
	else:
		tx("在 Steam 聊天中接受好友的邀请，\n然后回到这里加入远征。",884,362,463,120,20,IVORY,1,true)
	tx("队伍最多 4 人，请使用相同版本的 Mod 和卡牌表。",150,698,1150,42,17,DIM,1)
func cancel_invitation(slot):
	net.disconnect_peer("邀请已取消",slot)
	render()
func disconnect_friend():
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

func preview_card(b,k,container,preview):
	if not is_instance_valid(container) or not container.is_visible_in_tree():return
	var center=field.get_global_transform().affine_inverse()*(b.get_global_transform()*b.size*.5)
	var piece=Native.new(self).card_face(preview,k,g.fee_text(k))
	piece.scale=Vector2.ONE*.89
	piece.position=Vector2(center.x+(237 if center.x<720 else -237),clampf(center.y,279,546))
	piece.z_index=30
	piece.name="Magnified"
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
		if healing:tx("营火   修理剩余 %d 次     随身石材 %d"%[g.fires_left(),g.carried("stone")],753,75,407,43,17,GOLD)
		else:tx("背包空间   %d / %d"%[g.occupied(),g.capacity()],755,75,350,43,17,TEAL)
		button("继续探索",1221,77,163,39,go.bind(""),1,17)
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
			tx("最少 %d   ·   最多 %d"%[g.minimum(),g.region().max],x+345,142,306,45,16,DIM,2)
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
				cb=act.bind("swap",i*100+swap_from) if field_mode else act.bind("camp_swap",str(i)+"/"+str(swap_from))
			var hit=native.hit(g.cname(k),cx-69,cy-86,138,174,cb)
			hit.mouse_filter=Control.MOUSE_FILTER_PASS
			hit.mouse_entered.connect(preview_card.bind(hit,k,container,root))
			Motion.bind(hit,face,1.035)
			tx(g.cname(k),cx-76,cy+86,122 if side else 152,25,15,C[g.grade(k)],1)
			var n=g.uses(k)
			tx("归火" if n<0 else "%d/%d"%[n,g.durability(k)],cx-77,cy+114,50,29,14,GOLD if n<0 else TEAL if n else RED,1)
			var bx=cx-26
			if side:
				button("×" if picked else "⇄",cx+48,cy+87,28,24,select_bag.bind(i),1 if picked else 0,16).tooltip_text="取消交换" if picked else "再点左侧一张牌交换"
			if field_mode:
				if healing and n>=0 and n<g.durability(k):
					var cost=g.repair_cost(k)
					var fix=button("修理 ×"+str(cost),bx,cy+115,80,27,act.bind("fire_repair",ref),4,14)
					fix.disabled=g.carried("stone")<cost
					fix.tooltip_text="修至满耐久    石材 ×%d"%cost
				continue
			var t=g.upgrade_cost_tier(k)
			var can_plus=not side and not k.ends_with("+") and not g.pending_upgrade(k)
			var can_break=side and n>=0
			var can_rank=g.promoted(k)!=""
			var left=cx-26
			if can_plus:
				button("升级",left,cy+114,47,28,act.bind("upgrade",i),4,14).tooltip_text="石材 ×%d    药草 ×1    精华 ×%d"%[t+1,t]
			elif can_break:
				button("分解",left,cy+114,47,28,act.bind("salvage",i),4,14).tooltip_text="石材 +%d"%(1+t)
			if can_rank:
				var rank=button("升阶",left+(50 if can_plus or can_break else 0),cy+114,47,28,begin_fusion.bind(ref),3,13)
				rank.tooltip_text="消耗两张同名同品质的牌"
				if ref=="deck/0":tutorial.remember("rank",rank)
		book=root
	for t in 4:tx("%s  %d / %d"%[g.TIERS[t],g.count_tier(t),g.limit(t)],57+t*163,720,158,34,16,C[t] if g.count_tier(t)<=g.limit(t) else RED)
	tx(g.restriction() if g.restriction() else "悬停放大卡牌    ·    点击在两侧移动",746,720,630,34,16,RED if g.restriction() else DIM,2)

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
		var need=g.Jobs.NEED[t]
		button(g.TIERS[t]+("  ·  声望 "+str(need) if rep<need else ""),61+t*166,135,156,38,choose_tier.bind(t),1 if tier==t else 0,16)
	tx("声望  %d"%rep,779,132,150,42,17,TEAL)
	tx("学费",927,131,65,42,16,DIM)
	stock_line(993,134,[0,0,g.Jobs.FEES[tier][0],0,g.Jobs.FEES[tier][1]],85)
	if tier>=2:
		material_icon("wind",1169,134,30)
		tx("部分另需 ×1",1206,132,179,37,15,TEAL)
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
		if locked:piece.modulate=Color("887e82")
		var cb=card_action.bind("lesson",resident+"/"+k,piece)
		var hit=native.hit(g.cname(k),x-59,y-74,118,148,cb)
		hit.mouse_filter=Control.MOUSE_FILTER_PASS
		hit.mouse_entered.connect(preview_card.bind(hit,k,container,root))
		Motion.bind(hit,piece,1.04)
		tx("声望 %d"%need if locked else g.cname(k),x-69,y+71,138,28,15,DIM if locked else C[tier],1)
		if g.Jobs.lesson_cost(g.card(k)).has("wind"):material_icon("wind",x+29,y+44,28)
		hit.tooltip_text="需要声望 "+str(need) if locked else fee_label(k)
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
		native.caption(g.TIERS[g.grade(key)],x-96,585,192,37,21,C[g.grade(key)])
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
		tx(g.cname(k),94,y+3,288,33,18,C[g.grade(k)])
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

func imprint():
	var ids=g.world.monster_cards.keys()
	var id=ids[chosen]
	var data=g.world.monster_cards[id]
	tier=clampi(tier,0,g.TIERS.size()-1)
	var key=id+":"+str(tier)
	title("兽印台","")
	var native=Native.new(self)
	panel(78,184,373,535,"10212cf1","97714b")
	var previous=begin_scroll("monster",88,198,350,504,ids.size()*59+6)
	for i in ids.size():
		var k=ids[i]+":0"
		var def=g.world.monster_cards[ids[i]]
		var y=4+59*i
		var selected=i==chosen
		var tone={"wind":"89e7ed","poison":"b6df72"}.get(def.get("element",""),GOLD)
		var line=panel(4,y,319,53,"34474b" if selected else "1b313e",GOLD if selected else "425769",9)
		image(g.card_art(k),10,y+6,63,41)
		tx(def.name,84,y+2,143,47,19,GOLD if selected else IVORY)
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
	tx("普通牌由材料学习，升阶消耗两张同名同品质牌",452,674,449,44,16,DIM,1)
	panel(914,184,449,535,"10212cf1","97714b")
	tx("学习材料",940,203,391,44,23,GOLD,1)
	ornament(1138,259,316)
	var row=0
	for mat in data.recipe:
		var info=g.world.materials[mat]
		var count=s[info.stock]
		var y=275+row*83
		material_icon(mat,946,y+4,55)
		tx(info.name,1014,y,218,33,19,IVORY)
		tx("%d / %d"%[count,data.recipe[mat]],1221,y,109,33,18,TEAL if count>=data.recipe[mat] else RED,2)
		tx(info.get("source","密林"),1014,y+30,315,35,15,DIM,0,true)
		row+=1
	var tips={"SfGust":"摇曳每层提高 15% 风伤，目标回合结束时减少 1 层。","SfDust":"摇曳每层提高 15% 风伤，目标回合结束时减少 1 层。","SfGale":"摇曳每层提高 15% 风伤，目标回合结束时减少 1 层。","SfImbue":"每层为每次伤害追加 1 点风伤。附伤不会触发自身。","SfBarrier":"防护持续到自己的下回合开始。"}
	var copies=(s.stash+s.deck).filter(func(k):return g.simple(k)==key).size()
	tx(tips.get(id,"已拥有 %d 张%s牌"%[copies,g.TIERS[tier]]),945,518,389,62,17,DIM,1,true)
	button("学习普通版" if g.can_learn(id) else "材料不足",963,596,351,57,act.bind("learn",id),3,20).disabled=not g.can_learn(id)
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
	title("修复台","")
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
		panel(x,y,645,106,"142d38",C[g.grade(k)])
		icon(k,x+15,y+12,82)
		tx(g.item_title(k),x+118,y+9,301,40,21,C[g.grade(k)])
		tx(("出战" if data[1]==0 else "仓库")+"    "+g.label_wear(k),x+118,y+54,300,36,18,TEAL if g.uses(k) else RED)
		var cost=g.repair_cost(k)
		button("修复 · %d 石材"%cost,x+438,y+28,185,51,act.bind("repair",data[1]*100+data[2]),1).disabled=s.metal<cost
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
	if b==0 or b==4:
		panel(453,265,912,438)
		if b==0:
			tx("远征胸甲    +"+str(s.armor),510,325,785,59,29,GOLD)
			tx("生命上限  %d  →  %d"%[g.maxhp(),g.maxhp()+5],510,406,740,90,21,IVORY,0,true)
			button("锻造    3 石材 + 1 精华",510,557,385,64,act.bind("armor"),3)
		else:
			tx("精华萃取",510,325,785,59,29,GOLD)
			for i in 2:button("%d %s    换 1 精华"%[6-n,["石材","药草"][i]],510+i*386,557,347,64,act.bind("alchemy",i),3)
		return
	var list=[]
	if b in [2,3]:
		for t in 4:
			button(g.TIERS[t],454+t*111,269,102,41,choose_tier.bind(t),3 if tier==t else 0).disabled=t>=n
	if b==1:
		panel(453,265,912,438)
		tx("刻印台",510,319,800,52,27,GOLD)
		tx("可升级"+g.TIERS[n-1]+"及以下品质的卡牌。向旅人学习新牌。",510,402,804,65,20,IVORY)
		button("查看牌组",510,530,298,54,go.bind("deck"),3)
		button("拜访旅人",848,530,298,54,change_hearth,0)
		return
	elif b==2:
		for k in g.region().relics:
			if g.choices(k).has(tier):list.append(k+":"+str(tier))
	else:
		for id in g.region().potions.slice(0,n*2):
			list.append(id if tier==0 else id+":"+str(tier))
	var previous=begin_scroll("craft",446,319,951,393,ceili(list.size()/2.)*129+10)
	for i in list.size():
		var k=list[i]
		var x=8+i%2*458
		var y=6+int(i/2)*129
		var blocked=g.make_block(k,b==3)
		var cost=g.recipe_cost(k)
		var recipe=panel(x,y,444,117,"17303eef","54747d" if blocked else "cfb57b",13)
		icon(k,x+12,y+15,61)
		var name_text=g.item_title(k)
		tx(name_text,x+81,y+4,228,33,18,C[tier])
		tx(g.compact_text(k),x+81,y+35,346,33,16,IVORY)
		var label=blocked if blocked else ("升阶" if tier else "制作")
		tx(label,x+242,y+5,187,30,14,TEAL if not blocked else DIM,2)
		var detail=[name_text,g.describe(k)]
		var prior=g.previous_item(k)
		if prior:detail.append("消耗  "+g.item_title(prior))
		var j=0
		for mat in cost:
			var material=g.world.materials[mat]
			var n_owned=s[material.stock]
			material_icon(mat,x+20+j*211,y+74,31)
			var desc="%s  %d/%d"%[material.name,n_owned,cost[mat]]
			tx(desc,x+57+j*211,y+72,173,34,15,TEAL if n_owned>=cost[mat] else RED)
			detail.append(desc)
			j+=1
		var seller=g.Jobs.owner(k) if b==2 else ""
		if seller:detail.append(seller+"  ·  声望 10")
		if cost.is_empty():tx("向"+seller+"购买",x+79,y+73,310,35,16,TEAL)
		var cb=act.bind("forge" if b==2 else "brew",k)
		if seller and blocked and g.Jobs.present(s,seller) and (cost.is_empty() or "声望" in blocked):cb=visit.bind(seller)
		var craft=Native.new(self).hit(label+" "+name_text,x,y,444,117,cb,"\n".join(detail))
		craft.mouse_filter=Control.MOUSE_FILTER_PASS
		Motion.bind(craft,recipe,1.018)
	book=previous
	if list.is_empty():tx("没有匹配的物品",536,414,722,114,24,DIM,1)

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
		tx("声望 %d"%s.rep.get(k,0),x+244,y+7,140,37,16,TEAL,2)
		var data=g.world.npc[k]
		tx(data[1]+(" +"+str(data[2]) if data[2] else ""),x+21,y+46,358,32,16,IVORY)
		Motion.bind(Native.new(self).hit(k,x,y,408,87,visit.bind(k)),base,1.03)
	book=saved
func bag():
	pack_ui=PackView.new()
	pack_ui.attach(self)

func loot():
	if s.offers.is_empty():
		if not Native.new(self).rewards():
			for j in s.floor.size():button(g.item_title(s.floor[j]),506,175+58*j,426,52,act.bind("take",j))
			button("继续",615,690,210,43,act.bind("pass"))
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
		native.caption(g.TIERS[g.grade(k)],x-90,587,180,37,17,C[g.grade(k)])
	button("跳过",641,663,158,40,act.bind("reward",3),4,17)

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
	sheet_bg(315,145,810,513)
	tx(s.report,389,194,664,304,19,INK,1,true)
	button("回到月栖营地",580,549,280,49,act.bind("camp"),1,18)

func guide():
	title("雾境远征    /    玩法","捏奥在迷雾里找到了你。你是游荡者，战士与猎人的牌可以自由混搭。")
	if s.stage=="camp":
		button("重看升阶教学",1109,113,207,46,tutorial.review,3,18)
		if g.native_engine and not (net.live or net.hosting or net.guest or net.running):
			button("重温序章",902,113,187,46,tide.review,3,18)
	var help=[
	["准备","在任务簿寻访新居民。完成委托提升声望，向导师学习卡牌。同名同品质的三张牌可以升阶。"],
	["探索","周围两圈为当前视野，见过的地点和道路会留在地图上。拖动地图或滚轮缩放，点击金圈移动。密林深处更危险。青色的回响可领悟角色卡牌。"],
	["战斗",("悬停查看可能出现的敌人，未见过的敌人显示为未知。每次经过都要战斗，独自进入时重抽。非赠牌每战扣 1 耐久。" if g.native_engine else "点击或拖动出牌。点背包使用药水，空格结束回合。")],
	["带回物资","点击奖励收入行囊。材料撤离后入库。行囊可对照库存。出发限三件遗物，途中可装十件。"],
	["失败代价","阵亡或放弃时，牌组和行囊中只有「归火」牌能带回营地。初始赠牌自带归火。随身遗物全部遗失，营地仓库与藏品库安全。"],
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

func read_pile():
	var list=s.deck
	var text="出发牌组"
	var h=g.my()
	if tab!="pile_deck":
		text=tab.trim_prefix("pile_")
		list={"抽牌堆":h.draw,"弃牌堆":h.trash,"消耗堆":h.spent}[text].duplicate()
		if text=="抽牌堆":list.sort()
	title(text,"共 %d 张牌"%list.size())
	var saved=begin_scroll("pile",55,198,1331,500,ceili(list.size()/3.)*117)
	for i in list.size():
		var k=list[i]
		var x=6+(i%3)*434
		var y=3+int(i/3)*117
		panel(x,y,428,108)
		icon(k,x+13,y+20,65)
		tx(g.cname(k)+"     "+g.fee_text(k)+" 费",x+91,y+5,331,36,18,C[g.grade(k)])
		tx(g.compact_text(k),x+91,y+40,324,62,15,IVORY,0,true)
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

func begin_replica():
	if inside_engine or not s.has("assist") or net.frame.is_empty() or replica_failed==s.assist.key:return
	var f=net.frame
	var enemy=g.world.native_encounters.find_key(f.scene)
	if enemy==null:return
	var req=g.engine_request({"enemy":{"id":enemy},"pos":s.assist.to,"battle_key":s.assist.key})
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
	squad_note.position=Vector2(466,77)
	squad_note.size=Vector2(508,38)
	squad_note.text="正在同步战斗"
	field.add_child(squad_note)
	launch_engine.call(JSON.stringify(req))

func pump_replica():
	if not s.has("assist") or s.assist.key!=replica or net.frame.is_empty() or not net.live:
		sync_mirror.call("leave")
		return
	var f=net.frame
	var changed=net.frame_text!=mirror_frame
	mirror_frame=net.frame_text
	if not sync_mirror.call(mirror_frame if changed else ""):
		if net.now()-mirror_started>25000:sync_mirror.call("leave")
		return
	squad_note.text="第 %d 回合   ·   "%f.round+("敌方行动" if f.enemy else "等待同伴" if f.done else "同伴已结束回合" if f.team.filter(func(m):return not m.escort and m.hp>0).all(func(m):return m.id==f.team[1].id or m.done) else "协同作战")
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
			var piece=Native.new(self).card_face(book,c.key,str(c.fee))
			piece.position=Vector2(x,376 if c.chosen else 410)
			piece.scale=Vector2.ONE*.62
			Motion.bind(Native.new(self).hit(c.title,x-88,225,176,360,cb,g.describe(c.key)),piece,1.12)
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
	squad_note.position=Vector2(489,82)
	squad_note.size=Vector2(462,38)
	field.add_child(squad_note)
	var req=g.engine_request()
	req.partySize=maxi(1,net.roster.size())
	req.slot=net.me
	launch_engine.call(JSON.stringify(req))

func tide_fallen():
	tide.line(0)

func tide_speaking():
	return tide.page>=0

func engine_return(payload):
	close_chart()
	gear_ui.cells.clear()
	inside_engine=false
	assisting.clear()
	if is_instance_valid(squad_note):squad_note.queue_free()
	var response=g.integers(JSON.parse_string(payload))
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
