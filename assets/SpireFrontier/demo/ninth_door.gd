extends Control
signal opened
const CAMP=preload("res://SpireFrontier/demo/door_art.gd").CAMP
const FRAME=Rect2(46,-5,348,522)
var ignited=0.
var route=PackedVector2Array()
var progress=0
var elapsed=0.
var autoplay=false
var dragging=false
var sent=false
const GOLD=Color("ffda86")
const MINT=Color("9affed")
func _ready():
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	# Trace the grain of the two carved columns and the arch between them.
	for j in 36:route.append(Vector2(85+7*sin(j*.25),447-j*7.4))
	for j in 57:
		var u=j/56.
		route.append(Vector2(220-131*cos(u*PI),180-118*sin(u*PI)))
	for j in 36:route.append(Vector2(351-7*sin(j*.25),187+j*7.4))
	progress=1

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=event.pressed
		if dragging and event.position.distance_to(route[progress-1])<=54:follow(event.position)
	elif dragging and event is InputEventMouseMotion:follow(event.position)
func follow(point):
	while progress<route.size() and route[progress].distance_to(point)<48:
		progress+=1
func finish():
	autoplay=true
func _process(dt):
	elapsed+=dt
	if autoplay:progress=mini(progress+maxi(1,roundi(127*dt)),route.size())
	if sent:ignited+=dt
	if progress==route.size() and not sent:
		sent=true
		opened.emit()
	queue_redraw()
func _draw():
	if route.is_empty():return
	var glow=smoothstep(0.,.65,ignited)
	var traced=progress/float(route.size())
	# The silhouette lets the user follow the carved door even before the
	# first stroke. Only the completed portal reveals the fire beyond.
	draw_texture_rect(CAMP,FRAME,false,Color("101520").lerp(Color.WHITE,glow))
	if not sent:
		for i in range(0,route.size()-2,4):
			draw_line(route[i],route[i+2],Color(GOLD,.73),2.2,true)
	# Let the illuminated surface travel with the quill along the frame.
	if progress>1 and glow<1.:
		var path=route.slice(0,progress)
		for j in 7:draw_polyline(path,Color(MINT,.08*(1.-glow)),38-j*5,true)
		draw_polyline(path,Color(GOLD,1.-glow),4.,true)
		draw_texture_rect(CAMP,FRAME,false,Color(1.,.82,.58,.39*traced*(1.-glow)))
	if sent:
		var fire=Vector2(214,338)
		for i in 9:
			draw_circle(fire,(7.+sin(9.*elapsed))*i,Color(GOLD,.044*glow))
		for j in 29:
			var f=fposmod(j*.513+elapsed*.35,1.)
			var p=fire+Vector2(26.*sin(j*3.7+f*4.),-f*128.)
			draw_circle(p,1.+j%2,Color(GOLD,sin(f*PI)*.89*glow))
	else:
		var p=route[progress-1]
		for i in range(1,9):draw_circle(p,(4.+sin(6.*elapsed))*i,Color(MINT,.12))
		draw_circle(p,7,GOLD)
