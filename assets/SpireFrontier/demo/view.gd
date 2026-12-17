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
var assisting=""
var next_frame=0
var squad_note:Label
var aim=-1
var last_foe_motion=""
var last_hero_motion={}
var resident=""
var focus_item=-1
var pack_page=0
var pack_ui
var camp_ui
var camp_names=false
var label_switch
const Native=preload("res://SpireFrontier/demo/native.gd")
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
var start_error=""
var engine_queued=false
var sheet=""
var read_save:Callable
var write_save:Callable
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
var source=0
var server_index=0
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
func _input(event):
	if inside_engine:return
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
			if camp_ui and resident not in Camp.ANCIENTS:toggle_marks()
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
			if tab!="":go("")
			elif s.stage=="camp" and resident in Camp.ANCIENTS and camp_ui:camp_ui.dismiss()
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
	net.tick()
	if inside_engine and assist_tick.is_valid():
		if s.has("reinforcement"):
			var key=s.battle_key
			var fresh=key!=assisting
			if fresh or net.now()>=next_frame or net.inbox.size():
				assisting=key
				next_frame=net.now()+85
				var payload=assist_tick.call(JSON.stringify(s.reinforcement) if fresh else "",net.inbox.pop_front() if net.inbox.size() else "")
				if fresh:
					squad_note.text="同伴正在赶来   ·   下个回合加入"
				if payload!="":
					var body=JSON.parse_string(payload)
					var ally=body.team[1]
					var status="等待选牌" if body.pick.size() else "已结束回合" if body.done else "行动中"
					squad_note.text="同伴   %d / %d    %s"%[ally.hp,ally.max,"" if body.enemy else status]
					net.send_obj({"t":"coframe","key":key,"body":body})
		elif assisting!="" and net.now()>=next_frame:
			next_frame=net.now()+200
			assist_tick.call("leave","")
			squad_note.text="同伴已离线"
	if net.dirty:
		net.dirty=false
		checkpoint()
	if net.changed:
		net.changed=false
		if tab=="net" and net.live and not net.running:tab=""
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
func tx(message,x,y,w,h,px=20,ink=IVORY,align=0,wrap=false):
	var n=Label.new()
	n.add_theme_font_override("font",font)
	n.add_theme_font_size_override("font_size",px)
	n.add_theme_color_override("font_color",Color(ink))
	n.text=str(message)
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.horizontal_alignment=align
	n.clip_text=true
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if wrap:n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return put(n,x,y,w,h)
func button(message,x,y,w,h,cb,kind=0,px=18):
	var n=Button.new()
	n.text=message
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
	if values.is_empty():step=mini(step,int(440./g.world.materials.size()))
	for id in g.world.materials:
		var mat=g.world.materials[id]
		var n=s[mat.stock] if values.is_empty() else values[j] if j<values.size() else 0
		j+=1
		if not values.is_empty() and n==0:continue
		material_icon(id,x,y,31)
		var label=tx(str(n),x+33,y,step-33,31,14 if step<70 and n>=100 else 17,IVORY)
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
	var t=0 if is_potion else g.grade(key)
	var file=""
	if is_card:
		if image(g.card_art(key),x,y,sz,sz):return
	elif is_potion:file="potion_atlas.sprites/"+key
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
	line.points=PackedVector2Array([Vector2(cx-w*.5,y),Vector2(cx+w*.5,y)])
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
	var ok=net.action(op,arg)
	focus_item=-1
	if op in ["field_add","field_store","swap"]:swap_from=-1

	if net.dirty:
		net.dirty=false
		checkpoint()
	if ok and (not net.guest or not net.running) and op in ["learn","upgrade","bench","armor","brew","print","forge","alchemy","repair"]:notice=s.news
	if ok and op=="equip_kit":page=0
	if ok and op in ["learn","equip_kit","upgrade","armor","bench","print","forge","brew","alchemy","recruit","take","take_all","repair","reward","field_add","swap","field_store"]:
		sfx("gain")
		Motion.burst(self,field.get_local_mouse_position(),Color(TEAL),12)
	if op=="camp":district=4
	if op in ["abandon","camp","launch","exit","skip","recruit","pass"] and ok:tab=""
	render()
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
	var next=s.get("stage","")+tab+str(district)+str(page)+str(building)+str(tier)+str(source)
	if shown!=next:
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
		Native.new(self).support_view()
		refreshing=false
		return
	if g.in_engine():
		engine_page()
		refreshing=false
		return
	if tab in ["","route"] and s.stage in ["map","battle"]:
		var native=Native.new(self)
		var ok=native.combat() if s.stage=="battle" and tab!="route" else native.map_view(tab=="route")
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
		var backdrop=Camp.path(district) if s.stage=="camp" else g.region().back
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
	if mode not in ["camp","loot","bag","field_deck","event","rescue","report"]:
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
		"deck","stash":deck()
		"field_deck":field_deck()
		"repair":repair()
		"imprint":imprint()
		"shop":workshop()
		"crew":residents()
		"bag":bag()
		"loot":loot()
		"rescue":rescue()
		"event":event_page()
		"report":report()
		"help":guide()
		"leave","abandon":warning()
	book=surface
	footer()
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
		stock_line(538,11,[],67 if tab=="" and district!=4 else 92)
	else:
		image(Motion.UI+"top_bar/top_bar_heart.tres",538,12,31,31)
		native.caption("%d / %d"%[s.party[0].hp,g.maxhp()],570,7,96,39,17,RED)
		native.caption("行动  %d"%s.steps,668,7,103,39,17)
		if tab!="bag" and s.stage!="loot":
			image("res://images/relics/bag_of_preparation.png",792,10,34,34)
			native.caption("%d / %d"%[g.occupied(),g.capacity()],830,7,89,39,17,TEAL)
	if s.stage=="camp" and tab=="":
		native.caption(Camp.ZONES[district],319,5,198,40,21,GOLD)
		if district!=4:button("‹ 营地总览",879,9,132,36,change_zone.bind(4),0,16)
	var mode="已联机" if net.live else "等待加入" if net.hosting else "连接中" if net.guest else "双人联机"
	button(mode,1040,9,114,36,go.bind("net"),3 if net.live else 0,16)
	button("玩法",1162,9,78,36,go.bind("help"),0,16)
	if tab!="":button("返回",1248,9,137,36,go.bind(""),0,16)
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
	if net.live and net.ally.size():
		var mate=net.ally
		var pos=mate.get("pos",-1)
		var zone=g.ally_place(pos)
		info="同伴   "+zone+"   "+{"battle":"战斗","loot":"搜刮","report":"已结算","camp":"整备","map":"探索","rescue":"营救","event":"事件"}.get(mate.stage,"")+"   "+("开战时生命 %d / %d"%[mate.hp,mate.max] if g.native_engine and mate.stage=="battle" else "生命 %d / %d"%[mate.hp,mate.max] if pos>=0 else ("已准备" if net.peer_ready else ""))
	elif net.hosting:info=net.endpoint+"     房间码  "+net.code
	tx(info,910,y-5,482,48,17,TEAL,2)

