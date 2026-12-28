extends RefCounted
# A separate overlay keeps the previous camp page, stock scroll position,
# battle target and shared loot UI intact. Only camp may change the loadout.
var v
var g
var surface
var stage=""
var chosen=""
var catalog=[]
var art={}
var scroller

func _init(view):
	v=view
	g=view.g

func active():
	return is_instance_valid(surface) and surface.visible

func close():
	if is_instance_valid(surface):
		surface.hide()
		surface.queue_free()
	surface=null

func sync():
	if not active():return
	if stage!=g.s.stage:close()
	else:surface.move_to_front()

func icon(id,x,y,sz):
	if not art.has(id):
		var index=g.world.bonds[id].icon
		var path="res://SpireFrontier/demo/art/keepsakes/page%d.png"%int(index/9)
		var sheet=v.texture(path)
		if not sheet and FileAccess.file_exists(path):
			# Also allow unimported source assets in an independent preview.
			var img=Image.load_from_file(path)
			if img and not img.is_empty():
				img.generate_mipmaps()
				sheet=ImageTexture.create_from_image(img)
				v.tex_cache[path]=sheet
		if not sheet:return
		var cell=sheet.get_size()/3.
		var region=AtlasTexture.new()
		region.atlas=sheet
		region.region=Rect2(cell*Vector2(index%3,int(index%9/3)),cell).grow(-4.)
		region.filter_clip=true
		art[id]=region
	var image=v.Motion.sprite(v.book,art[id],Vector2(x+sz*.5,y+sz*.5),Vector2.ONE*sz)
	image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return image

func hint(id):
	var row=g.world.bonds[id]
	return v.display_name_of("%s  ·  %s  声望 %d 级\n%s\n点击查看信物详情"%[row.name,row.owner,g.Chronicle.level(g.s,row.owner),g.Bonds.text(g,id)])

func worn_text():
	var names=[]
	for id in g.Bonds.worn(g.s):names.append(g.world.bonds[id].name)
	return v.display_name_of("已佩戴  "+"、".join(names) if names else "在营地佩戴信物，每场战斗自动生效。")

func shortcut(x,y,w,h):
	var title="信物  %d/%d"%[g.Bonds.worn(g.s).size(),g.Bonds.MAX_WORN] if w>=110 else "信物"
	var b=v.button(title,x,y,w,h,open,4,17)
	b.name="Keepsakes"
	b.tooltip_text=worn_text()

# Inventory, map and reinforcement icons use the same owner-specific details.
func badge(parent,id,x,y,sz):
	var old=v.book
	v.book=parent
	var b=Button.new()
	b.name="Keepsake_"+id
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_filter=Control.MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.tooltip_text=hint(id)
	b.custom_minimum_size=Vector2.ONE*sz
	b.add_theme_stylebox_override("normal",v.box("091925","927741",8))
	b.add_theme_stylebox_override("hover",v.box("2e4456","ffe8a6",8))
	b.add_theme_stylebox_override("pressed",v.box("355367","8ee4d3",8))
	b.pressed.connect(open.bind(id))
	v.put(b,x,y,sz,sz)
	v.book=b
	var image=icon(id,3,3,sz-6)
	if image:v.Motion.bind(b,image,1.12)
	v.sound_button(b)
	v.book=old

func strip(x,y,sz):
	for id in g.Bonds.worn(g.s):
		badge(v.book,id,x,y,sz)
		x+=sz+6

func open(id=""):
	if active() or v.gear_ui.inspecting():return
	v.region_menu.dismiss()
	var worn=g.Bonds.worn(g.s)
	catalog.clear()
	for key in g.world.bonds:
		var row=g.world.bonds[key]
		if row.kind=="charm" and (row.owner in g.s.crew or key in worn):catalog.append(key)
	chosen=id if id in catalog else worn.front() if worn else catalog.front() if catalog else ""
	stage=g.s.stage
	surface=Control.new()
	surface.name="KeepsakePanel"
	surface.size=v.V
	surface.z_index=64
	v.field.add_child(surface)
	draw(maxi(0,int(catalog.find(chosen)/3)*103-100))
	v.Motion.appear(surface,0.,6)

func select(id):
	chosen=id
	draw(scroller.scroll_vertical)

func toggle():
	if not active() or stage!="camp" or stage!=g.s.stage:return
	var prior=chosen in g.Bonds.worn(g.s)
	v.act("keepsake",chosen)
	if not active():return
	if prior!=(chosen in g.Bonds.worn(g.s)):
		v.sfx("gain")
		v.Motion.burst(v,v.field.get_local_mouse_position(),Color(v.GOLD),13)
	draw(scroller.scroll_vertical)

