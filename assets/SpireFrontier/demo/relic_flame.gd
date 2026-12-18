extends Control

var pulse=0.
var points=-1:
	set(value):
		if points!=value:
			points=value
			queue_redraw()
var resting=false

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func _process(delta):
	if not resting and is_visible_in_tree():
		pulse+=delta
		queue_redraw()

func _draw():
	if points<0:
		draw_wick()
		return
	for i in 3:
		draw_set_transform(Vector2((i-1)*16,0),0.,Vector2(.82,.82))
		if i<points:
			draw_wick()
		else:
			var hollow=PackedVector2Array([Vector2(0,-8),Vector2(5,-1),Vector2(0,5),Vector2(-5,-1)])
			draw_colored_polygon(hollow,Color("0c1c24"))
			hollow.append(hollow[0])
			draw_polyline(hollow,Color("61717c"),1.45,true)

func draw_wick():
	var sway=sin(pulse*4.1)*1.45
	var tip=Vector2(1+sway,-12.-sin(pulse*5.7)*1.6)
	for j in range(7,0,-1):
		draw_circle(Vector2(0,-1),float(4+j*1.65),Color(.08,.95,.84,.055))
	var outline=PackedVector2Array([Vector2(0,6),Vector2(-5,4),Vector2(-7,0),Vector2(-5,-7),Vector2(-3,-4),tip,Vector2(4,-4),Vector2(6,-6),Vector2(7,1),Vector2(5,4)])
	draw_colored_polygon(outline,Color("20dfc0"))
	outline.append(outline[0])
	draw_polyline(outline,Color("113447"),1.5,true)
	draw_colored_polygon(PackedVector2Array([Vector2(0,4),Vector2(-3,1),Vector2(sway*.6,-6),Vector2(3,1)]),Color("fcffbf"))