func toggle_marks():
	camp_names=not camp_names
	camp_ui.refresh_names()
	if is_instance_valid(label_switch):label_switch.text=mark_title()
func mark_title():return ("隐藏名称" if camp_names else "显示名称")+"   Tab"
func camp():
	var y=748
	button("牌组   %d"%s.deck.size(),42,y,136,40,go.bind("deck"),0,17)
	button("仓库   %d"%s.stash.size(),182,y,132,40,go.bind("stash"),0,17)
	button("行囊",318,y,106,40,go.bind("bag"),0,17)
	button("居民",428,y,106,40,go.bind("crew"),0,17)
	if resident not in Camp.ANCIENTS:label_switch=button(mark_title(),638,y,164,40,toggle_marks,5,16)
	button(g.region().title,1009,y,129,40,next_region,0,17)
	var title="进入"+g.region().title if not net.hosting else "队伍出发"
	if net.guest:title="取消准备" if net.ready else "准备出发"
	if net.running:title="等候同伴撤离"
	button(title,1144,y-3,246,46,act.bind("launch"),1,20).disabled=net.running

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
func network():
	title("双人远征","请在可信局域网内组队。")
	panel(60,210,645,469)
	panel(735,210,645,469)
	tx("创建房间",95,235,505,45,27,TEAL)
	tx("选择朋友能访问的本机 IPv4，房间使用 TCP 28742。",95,293,575,46,18,IVORY,0,true)
	var addr=net.addresses[server_index%net.addresses.size()]
	button(addr+"    切换网卡",95,363,540,50,cycle_addr).disabled=net.hosting or net.guest
	tx("127.0.0.1 仅供本机双开测试。" if addr=="127.0.0.1" else "将上面的地址和创建后的 8 位房间码告诉朋友。",95,424,560,45,17,GOLD)
	if net.hosting:
		tx("房间码    "+net.code,95,478,550,55,29,GOLD)
		button("关闭房间",95,566,540,60,disconnect_lan,2)
	else:
		button("创建房间",95,566,540,60,start_host,1).disabled=net.guest or s.stage!="camp"
	tx("加入朋友",770,235,544,45,27,TEAL)
	tx("请使用相同版本的 Mod、卡牌表与地图数据。",770,293,556,46,18)
	var ip=edit(net.endpoint if net.guest else "","房主 IPv4",770,360,535)
	var code=edit("","8 位房间码",770,431,535)
	code.max_length=8
	tx("加入后点「准备出发」，由房主开始。",770,501,552,42,17,DIM)
	if net.guest:button("断开连接",770,566,535,60,disconnect_lan,2)
	else:button("加入房间",770,566,535,60,start_join.bind(ip,code),1).disabled=net.hosting or s.stage!="camp"
	tx("中途断开后，双方可继续各自的单人进度。重新联机须先回营。",65,685,1300,42,18,GOLD,1)
