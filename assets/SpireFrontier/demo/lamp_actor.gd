extends Node2D
const MONSTER=preload("res://SpireFrontier/demo/art/lantern/maw.png")
const BELL=preload("res://SpireFrontier/demo/art/lantern/bell.png")
var heart=false
var t=0.
var hit=0.
var swing=0.

func perform(action):
	match action:
		"Heart":heart=true
		"Attack":swing=.68
		"Hit":hit=.28

func _process(dt):
	t+=dt
	swing=maxf(0,swing-dt)
	hit=maxf(0,hit-dt)
	queue_redraw()

func _draw():
	var thrust=sin(PI*pow(1.-swing/.68,1.32))
	var recoil=hit*3.*sin(hit*47.)
	var c=Vector2(-120.*thrust+22*recoil, -215+9*sin(t*2.1)-21*thrust)
	draw_set_transform(c,.06*thrust+.025*recoil+sin(t*1.83)*(.089 if heart else .019))
	var img=BELL if heart else MONSTER
	var w=443 if heart else 678
	var dim=Vector2(w,w*img.get_height()/float(img.get_width()))
	draw_texture_rect(img,Rect2(-dim*.5,dim),false,Color(1,1-hit,1-hit*1.7))
	var spots=[Vector2(-60,37)] if heart else [Vector2(-294,-141),Vector2(-267,-87)]
	for p in spots:
		for i in range(9,0,-1):draw_circle(p,6.*i*(1+.16*sin(t*6.)),Color(1,.52,.11,.034))
	for i in 29:
		var a=fposmod(i*.228+t*.35,1.)
		draw_circle(Vector2(sin(i*25.4)*w*.45+8*sin(5*a+i),173-395*a),1.+i%3,Color(.35,.95,.96,.62*sin(a*PI)))
