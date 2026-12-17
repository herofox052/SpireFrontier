extends Control
const COLORS=["d6d9cd","66c5ff","ffc558","e4a0ff"]
var tier=0
var t=0.0
func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_process(tier>0)
func _process(delta):
	t+=delta
	queue_redraw()
func _draw():
	var p=size*.5
	var r=minf(p.x,p.y)*.83
	var c=Color(COLORS[tier])
	var pulse=sin(t*2.7)*.5+.5
	if tier>0:
		for j in range(8,0,-1):draw_circle(p,r*(1+j*.085),Color(c,.035+pulse*.042))
	draw_circle(p,r,Color("172735"))
	draw_arc(p,r,0,TAU,48,c,1.8+pulse,true)
	if tier==2:
		for i in 12:
			var v=Vector2.from_angle(i*PI/6)
			draw_line(p+v*r,p+v*r*(1.1+.24*(i%2)+.12*pulse),c,1.8,true)
			var f=fmod(i*.37+t*.52,1.)
			draw_circle(p+Vector2(sin(i*31.2+f)*r*1.1,-r*(f+0.64)),1.8,Color(c,1-f))
	if tier==3:
		draw_arc(p,r*1.24,0,TAU,60,Color("ffdf89"),1,true)
		for i in 8:
			var v=Vector2.from_angle(i*PI/4+t*.52)
			var a=p+v*r*1.23
			var w=v.orthogonal()
			draw_colored_polygon([a-v*6,a+w*3,a+v*6,a-w*3],Color("ffe293" if i%2 else "edc8ff"))
			draw_circle(p+Vector2.from_angle(i*.85-t)*r*1.52,1.4+pulse,Color("faf4ff"))