func cycle_addr():
	server_index=(server_index+1)%net.addresses.size()
	render()
func start_host():
	net.host(net.addresses[server_index])
	render()
func start_join(ip,pin):
	net.join(ip.text.strip_edges(),pin.text.strip_edges())
	render()
func disconnect_lan():
	net.stop()
	tab=""
	render()
func bind_card(hit,piece):
	Motion.bind(hit,piece,1.52)
	hit.mouse_entered.connect(func():piece.z_index=9)
	hit.mouse_exited.connect(func():piece.z_index=0)
func deck():
	var equipped=tab=="deck"
	var list=s.deck if equipped else s.stash
	title("整备牌组" if equipped else "卡牌仓库","%d 张    (%d–%d)         普通 %d/%d     稀有 %d/%d     传说 %d/%d     神话 %d/%d"%[s.deck.size(),g.minimum(),g.region().max,g.count_tier(0),g.limit(0),g.count_tier(1),g.limit(1),g.count_tier(2),g.limit(2),g.count_tier(3),g.limit(3)])
	if equipped:button("装备初始牌组",925,103,227,46,act.bind("equip_kit"),4).tooltip_text="其余牌放回仓库"
	button("切到仓库" if equipped else "切到牌组",1173,103,188,46,go.bind("stash" if equipped else "deck"),3)
	pager(list.size(),10,1090,680)
	var native=Native.new(self)
	for j in 10:
		var i=page*10+j
		if i>=list.size():break
		var x=194+(j%5)*263
		var y=288+int(j/5)*243
		var k=list[i]
		var t=g.upgrade_cost_tier(k)
		var piece=native.card_face(book,k,g.fee_text(k))
		piece.position=Vector2(x,y)
		piece.scale=Vector2.ONE*.446
		var tip=("移入仓库" if equipped else "加入牌组")+"\n"+g.describe(k)
		var hit=native.hit(g.cname(k),x-78,y-98,156,193,act.bind("store" if equipped else "add",i),tip)
		bind_card(hit,piece)
		var condition="" if g.uses(k)<0 else "%d/%d"%[g.uses(k),g.CONDITION]
		var shift=0 if condition=="" else 23
		if condition:tx(condition,x-82,y+103,51,32,15,TEAL if g.uses(k) else RED,1)
		if equipped:
			if not k.ends_with("+") and not g.pending_upgrade(k):
				var upgrade=button("升级",x-52+shift,y+103,104,32,act.bind("upgrade",i),4,16)
				upgrade.tooltip_text="石材 ×%d    药草 ×1    精华 ×%d"%[t+1,t]
		elif g.uses(k)>=0:
			button("分解",x-52+shift,y+103,104,32,act.bind("salvage",i),4,16).tooltip_text="石材 +%d"%(1+t)
	if list.size()==0:tx("暂时没有卡牌",225,301,960,122,28,DIM,1)
	if not equipped:button("按名称整理",64,681,152,39,act.bind("sort"))
	var hint=g.restriction()

	tx(hint,82 if equipped else 253,674,805,54,17,GOLD)

