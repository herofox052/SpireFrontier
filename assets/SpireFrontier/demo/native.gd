extends RefCounted
# Instantiate the installed scenes without driving the game's singleton run or its vote queue.
# Only the fresh instance is rebound. No edits to shared resources or other scene trees.
const SC="res://scenes/"
const UI="res://images/atlases/ui_atlas.sprites/"
const AT="res://images/atlases/compressed_atlas.sprites/"
const CARD=UI+"card/"
const DIM="e6d7bd"
var v
var g
var s
var h
var net
var root
var ink="382519"
func _init(view):
	v=view
	g=view.g
	s=g.s
	h=g.my() if s.get('party',[]).size() else {}
	net=v.net
	root=v.book

func neutral(node):
	if node.get_script():node.set_script(null)
	if node is Control:
		node.mouse_filter=Control.MOUSE_FILTER_IGNORE
		node.focus_mode=Control.FOCUS_NONE
	if node is Label:
		node.add_theme_font_override("font",v.font)
		node.text=""
	if node is RichTextLabel:
		node.add_theme_font_override("normal_font",v.font)
		node.text=""
	for ch in node.get_children():neutral(ch)

func scene(file):
	var packed=v.texture(SC+file+".tscn")
	if not packed:return null
	var n=packed.instantiate()
	neutral(n)
	return n
func place(par,n,x,y,w=0,height=0,factor=1.):
	par.add_child(n)
	if n is Control:
		n.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		n.custom_minimum_size=Vector2.ZERO
		n.size=Vector2(w,height)
		n.pivot_offset=Vector2.ZERO
	n.position=Vector2(x,y)
	n.scale=Vector2.ONE*factor
	return n
func hide_all(n,paths):
	for path in paths:
		var obj=n.get_node_or_null(path)
		if obj:obj.hide()
func only(n,keep):
	for sub in n.get_children():
		if sub is CanvasItem:sub.visible=str(sub.name) in keep
func label(n,text,px=23,col="fff3d9",shadow=4):
	n.text=str(text)
	n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.add_theme_font_size_override("font_size",px)
	n.add_theme_color_override("font_color",Color(col))
	n.add_theme_color_override("font_outline_color",Color("271c17"))
	n.add_theme_constant_override("outline_size",shadow)
	n.show()
	return n
func caption(text,x,y,w,height,px=19,col="fff4d7",border=4):
	var a=v.tx(text,x,y,w,height,px,col,1)
	a.add_theme_color_override("font_outline_color",Color("201616"))
	a.add_theme_constant_override("outline_size",border)
	return a
func hit(name,x,y,w,height,cb,tip=""):
	var b=Button.new()
	b.text=name
	b.clip_text=true
	b.modulate=Color(1,1,1,0)
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.tooltip_text=tip
	b.pressed.connect(cb)
	v.put(b,x,y,w,height)
	v.sound_button(b)
	return b
func hot(button,item):
	v.Motion.bind(button,item,1.16 if item.size==Vector2(100,78) else 1.055)
