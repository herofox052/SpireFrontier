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

static func skin(v,btn,kind):
	var path=["event_button","popup_confirm_button","popup_cancel_button","event_button","ancient_event_option_button","event_button"][kind]
	var tex=v.texture(UI+path+".tres")
	if not tex:return
	for key in ["normal","hover","pressed","disabled"]:
		var style=StyleBoxTexture.new()
		style.texture=tex
		var c=Color(["b9eaff","ffffff","ffffff","93ffcf","fff1c7","cfedff"][kind])
		if key=="hover":c=c.lightened(.4)
		if key=="pressed":c=c.darkened(.24)
		if key=="disabled":c=Color("6e7885b8")
		style.modulate_color=c
		for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
			style.set_content_margin(side,1)
		btn.add_theme_stylebox_override(key,style)
	btn.add_theme_color_override("font_color",Color("fff1c8" if kind==1 else "f6f3e6"))
	btn.add_theme_color_override("font_hover_color",Color("ffedab"))
	btn.add_theme_color_override("font_pressed_color",Color.WHITE)
	btn.add_theme_color_override("font_outline_color",Color("172023"))
	btn.add_theme_constant_override("outline_size",4)
	if kind==4:
		for key in ["font_color","font_hover_color","font_pressed_color"]:btn.add_theme_color_override(key,Color("392720"))
		btn.add_theme_constant_override("outline_size",0)