func imprint():
	var ids=g.world.monster_cards.keys()
	var id=ids[clampi(page,0,ids.size()-1)]
	var recipe=g.world.monster_cards[id].recipe
	var key=id+":0"
	var ready=g.can_learn(id)
	var native=Native.new(self)
	sheet_bg(231,85,979,620)
	ink_title("兽印台",474,149,492,52,33)
	ornament(720,215,608,true)
	var piece=native.card_face(book,key,g.fee_text(key))
	piece.position=Vector2(492,421)
	piece.scale=Vector2.ONE*.79
	var inspect=Control.new()
	inspect.tooltip_text=g.describe(key)
	put(inspect,361,244,262,354)
	inspect.mouse_entered.connect(func():piece.create_tween().tween_property(piece,"scale",Vector2.ONE*.86,.12))
	inspect.mouse_exited.connect(func():piece.create_tween().tween_property(piece,"scale",Vector2.ONE*.79,.12))
	ink_title("兽牙留痕",676,244,410,49,25)
	tx("将两种兽牙嵌入书页，让兽魂重现咬合的瞬间。",691,301,380,64,18,INK,1,true)
	var j=0
	for mat in recipe:
		var def=g.world.materials[mat]
		var n=s[def.stock]
		var y=375+65*j
		material_icon(mat,705,y,54)
		tx(def.name,770,y+4,184,43,20,INK)
		tx("%d / %d"%[n,recipe[mat]],950,y+4,97,43,21,"225e4c" if n>=recipe[mat] else "8d3227",2)
		j+=1
	ornament(878,511,370,true)
	button("学习「"+g.cname(key)+"」" if ready else "尚缺兽牙",706,533,345,55,act.bind("learn",id),3,20).disabled=not ready
	var copies=(s.deck+s.stash).filter(func(k):return g.simple(k)==key).size()
	tx("已拥有 %d 张"%copies if copies else "可在密林与兽骨荒野寻找这两种野兽",675,596,401,40,16,INK,1)
	if ids.size()>1:pager(ids.size(),1,636,680)
	if copies:button("查看仓库",635,698,170,43,go.bind("stash"),4,17)

func repair():
	title("修复台","")
	var damaged=[]
	for id in [0,1]:
		var list=s.deck if id==0 else s.stash
		for i in list.size():
			var n=g.uses(list[i])
			if n>=0 and n<g.CONDITION:damaged.append([list[i],id,i])
	pager(damaged.size(),8,1090,680)
	if damaged.is_empty():tx("目前没有受损的卡牌。",200,306,1040,95,29,TEAL,1)
	for j in 8:
		var idx=page*8+j
		if idx>=damaged.size():break
		var data=damaged[idx]
		var k=data[0]
		var x=62+j%2*666
		var y=204+int(j/2)*117
		panel(x,y,645,106,"142d38",C[g.grade(k)])
		icon(k,x+15,y+12,82)
		tx(g.item_title(k),x+118,y+9,301,40,21,C[g.grade(k)])
		tx(("出战" if data[1]==0 else "仓库")+"    "+g.label_wear(k),x+118,y+54,300,36,18,TEAL if g.uses(k) else RED)
		button("修复 · 1 石材",x+438,y+28,185,51,act.bind("repair",data[1]*100+data[2]),1).disabled=s.metal<1
