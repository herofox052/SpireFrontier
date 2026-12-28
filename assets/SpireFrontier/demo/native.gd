extends RefCounted
# Instantiate the installed scenes without driving the game's singleton run or its vote queue.
# Only the fresh instance is rebound. No edits to shared resources or other scene trees.
const EventArt=preload("res://SpireFrontier/demo/event_art.gd")
const SC="res://scenes/"
const UI="res://images/atlases/ui_atlas.sprites/"
const CARD=UI+"card/"
const MYTHIC=preload("res://SpireFrontier/demo/mythic_card.tres")
const CARD_COLORS=["d6d9cd","66c5ff","ffc558","ff7478"]
# Scene-only previews have no C# model provider. Use the installed pool
# materials in that case too, without tinting the native textures.
const FRAME_DIR="res://materials/cards/frames/"
const BANNER_DIR="res://materials/cards/banners/"
const BANNERS=["common","uncommon","rare"]
const POOLS={
	"战士":["red","ironclad","802020"],"猎人":["green","silent","1a6625"],
	"储君":["orange","regent","803d0e"],"亡灵契约师":["pink","necrobinder","803367"],
	"故障机器人":["blue","defect","1d5673"],"愚者":["yellow","fool","5a4411"],
	"观者":["purple","watcher","5c5440"]
}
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
	# Keep just the native typesetter. The card scene itself must not run
	# gameplay callbacks when opened in a camp or on the assisting client.
	if node.name=="DescriptionLabel" and node is RichTextLabel and node.has_method("SetTextAutoSize") and g.render_card.is_valid():return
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
func turn_bottles(by,pages):
	v.bottle_page=posmod(v.bottle_page+by,pages)
	v.render()