func bar():
	var bar=scene("ui/top_bar")
	if not bar:return
	place(root,bar,0,0,1920,1080,.75)
	only(bar,["BgImage","LeftAlignedStuff","RightAlignedStuff"])
	var left=bar.get_node("LeftAlignedStuff")
	only(left,["TopBarHp","RoomIcons"])
	label(left.get_node("TopBarHp/HpLabel"),"%d/%d"%[h.hp,g.maxhp()],28,"ff9385")
	var room=left.get_node("RoomIcons")
	only(room,["FloorIcon"])
	label(room.get_node("FloorIcon/FloorNumLabel"),"行动 %d"%s.steps,25)
	var right=bar.get_node("RightAlignedStuff")
	only(right,["Map","Deck","PauseButton"])
	hide_all(right,["Map/Control/HotkeyIcon","Deck/HotkeyIcon","PauseButton/HotkeyIcon"])
	label(right.get_node("Deck/DeckCardCount"),s.deck.size(),22)
	var bag_label=caption("背包 %d / %d"%[g.occupied(),g.capacity()],265,7,125,45,19)
	hot(hit("背包",254,4,145,54,v.go.bind("bag"),"查看战利品或使用药水"),bag_label)
	var slot=0
	for i in s.bag.size():
		if not g.world.potions.has(s.bag[i]):continue
		var x=405+slot*48
		v.icon(s.bag[i],x,7,42)
		hot(hit("药水",x,7,42,43,v.go.bind("bag"),g.describe(s.bag[i])),root.get_child(-2))
		slot+=1
		if slot>=4:break
	caption(g.region().title+"   ·   "+g.region().nodes[s.pos][0],586,6,260,47,21)
	var online=caption("双人远征" if net.live else "单人远征",943,6,155,47,17,v.TEAL)
	hot(hit("联机",943,6,155,47,v.go.bind("net")),online)
	hot(hit("地图",1230,0,74,60,v.go.bind("route") if s.stage=="battle" else v.go.bind("help"),"查看地图" if s.stage=="battle" else "玩法"),right.get_node("Map"))
	hot(hit("牌组",1304,0,69,60,v.go.bind("field_deck" if s.stage=="map" else "pile_deck"),"调整出战牌组"),right.get_node("Deck"))
	hot(hit("设置",1373,0,65,60,v.go.bind("pause"),"远征菜单"),right.get_node("PauseButton"))
	for i in s.relics.size():
		var key=s.relics[i]
		v.icon(key,21+i*57,72,39)
		hot(hit("遗物",15+i*57,67,52,52,v.go.bind("bag"),g.item_title(key)+"  "+g.describe(key)),root.get_child(-2))
	if net.live and net.ally.size():
		var m=net.ally
		var place_name=g.region().nodes[m.pos][0] if m.pos>=0 else "营地"
		caption("队友在"+place_name+("  ·  战斗中" if g.native_engine and m.stage=="battle" else "  ·  生命 "+str(m.hp) if m.pos>=0 else ""),970,74,430,36,18,v.TEAL)
	var msg=v.save_error if v.save_error else net.note if net.note else v.notice
	if msg:caption(msg,261,80,881,37,19,v.RED)
