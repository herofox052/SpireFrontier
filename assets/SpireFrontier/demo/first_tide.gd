extends Node2D
# The base portrait stays intact. Only water, light and attack feedback move.
const ART=preload("res://SpireFrontier/demo/art/ancients/neow.png")
var body:Sprite2D
var move:Tween
var risen=false
var ripples=[]
var droplets=[]
var clock=0.

func _ready():
	body=Sprite2D.new()
	body.texture=ART
	body.flip_h=true
	body.scale=Vector2.ONE*(600./ART.get_width())
	body.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	body.position=Vector2(0,-190)
	add_child(body)

func perform(action):
	if not is_instance_valid(body):return
	if move:move.kill()
	move=create_tween().set_trans(Tween.TRANS_SINE)
	match action:
		"Hit":
			body.modulate=Color(1.8,1.65,1.44)
			move.tween_property(body,"position",Vector2(22,-189),.065)
			move.set_parallel()
			move.tween_property(body,"modulate",Color.WHITE,.23)
			move.tween_property(body,"position",Vector2(0,-190),.25).set_delay(.065)
		"Submerge":
			spray(38,1.)
			move.set_parallel()
			move.tween_property(body,"position",Vector2(0,-113),.8)
			move.tween_property(body,"modulate",Color(.1,.32,.52,.07),.78)
		"Rise":
			risen=true
			spray(84,1.5)
			move.set_parallel()
			move.tween_property(body,"position",Vector2(0,-205),.47).set_ease(Tween.EASE_OUT)
			move.tween_property(body,"modulate",Color(2.7,2.9,3.1),.29)
			move.tween_property(body,"modulate",Color(1.12,1.25,1.31),.66).set_delay(.29)
			move.tween_property(body,"position",Vector2(0,-190),.44).set_delay(.47)
		"Attack":
			spray(76 if risen else 22,1.4 if risen else .7)
			move.tween_property(body,"position",Vector2(28,-201),.2)
			move.tween_property(body,"position",Vector2(-95 if risen else -55,-190),.14)
			move.tween_property(body,"position",Vector2(0,-190),.37)
			ripples.append([-.21,risen])

func spray(count,power):
	for i in count:
		var a=TAU*(i*.618)
		var x=sin(a)*240.
		droplets.append([Vector2(x,-21),Vector2(x*.45,-(182.+142.*cos(i*2.3))*power),.78+sin(a)*.2])

func _process(dt):
	clock+=dt
	for drop in droplets:
		drop[1].y+=dt*710.
		drop[0]+=dt*drop[1]
		drop[2]-=dt
	while droplets.size()>0 and droplets[0][2]<0:droplets.pop_front()
	for ring in ripples:ring[0]+=dt
	while ripples.size()>0 and ripples[0][0]>.84:ripples.pop_front()
	queue_redraw()

func _draw():
	for i in 3:
		var p=fmod(clock*.29+i/3.,1.)
		draw_set_transform(Vector2(0,-20),0,Vector2(1,.13))
		draw_arc(Vector2.ZERO,210.+p*130.,0,TAU,90,Color(.28,.93,1.,.45*sin(PI*p)),6.,true)
	draw_set_transform(Vector2.ZERO)
	for drop in droplets:
		if drop[2]>0:draw_circle(drop[0],2.9*drop[2]+1,Color(.6,.95,1.,minf(1,drop[2]*2.)))
	for wave in ripples:
		if wave[0]<0:continue
		var p=wave[0]/.84
		var fade=sin(PI*p)
		for i in 7:
			var pos=Vector2(-140.-minf(p*4.,1.)*920.+i*19.,-128)
			var radius=(280. if wave[1] else 147.)-i*7.
			draw_arc(pos,radius,PI*.57,PI*1.49,44,Color(.26+i*.067,.9,1.,fade*(.82-i*.08)),(13.-i)*fade+1.,true)
