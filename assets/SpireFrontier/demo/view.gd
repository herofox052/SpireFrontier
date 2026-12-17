extends CanvasLayer

const PackView=preload("res://SpireFrontier/demo/pack_view.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
var sound:Callable
var last_hover=-100
var travel=false
var camera=Vector2.ZERO
var zoom=1.
var camera_ready=false
var swap_from=-1
var shown=""
var district=0
var resident=""
var focus_item=-1
var pack_page=0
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
			zoom=clampf(saved[2]/1000000.,.218,1.6)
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
		if opened and s.stage=="camp" and tab=="" and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
			change_zone(posmod(district+(-1 if event.keycode in [KEY_LEFT,KEY_A] else 1),4))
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
			elif s.stage=="loot":go("pause")
			else:close_game()
			get_viewport().set_input_as_handled()
func _process(_delta):
	if not net:return
	if get_viewport().get_visible_rect().size!=last_size:reframe()
	if not opened:
		if embedded and can_open.is_valid():launcher.visible=can_open.call()
		return
	net.tick()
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
	var marker=Motion.sprite(field,texture(MAP+"marker_ironclad.tres"),origin,Vector2(56,56))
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
func icon(key,x,y,sz):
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
	if ok and not net.guest and op in ["sort","add","store","salvage","upgrade","bench","armor","brew","print","forge","alchemy","unbrew"]:notice=s.news if op not in ["store","add","sort","salvage","unbrew"] else "整理完成"
	if ok and op=="equip_kit":page=0
	if ok and op in ["equip_kit","upgrade","armor","bench","print","forge","brew","alchemy","recruit","take","take_all","repair","reward","field_add","swap","field_store"]:
		sfx("gain")
		Motion.burst(self,field.get_local_mouse_position(),Color(TEAL),12)
	if op in ["abandon","camp","launch","exit","skip","recruit","pass"] and ok:tab=""
	render()
func pager(total,per,x,y):
	var pages=maxi(1,ceili(float(total)/per))
	page=clampi(page,0,pages-1)
	button("上一页",x,y,90,39,turn_page.bind(-1)).disabled=page<=0
	tx("%d / %d"%[page+1,pages],x+91,y,93,39,18,DIM,1)
	button("下一页",x+185,y,90,39,turn_page.bind(1)).disabled=page>=pages-1
func turn_page(n):
	page+=n
	render()
func render():
	if refreshing or not opened or inside_engine:return
	refreshing=true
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
		focus_item=-1
		pack_page=0
		tab=""
		current=s.stage
		page=0
		confirming=false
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
		Camp.new(self).draw()
	else:
		var plate=Motion.sprite(book,texture("res://images/rooms/rest_sites/overgrowth/overgrowth_rest_site_bg.png"),Vector2(720,405),V)
		plate.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		panel(-1,-1,1442,812,"081522db","081522db",0)
	header()
	if tab.begins_with("pile_"):read_pile()
	match mode:
		"pause":pause_menu()
		"camp":camp()
		"net":network()
		"deck","stash":deck()
		"field_deck":field_deck()
		"repair":repair()
		"shop":workshop()
		"crew":residents()
		"bag":bag()
		"loot":loot()
		"rescue":rescue()
		"report":report()
		"help":guide()
		"leave","abandon":warning()
	footer()
	refreshing=false

func header():
	panel(0,0,1440,76,"0c1b25fa","475457",0)
	tx("雾境远征",38,11,176,53,30,GOLD)
	tx("无名者   Lv.%d     %d / %d 经验"%[s.lv,s.xp,60*s.lv],220,14,320,48,18,IVORY)
	if s.stage in ["camp","report"]:
		tx("矿石  %d       草药  %d       精华  %d"%[s.metal,s.herb,s.dust],525,14,398,48,19,TEAL)
	else:
		tx("生命  %d / %d     行动  %d     背包  %d / %d"%[s.party[0].hp,g.maxhp(),s.steps,g.occupied(),g.capacity()],507,14,422,48,19,TEAL)
	var mode="已联机" if net.live else "等待加入" if net.hosting else "连接中" if net.guest else "双人联机"
	button(mode,958,15,136,45,go.bind("net"),3 if net.live else 0)
	button("玩法",1106,15,93,45,go.bind("help"))
	if tab!="":button("返回",1211,15,181,45,go.bind(""),1)
	elif s.stage=="camp":button("返回主菜单" if embedded else "保存并退出",1211,15,181,45,close_game)
	else:button("保存并离开",1211,15,181,45,close_game)
func footer():
	panel(0,741,1440,69,"0b1a23fa","394e56",0)
	var msg=save_error if save_error else (net.note if net.note else (notice if notice else s.news))
	tx(msg,34,744,868,61,17,RED if save_error else IVORY,0,true)
	var info="单人远征    /    进度自动保存"
	if net.live and net.ally.size():
		var mate=net.ally
		var pos=mate.get("pos",-1)
		var zone=g.ally_place(pos)
		info="同伴   "+zone+"   "+{"battle":"战斗","loot":"搜刮","report":"已结算","camp":"整备","map":"探索","rescue":"营救"}.get(mate.stage,"")+"   "+("开战时生命 %d / %d"%[mate.hp,mate.max] if g.native_engine and mate.stage=="battle" else "生命 %d / %d"%[mate.hp,mate.max] if pos>=0 else ("已准备" if net.peer_ready else ""))
	elif net.hosting:info=net.endpoint+"     房间码  "+net.code
	tx(info,910,749,482,48,17,TEAL,2)

func camp():
	var offset=28 if district<2 else 0
	if district>=2:panel(40,639,1360,85,"0e202bed","677271")
	button("整备牌组   %d"%s.deck.size(),59,656+offset,189,52,go.bind("deck"))
	button("仓库   %d"%s.stash.size(),262,656+offset,160,52,go.bind("stash"))
	button("背包与遗物",436,656+offset,165,52,go.bind("bag"))
	button("营地居民",615,656+offset,142,52,go.bind("crew"))
	button("地图   "+g.region().title,786,656+offset,212,52,next_region,0)
	var title="进入"+g.region().title if not net.hosting else "队伍出发"
	if net.guest:title="取消准备" if net.ready else "准备出发"
	if net.running:title="等候同伴撤离"
	button(title,1019,653+offset,358,58,act.bind("launch"),1,23).disabled=net.running

	if net.hosting:
		tx("房间已创建",1267,591,159,34,16,TEAL,1)
func change_zone(i):
	if district==i:return
	district=i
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
	tx(name,65,87,1280,58,33,GOLD)
	tx(detail,67,147,1310,38,18,DIM)
func network():
	title("双人远征",("原版独立战斗。各自出牌、结束回合与撤离。同一个战斗点也会各自抽取遭遇。请在可信局域网使用。" if g.native_engine else "旧版预览战斗，仅可与预览版联机。进入同一战斗时合流。"))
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
func deck():
	var equipped=tab=="deck"
	var list=s.deck if equipped else s.stash
	title("整备牌组" if equipped else "卡牌仓库","当前 %d 张，允许 %d 至 %d 张。  普通 %d/%d     稀有 %d/%d     传说 %d/%d     神话 %d/%d"%[s.deck.size(),g.region().min,g.region().max,g.count_tier(0),g.limit(0),g.count_tier(1),g.limit(1),g.count_tier(2),g.limit(2),g.count_tier(3),g.limit(3)])
	if equipped:button("装备初始牌组",925,103,227,46,act.bind("equip_kit"),4).tooltip_text="换上十张初始赠牌，其余牌全部保存在仓库。"
	button("切到仓库" if equipped else "切到牌组",1173,103,188,46,go.bind("stash" if equipped else "deck"),3)
	pager(list.size(),8,1090,680)
	for j in 8:
		var i=page*8+j
		if i>=list.size():break
		var x=65+(j%2)*662
		var y=202+int(j/2)*117
		var k=list[i]
		var t=g.grade(k)
		panel(x,y,645,107,"132833f3",C[t])
		icon(k,x+15,y+17,70)
		tx("%s    %s    %s 费"%[g.item_title(k),g.label_wear(k),g.fee_text(k)],x+100,y+7,417,36,19,C[t])
		tx(g.describe(k),x+100,y+43,399,55,16,IVORY,0,true)
		button("卸下" if equipped else "带上",x+515,y+10,115,40,act.bind("store" if equipped else "add",i),3)
		if equipped:
			button("已升级" if k.ends_with("+") else "升级待定" if g.pending_upgrade(k) else "升级",x+515,y+57,115,39,act.bind("upgrade",i),4).disabled=k.ends_with("+") or g.pending_upgrade(k)
		else:button("分解 +%d"%(1+t),x+515,y+57,115,39,act.bind("salvage",i),4).disabled=g.uses(k)==-1
	if list.size()==0:tx("暂时没有卡牌",225,301,960,122,28,DIM,1)
	if not equipped:button("按名称整理",64,681,152,39,act.bind("sort"))
	var hint=g.restriction()
	if hint=="":hint="升级消耗 1 至 4 矿石、1 草药、0 至 3 精华，刻印台等级须覆盖品质。" if equipped else "分解只返还矿石。价格回收尚未开放，带上后在牌组里升级。"
	tx(hint,82 if equipped else 253,674,805,54,17,GOLD)

func repair():
	title("修复台","每张 1 矿石，直接恢复至 %d 点耐久。初始赠牌无需修复。"%g.CONDITION)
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
		button("修复 · 1 矿石",x+438,y+28,185,51,act.bind("repair",data[1]*100+data[2]),1).disabled=s.metal<1
func select_bag(i):
	swap_from=i if i!=swap_from else -1
	render()
func field_turn(delta):
	pack_page+=delta
	render()
func field_deck():
	title("临战换牌   ·   %d / %d"%[s.deck.size(),g.region().max],"牌组至少 %d 张。出战牌每战损耗 1 点，损坏后无法打出。背包里的牌不损耗。"%g.region().min)
	button("继续探索",1142,102,230,52,go.bind(""),1,20)
	var stored=[]
	for i in s.bag.size():
		if g.is_card(s.bag[i]):stored.append(i)
	if swap_from not in stored:swap_from=-1
	tx("出战牌组",57,181,169,37,20,GOLD)
	var counts=[]
	for t in 4:counts.append("%s %d/%d"%[g.TIERS[t],g.count_tier(t),g.limit(t)])
	tx("    ".join(counts),199,181,541,37,16,TEAL)
	tx("背包卡牌   ·   %d 张"%stored.size(),740,181,440,37,20,GOLD)
	pager(s.deck.size(),6,54,685)
	var last=maxi(0,int((stored.size()-1)/6))
	pack_page=clampi(pack_page,0,last)
	if last>0:
		button("上一页",1072,685,95,40,field_turn.bind(-1)).disabled=pack_page==0
		tx("%d / %d"%[pack_page+1,last+1],1167,685,95,40,18,IVORY,1)
		button("下一页",1262,685,95,40,field_turn.bind(1)).disabled=pack_page==last
	if stored.is_empty():tx("背包里还没有卡牌。\n搜刮后可以在这里换牌。",757,348,604,129,22,DIM,1,true)
	for side in 2:
		for j in 6:
			var idx=(pack_page if side else page)*6+j
			if idx>=(stored.size() if side else s.deck.size()):break
			var i=stored[idx] if side else idx
			var k=s.bag[i] if side else s.deck[i]
			var x=51+side*680
			var y=223+76*j
			var selected=side and swap_from==i
			panel(x,y,658,71,"284d45" if selected else "122934",GOLD if selected else "48616e")
			icon(k,x+7,y+5,60)
			var title_line=g.item_title(k)+"   "+g.fee_text(k)+" 费   ·   "+g.label_wear(k)
			tx(title_line,x+78,y+4,375,33,17,C[g.grade(k)] if g.uses(k) else RED)
			tx(g.describe(k),x+78,y+35,372,30,15,IVORY)
			var tip=Native.new(self).hit(g.cname(k),x,y,451,70,select_bag.bind(i) if side else func():pass,title_line+"\n"+g.describe(k))
			if side:
				button("带上",x+459,y+13,85,44,act.bind("field_add",i),3)
				button("取消" if selected else "交换",x+549,y+13,99,44,select_bag.bind(i),1 if selected else 4)
			elif swap_from>=0:button("与所选牌交换",x+466,y+13,176,44,act.bind("swap",i*100+swap_from),1)
			else:button("放入背包",x+477,y+13,164,44,act.bind("field_store",i),4)
	tx("选择左侧要换下的牌" if swap_from>=0 else "背包已满时，可先点右侧的「交换」。",355,685,637,40,17,GOLD)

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
	title("营地工坊","材料在成功撤离后入库。所有升级只影响自己的营地。")
	for i in 5:button(g.world.benches[i][0],65+i*260,199,240,46,open_work.bind(i),1 if i==b else 0,19)
	panel(64,265,364,438)
	tx(g.world.benches[b][0]+"    Lv."+str(n),91,290,305,56,27,GOLD)
	tx(g.world.benches[b][1],91,350,304,83,19,IVORY,0,true)
	tx("升级工作台所需",91,468,300,47,18,TEAL)
	tx("矿石 %d　草药 %d　精华 %d"%[n*2,n,n-1] if n<4 else "已达到最高等级",91,515,320,45,18,IVORY)
	button("升级工作台",90,603,307,59,act.bind("bench",b),1).disabled=n>=4
	if b==0 or b==4:
		panel(453,265,912,438)
		if b==0:
			tx("远征胸甲    +"+str(s.armor),510,325,785,59,29,GOLD)
			tx("每次锻造提升 5 点生命上限。当前生命上限 %d，每级铸甲炉可锻造两次。"%g.maxhp(),510,406,740,90,21,IVORY,0,true)
			button("锻造    3 矿石 + 1 精华",510,557,385,64,act.bind("armor"),3)
		else:
			tx("精华萃取",510,325,785,59,29,GOLD)
			tx("每升一级，单次萃取少消耗一份材料。",510,405,787,75,21)
			for i in 2:button("%d %s    换 1 精华"%[6-n,["矿石","草药"][i]],510+i*386,557,347,64,act.bind("alchemy",i),3)
		return
	var list=[]
	if b in [1,2]:
		for t in 4:
			button(g.TIERS[t],454+t*111,269,102,41,choose_tier.bind(t),3 if tier==t else 0).disabled=t>=n
	if b==1:
		var f=edit(search,"按牌名检索",912,266,251)
		f.text_submitted.connect(func(_q):find_card(f))
		button("检索",1173,269,90,42,find_card.bind(f))
		button(["全部","战士","猎人","无名者"][source],1273,269,91,42,filter_print.bind((source+1)%4))
		for k in g.cards:
			if g.requires_ally(k):continue
			if g.grade(k)==tier and (source==0 or g.card(k).who==["全部","战士","猎人","无名者"][source]) and (search.is_empty() or search in g.cname(k)):list.append(k)
	elif b==2:
		for k in g.region().relics:
			if g.choices(k).has(tier):list.append(k+":"+str(tier))
	else:
		list=g.region().potions.slice(0,n*2)
		tx("升级增加可酿制的药水，满级后配方消耗减少。",460,264,899,46,18,TEAL)
	pager(list.size(),6,1088,663)
	tx(["","消耗 %d 矿石、1 草药、%d 精华"%[2+tier,tier*2],"消耗 %d 矿石、%d 精华"%[tier+2,1+2*tier],"消耗 %d 草药"%(3 if n<4 else 2)][b],461,659,599,48,18,GOLD)
	for j in 6:
		var i=page*6+j
		if i>=list.size():break
		var k=list[i]
		var x=454+j%2*460
		var y=329+int(j/2)*107
		panel(x,y,449,98)
		icon(k,x+19,y+25,50)
		var name_text=g.item_title(k)+("   %s费"%g.fee_text(k) if b==1 else "")
		tx(name_text,x+85,y+6,279,36,18,C[tier])
		tx(g.describe(k),x+85,y+41,267,50,15,IVORY,0,true)
		button("制作",x+359,y+24,76,49,act.bind(["","print","forge","brew"][b],k),3)
	if list.is_empty():tx("没有匹配的物品",536,414,722,114,24,DIM,1)

func residents():
	title("营地居民","在林中遇到同伴后，请带他们一起撤离。每位居民会提供永久加成。")
	var names=["捏奥"]+g.region().npc
	for i in names.size():
		var k=names[i]
		var x=65+i%2*661
		var y=194+int(i/2)*103
		var unlocked=s.crew.has(k)
		panel(x,y,642,93,"173638" if unlocked else "12232eef","508780" if unlocked else "30434c")
		tx(k,x+19,y+10,185,34,22,GOLD if unlocked else DIM)
		tx(g.world.npc[k][0] if unlocked else "尚未回营",x+19,y+46,599,38,16,IVORY if unlocked else DIM)
		tx(g.world.npc[k][1]+(" +"+str(g.world.npc[k][2]) if i else ""),x+207,y+10,413,34,18,TEAL if unlocked else DIM,2)
func bag():
	PackView.new().attach(self)

func loot():
	if s.offers.is_empty():
		bag()
		return
	title("选择一张卡牌","选中的卡牌自动收下，占用 2 容量。空间不足时可先放下其他物品。")
	var native=Native.new(self)
	var candidates=s.offers[0]
	for j in candidates.size():
		var k=candidates[j]
		var x=327+j*393
		var piece=native.card_face(book,k,g.fee_text(k))
		piece.position=Vector2(x,406)
		piece.scale=Vector2.ONE*.91
		var b=native.hit(g.cname(k),x-154,192,308,424,act.bind("reward",j),g.describe(k))
		Motion.bind(b,piece,1.075)
		button("选择   ·   "+g.TIERS[g.grade(k)],x-125,610,250,52,act.bind("reward",j),3,20)
	button("跳过这次选牌",591,681,258,43,act.bind("reward",3),4)

func rescue():
	title("林间相遇","护送同伴到撤离点，即可邀请其常驻营地。")
	var person=g.world.npc[s.stranger]
	panel(255,220,930,416)
	tx(s.stranger,277,265,886,62,39,GOLD,1)
	tx("「"+person[0]+"」",280,346,880,64,23,IVORY,1,true)
	tx("常驻效果    "+person[1]+" +"+str(person[2]),277,421,886,53,21,TEAL,1)
	button("独自离开",396,519,277,59,act.bind("skip"))
	button("护送回营",744,519,277,59,act.bind("recruit"),1)

func report():
	panel(187,137,1066,538)
	tx(s.report,239,182,961,330,23,IVORY,1,true)
	button("回到月栖营地",526,557,390,65,act.bind("camp"),1,23)

func guide():
	title("雾境远征    /    玩法","捏奥在迷雾里找到了你。你是无名者，战士与猎人的牌可以自由混搭。")
	var help=[
	["准备","点击工坊制作卡牌、胸甲、药水与遗物。更高品质需要先升级设备。出发前检查牌组数量与品质上限。"],
	["探索","周围两圈可见，走过的路留在雾中。拖动地图或滚轮缩放，点击金圈移动。强度每圈增加 0.2 倍，最高 3 倍。"],
	["战斗",("悬停查看怪物池。每次经过都要战斗，进入时重抽，即使同伴正在此处战斗。非赠牌每战扣 1 耐久。" if g.native_engine else "点击或拖动出牌。点背包使用药水，空格结束回合。")],
	["带回物资","药水占 1 容量，卡牌占 2，遗物占 4。点击拾取，撤离后物资入库，幸存者回营。"],
	["失败代价","倒下或放弃会丢掉本次收集的战利品、身上的药水和未护送的同伴。已装备遗物和出发时的牌组保留。"],
	["双人远征",("各自移动、出牌、战斗和撤离。原版战斗只含自己，队友经过同一节点时不会加入。" if g.native_engine else "旧版预览支持进入队友的战斗节点增援。")]]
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
	tx("背包、未入库材料和未回营的同伴都将失去。" if abandon else "同伴可继续单人行动。重新组队需要双方都回到营地。",297,350,846,62,20,IVORY,1,true)
	button("继续游戏",434,451,259,54,go.bind(""))
	button("放弃远征" if abandon else "断开并离开",736,451,259,54,act.bind("abandon") if abandon else close_game,2)


func pause_menu():
	title("远征菜单","各自保存进度。联机双方断开后，都能独立完成本次探索。")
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
		tx(g.describe(k),x+107,y+43,515,52,16,IVORY,0,true)

func engine_page():
	if tab in ["abandon","leave"]:
		warning()
		return
	if s.has("receipt"):
		tx("正在同步独立战斗结果",240,338,960,72,27,GOLD,1)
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
	hide()
	launch_engine.call(JSON.stringify(g.engine_request()))

func engine_return(payload):
	inside_engine=false
	show()
	var response=g.integers(JSON.parse_string(payload))
	start_error=response.get("error","")
	if start_error=="" and not response.get("retry",false):
		if not net.engine_result(response):
			start_error="结算信息与当前战斗不符。进度保留在开战前。"
	if response.get("retry",false):start_error="已保留开战前的状态，重试将从同一遭遇开始。"
	checkpoint()
	tab=""
	render()
