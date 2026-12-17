extends Control
const Grid=preload("res://SpireFrontier/demo/pack.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
var v
var g
var base=false
var ground=false
var cell=84
var origin=Vector2.ZERO
var area=Rect2()
var slots=[]
var grab=null
var ghost
var hovered=null
var pressed=Vector2.ZERO
var pointer=Vector2.ZERO
var offset=Vector2.ZERO
var moving=false
var turn=false
var highlight
var detail
var info_name
var info_text
var info_size
var hint
var controls
var info_icon
var selected=null
var prompt=false
var serial=0
var stage=""
var last_slot=-1

func dragging():return grab!=null
func attach(view):
	v=view
	g=v.g
	base=g.s.stage=="camp"
	ground=g.s.stage=="loot"
	serial=g.s.serial
	stage=g.s.stage
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(self,0,0,1440,810)
	v.title("行囊与装备" if base else "搜刮战利品" if ground else "远征背包","拖动物品摆放。拖动时按 R 或右键旋转卡牌，Esc 取消。绿色可以放置，红色表示冲突。")
	v.button("自动整理",1168,105,192,49,v.act.bind("tidy"),3)
	v.panel(47,195,366,434,"101f2bf2","5f796f",13)
	v.panel(428,195,582,434,"112633f5","94754e",13)
	v.panel(1025,195,367,434,"11252ff7","566c73",13)
	v.tx("地面物品" if ground else "已装备遗物",71,204,205,39,22,v.GOLD)
	v.tx("随身格位",454,204,172,39,22,v.GOLD)
	v.tx("%d / %d 格"%[g.occupied(),g.capacity()],780,204,199,39,19,v.TEAL,2)
	v.image("res://images/relics/bag_of_preparation.png",675,197,55,50)
	cell=mini(87,int(366/g.rows()))
	origin=Vector2(719-cell*3,432-int(g.rows()*cell*.5))
	area=Rect2(origin,Vector2(cell*6,cell*g.rows()))
	for j in g.rows():
		for i in Grid.COLS:
			var p=origin+Vector2(i,j)*cell
			v.panel(p.x+2,p.y+2,cell-4,cell-4,"0c1922" if (j+i)%2 else "10202a","385060",6)
			v.tx("·",p.x,p.y,cell,cell,22,"4c6971",1)
	for i in g.contents().size():
		var k=g.contents()[i]
		var r=Grid.rect(g,k,g.s.slots[i])
		var bounds=Rect2(origin+Vector2(r.position)*cell,Vector2(r.size)*cell)
		add_item(k,i,"bag",bounds,g.s.slots[i]%2==1)
	if ground:
		var total=g.s.floor.size()
		var pages=maxi(1,ceili(total/4.))
		v.pack_page=clampi(v.pack_page,0,pages-1)
		if pages>1:
			v.button("‹",264,202,46,39,turn_page.bind(-1)).disabled=v.pack_page==0
			v.button("›",333,202,46,39,turn_page.bind(1)).disabled=v.pack_page==pages-1
		else:v.tx("%d 件"%total,280,202,105,39,17,v.DIM,2)
		for j in 4:
			var idx=v.pack_page*4+j
			if idx>=total:break
			add_item(g.s.floor[idx],idx,"floor",Rect2(62,253+90*j,336,85))
		if total==0:v.tx("已搜空",76,335,308,114,23,v.DIM,1)
		v.button("继续探索" if not total else "留下其余物品并离开",1035,657,350,57,v.act.bind("pass"),1,21)
	else:
		for i in g.s.relics.size():
			add_item(g.s.relics[i],i,"relic",Rect2(62+i%2*168,250+90*int(i/2),164,86))
		v.button("返回营地" if base else "继续远征",1035,657,350,57,v.go.bind(""),1,21)
	v.tx("装备在背包之外生效。可在出发前移动药水。" if base else "本次收集    矿石 %d      草药 %d      精华 %d"%g.s.goods,66,645,847,42,18,v.TEAL)
	hint=v.tx("把战利品拖进格子，或把背包物品拖回地面。" if ground else "点选物品查看用途，拖动可以重新摆放。",66,683,931,43,18,v.IVORY)
	highlight=v.panel(0,0,2,2)
	highlight.hide()
	info_name=v.tx("",1037,210,342,52,21,v.GOLD,1)
	info_icon=Motion.sprite(v.book,null,Vector2(1208,327),Vector2(164,124))
	info_size=v.tx("",1044,396,328,38,18,v.TEAL,1)
	info_text=v.tx("",1048,430,320,96,17,v.IVORY,1,true)
	controls=Control.new()
	controls.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(controls,0,0,1440,810)
	for e in slots:
		if e.source=="bag" and e.idx==v.focus_item:selected=e
	if not selected:
		for e in slots:
			if e.source=="floor" or (e.source=="bag" and not selected):selected=e
			if e.source=="floor":break
	if selected:inspect_item(selected)
	else:
		info_name.text="物品详情"
		info_text.text="将鼠标移到物品上查看。"

func turn_page(n):
	v.pack_page+=n
	v.render()

func art(k):
	if g.world.potions.has(k):return v.texture("res://images/atlases/potion_atlas.sprites/"+k+".tres")
	if g.is_card(k):
		var d=g.card(k)
		return v.texture(g.card_art(k))
	var name=k.get_slice(":",0)
	var res=v.texture("res://images/relics/"+name+".png")
	return res if res else v.texture("res://images/atlases/relic_atlas.sprites/"+name+".tres")

func tint(k):
	return Color(v.TEAL if g.world.potions.has(k) else v.C[g.grade(k)])

func tile(k,rect,mode,flipped=false):
	var old=v.book
	var node=Control.new()
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(node,rect.position.x,rect.position.y,rect.size.x,rect.size.y)
	node.pivot_offset=rect.size*.5
	v.book=node
	var w=rect.size.x
	var h=rect.size.y
	var shade=tint(k)
	var bg=Color("112334").lerp(shade,.16 if mode=="bag" else .07)
	var pl=v.panel(3,3,w-6,h-6,bg,shade.darkened(.23),7)
	pl.get_theme_stylebox("panel").set_border_width_all(2)
	var sz=rect.size-Vector2(16,16)
	var center=rect.size*.5
	if mode=="floor":
		sz=Vector2(67,67)
		center=Vector2(45,43)
		v.tx(g.item_title(k),91,8,230,35,17,shade)
		var dims=Grid.shape(g,k)
		v.tx("%d × %d 格     拖入背包"%[dims.x,dims.y],91,40,230,32,16,v.DIM)
	elif mode=="relic":
		sz=Vector2(49,49)
		center.y-=10
		v.tx(g.relic(k)[0],4,54,w-8,26,14,shade,1)
	elif g.is_card(k):
		var a=sz.x
		var b=sz.y
		if flipped:
			a=sz.y
			b=sz.x
		var wrap=Control.new()
		wrap.mouse_filter=Control.MOUSE_FILTER_IGNORE
		v.put(wrap,center.x-a*.5,center.y-b*.5,a,b)
		wrap.pivot_offset=Vector2(a,b)*.5
		if flipped:
			wrap.pivot_offset=Vector2.ZERO
			wrap.position=Vector2(8,8)
			var swap=a
			a=b
			b=swap
			wrap.size=Vector2(a,b)
		v.book=wrap
		var sprite=Motion.sprite(wrap,art(k),Vector2(a*.5,b*.38),Vector2(a,b*.7))
		sprite.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		sprite.clip_contents=true
		v.tx(g.cname(k),-2,b*.73,a+4,b*.27,clampi(int(a*.19),11,16),shade,1)
		v.book=old
		return node
	else:
		sz*=.92
	if not g.world.potions.has(k) and not g.is_card(k):
		var glow=v.Halo.new()
		glow.tier=g.grade(k)
		var span=minf(sz.x,sz.y)*.89
		v.put(glow,center.x-span*.5,center.y-span*.5,span,span)
	Motion.sprite(node,art(k),center,sz*.85)
	v.book=old
	return node

func add_item(k,idx,source,r,flip=false):
	var n=tile(k,r,source,flip)
	n.mouse_filter=Control.MOUSE_FILTER_STOP
	n.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if source=="relic" else Control.CURSOR_DRAG
	if source=="bag" and v.focus_item==idx:
		n.scale=Vector2.ONE*.91
		var settle=n.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		settle.tween_property(n,"scale",Vector2.ONE,.16)
	slots.append({"node":n,"rect":r,"idx":idx,"source":source,"key":k,"rot":flip})

func inspect_item(e):
	if not e:return
	info_name.text=g.item_title(e.key)
	info_name.add_theme_color_override("font_color",tint(e.key))
	info_icon.texture=art(e.key)
	info_text.text=g.describe(e.key)+("   ·   "+g.label_wear(e.key) if g.is_card(e.key) else "")
	var shape=Grid.shape(g,e.key,e.rot)
	info_size.text="已装备 · 不占格" if e.source=="relic" else "%d × %d 格     %s"%[shape.x,shape.y,"地面" if e.source=="floor" else "背包"]
	for n in controls.get_children():n.hide();n.queue_free()
	var old=v.book
	v.book=controls
	if e.source=="bag":
		if base:
			v.button("分解为 1 草药",1075,554,266,46,request.bind("unbrew",e),2)
		else:
			if g.world.potions.has(e.key):
				var b=v.button("使用",1044,553,146,48,request.bind("use",e),3)
				b.disabled=g.s.stage!="battle" and e.key!="blood_potion"
				if b.disabled:b.tooltip_text="仅限战斗使用"
			var label="出发牌" if "@" in e.key else "放回地面" if ground else "确认丢弃" if prompt else "丢弃"
			v.button(label,1210,553,156,48,request.bind("unpack" if ground else "drop",e),2).disabled="@" in e.key
	else:
		v.tx("拖入背包，撤离后带回" if e.source=="floor" else "远征时自动生效",1045,553,326,48,17,v.DIM,1)
	v.book=old

func request(op,e):
	if op=="drop" and not prompt:
		prompt=true
		inspect_item(e)
		hint.text="再次点击确认，丢弃后无法恢复。"
		return
	v.focus_item=-1
	v.act(op,e.idx)

func over(p):
	for e in slots:
		if e.rect.has_point(p):return e
	return null

func hover(e):
	if hovered==e:return
	if hovered:
		hovered.node.modulate=Color.WHITE
		hovered.node.scale=Vector2.ONE
		hovered.node.z_index=0
	hovered=e
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if e else Control.CURSOR_ARROW
	if e:
		prompt=false
		e.node.modulate=Color(1.24,1.22,1.18)
		e.node.scale=Vector2.ONE*1.045
		e.node.z_index=1
		v.sfx("hover")
		selected=e
		inspect_item(e)

func start_drag():
	moving=true
	grab.node.modulate=Color(1,1,1,.29)
	grab.node.scale=Vector2.ONE
	grab.node.z_index=0
	var dims=Vector2(Grid.shape(g,grab.key,turn))*cell
	if ghost:ghost.queue_free()
	ghost=tile(grab.key,Rect2(Vector2.ZERO,dims),"bag",turn)
	ghost.z_index=16
	ghost.modulate.a=.88
	ghost.rotation=-.035
	last_slot=-1
	update_drag()

func update_drag():
	ghost.position=pointer-offset
	highlight.hide()
	last_slot=-1
	if ground and grab.source=="bag" and Rect2(48,195,365,433).has_point(pointer):
		hint.text="松开放回地面，离开地点后无法取回。"
		return
	var xy=Vector2i(((pointer-offset-origin)/cell).round())
	var slot=(xy.y*Grid.COLS+xy.x)*2+int(turn)
	var valid=area.has_point(pointer) and xy.x>=0 and xy.x<Grid.COLS and xy.y>=0 and xy.y<g.rows()
	var skip=grab.idx if grab.source=="bag" else -1
	valid=valid and Grid.fits(g,g.contents(),g.s.slots,grab.key,slot,skip)
	if valid:last_slot=slot
	var color=Color("72f6b1" if valid else "ff705e")
	if area.has_point(pointer):
		highlight.position=origin+Vector2(xy)*cell
		highlight.size=ghost.size
		highlight.add_theme_stylebox_override("panel",v.box(Color(color,.37),color,7))
		highlight.get_theme_stylebox("panel").set_border_width_all(3)
		highlight.z_index=17
		highlight.show()
	hint.text="松开鼠标放置  ·  R 或右键旋转卡牌" if valid else "不能放在这里，请检查边界和重叠。"

func release(cancel=false):
	var e=grab
	grab=null
	highlight.hide()
	if not moving or cancel:
		moving=false
		if ghost:ghost.queue_free()
		ghost=null
		e.node.modulate=Color.WHITE
		hint.text="已取消摆放" if cancel else "拖动可以重新摆放。"
		return
	moving=false
	ghost.queue_free()
	ghost=null
	e.node.modulate=Color.WHITE
	if serial!=g.s.serial or stage!=g.s.stage:
		v.render()
		return
	if ground and e.source=="bag" and Rect2(48,195,365,433).has_point(pointer):
		request("unpack",e)
	elif last_slot>=0:
		v.focus_item=g.contents().size() if e.source=="floor" else e.idx
		v.act("stow" if e.source=="floor" else "pack",e.idx*1000+last_slot)
	else:
		hint.text="位置无效，物品已回到原处。"
		Motion.burst(v,e.rect.get_center(),Color(v.RED),5)
		var t=e.node.create_tween()
		for dx in [-6,5,-2,0]:t.tween_property(e.node,"position:x",e.rect.position.x+dx,.055)

func handle(ev):
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if grab and ev.keycode==KEY_ESCAPE:
			release(true)
			return true
		if grab and ev.keycode==KEY_R:
			rotate_grab()
			return true
	if not (ev is InputEventMouseMotion or ev is InputEventMouseButton):return false
	pointer=v.book.get_global_transform_with_canvas().affine_inverse()*ev.position
	if ev is InputEventMouseMotion:
		if not grab:
			hover(over(pointer))
			return false
		if not moving and pointer.distance_to(pressed)>5:start_drag()
		if moving:update_drag()
		return true
	if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed and grab:
		rotate_grab()
		return true
	if ev.button_index!=MOUSE_BUTTON_LEFT:return false
	if ev.pressed:
		if grab:release(true)
		var e=over(pointer)
		if e==null:return false
		hover(e)
		if e.source=="relic" or v.net.pending>v.net.now():return true
		v.sfx("click")
		pressed=pointer
		grab=e
		turn=e.rot
		offset=pointer-e.rect.position if e.source=="bag" else Vector2(Grid.shape(g,e.key,turn))*cell*.5
		return true
	if grab:
		if not moving and pointer.distance_to(pressed)>5:start_drag()
		if moving:update_drag()
		release()
		return true
	return false

func rotate_grab():
	if not g.is_card(grab.key):return
	turn=not turn
	offset=Vector2(offset.y,offset.x)
	start_drag()
	v.sfx("click")