func bar():
	var bar=scene("ui/top_bar")
	if not bar:return
	place(root,bar,0,0,1920,1080,.75)
	only(bar,["BgImage","LeftAlignedStuff","RightAlignedStuff"])
	var left=bar.get_node("LeftAlignedStuff")
	only(left,["TopBarHp"])
	label(left.get_node("TopBarHp/HpLabel"),"%d/%d"%[h.hp,g.maxhp()],24,"ff9385")
	var right=bar.get_node("RightAlignedStuff")
	only(right,["Map","Deck","PauseButton"])
	hide_all(right,["Map/Control/HotkeyIcon","Deck/HotkeyIcon","PauseButton/HotkeyIcon"])
	label(right.get_node("Deck/DeckCardCount"),s.deck.size(),22)
	var bag_label=caption("背包 %d / %d"%[g.occupied(),g.capacity()],258,7,137,45,16 if g.capacity()>=100 else 17)
	hot(hit("背包",254,4,145,54,v.go.bind("bag"),"查看战利品或使用药水"),bag_label)
	var ids=range(s.bag.size()).filter(func(i):return g.world.potions.has(s.bag[i]))
	var pages=maxi(1,ceili(ids.size()/8.))
	v.bottle_page=clampi(v.bottle_page,0,pages-1)
	for slot in mini(8,ids.size()-8*v.bottle_page):
		var i=ids[slot+8*v.bottle_page]
		var x=403+slot*43
		v.icon(s.bag[i],x,10,36)
		hot(hit("药水",x,7,42,43,v.act.bind("use",i) if s.stage=="battle" or (s.stage=="map" and s.bag[i].get_slice(":",0)=="blood_potion") else v.go.bind("bag"),g.item_title(s.bag[i])+"\n"+g.describe(s.bag[i])),root.get_child(-2))
	if pages>1:
		v.button("‹",749,11,32,35,turn_bottles.bind(-1,pages),4,19)
		caption("%d/%d"%[v.bottle_page+1,pages],781,7,56,44,15)
		v.button("›",837,11,32,35,turn_bottles.bind(1,pages),4,19)
	caption(g.region().title+"   ·   "+g.region().nodes[s.pos][0],875 if pages>1 else 750,6,200 if pages>1 else 260,47,15 if pages>1 else 17)
	var online=caption("%d 人远征"%net.roster.size() if net.live else "单人远征",1079,6,132,47,15,v.TEAL)
	hot(hit("联机",1079,6,132,47,v.go.bind("net")),online)
	hot(hit("地图",1230,0,74,60,v.go.bind("route") if s.stage in ["battle","event"] else v.go.bind("help"),"查看地图" if s.stage in ["battle","event"] else "玩法"),right.get_node("Map"))
	hot(hit("牌组",1304,0,69,60,v.go.bind("field_deck" if s.stage=="map" else "pile_deck"),"调整出战牌组" if s.stage=="map" else "查看出战牌组"),right.get_node("Deck"))
	hot(hit("设置",1373,0,65,60,v.go.bind("pause"),"远征菜单"),right.get_node("PauseButton"))
	var shown=9 if s.relics.size()>10 else s.relics.size()
	for i in shown:
		var key=s.relics[i]
		v.icon(key,21+i*57,72,39)
		var gear=hit("遗物",15+i*57,67,52,52,v.go.bind("relics"),g.item_title(key)+"  "+g.relic_tip(key))
		hot(gear,root.get_child(-2))
		v.gear_ui.attach(gear,key,i,s.relics)
		v.gear_ui.seal_badge(key,45+i*57,66)
		if g.rechargeable(key):v.gear_ui.flame(40+i*57,113,i,g.charges(key),true)
	var extra=21+shown*57
	if shown<s.relics.size():
		v.button("+%d"%(s.relics.size()-shown),extra-3,72,59,39,v.go.bind("relics"),3,15).name="MoreRelics"
		extra+=64
	if s.get("loan",""):
		v.icon(s.loan,extra,72,39)
		var blessing=hit("赐福",extra-6,67,52,52,v.go.bind("relics"),"出发赐福    "+g.item_title(s.loan)+"  "+g.relic_tip(s.loan))
		hot(blessing,root.get_child(-2))
		v.gear_ui.attach(blessing,s.loan,0,[s.loan])
		extra+=57
	v.keepsakes.strip(extra,69,46)
	if net.live:
		var rows=net.others()
		for j in rows.size():
			var m=rows[j]
			var zone=g.ally_place(m.pos) if m.pos>=0 else "营地"
			var label={"battle":"战斗中","assist":"增援中","loot":"搜刮","event":"事件"}.get(m.stage,"生命 "+str(m.hp) if m.pos>=0 else "整备")
			var status=v.squad.status_of(m)
			if status in ["连接不稳","同步地图中"]:label=status
			caption("%dP  "%(m.slot+1)+m.name.left(10)+"   ·   "+zone+"   ·   "+label,972,66+j*27,446,28,16,v.GOLD if status in ["连接不稳","同步地图中"] else v.TEAL)
	var msg=v.save_error if v.save_error else net.note if net.note else v.notice
	if msg:
		var y=153 if net.live else 123
		v.panel(315,y,810,42,"0d1928ee","915642",11)
		caption(msg,325,y+1,790,40,17,v.RED)

func event_effect(choice):
	var lines=[]
	var hp=choice.get("hp",0)
	if hp<0:lines.append("失去 [color=#ff9287]%d[/color] 点生命"%-hp)
	if choice.get("pay") is Dictionary:
		var costs=[]
		for id in choice.pay:
			if id in g.world.materials:costs.append("%s ×%s"%[g.world.materials[id].name,choice.pay[id]])
		if costs:lines.append("消耗背包中的[color=#ffb58b]"+"、".join(costs)+"[/color]")
	if hp>0:
		var gain=mini(hp,g.maxhp()-g.my().hp)
		lines.append("回复 [color=#95e697]%d[/color] 点生命"%gain if gain>0 else "生命已满")
	if choice.has("repair") and choice.repair is int:
		var slot=g.event_repair_slot()
		if slot<0:lines.append("为出战牌恢复 %d 点耐久"%choice.repair)
		else:
			var key=s.deck[slot]
			var restored=mini(choice.repair,g.durability(key)-g.uses(key))
			lines.append("为[color=#efc851]「%s」[/color]恢复 [color=#95e697]%d[/color] 点耐久"%[g.cname(key),restored])
	if choice.has("duel"):
		var drops={"friend_one":"训练假人弹簧","friend_two":"训练假人弹簧、构造体零件","friend_three":"训练假人弹簧、校准核心"}
		lines.append("开始战斗。可能获得[color=#efc851]"+drops[choice.duel]+"[/color]")
	if choice.has("relic"):lines.append("获得遗物 [color=#efc851]"+g.world.relics[choice.relic][0]+"[/color]（随机品阶）")
	if choice.has("local_relic"):lines.append("获得一件随机的[color=#efc851]"+choice.local_relic+"遗物[/color]（随机品阶）")
	if choice.has("potion"):lines.append("获得一瓶[color=#efc851]"+g.world.potions[choice.potion][0]+"[/color]")
	if choice.has("material"):lines.append("获得 [color=#efc851]%d[/color] 份%s"%[g.material_reward(choice.material,choice.count),g.world.materials[choice.material].name])
	if choice.has("mentor"):
		var mentor="铁甲战士" if choice.mentor=="战士" else "静默猎手" if choice.mentor=="猎人" else choice.mentor
		lines.append("从 3 张[color=#efc851]%s[/color]的牌中选择 1 张"%mentor)
	return "，".join(lines)+"。" if lines else "不取走任何东西。"

