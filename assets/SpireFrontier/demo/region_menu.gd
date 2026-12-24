extends RefCounted

# This is a transient camp overlay. Never put its state in an expedition save
# or send a preview to the party before the leader confirms a destination.
const GateArt=preload("res://SpireFrontier/demo/door_art.gd")
const WIDTH=254
const STEP=50
var v
var anchor
var arrow
var overlay
var rows=[]
var cursor=0

func _init(view):v=view

func allowed():
	return v.opened and v.s.stage=="camp" and v.tab=="" and not v.inside_engine \
		and not v.net.guest and not v.net.running and v.tutorial.step<0 and v.g.advances.is_empty() \
		and not v.finale.active() and not (is_instance_valid(v.reveal) and v.reveal.visible)

func draw(x,y):
	anchor=v.button(v.g.region().title,x,y,129,40,open,0,17)
	anchor.name="RegionPicker"
	anchor.disabled=not allowed()
	anchor.tooltip_text="由队长选择远征地图" if v.net.guest else "队伍返回营地后可更换地图" if v.net.running else "选择远征地图"
	if anchor.disabled:return
	arrow=Line2D.new()
	arrow.points=PackedVector2Array([Vector2(-5,2),Vector2(0,-2),Vector2(5,2)])
	arrow.position=Vector2(116,20)
	arrow.default_color=Color(v.GOLD)
	arrow.width=2.2
	arrow.antialiased=true
	anchor.add_child(arrow)

func active():return is_instance_valid(overlay) and overlay.visible

func dismiss():
	if not active():return
	overlay.hide()
	overlay.queue_free()
	overlay=null
	rows.clear()
	if is_instance_valid(arrow):arrow.rotation=0.

func select(code):
	if not active():return
	dismiss()
	if allowed() and code!=v.s.map:v.act("region",code)

func outside(event):
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		overlay.accept_event()
		if not event.pressed:dismiss()

func keys(event):
	if not active() or not event is InputEventKey:return false
	if not event.pressed or event.echo:return true
	match event.keycode:
		KEY_ESCAPE,KEY_F8:dismiss()
		KEY_UP,KEY_DOWN:
			cursor=posmod(cursor+(-1 if event.keycode==KEY_UP else 1),rows.size())
			rows[cursor].grab_focus()
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:select(rows[cursor].get_meta("region"))
	return true

func open(animate=true):
	if active() or not allowed():return
	var page=v.book
	var codes=v.g.world.maps.keys()
	var height=STEP*codes.size()+64
	cursor=codes.find(v.s.map)
	arrow.rotation=PI
	overlay=Control.new()
	overlay.name="RegionMenu"
	overlay.z_index=40
	v.put(overlay,0,0,v.V.x,v.V.y)
	v.book=overlay
	# Consume the entire outside click, including the mouse-up over Launch.
	var shade=ColorRect.new()
	shade.color=Color("02081163")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(outside)
	v.put(shade,-3000,-3000,7440,6810)
	var frame=v.panel(roundi(anchor.position.x+(anchor.size.x-WIDTH)*.5),anchor.position.y-height-10,WIDTH,height,"0c1b27fc","cda365",12)
	var frame_style=frame.get_theme_stylebox("panel")
	frame_style.shadow_color=Color("020911b0")
	frame_style.shadow_size=10
	v.book=frame
	v.panel(5,5,WIDTH-10,height-10,"102330","544c3b",9)
	v.tx("选择远征地图",0,7,WIDTH,35,20,v.GOLD,1)
	v.ornament(WIDTH*.5,45,WIDTH-20)
	for i in codes.size():row(i,codes[i])
	if animate:v.Motion.appear(frame,0.,10)
	v.book=page

func hover(i):
	if not active():return
	cursor=i
	rows[i].grab_focus()

func row(i,code):
	var chosen=code==v.s.map
	var b=v.button(v.g.world.maps[code].title,12,54+STEP*i,WIDTH-24,STEP-4,select.bind(code),0,18)
	rows.append(b)
	b.name="Region_"+code
	b.set_meta("region",code)
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode=Control.FOCUS_ALL
	b.mouse_entered.connect(hover.bind(i))
	var base=v.box("4a3926" if chosen else "172e3d", "efbd6c" if chosen else "304858",6)
	base.content_margin_left=57
	var lit=v.box("604629" if chosen else "245068","ffe1a0" if chosen else "85c6d2",6)
	lit.content_margin_left=57
	b.add_theme_stylebox_override("normal",base)
	b.add_theme_stylebox_override("hover",lit)
	b.add_theme_stylebox_override("pressed",lit)
	b.add_theme_stylebox_override("focus",lit)
	b.add_theme_color_override("font_color",Color(v.GOLD if chosen else v.IVORY))
	var art_index=v.g.Finale.MAPS.find(code)
	if art_index>=0:
		var icon=v.Motion.sprite(b,GateArt.portrait(art_index),Vector2(28,23),Vector2(41,42))
		icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if chosen:
		var frame=v.book
		v.book=b
		v.tx("已选",166,0,52,46,15,v.GOLD,1).name="RegionSelected"
		v.book=frame
