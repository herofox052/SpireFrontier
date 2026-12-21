extends Node2D
var heart=false
var t=0.
var hit=0.
var motion

func _ready():
	if not motion:form(9)

func form(i):
	if not motion:
		motion=preload("res://SpireFrontier/demo/finale_action.gd").new()
		add_child(motion)
	heart=i==18
	if motion.ident!=i:motion.configure(i)

func perform(action,windup=.34):
	if not motion:form(9)
	match action:
		"Heart":form(18)
		"Attack","Cast":motion.strike(windup)
		"Hit":hit=.23

func _process(dt):
	t+=dt
	hit=maxf(0,hit-dt)
	motion.anchor=Vector2(8.*hit*4.*sin(hit*47.),5*sin(t*2.1))
	motion.modulate=Color(1,1-hit,1-hit*1.7)
	motion.advance(dt)
	queue_redraw()

func _draw():
	if not motion:return
	draw_set_transform(motion.anchor+Vector2(0,-215))
	var w=443 if heart else 678
	var spots=[] if motion.active else ([Vector2(-60,37)] if heart else [Vector2(-294,-141),Vector2(-267,-87)])
	for p in spots:
		for i in range(9,0,-1):draw_circle(p,6.*i*(1+.16*sin(t*6.)),Color(1,.52,.11,.034))
	for i in 29:
		var a=fposmod(i*.228+t*.35,1.)
		draw_circle(Vector2(sin(i*25.4)*w*.45+8*sin(5*a+i),173-395*a),1.+i%3,Color(.35,.95,.96,.62*sin(a*PI)))
