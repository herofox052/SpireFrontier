extends ColorRect

# The reveal consumes confirmed card keys. It never mutates inventory, chooses
# targets or replays an upgrade when a saved expedition is opened.
const TALISMAN="neows_talisman"
const STRIKES=["WanderStrike","StrikeIronclad","StrikeSilent"]
const BLOCKS=["WanderDefend","DefendIronclad","DefendSilent"]
const GLOW="res://images/packed/vfx/generic/round_glow.png"

func present(v,keys,source,temporary):
	name="UpgradeReveal"
	color=Color("04101ad9")
	z_index=65
	size=v.V
	mouse_filter=Control.MOUSE_FILTER_STOP
	v.field.add_child(self)
	var native=v.Native.new(v)
	var page=v.book
	v.book=self
	var talisman=source==TALISMAN
	if talisman:
		v.image("res://images/atlases/relic_atlas.sprites/neows_talisman.tres",686,55,68,68)
	native.caption("涅奥的护符" if talisman else "刻印台",420,119,600,54,31,v.GOLD)
	v.ornament(720,185,512)
	var label="本次远征有效" if temporary else "永久升级"
	native.caption(label,520,650,400,47,21,v.TEAL)
	for i in keys.size():
		var center=Vector2(720+(i-(keys.size()-1)*.5)*355,391)
		spread(v,native,keys[i],center,i*.10)
	v.book=page
	var end=2.05 if talisman else 1.35
	var t=create_tween()
	t.tween_property(self,"modulate:a",1.,.12).from(0.)
	t.tween_interval(end-.30)
	t.tween_property(self,"modulate:a",0.,.18)
	t.tween_callback(dismiss)

func spread(v,native,key,center,delay):
	var card=Control.new()
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.position=center
	add_child(card)
	var base=key.trim_suffix("+")
	var glow=v.Motion.sprite(card,v.texture(GLOW),Vector2.ZERO,Vector2(590,616))
	glow.modulate=Color("78f7ce00")
	var old=native.card_face(card,base,v.g.fee_text(base))
	var up=native.card_face(card,key,v.g.fee_text(key))
	up.hide()
	var fx=native.scene("vfx/vfx_card_upgrade")
	if fx:card.add_child(fx)
	var id=v.g.card(key).id
	var caption=v.g.TIERS[v.g.grade(key)]
	if id in STRIKES or id in BLOCKS:
		var idx=1 if id in STRIKES else 3
		caption+="    ·    "+("伤害" if idx==1 else "格挡")+"  %d → %d"%[v.g.val(base)[idx],v.g.val(key)[idx]]
	else:caption+="    ·    "+v.g.cname(key)
	var stats=native.caption(caption,center.x-174,597,348,44,20,v.IVORY)
	stats.modulate.a=0.
	card.position.y+=58
	card.scale=Vector2.ONE*.32
	var t=card.create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	t.tween_property(card,"position",center,.28).set_delay(delay).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(card,"scale",Vector2.ONE*.88,.27).set_delay(delay).set_trans(Tween.TRANS_BACK)
	t.tween_property(card,"modulate:a",1.,.14).from(0.).set_delay(delay)
	var hit=delay+.42
	t.tween_property(card,"scale",Vector2.ONE*.80,.09).set_delay(hit-.09)
	t.tween_callback(func():
		old.hide()
		up.show()
		if fx:
			for particle in fx.find_children("*","CPUParticles2D",true,false):
				particle.restart()
				particle.emitting=true
		if delay==0:v.sfx("gain")
	).set_delay(hit)
	t.tween_property(up,"modulate",Color.WHITE,.30).from(Color(2.5,2.7,2.1)).set_delay(hit)
	t.tween_property(card,"scale",Vector2.ONE*.885,.27).set_trans(Tween.TRANS_BACK).set_delay(hit)
	t.tween_property(glow,"modulate:a",1.,.10).set_delay(hit)
	t.tween_property(glow,"modulate:a",.48,.46).set_delay(hit+.10)
	t.tween_property(stats,"modulate:a",1.,.14).set_delay(hit)

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		dismiss()

func dismiss():
	hide()
	queue_free()