func event_choice(parent,choice,i,entering):
	var face=scene("events/event_option_button")
	if not face:return false
	var cell=Control.new()
	cell.custom_minimum_size=face.custom_minimum_size
	cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(cell)
	cell.add_child(face)
	hide_all(face,["RedFlash","BlueFlash","PlayerVoteContainer"])
	var desc=face.get_node("Text")
	var blocked=g.event_block(choice)
	desc.text="[color=#efc851][lb]%s[rb][/color]  "%choice.label+event_effect(choice)
	var b=Button.new()
	b.name="EventChoice"+str(i)
	b.clip_text=true
	b.focus_mode=Control.FOCUS_NONE
	b.self_modulate=Color.TRANSPARENT
	cell.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if blocked:
		desc.text+="  [color=#ff9287]（%s）[/color]"%blocked
		b.disabled=true
		face.modulate=Color(.74,.74,.74,.8)
	else:
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.pressed.connect(v.act.bind("event",i))
		v.sound_button(b)
		v.Motion.bind(b,face,1.03)
		var glow=face.get_node("Outline")
		b.mouse_entered.connect(func():glow.modulate=Color("efc851ce"))
		b.mouse_exited.connect(func():glow.modulate.a=0.)
	b.text=desc.get_parsed_text()
	if entering:
		cell.modulate.a=0.
		cell.create_tween().tween_property(cell,"modulate:a",1.,.18).set_delay(.14+.08*i)
	return true

func event_page(entering):
	var event=g.region().events[s.event_id]
	var layout=scene("events/default_event_layout")
	if not layout:return false
	place(root,layout,0,-29.25,1920,1080,.75)
	var art=layout.get_node("Portrait")
	EventArt.present(art,event.art)
	var box=layout.get_node("VBoxContainer")
	hide_all(box,["SharedEventLabel"])
	var title=box.get_node("Title")
	title.text=event.name
	title.modulate.a=1.
	var desc=box.get_node("EventDescription")
	desc.text=event.text
	desc.modulate.a=1.
	var options=box.get_node("OptionsContainer")
	for i in event.choices.size():
		if not event_choice(options,event.choices[i],i,entering):
			layout.hide()
			return false
	if entering:
		art.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(art,"scale",Vector2.ONE,.75)
	else:art.scale=Vector2.ONE
	bar()
	return true

func map_view(preview=false):
	var screen=scene("screens/map/map_screen")
	if not screen:return false
	place(root,screen,0,0,1440,810)
	screen.show()
	only(screen,["Backstop","TheMap"])
	var map=screen.get_node("TheMap")
	only(map,["MapBg"])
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
	bg.position.x=-187
	bg.size.x=1814
	var atlas=preload("res://SpireFrontier/demo/atlas.gd").new()
	atlas.attach(v,preview)
	if preview and v.inside_engine:
		v.panel(-1,-2,1442,62,"0e1e2ace","745946",0)
		caption("战斗中   ·   "+g.region().nodes[s.pos][0],340,6,760,46,21,v.GOLD)
		v.button("牌组与耐久",49,10,166,39,v.battle_wear,3,17).name="BattleDeck"
		v.button("收起地图   M",1233,10,145,39,v.close_chart,0,16)
	else:bar()
	atlas.controls()
	return true

