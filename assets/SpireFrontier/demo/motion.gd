extends RefCounted
const UI="res://images/atlases/ui_atlas.sprites/"
const SPARK="res://images/packed/vfx/generic/sparkle.png"
const DUST="res://images/vfx/tiny_spark_particle.png"

static func sprite(parent,tex,center,sz):
	var a=TextureRect.new()
	a.texture=tex
	a.mouse_filter=Control.MOUSE_FILTER_IGNORE
	a.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	a.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	a.size=sz
	a.pivot_offset=sz*.5
	a.position=center-a.pivot_offset
	parent.add_child(a)
	return a

static func burst(view,pos,color=Color("ffdc84"),count=8):
	if not view.opened:return
	var tex=view.texture(SPARK)
	if not tex:return
	for i in count:
		var star=sprite(view.field,tex,pos,Vector2.ONE*(12+5*(i%3)))
		star.modulate=color
		star.z_index=30
		var t=star.create_tween().set_parallel()
		t.tween_property(star,"position",star.position+Vector2.from_angle(i*TAU/count)*float(22+9*(i%4)),.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(star,"rotation",1.3,.35)
		t.tween_property(star,"scale",Vector2.ONE*.1,.30).set_delay(.05)
		t.tween_property(star,"modulate:a",0.,.27).set_delay(.08)
		t.chain().tween_callback(star.queue_free)

static func ambient(view):
	var tex=view.texture(DUST)
	var shimmer=view.texture(SPARK)
	for i in 30:
		var pos=Vector2(704+sin(i*7.8)*34,516) if i<16 else Vector2(90+(i*281)%1290,390+(i*43)%209)
		var life=1.15+.12*(i%8) if i<16 else 3.2
		var dust=sprite(view.book,tex if i%3 else shimmer,pos,Vector2.ONE*(6+i%5*2))
		dust.modulate=Color("ffc15800" if i<16 else "ffed9800")
		var t=dust.create_tween().set_parallel().set_loops()
		t.tween_property(dust,"position",dust.position+Vector2(19*sin(i),-65-i%7*11),life).from(dust.position)
		t.tween_property(dust,"modulate:a",.97,.21).from(0.)
		t.tween_property(dust,"rotation",2.7,life).from(0.)
		t.tween_property(dust,"modulate:a",0.,life*.44).set_delay(life*.56)
		t.custom_step(life*fmod(.618*i,1.))

static func bind(btn,item,zoom=1.065):
	var scale=item.scale
	var tint=item.modulate
	if item==btn:item.pivot_offset=item.size*.5
	var change=func(factor,brightness):
		if btn.disabled or not is_instance_valid(item) or not item.is_inside_tree():return
		var prev=item.get_meta("anim") if item.has_meta("anim") else null
		if prev and prev.is_valid():prev.kill()
		var t=item.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		item.set_meta("anim",t)
		t.tween_property(item,"scale",scale*factor,.11 if factor>=1 else .055)
		t.tween_property(item,"modulate",Color(tint.r*brightness,tint.g*brightness,tint.b*brightness,tint.a),.09)
	btn.mouse_entered.connect(change.bind(zoom,1.24))
	btn.mouse_exited.connect(change.bind(1.,1.))
	btn.button_down.connect(change.bind(.93,.82))
	btn.button_up.connect(func():change.call(zoom if btn.is_hovered() else 1.,1.1 if btn.is_hovered() else 1.))

static func appear(node,delay=0.,travel=14):
	var end=node.position
	node.position.y+=travel
	node.modulate.a=0.
	var t=node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(node,"position",end,.22).set_delay(delay)
	t.tween_property(node,"modulate:a",1.,.16).set_delay(delay)

static func pulse(node,high=1.1):
	var t=node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	t.tween_property(node,"scale",node.scale*high,.82)
	t.tween_property(node,"scale",node.scale,.82)

# Nine-slice painted rims keep small buttons sharp and wide tabs legible.
# Navigation, primary, destructive, positive, workshop, quiet.
const PALETTES=[
	["345b82","1a314d","78b5dc","eff7ff"],
	["ffda77","d18a35","ffedac","321f13"],
	["bb5247","742b32","ff9582","fff3de"],
	["288878","104b4a","73e6bb","ebfff3"],
	["73598e","412e5e","d6a5ec","fff1ff"],
	["233745","14232f","465e69","b3c8ce"],
	["283139","1c232b","43505b","929fa9"]
]
static var plates={}
static func plate(kind,state):
	var slot=str(kind)+state
	if plates.has(slot):return plates[slot]
	var colors=PALETTES[kind]
	var top=Color(colors[0])
	var foot=Color(colors[1])
	var rim=Color(colors[2])
	var pressed=state=="pressed"
	var lit=state=="hover"
	var texture=Image.create(64,44,false,Image.FORMAT_RGBA8)
	for y in 44:
		for x in 64:
			var edge=mini(x,63-x)
			var end=mini(y,43-y)
			var d=minf(mini(edge,end),(edge+end-7)*.707)
			if d<0:continue
			var fill=top.lerp(foot,float(y)/43.)
			if lit:fill=fill.lightened(.16)
			if pressed:fill=fill.darkened(.19)
			if d<1:fill=Color("0b141d")
			elif d<2.1:fill=rim.lightened(.3) if lit else rim
			elif d<3.5:fill=foot.darkened(.45)
			elif d<5:fill=fill.lerp(rim,.45 if y<20 else .14)
			if y>37 and d>=3:fill=fill.darkened(.26)
			texture.set_pixel(x,y,fill)
	var style=StyleBoxTexture.new()
	style.texture=ImageTexture.create_from_image(texture)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_texture_margin(side,12 if side in [SIDE_LEFT,SIDE_RIGHT] else 9)
		style.set_content_margin(side,1)
	plates[slot]=style
	return style

static func skin(btn,kind):
	for state in ["normal","hover","pressed"]:
		btn.add_theme_stylebox_override(state,plate(kind,state))
	btn.add_theme_stylebox_override("disabled",plate(6,"disabled"))
	btn.add_theme_color_override("font_color",Color(PALETTES[kind][3]))
	btn.add_theme_color_override("font_hover_color",Color("281609" if kind==1 else "fff8ce"))
	btn.add_theme_color_override("font_pressed_color",Color("221608" if kind==1 else "ffffff"))
	btn.add_theme_color_override("font_disabled_color",Color(PALETTES[6][3]))
	btn.add_theme_color_override("font_outline_color",Color("0b1324a6"))
	btn.add_theme_constant_override("outline_size",0 if kind==1 else 2)