func draw(offset):
	var old=v.book
	v.book=surface
	for child in surface.get_children():
		child.hide()
		surface.remove_child(child)
		child.queue_free()
	var shade=ColorRect.new()
	shade.color=Color("040b12dc")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	v.put(shade,-3000,-3000,7440,6810)
	v.panel(78,42,1284,726,"0c1c2a","c8a55b",19)
	v.panel(86,50,1268,710,"112634","4d5d5c",16)
	var worn=g.Bonds.worn(g.s)
	v.tx("信物",123,65,126,58,32,v.GOLD)
	v.tx("已佩戴  %d / %d"%[worn.size(),g.Bonds.MAX_WORN],248,73,185,46,20,v.TEAL)
	v.tx("每场战斗自动生效，不占遗物栏。",460,73,526,46,18,v.IVORY,1)
	v.button("关闭   Esc",1162,71,159,45,close,1,18).name="CloseKeepsakes"
	for i in g.Bonds.MAX_WORN:
		var x=119+i*406
		if i<worn.size():
			var id=worn[i]
			entry(id,x,142,391,true).name="Worn_"+id
		else:
			v.panel(x,142,391,96,"0d1e2c","38515b",12)
			v.tx("未佩戴",x,143,391,93,19,v.DIM,1)
	v.tx("营地居民的信物",126,255,380,50,22,v.GOLD)
	v.tx("选择信物，查看效果和成长",516,257,359,48,17,v.DIM,2)
	scroller=ScrollContainer.new()
	scroller.name="KeepsakeList"
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	v.put(scroller,119,312,779,411)
	var rail=scroller.get_v_scroll_bar()
	rail.custom_minimum_size.x=12
	rail.add_theme_stylebox_override("scroll",v.box("091621","233941",5))
	rail.add_theme_stylebox_override("grabber",v.box("ac8850","e3c27b",5))
	rail.add_theme_stylebox_override("grabber_highlight",v.box("f2c369","ffdfaf",5))
	var list=Control.new()
	list.mouse_filter=Control.MOUSE_FILTER_PASS
	list.custom_minimum_size=Vector2(758,maxi(411,ceili(catalog.size()/3.)*103))
	scroller.add_child(list)
	v.book=list
	for i in catalog.size():
		var id=catalog[i]
		entry(id,2+(i%3)*253,int(i/3)*103,243,id in worn).name="Pick_"+id
	scroller.set_deferred("scroll_vertical",offset)
	v.book=surface
	if chosen:details(chosen,worn)
	else:v.tx("与居民交谈并提升声望，即可获得信物。",180,380,1064,66,23,v.IVORY,1)
	v.book=old

func entry(id,x,y,w,equipped):
	var old=v.book
	var unlocked=g.Bonds.allowed(g,id)
	var row=g.world.bonds[id]
	var b=Button.new()
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_filter=Control.MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(select.bind(id))
	b.add_theme_stylebox_override("normal",v.box("274550" if id==chosen else "183943" if equipped else "142d3a" if unlocked else "0e2230","ebc070" if id==chosen else "70bda5" if equipped else "365361",11))
	b.add_theme_stylebox_override("hover",v.box("304858","f1d090",11))
	b.add_theme_stylebox_override("pressed",v.box("34555a","b9eff2",11))
	v.put(b,x,y,w,96)
	v.sound_button(b)
	v.book=b
	var image=icon(id,12,16,64)
	if image and not unlocked:image.modulate=Color("96a4ab")
	v.tx(row.name,87,7,w-92,32,17,v.GOLD if unlocked else v.DIM)
	v.tx(row.owner,87,37,w-97,25,15,v.IVORY)
	var status="已佩戴" if equipped else "可佩戴" if unlocked and stage=="camp" else "已解锁" if unlocked else "声望 %d 级解锁"%row.rank
	v.tx(status,87,61,w-98,26,15,v.TEAL if equipped else v.DIM)
	v.book=old
	return b

func details(id,worn):
	var row=g.world.bonds[id]
	var level=g.Chronicle.level(g.s,row.owner)
	var unlocked=g.Bonds.allowed(g,id)
	var equipped=id in worn
	v.panel(917,262,404,462,"0b1b28","76633e",13)
	icon(id,940,284,84)
	v.tx(row.name,1041,281,267,50,23,v.GOLD)
	v.tx("%s   ·   声望 %d 级"%[row.owner,level],1041,330,259,39,17,v.IVORY)
	v.ornament(1118,390,331)
	# A locked charm previews the value at unlock, including earlier growth steps.
	var shown=maxi(level,row.rank)
	var title="当前效果" if unlocked else "声望达到 %d 级时解锁"%row.rank
	v.tx(title,945,397,348,31,18,v.TEAL)
	var current=v.tx(g.Bonds.charm_text(row,shown),945,430,350,80,18,v.IVORY,0,true)
	current.name="CurrentEffect"
	current.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	if row.step:
		var rank=(int(shown/row.step)+1)*row.step
		var more=rank<=g.Chronicle.MAX_RANK
		v.tx("下次提升" if more else "已达到最高效果",945,512,348,31,18,v.GOLD)
		if more:
			var note="%s声望达到 %d 级后，%s"%[row.owner,rank,g.Bonds.charm_text(row,rank)]
			var preview=v.tx(note,945,545,350,93,17,v.IVORY,0,true)
			preview.name="NextEffect"
			preview.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	if stage!="camp":
		v.tx("返回营地后可更换信物",936,640,364,53,18,v.TEAL,1)
		return
	var full=not equipped and worn.size()>=g.Bonds.MAX_WORN
	var text="摘下信物" if equipped else "声望不足" if not unlocked else "请先摘下一件信物" if full else "佩戴信物"
	var action=v.button(text,963,643,309,51,toggle,2 if equipped else 1,19)
	action.name="ToggleKeepsake"
	action.disabled=not unlocked or full