func backdrop(layer):
	var point=s.get("assist",{}).get("to",s.get("pos",-1))
	var zone=g.Route.zone(s.get("layout",{}),point)
	if zone>=0 and not s.has("door") and g.Finale.boss_name(s.get("enemy",{}).get("id",""))=="":
		var local=v.biome_backdrop(s.map,zone)
		if local:
			local.size=Vector2(1440,810)
			layer.add_child(local)
			return
	if s.map in ["underdocks","wastes","astral","hive","dune","factory","ruins"]:
		var panel=TextureRect.new()
		panel.texture=v.texture(g.region().back)
		panel.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		panel.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		panel.size=Vector2(1440,810)
		panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
		layer.add_child(panel)
		return
	var bg=scene("backgrounds/overgrowth/overgrowth_background")
	if not bg:return
	place(layer,bg,720,405,0,0,.625)
	for i in 5:
		var slot=bg.get_node("Layer_0"+str(i))
		var piece=scene("backgrounds/overgrowth/layers/overgrowth_bg_0"+str(i)+"_a")
		if piece:slot.add_child(piece)
	var fg=scene("backgrounds/overgrowth/layers/overgrowth_fg_a")
	if fg:bg.get_node("Foreground").add_child(fg)

func creature(layer,id,x,y,high,partner=false):
	if id=="wanderer":
		var hero=v.texture("res://SpireFrontier/demo/wanderer.tscn").instantiate()
		hero.configure(high,partner)
		hero.position=Vector2(x,y)
		layer.add_child(hero)
		return hero
	if g.world.wildlife.has(id):
		var actor=v.texture("res://SpireFrontier/demo/wild_actor.tscn").instantiate()
		actor.configure(id,minf(high,g.world.wildlife[id].size*.76))
		actor.position=Vector2(x,y)
		layer.add_child(actor)
		return actor
	if not ClassDB.class_exists("SpineSprite"):return
	var visual=scene("creature_visuals/"+id)
	if not visual:return
	hide_all(visual,["Visuals/Beam","DeathParticles"])
	var bounds=visual.get_node_or_null("Bounds")
	var scale=minf(1.,high/maxf(1.,bounds.size.y)) if bounds else .7
	place(layer,visual,x,y,0,0,scale)
	var body=visual.get_node_or_null("Visuals")
	if body and body.has_method("get_animation_state"):
		var data=body.get_skeleton_data_res()
		var anim=body.get_animation_state()
		if data and anim:
			for track in ["idle_loop","idle","Idle","idle_1_loop"]:
				if data.find_animation(track):
					anim.set_animation(track,true,0)
					break

	return visual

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

func class_energy(preview,pool):
	if preview.has("energyPath"):
		var texture=v.texture(preview.energyPath)
		if texture:return texture
	var name=pool[1]
	if name=="watcher":
		var watcher_orb=v.texture("res://images/watcher/card_purple_orb.png")
		if watcher_orb:return watcher_orb
	var orb=v.texture(CARD+"energy_"+name+".tres")
	if not orb:orb=v.texture("res://images/packed/energy_icons/energy_"+name+".png")
	return orb if orb else v.texture(CARD+"energy_colorless.tres")

