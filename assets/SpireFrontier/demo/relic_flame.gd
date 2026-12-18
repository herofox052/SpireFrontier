extends Control

var pulse=0.

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(delta):
	if is_visible_in_tree():
		pulse+=delta
		queue_redraw()

func _draw():
	var sway=sin(pulse*4.1)*1.45
	var tip=Vector2(1+sway,-12.-sin(pulse*5.7)*1.6)
	for j in range(7,0,-1):
		draw_circle(Vector2(0,-1),float(4+j*1.65),Color(.08,.95,.84,.055))
	var outline=PackedVector2Array([Vector2(0,6),Vector2(-5,4),Vector2(-7,0),Vector2(-5,-7),Vector2(-3,-4),tip,Vector2(4,-4),Vector2(6,-6),Vector2(7,1),Vector2(5,4)])
	draw_colored_polygon(outline,Color("20dfc0"))
	outline.append(outline[0])
	draw_polyline(outline,Color("113447"),1.5,true)
	draw_colored_polygon(PackedVector2Array([Vector2(0,4),Vector2(-3,1),Vector2(sway*.6,-6),Vector2(3,1)]),Color("fcffbf"))