func select_bag(i):
	swap_from=i if i!=swap_from else -1
	render()
func field_turn(delta):
	pack_page+=delta
	render()
func field_deck():
	var native=Native.new(self)
	var stored=[]
	for i in s.bag.size():
		if g.is_card(s.bag[i]):stored.append(i)
	if swap_from not in stored:swap_from=-1
	native.caption("调整牌组",518,104,404,44,27,GOLD)
	var counts=[]
	for t in 4:counts.append("%s %d/%d"%[g.TIERS[t],g.count_tier(t),g.limit(t)])
	native.caption("      ".join(counts),379,152,682,34,16,IVORY)
	for side in 2:
		var x=188+side*540
		var total=stored.size() if side else s.deck.size()
		sheet_bg(x,202,525,444)
		ink_title("行囊   %d"%total if side else "出战   %d 张  (%d–%d)"%[total,g.minimum(),g.region().max],x+86,221,247,42,18)
		ornament(x+262,265,403,true)
		if total==0:ink_title("暂无卡牌",x+70,387,390,38,17)
		var last=maxi(0,int((total-1)/6))
		var first=clampi(pack_page if side else page,0,last)
		if side:pack_page=first
		else:page=first
		if last:
			var move=field_turn if side else turn_page
			if first:button("‹",x+57,225,45,34,move.bind(-1),0,22)
			if first<last:button("›",x+419,225,45,34,move.bind(1),0,22)
			ink_title("%d / %d"%[first+1,last+1],x+327,225,77,34,15)
		for j in 6:
			var idx=first*6+j
			if idx>=total:break
			var i=stored[idx] if side else idx
			var k=s.bag[i] if side else s.deck[i]
			var y=275+54*j
			var cb=act.bind("field_add",i) if side else act.bind("swap",i*100+swap_from) if swap_from>=0 else act.bind("field_store",i)
			var selected=side and i==swap_from
			var tip=("加入牌组" if side else "交换" if swap_from>=0 else "移入行囊")+"\n"+g.describe(k)
			ribbon(g.cname(k),x+48,y,429,49,cb,tip,"fbd38c" if selected else "accdd7")
			icon(k,x+65,y+3,44)
			tx(g.cname(k),x+122,y+4,149,40,17,C[g.grade(k)] if g.uses(k) else RED)
			tx(g.fee_text(k)+" 费",x+270,y+4,55,40,15,IVORY,1)
			tx(("归火" if g.uses(k)<0 else "归火 %d/%d"%[g.uses(k),g.CONDITION]) if g.has_keyword(k,g.HEARTH) else g.label_wear(k),x+324,y+4,98,40,15,GOLD if g.has_keyword(k,g.HEARTH) else DIM,1)
			if side:
				var exchange=native.caption("×" if selected else "⇄",x+420,y+2,43,44,21,GOLD)
				Motion.bind(native.hit("交换",x+418,y+1,46,44,select_bag.bind(i),"取消" if selected else "交换"),exchange,1.15)
	if swap_from>=0:native.caption("选择要换下的牌",520,646,400,44,17,GOLD)
	button("继续探索",626,699,188,44,go.bind(""),1,17)

func choose_tier(t):
	tier=t
	page=0
	render()
func filter_print(index):
	source=index
	page=0
	render()