func card_face(par,k,fee,seal_spent=false):
	var piece=scene("cards/card")
	var c=g.card(k)
	var preview=g.native_text(k)
	var type={"攻击":"attack","技能":"skill","能力":"power"}[c.kind]
	var face=piece.get_node("CardContainer")
	var pool=POOLS.get(c.who,POOLS["战士"])
	var custom=c.who in ["游荡者","怪物"]
	var pigment
	if custom:
		pigment=ShaderMaterial.new()
		pigment.shader=preload("res://SpireFrontier/demo/origin.gdshader")
		pigment.set_shader_parameter("beast",c.get("frame",c.who)=="怪物")
	else:
		pigment=v.texture(preview.get("framePath",FRAME_DIR+"card_frame_"+pool[0]+"_mat.tres"))
		if not pigment:pigment=v.texture(FRAME_DIR+"card_frame_colorless_mat.tres")
	var tint=MYTHIC if c.tier==3 else v.texture(BANNER_DIR+"card_banner_"+BANNERS[c.tier]+"_mat.tres")
	hide_all(face,["Enchantment","Highlight","Lock","EnchantmentVfxOverride","CardSparkles",
		"AncientBanner","AncientBorder","AncientTextBg","PortraitCanvasGroup/AncientPortrait"])
	var frame=face.get_node("Frame")
	frame.texture=v.texture(CARD+"card_frame_"+type+"_s.tres")
	frame.show()
	frame.material=pigment
	frame.modulate=Color.WHITE
	frame.self_modulate=Color.WHITE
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
	var banner=face.get_node("TitleBanner")
	banner.show()
	banner.texture=v.texture(CARD+"card_banner.tres")
	for trim in [border,banner,face.get_node("TypePlaque")]:
		trim.material=tint
		trim.modulate=Color.WHITE
		trim.self_modulate=Color.WHITE
	var energy=face.get_node("EnergyIcon")
	energy.visible=c.id!="WatcherDeusExMachina" and str(fee)!="-1"
	energy.texture=class_energy(preview,pool)
	energy.material=pigment if custom else null
	var energy_label=label(energy.get_node("EnergyLabel"),fee,32,"fff6e2",16)
	energy_label.add_theme_color_override("font_outline_color",Color("271c17") if custom else preview.get("energyOutline",Color(pool[2])))
	var star=face.get_node("StarIcon")
	var price=g.star_price(k,preview)
	star.visible=not price.is_empty()
	if star.visible:
		var star_label=label(star.get_node("StarLabel"),price,22,"fff6e2",12)
		star_label.add_theme_color_override("font_outline_color",Color("175561dc"))
	label(face.get_node("TitleLabel"),g.cname(k),26 if c.name.length()<7 else 21,"92ff8f" if k.ends_with("+") else "fff7e2")
	label(face.get_node("TypePlaque/TypeLabel"),c.kind,18,"31231a",0)
	var desc=face.get_node("DescriptionLabel")
	var seal=g.Bonds.note(g,k)
	if seal and seal_spent:seal+="（本场已触发）"
	if not preview.is_empty() and desc.has_method("SetTextAutoSize"):
		desc.call("SetTextAutoSize","[center]"+preview.rich+("\n[color=#8fe5dc]"+seal+"[/color]" if seal else "")+"[/center]")
	else:
		desc.bbcode_enabled=true
		desc.scroll_active=false
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_color_override("default_color",Color("fff8ed"))
		desc.add_theme_constant_override("outline_size",3)
		desc.add_theme_color_override("font_outline_color",Color("2c201b"))
		var text=g.effect_text(k).replace("   ","　").trim_suffix("　能力") if preview.is_empty() else preview.plain
		if seal:text+="\n[color=#8fe5dc]"+seal+"[/color]"
		if preview.is_empty() and g.has_keyword(k,g.HEARTH):text+="\n[color=#ffce73]归火[/color]"
		desc.add_theme_font_size_override("normal_font_size",18 if text.length()>52 else 20 if text.length()>37 else 23)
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

func tint_attack(icon,element):
	if element=="":return
	icon.material=ShaderMaterial.new()
	icon.material.shader=preload("res://SpireFrontier/demo/element.gdshader")
	icon.material.set_shader_parameter("toxin",element=="poison")
	icon.material.set_shader_parameter("water",element=="water")
	icon.material.set_shader_parameter("shadow",element=="dark")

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
	creature(heroes,"wanderer",hero_x,430,218)
	if team:
		creature(heroes,"wanderer",523,421,190,true)
		health(523,453,net.ally.get("name","队友"),net.ally.hp,net.ally.max,0,"已结束" if net.ally.done else "行动中")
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
	var orb_ink=ShaderMaterial.new()
	orb_ink.shader=preload("res://SpireFrontier/demo/origin.gdshader")
	for gem in energy.find_children("*","TextureRect",true,false):gem.material=orb_ink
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
	if h.get("wet",0):buffs.append("潮湿 "+str(h.wet))
	if h.get("blind",0):buffs.append("视野受限 "+str(h.blind))
	if h.get("poison",0):buffs.append("中毒 "+str(h.poison))
	if h.str+h.temp:status_icon("strength",h.str+h.temp,hero_x-125,484)
	if h.dex+h.tempdex:status_icon("dexterity",h.dex+h.tempdex,hero_x+87,484)
	for key in h.powers:
		if h.powers[key]>0:buffs.append(key+" "+str(h.powers[key]))
	health(hero_x,453,"游荡者",h.hp,g.maxhp(),h.block,"   ".join(buffs))
	var stat=0
	for st in [["poison","中毒"],["weak","虚弱"],["vuln","易伤"],["str","力量"]]:
		if e[st[0]]:
			status_icon({"vuln":"vulnerable","str":"strength"}.get(st[0],st[0]),e[st[0]],foe-77+stat*45,483)
			stat+=1
	health(foe,453,e.name,e.hp,e.max,e.get("block",0),"")
	var intent=scene("combat/intent")
	place(root,intent,foe-30,110,64,64,.93)
	hide_all(intent,["IntentHolder/IntentParticle"])
	var icon=intent.get_node("IntentHolder/Intent")
	icon.texture=v.texture("res://images/packed/intents/attack/intent_attack_"+str(clampi(1+int(g.incoming()/6),1,5))+".png")
	icon.scale=Vector2.ONE*.63
	var move=g.current_move()
	tint_attack(icon,move.get("element",""))
	var label=str(g.incoming())
	if move.get("hits",1)>1:label+="×"+str(move.hits)
	if move and not move.get("damage",0):
		icon.visible=false
		label=move.name
	caption(label,foe-90,145,180,37,22)
	if v.save_error=="" and net.note=="" and v.notice=="":caption("第 "+str(e.turn)+" 回合",806,76,155,48,21)
	bar()
	fan(holder)
	return true