func map_view(preview=false):
	var screen=scene("screens/map/map_screen")
	if not screen:return false
	place(root,screen,0,0,1440,810)
	screen.show()
	only(screen,["Backstop","TheMap"])
	var map=screen.get_node("TheMap")
	only(map,["MapBg","Paths","Points"])
	var bg=map.get_node("MapBg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	bg.position=Vector2.ZERO
	bg.size=Vector2(1440,810)
	only(bg,["MapMid"])
	var mid=bg.get_node("MapMid")
	mid.texture=v.texture(g.region().paper)
	mid.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mid.stretch_mode=TextureRect.STRETCH_SCALE
	mid.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if s.get("layout",{}).has("rings"):
		bg.position.x=-187
		bg.size.x=1814
		var atlas=preload("res://SpireFrontier/demo/atlas.gd").new()
		atlas.attach(v,preview)
		bar()
		atlas.controls(self)
		return true
	var coords=[]
	var region=g.region()
	for pt in region.nodes:
		coords.append(Vector2(pt[1],pt[2]) if s.has("layout") else Vector2(155+pt[1]*.94,70+pt[2]*.96))
	var layer=map.get_node("Paths")
	var near=g.neighbors()
	var dots={}
	for edge in region.edges:
		var a=coords[edge[0]]
		var b=coords[edge[1]]
		var count=maxi(7,roundi(a.distance_to(b)/13.))
		var route=edge.has(s.pos)
		var dest=edge[0] if edge[0]!=s.pos else edge[1]
		if route:dots[dest]=[]
		for j in range(2,count-1):
			var frac=float(j)/count
			var p=a.lerp(b,frac)+(b-a).normalized().orthogonal()*6.*sin(frac*PI)
			var dot=scene("ui/map_dot")
			place(layer,dot,p.x-5,p.y-5,10,10)
			dot.modulate=Color("b2381e") if route else Color("543318b5")
			if route:
				if edge[0]==s.pos:dots[dest].append(dot)
				else:dots[dest].push_front(dot)
	var legend={"exit":"撤离","weak":"遭遇","normal":"遭遇","rest":"休息","elite":"精英","rescue":"营救","cache":"补给","boss":"首领"}
	var symbols={"exit":"shop","weak":"monster","normal":"monster","rest":"rest","elite":"elite","rescue":"unknown","cache":"chest","boss":"chest_boss"}
	for i in coords.size():
		var p=coords[i]
		var pt=region.nodes[i]
		var type=pt[3]
		var live=not preview and near.has(i)
		var done=s.visited.has(i) or s.claimed.has(i)
		var mate=net.ally.get("pos")==i
		var group=Control.new()
		group.mouse_filter=Control.MOUSE_FILTER_IGNORE
		v.put(group,p.x-50,p.y-39,100,78)
		group.pivot_offset=Vector2(50,39)
		var path=symbols[type]
		var tip=pt[0]+"  ·  "+legend[type]
		if type=="boss":tip+="  "+g.world.monsters[pt[4]][0]
		var center=Vector2(50,39)
		var sz=Vector2.ONE*(58 if type=="boss" else 64 if live or i==s.pos else 54)
		if live:
			var halo=v.Motion.sprite(group,v.texture(AT+"map_"+path+"_outline.tres"),center,sz*1.23)
			halo.modulate=Color("ffed93")
			v.Motion.pulse(halo,1.12)
		var file=v.MAP+path+".tres"
		if type=="boss":
			var boss_file="res://images/ui/run_history/"+("ceremonial_beast" if pt[4]=="ceremonial_beast" else "the_kin")+"_boss.png"
			if v.texture(boss_file):file=boss_file
		var ico=v.Motion.sprite(group,v.texture(file),center,sz)
		if done and i!=s.pos:ico.modulate=Color("736047ad")
		if done or mate:
			var ring=v.Motion.sprite(group,v.texture(AT+"map_circle_4.tres"),center,Vector2.ONE*(87 if i==s.pos else 70))
			ring.modulate=Color("539dde" if mate and s.pos!=i else "c5371b" if s.pos==i else "65442899")
			if i==s.pos:v.Motion.pulse(ring,1.1)
		if mate:caption("队友",p.x+17,p.y-27,52,25,14,"9feeff")
		var text=pt[0]
		if type=="boss":text+=" · 首领"
		if mate and net.ally.get("stage")=="battle":text+=(" · 经过" if g.native_engine else " · 合流")
		if live or i==s.pos or type in ["exit","boss"]:
			caption(text,p.x-74,p.y+24,148,24,15,"ffe597" if live else "fff5da",4)
		if live:
			var b=hit(pt[0],p.x-48,p.y-35,96,76,v.walk.bind(i,p,coords[s.pos]),tip)
			hot(b,group)
			b.mouse_entered.connect(light_path.bind(dots[i],true))
			b.mouse_exited.connect(light_path.bind(dots[i],false))
		else:
			var hover=Control.new()
			hover.tooltip_text=tip+(" · 已探索" if done else "")
			hover.mouse_filter=Control.MOUSE_FILTER_STOP
			v.put(hover,p.x-25,p.y-24,50,48)
			hover.mouse_entered.connect(func():if is_instance_valid(group):group.scale=Vector2.ONE*1.12)
			hover.mouse_exited.connect(func():if is_instance_valid(group):group.scale=Vector2.ONE)
	bar()
	v.panel(0,726,1440,84,"10212bf6","736449",0)
	var x=145
	for key in ["normal","elite","rest","rescue","cache","boss","exit"]:
		v.image(v.MAP+symbols[key]+".tres",x-5,730,38,38)
		caption(legend[key],x+30,734,53,30,16)
		x+=132
	var hint=s.news if not preview else "查看路线"
	caption(hint,103,766,1005,31,16,"f3daad")
	if preview or (region.nodes[s.pos][3]=="exit" and s.visited.size()>1):
		var action=scene("ui/proceed_button")
		place(root,action,1172,640,269,108,.87)
		hide_all(action,["HotkeyIcon","MultiplayerVoteContainer","Image/Outline"])
		action.modulate=Color.WHITE
		var title="返回战斗" if preview else "安全撤离"
		label(action.get_node("Image/Label"),title,27)
		hot(hit(title,1172,635,260,111,v.go.bind("") if preview else v.act.bind("exit")),action)
	else:caption("沿亮起的路线移动",1150,743,260,47,18,"ffda85")
	return true

func light_path(dots,active):
	for i in dots.size():
		var dot=dots[i]
		if not is_instance_valid(dot) or not dot.is_inside_tree():continue
		var old=dot.get_meta("trail") if dot.has_meta("trail") else null
		if old and old.is_valid():old.kill()
		var t=dot.create_tween()
		dot.set_meta("trail",t)
		t.tween_property(dot,"modulate",Color("ffe186" if active else "b2381e"),.08).set_delay(i*.021 if active else 0.)


func backdrop(layer):
	var bg=scene("backgrounds/overgrowth/overgrowth_background")
	if not bg:return
	place(layer,bg,720,405,0,0,.625)
	for i in 5:
		var slot=bg.get_node("Layer_0"+str(i))
		var piece=scene("backgrounds/overgrowth/layers/overgrowth_bg_0"+str(i)+"_a")
		if piece:slot.add_child(piece)
	var fg=scene("backgrounds/overgrowth/layers/overgrowth_fg_a")
	if fg:bg.get_node("Foreground").add_child(fg)

func creature(layer,id,x,y,high,hero=false):
	if not ClassDB.class_exists("SpineSprite"):return
	var visual=scene("creature_visuals/"+id)
	if not visual:return
	hide_all(visual,["Visuals/Beam","DeathParticles"])
	var bounds=visual.get_node_or_null("Bounds")
	var scale=minf(1.,high/maxf(1.,bounds.size.y)) if bounds else .7
	place(layer,visual,x,y,0,0,scale)
	if hero:
		visual.scale.x=-scale
		visual.modulate=Color("789fb0")
	var body=visual.get_node_or_null("Visuals")
	if body and body.has_method("get_animation_state"):
		var data=body.get_skeleton_data_res()
		var anim=body.get_animation_state()
		if data and anim:
			for track in ["idle_loop","idle","Idle","idle_1_loop"]:
				if data.find_animation(track):
					anim.set_animation(track,true,0)
					break

func health(x,y,name,hp,total,block,status):
	var widget=scene("combat/health_bar")
	place(root,widget,x,y,0,0,.88)
	widget.show()
	var bar=widget.get_node("HpBarContainer")
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	bar.position=Vector2(-121,0)
	bar.size=Vector2(242,26)
	var mask=bar.get_node("HpForegroundContainer/Mask")
	hide_all(mask,["HpMiddleground","PoisonForeground","DoomForeground"])
	var fill=mask.get_node("HpForeground")
	fill.anchor_right=clampf(float(hp)/total,0.,1.)
	fill.offset_right=0
	var image=bar.get_node("BlockOutline")
	image.visible=block>0
	var shield=widget.get_node("BlockContainer")
	shield.visible=block>0
	shield.position=Vector2(-164,-21)
	label(shield.get_node("BlockLabel"),block,24)
	label(bar.get_node("HpLabel"),"%d/%d"%[hp,total],21)
	caption(name,x-174,y-37,348,36,19)
	caption(status,x-212,y+26,424,36,16)
func status_icon(id,n,x,y):
	if not v.image("res://images/atlases/power_atlas.sprites/"+id+"_power.tres",x,y,33,33):return
	caption(str(n),x+14,y+16,35,25,15)

func pile(container,path,count,what):
	var obj=container.get_node(path)
	obj.show()
	hide_all(obj,["HotkeyIcon"])
	label(obj.get_node("CountContainer/Count"),count,26)
	var x=0 if path=="DrawPile" else 1350
	var y=596 if path=="ExhaustPile" else 723
	hot(hit(what,x,y,90,87,v.go.bind("pile_"+what),what),obj)

func card_face(par,k,fee):
	var piece=scene("cards/card")
	var c=g.card(k)
	var type={"攻击":"attack","技能":"skill","能力":"power"}[c.kind]
	var pool="silent" if c.who=="猎人" else "ironclad"
	var face=piece.get_node("CardContainer")
	var high=c.tier==3
	var color=Color("d06a55" if c.who=="战士" else "50a976")
	var grade=Color(["e5e5de","75c5ff","ffcd65","e5a9ff"][c.tier])
	var tint=ShaderMaterial.new()
	tint.shader=v.texture("res://shaders/hsv.gdshader")
	tint.set_shader_parameter("s",0.)
	tint.set_shader_parameter("v",1.12)
	hide_all(face,["Enchantment","StarIcon","Highlight","Lock","EnchantmentVfxOverride","CardSparkles"])
	var frame=face.get_node("Frame")
	frame.texture=v.texture(CARD+"card_frame_"+type+"_s.tres")
	frame.show()
	frame.material=null
	frame.modulate=Color.WHITE
	frame.self_modulate=color
	var portrait=face.get_node("PortraitCanvasGroup/Portrait")
	var art=c.id.to_snake_case()
	if c.id=="InkShiv":art="shiv"
	portrait.texture=v.texture(g.card_art(k))
	if not portrait.texture:portrait.texture=v.texture("res://images/atlases/card_atlas.sprites/token/"+art+".tres")
	portrait.show()
	portrait.material=null
	var border=face.get_node("PortraitBorder")
	border.show()
	border.texture=v.texture(CARD+"card_portrait_border_"+type+"_s.tres")
	border.material=tint
	border.modulate=Color.WHITE
	border.self_modulate=grade
	var banner=face.get_node("TitleBanner")
	banner.visible=not high
	banner.material=tint
	banner.modulate=Color.WHITE
	banner.self_modulate=grade
	face.get_node("AncientBanner").visible=high
	if high:
		var rim=face.get_node("AncientBorder")
		rim.texture=v.texture(AT+"ancient_card_border.tres")
		rim.show()
		face.get_node("AncientBanner/Fire").play()
	var energy=face.get_node("EnergyIcon")
	energy.texture=v.texture(CARD+"energy_"+pool+".tres")
	label(energy.get_node("EnergyLabel"),fee,36)
	label(face.get_node("TitleLabel"),g.cname(k),26 if c.name.length()<7 else 21,"92ff8f" if k.ends_with("+") else "fff7e2")
	label(face.get_node("TypePlaque/TypeLabel"),c.kind,18,"31231a",0)
	var desc=face.get_node("DescriptionLabel")
	desc.bbcode_enabled=true
	desc.scroll_active=false
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("default_color",Color("fff8ed"))
	desc.add_theme_constant_override("outline_size",3)
	desc.add_theme_color_override("font_outline_color",Color("2c201b"))
	var text=g.describe(k).replace("   ","　").trim_suffix("　能力")
	desc.add_theme_font_size_override("normal_font_size",20 if text.length()>37 else 23)
	desc.text="[center]"+text+"[/center]"
	desc.show()
	piece.mouse_filter=Control.MOUSE_FILTER_IGNORE
	par.add_child(piece)
	return piece

func fan(holder):
	var pending=not h.choices.is_empty()
	var list=g.options(h) if pending else h.hand
	if list.size()<=10:v.page=0
	else:v.pager(list.size(),10,583,112)
	var count=mini(10,list.size()-10*v.page)
	if pending:caption("请选择要"+h.choices[0].kind+"的牌   ×"+str(h.choices[0].n),330,492,780,52,26)
	elif h.done:caption("正在等待队友结束回合",360,502,720,50,23)
	var spacing=minf(168.,1000./maxi(1,count-1))
	for j in count:
		var i=j+10*v.page
		var k=list[i]
		var fee=g.cost(h,k)
		var pose=Vector2(720+(j-(count-1)*.5)*spacing,661+pow((j-(count-1)*.5)*spacing/470.,2)*25)
		var tilt=(pose.x-720)*.0004
		var piece=card_face(holder,k,"X" if "X费" in g.tags(k) else str(fee))
		piece.position=pose
		piece.rotation=tilt
		piece.scale=Vector2.ONE*.595
		if not pending and (fee>h.energy or h.done):piece.modulate=Color(.65,.62,.64)
		var b=hit(g.cname(k),pose.x-spacing*.5,pose.y-128,spacing,252,v.act.bind("choose" if pending else "play",i))
		if not pending:
			b.button_down.connect(v.begin_card.bind(i,piece))
		b.mouse_entered.connect(func():
			piece.z_index=8
			piece.position=Vector2(pose.x,561)
			piece.scale=Vector2.ONE*.99
			piece.rotation=0)
		b.mouse_exited.connect(func():
			if v.drag_card==i:return
			piece.z_index=0
			piece.position=pose
			piece.scale=Vector2.ONE*.595
			piece.rotation=tilt)

func combat():
	var room=scene("rooms/combat_room")
	if not room:return false
	var e=s.enemy
	place(root,room,0,0,1440,810)
	room.show()
	only(room,["CombatSceneContainer","CombatUi"])
	var layer=room.get_node("CombatSceneContainer")
	layer.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	layer.size=Vector2(1440,810)
	var bg=layer.get_node("BgContainer")
	bg.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	backdrop(bg)
	var heroes=layer.get_node("AllyContainer")
	var enemies=layer.get_node("EnemyContainer")
	heroes.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	enemies.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var team=net.live and net.ally.get("stage")=="battle" and net.ally.get("pos")==s.pos
	var hero_x=242 if team else 363
	creature(heroes,"the_lost",hero_x,430,218,true)
	if team:
		creature(heroes,"the_lost",523,421,190,true)
		health(523,453,"队友",net.ally.hp,net.ally.max,0,"已结束" if net.ally.done else "行动中")
	var foe=1042
	if e.id=="kin_priest":
		creature(enemies,"kin_follower",878,433,145)
		creature(enemies,"kin_follower",1208,433,145)
	creature(enemies,e.id,foe,429,235 if e.kind=="boss" else 205)
	var hud=room.get_node("CombatUi")
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud.size=Vector2(1920,1080)
	hud.scale=Vector2.ONE*.75
	hud.show()
	only(hud,["EnergyCounterContainer","EndTurnButton","CombatPileContainer","Hand"])
	var energy=scene("combat/energy_counters/ironclad_energy_counter")
	place(hud.get_node("EnergyCounterContainer"),energy,0,-25,128,128)
	label(energy.get_node("Label"),"%d/3"%h.energy,36)
	var turn=hud.get_node("EndTurnButton")
	turn.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	turn.position=Vector2(1577,789)
	turn.size=Vector2(220,90)
	hide_all(turn,["Bar","Visuals/GlowVfx","Visuals/Glow","Visuals/HotkeyIcon","PlayerIconContainer"])
	label(turn.get_node("Visuals/Label"),"等待中" if h.done else "结束回合",27)
	hot(hit("结束回合",1170,576,203,99,v.act.bind("end")),turn)
	var piles=hud.get_node("CombatPileContainer")
	pile(piles,"DrawPile",h.draw.size(),"抽牌堆")
	pile(piles,"DiscardPile",h.trash.size(),"弃牌堆")
	pile(piles,"ExhaustPile",h.spent.size(),"消耗堆")
	var hands=hud.get_node("Hand")
	only(hands,["CardHolderContainer"])
	var holder=hands.get_node("CardHolderContainer")
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	holder.scale=Vector2.ONE/.75
	var buffs=[]
	if h.str+h.temp:status_icon("strength",h.str+h.temp,hero_x-125,484)
	if h.dex+h.tempdex:status_icon("dexterity",h.dex+h.tempdex,hero_x+87,484)
	for key in h.powers:
		if h.powers[key]>0:buffs.append(key+" "+str(h.powers[key]))
	health(hero_x,453,"无名者",h.hp,g.maxhp(),h.block,"   ".join(buffs))
	var stat=0
	for st in [["poison","中毒"],["weak","虚弱"],["vuln","易伤"],["str","力量"]]:
		if e[st[0]]:
			status_icon({"vuln":"vulnerable","str":"strength"}.get(st[0],st[0]),e[st[0]],foe-77+stat*45,483)
			stat+=1
	health(foe,453,e.name,e.hp,e.max,0,"")
	var intent=scene("combat/intent")
	place(root,intent,foe-30,110,64,64,.93)
	hide_all(intent,["IntentHolder/IntentParticle"])
	var icon=intent.get_node("IntentHolder/Intent")
	icon.texture=v.texture("res://images/packed/intents/attack/intent_attack_"+str(clampi(1+int(g.incoming()/6),1,5))+".png")
	icon.scale=Vector2.ONE*.63
	caption(str(g.incoming()),foe-22,155,44,37,23)
	if v.save_error=="" and net.note=="" and v.notice=="":caption("第 "+str(e.turn)+" 回合",616,76,200,48,21)
	bar()
	fan(holder)
	return true