func find_card(input):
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
	panel(64,265,364,438)
	tx("Lv. "+str(n),91,290,305,56,27,GOLD)
	tx(g.world.benches[b][1],91,350,304,83,19,IVORY,0,true)
	tx("下一级",91,468,300,47,18,TEAL)
	if n<4:stock_line(91,520,[n*2,n,n-1],98)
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
	if b in [1,2]:
		for t in 4:
			button(g.TIERS[t],454+t*111,269,102,41,choose_tier.bind(t),3 if tier==t else 0).disabled=t>=n
	if b==1:
		var f=edit(search,"按牌名检索",912,266,251)
		f.text_submitted.connect(func(_q):find_card(f))
		button("检索",1173,269,90,42,find_card.bind(f))
		button(["全部","战士","猎人","游荡者"][source],1273,269,91,42,filter_print.bind((source+1)%4))
		for k in g.cards:
			if g.requires_ally(k) or g.card(k).id in g.world.monster_cards:continue
			if g.grade(k)==tier and (source==0 or g.card(k).who==["全部","战士","猎人","游荡者"][source]) and (search.is_empty() or search in g.cname(k)):list.append(k)
	elif b==2:
		for k in g.region().relics:
			if g.choices(k).has(tier):list.append(k+":"+str(tier))
	else:
		list=g.region().potions.slice(0,n*2)
		tx("酿药配方",460,264,899,46,18,TEAL)
	pager(list.size(),6,1088,663)
	stock_line(467,669,[[],[2+tier,1,tier*2],[tier+2,0,1+2*tier],[0,3 if n<4 else 2,0]][b])
	for j in 6:
		var i=page*6+j
		if i>=list.size():break
		var k=list[i]
		var x=454+j%2*460
		var y=329+int(j/2)*107
		var recipe=panel(x,y,449,98,"17303ee8","54747d")
		icon(k,x+19,y+25,50)
		var name_text=g.item_title(k)+("   %s费"%g.fee_text(k) if b==1 else "")
		tx(name_text,x+85,y+6,279,36,18,C[tier])
		tx(g.compact_text(k),x+85,y+41,342,50,15,IVORY,0,true)
		var craft=Native.new(self).hit("制作 "+name_text,x,y,449,98,act.bind(["","print","forge","brew"][b],k),"制作  ·  "+name_text+"\n"+g.describe(k))
		Motion.bind(craft,recipe,1.035)
	if list.is_empty():tx("没有匹配的物品",536,414,722,114,24,DIM,1)

func residents():
	title("营地居民","")
	var names=["捏奥",Camp.SMITH]+g.region().npc
	for i in names.size():
		var k=names[i]
		var x=65+i%2*661
		var y=160+int(i/2)*99
		var unlocked=k==Camp.SMITH or s.crew.has(k)
		panel(x,y,642,93,"173638" if unlocked else "12232eef","508780" if unlocked else "30434c")
		tx(k,x+19,y+10,185,34,22,GOLD if unlocked else DIM)
		tx(g.world.npc[k][0] if unlocked else "尚未回营",x+19,y+46,599,38,16,IVORY if unlocked else DIM)
		tx(g.world.npc[k][1]+(" +"+str(g.world.npc[k][2]) if i>0 and k!=Camp.SMITH else ""),x+207,y+10,413,34,18,TEAL if unlocked else DIM,2)
func bag():
	pack_ui=PackView.new()
	pack_ui.attach(self)

func loot():
	if s.offers.is_empty():
		bag()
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
		var b=native.hit(g.cname(k),x-127,222,254,365,act.bind("reward",j),g.describe(k))
		Motion.bind(b,piece,1.11)
		native.caption(g.TIERS[g.grade(k)],x-90,587,180,37,17,C[g.grade(k)])
	button("跳过",641,663,158,40,act.bind("reward",3),4,17)

func event_page():
	var event=g.region().events[s.event_id]
	sheet_bg(381,133,678,531)
	if g.world.potions.has(event.icon):icon(event.icon,680,165,80)
	else:icon(event.icon+":0",680,165,80)
	ink_title(event.name,438,251,564,49,26)
	ornament(720,307,354,true)
	tx(event.text,474,321,492,70,18,INK,1,true)
	for i in event.choices.size():
		var option=event.choices[i]
		var lines=[]
		if option.has("hp"):lines.append("生命 %+d"%option.hp)
		if option.has("steps"):lines.append("行动 %+d"%option.steps)
		if option.has("mentor"):lines.append(option.mentor+"牌 · 三选一")
		if option.has("material"):lines.append(g.world.materials[option.material].name+" ×%d"%option.count)
		var y=422+i*62
		ribbon(option.label,491,y,458,53,act.bind("event",i),"","b9e4ee")
		tx(option.label,532,y+3,146,47,18,GOLD)
		tx("    ".join(lines),656,y+3,245,47,16,IVORY,2)
		if option.has("material"):material_icon(option.material,905,y+11,30)
	button("离开",648,564,144,39,act.bind("event",event.choices.size()),4,16)