# If the local engine room could not start, the fallback still shows
# individual hits. Keep the labels alive across hand redraws.
func support_hits(f):
	if f.impacts.is_empty():return
	if v.impact_fight!=f.key:
		v.impact_fight=f.key
		v.impact_seq=0
	var places={}
	for i in f.team.size():
		places[f.team[i].id]=Vector2(108+(i%3)*187 if f.team.size()>=3 else 160+i*264,268-floori(i/3.)*157)
	for i in f.foes.size():
		places[f.foes[i].id]=Vector2(973+(i-(f.foes.size()-1)*.5)*minf(267.,760./maxi(1,f.foes.size())),270-(i%2)*67)
	for impact in f.impacts:
		if impact.seq<=v.impact_seq:continue
		v.impact_seq=impact.seq
		if not places.has(impact.target):continue
		var at=places[impact.target]
		var label=caption("格挡" if impact.blocked else str(impact.damage),at.x-66+(impact.seq%3-1)*27,at.y,132,62,34,"a4e5ff" if impact.blocked else "ffcf9f")
		label.reparent(v.field,false)
		label.z_index=31
		var tween=label.create_tween()
		tween.tween_property(label,"position:y",at.y-83,0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(label,"modulate:a",0.,0.43).set_delay(.42)
		tween.tween_callback(label.queue_free)

func support_view():
	backdrop(root)
	var f=net.frame
	if f.is_empty() or f.get("key")!=s.assist.key:
		creature(root,"wanderer",702,458,226)
		caption("赶往战场",380,488,680,58,32)
		caption("下个玩家回合加入",380,550,680,44,21)
		return
	support_hits(f)
	var active=f.active
	caption("第 %d 回合    ·    "%f.round+("敌方行动" if f.enemy else "等待同伴" if f.done else "协同作战"),381,29,678,48,24)
	for i in f.team.size():
		var member=f.team[i]
		var npc=member.get("escort",false)
		var x=108+(i%3)*187 if f.team.size()>=3 else 160+i*264
		var y=418-floori(i/3.)*157
		var hero=creature(root,"ironclad" if npc else "wanderer",x,y,101 if f.team.size()>3 else 168,i!=1)
		var token="%s/%d"%[f.key,member.get("seq",0)]
		if member.get("seq",0)>0 and v.last_hero_motion.get(i,"")!=token:
			v.last_hero_motion[i]=token
			hero.perform(member.motion)
		health(x,y+41,v.display_name_of(member.get("story","同行者")) if npc else v.party_label(member.get("seat",0)),member.hp,member.max,member.block,"已结束" if member.done else member.powers)
	if not f.foes.any(func(e):return e.id==v.aim and e.valid):
		v.aim=-1
		for enemy in f.foes:
			if enemy.valid:
				v.aim=enemy.id
				break
	for i in f.foes.size():
		var enemy=f.foes[i]
		var x=973+(i-(f.foes.size()-1)*.5)*minf(267.,760./maxi(1,f.foes.size()))
		var y=420-(i%2)*67
		var id=enemy.name if enemy.name.is_valid_ascii_identifier() else "fallback"
		var actor=creature(root,id,x,y,185)
		var element=enemy.get("element","")
		if actor and enemy.get("seq",0)>0:
			var token="%s/%d/%d"%[f.key,enemy.id,enemy.seq]
			if token!=v.last_foe_motion:
				v.last_foe_motion=token
				actor.perform(enemy.motion,enemy.motionElement)
		if element!="":
			var sword=Sprite2D.new()
			sword.texture=v.texture("res://images/packed/intents/attack/intent_attack_2.png")
			sword.scale=Vector2.ONE*.42
			sword.position=Vector2(x-80,y-230)
			root.add_child(sword)
			tint_attack(sword,element)
		var title=enemy.title
		caption(enemy.intent,x-105,y-246,210,34,19,"76acff" if element=="water" else "d695ff" if element=="dark" else "72eaff" if element=="wind" else "c1ff74" if element=="poison" else "fcd091")
		if v.aim==enemy.id:title="◆  "+title
		health(x,y+42,title,enemy.hp,enemy.max,enemy.block,enemy.powers)
		if enemy.valid:
			var b=hit(title,x-92,y-182,184,256,focus_foe.bind(enemy.id))
			b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var picking=not f.pick.is_empty()
	var options=f.pick if picking else f.hand
	if picking:
		caption("选择卡牌   %d / %d"%[f.count,f.max],466,98,508,42,22)
		v.pager(options.size(),9,1060,42)
	else:v.page=0
	var start=v.page*9
	var amount=mini(9,options.size()-start) if picking else options.size()
	var spacing=minf(161.,930./maxi(1,amount-1))
	for i in amount:
		var card=options[start+i]
		var x=720+(i-(amount-1)*.5)*spacing
		var play=net.send_order.bind("choose" if picking else "play",card.id,v.aim)
		var allowed=picking or (card.playable and (not card.aim or v.aim>=0))
		if g.valid_card(card.key):
			var piece=card_face(root,card.key,str(card.fee),card.get("sealSpent",false))
			piece.position=Vector2(x,658)
			piece.scale=Vector2.ONE*.58
			if picking and card.chosen:piece.position.y-=34
			if not allowed:piece.modulate=Color(.66,.64,.63)
			var b=hit(g.cname(card.key),x-spacing*.5,543,spacing,237,play,g.describe(card.key)+("（本场已触发）" if card.get("sealSpent",false) else ""))
			b.disabled=not allowed
			v.Motion.bind(b,piece,1.14)
			b.mouse_entered.connect(func():
				if is_instance_valid(piece):piece.z_index=2)
			b.mouse_exited.connect(func():
				if is_instance_valid(piece):piece.z_index=0)
		else:
			v.button(card.title+"  "+str(card.fee),x-spacing*.5,600,spacing,90,play,1 if picking and card.chosen else 0,15).disabled=not allowed
	var pages=maxi(1,ceili(f.potions.size()/8.))
	v.bottle_page=clampi(v.bottle_page,0,pages-1)
	if pages>1:
		v.button("‹",402,35,36,37,turn_bottles.bind(-1,pages),4,19)
		caption("%d/%d"%[v.bottle_page+1,pages],438,34,58,40,16)
		v.button("›",496,35,36,37,turn_bottles.bind(1,pages),4,19)
	for i in mini(8,f.potions.size()-v.bottle_page*8):
		var p=f.potions[i+v.bottle_page*8]
		var k=s.bag[p.id]
		v.icon(k,21+i*47,31,43)
		var b=hit(k,20+i*47,26,46,51,net.send_order.bind("potion",p.id,v.aim),g.world.potions[k][0])
		b.disabled=not active or picking or (p.aim and v.aim<0)
	var slots=range(s.relics.size()).filter(func(i):return v.gear_ui.tray_item(s.relics[i]))
	var previous=v.begin_scroll("active_gear",37,86,614,68,ceili(slots.size()/10.)*64) if slots.size()>10 else null
	for j in slots.size():
		var i=slots[j]
		var k=s.relics[i]
		var x=8+57*(j%10)+(0 if previous else 37)
		var y=2+64*int(j/10)+(0 if previous else 86)
		v.icon(k,x+4,y+4,46)
		v.gear_ui.seal_badge(k,x+34,y)
		support_relic(i,x,y,f)
	if previous:v.book=previous
	v.keepsakes.strip(880,27,50)
	caption("能量   %d"%f.energy,12,573,178,62,26)
	caption("抽牌 %d   弃牌 %d"%[f.draw,f.discard],6,648,191,36,17)
	if picking:v.button("确认选择",1248,598,167,58,net.send_order.bind("choose"),1,21).disabled=f.count<f.min
	else:v.button("结束回合",1248,598,167,58,net.send_order.bind("end"),1,21).disabled=not active

func support_relic(i,x,y,f):
	var k=s.relics[i]
	var ui=v.gear_ui
	var passive=not ui.can_activate(k)
	var click=ui.inspect_slot.bind(i,s.relics,true) if passive else net.send_order.bind("relic",i,-1)
	var b=hit(k,x,y,54,54,click,g.item_title(k)+"\n"+ui.details(k,i))
	b.mouse_filter=Control.MOUSE_FILTER_PASS
	ui.attach(b,k,i,s.relics,true)
	if passive:
		b.disabled=not v.inspect_relic.is_valid()
		return b
	var left=ui.charges_left(k,i,f)
	var locked=ui.slot_locked(i,f)
	var empty=left==0 if left>=0 else locked
	b.disabled=not net.live or not f.active or f.ack!=net.last_order or not f.pick.is_empty() or locked or empty
	if empty:v.panel(x,y,54,54,"121621bc","252525")
	if left>=0 or not b.disabled:ui.flame(x+27,y+50,i,left)
	return b

func focus_foe(id):
	v.aim=id
	v.render()

# Keep the game's reward screen and buttons, but the expedition owns
# material stacks, full-bag remainders and the return route.
func rewards():
	var screen=scene("screens/rewards_screen")
	if not screen:return false
	place(root,screen,0,0,1920,1080,.75)
	var window=screen.get_node("Rewards")
	place_window(window,Vector2(720,388)/.75,1.14)
	window.show()
	window.modulate=Color.WHITE
	hide_all(window,["Scrollbar","RewardContainerMask/RewardsContainer"])
	var heading=window.get_node("Background/Banner/HeaderLabel")
	label(heading,"战斗奖励" if g.region().nodes[s.pos][3] in g.BATTLES else "搜刮所得",36)
	var next=screen.get_node("ProceedButton")
	place_window(next,Vector2(1540,773),1.)
	next.show()
	next.modulate=Color.WHITE
	hide_all(next,["HotkeyIcon","Image/Outline"])
	var back="返回地图" if g.at_cache() else "交谈" if s.quest=="talk" else "继续"
	label(next.get_node("Image/Label"),back,31)
	v.Motion.bind(hit(back,1155,580,209,85,v.act.bind("pass")),next,1.07)
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_theme_constant_override("scrollbar_width",8)
	v.put(scroll,528,248,384,355)
	var rows=Control.new()
	rows.custom_minimum_size=Vector2(350,maxi(335,s.floor.size()*81))
	scroll.add_child(rows)
	var previous=v.book
	v.book=rows
	for i in s.floor.size():
		var k=s.floor[i]
		var row=scene("rewards/reward_button")
		place(rows,row,14,5+i*81,402,86,.86)
		hide_all(row,["SelectionReticle","LabelContainer"])
		var ok=g.fits(k)
		v.book=row
		v.icon(k,19,15,56)
		var tone=CARD_COLORS[3] if g.is_card(k) and g.grade(k)==3 else v.IVORY
		var text=caption(g.item_title(k),91,6,296,74,22,tone if ok else v.DIM)
		text.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		v.book=rows
		var b=hit(g.item_title(k),14,5+i*81,345,73,v.act.bind("take",i),g.describe(k) if ok else "背包空间不足")
		b.disabled=not ok
		if g.is_relic(k):v.gear_ui.attach(b,k,0,[k])
		b.mouse_filter=Control.MOUSE_FILTER_PASS
		if not ok:row.modulate=Color("978c87")
		else:
			v.Motion.bind(b,row,1.035)
			b.mouse_entered.connect(row.get_node("SelectionReticle").show)
			b.mouse_exited.connect(row.get_node("SelectionReticle").hide)
	v.book=previous
	if s.floor.is_empty():caption("已收齐",563,362,314,61,22,v.GOLD)
	return true

func place_window(n,at,factor):
	var original=n.size
	n.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	n.size=original
	n.pivot_offset=Vector2.ZERO
	n.scale=Vector2.ONE*factor
	n.position=at-original*factor*.5 if n.name=="Rewards" else at