func rescue():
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
	var help=[
	["准备","工坊的兽印台可用兽牙学习怪物牌。旅人营火制作或升级角色牌。药草庭酿药炼金。"],
	["探索","周围两圈为当前视野，见过的地点和道路会留在地图上。拖动地图或滚轮缩放，点击金圈移动。密林深处更危险。青色标记的回响可以学习角色牌。"],
	["战斗",("悬停查看怪物池。每次经过都要战斗，独自进入时重抽。非赠牌每战扣 1 耐久。" if g.native_engine else "点击或拖动出牌。点背包使用药水，空格结束回合。")],
	["带回物资","点击战利品收入行囊。材料自动堆叠，撤离后入库。右键可选中物品再丢弃。"],
	["失败代价","阵亡或放弃时，牌组和行囊中只有「归火」牌能带回营地。初始赠牌自带归火。仓库和已装备遗物安全。"],
	["双人远征",("各自探索。进入同伴正在战斗的地点，在下个常规回合加入。点敌人选目标，双方结束后敌人行动。" if g.native_engine else "旧版预览支持进入队友的战斗节点增援。")]]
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
	tx("将失去 %d 张没有「归火」的牌，以及其余行囊物品和未护送的同伴。\n此操作无法撤销。"%g.at_risk() if abandon else "同伴可继续单人行动。重新组队需要双方都回到营地。",297,350,846,62,20,IVORY,1,true)
	button("继续游戏",434,451,259,54,go.bind(""))
	button("放弃远征" if abandon else "断开并离开",736,451,259,54,act.bind("abandon") if abandon else close_game,2)


func pause_menu():
	title("远征菜单","")
	button("继续远征",490,238,460,63,go.bind(""),1)
	button("玩法",490,329,460,63,go.bind("help"))
	button("保存并离开",490,420,460,63,close_game)
	button("放弃本次远征",490,511,460,63,go.bind("abandon"),2)

func read_pile():
	var list=s.deck
	var text="出发牌组"
	var h=g.my()
	if tab!="pile_deck":
		text=tab.trim_prefix("pile_")
		list={"抽牌堆":h.draw,"弃牌堆":h.trash,"消耗堆":h.spent}[text].duplicate()
		if text=="抽牌堆":list.sort()
	title(text,"共 %d 张牌"%list.size())
	pager(list.size(),8,1090,682)
	for j in 8:
		var i=page*8+j
		if i>=list.size():break
		var k=list[i]
		var x=65+(j%2)*661
		var y=192+int(j/2)*118
		panel(x,y,642,106)
		icon(k,x+17,y+16,70)
		tx(g.item_title(k)+"     "+g.fee_text(k)+" 费",x+107,y+8,522,37,19,C[g.grade(k)])
		tx(g.compact_text(k),x+107,y+43,515,52,16,IVORY,0,true)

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
	launch_engine.call(JSON.stringify(g.engine_request()))

func engine_return(payload):
	inside_engine=false
	assisting=""
	if is_instance_valid(squad_note):squad_note.queue_free()
	var response=g.integers(JSON.parse_string(payload))
	start_error=response.get("error","")
	if start_error=="" and not response.get("retry",false):
		if not net.engine_result(response):
			start_error="结算信息与当前战斗不符。进度保留在开战前。"
	if response.get("retry",false) or start_error!="":net.cancel_join()
	if response.get("retry",false):start_error="已保留开战前的状态，重试将从同一遭遇开始。"
	checkpoint()
	tab=""
	render()
