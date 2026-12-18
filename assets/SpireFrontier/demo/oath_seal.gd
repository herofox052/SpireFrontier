extends Control
# Mythic legion charm.
func _draw():
	draw_set_transform(size*.5,0,Vector2.ONE*size.x/100.)
	var gold=Color("edb666")
	var light=Color("fff1b7")
	var edge=Color("301d24")
	var bg=Color("9b3429")
	var glint=Color("fff1bc")
	draw_circle(Vector2(1,4),45,Color("11132499"))
	for r in 4:draw_circle(Vector2.ZERO,[44,41,37,34][r],[edge,gold,edge,bg.darkened(.44)][r])
	draw_arc(Vector2.ZERO,39,3.3,5.6,24,light,2,true)
	for i in 8:
		var p=Vector2.from_angle(PI*.25*i)*38
		draw_circle(p,3,edge)
		draw_circle(p,2,gold)
	var pts=PackedVector2Array()
	var a=[-23,-17,0,-28,23,-17,21,8,0,29,-21,8]
	for i in range(0,a.size(),2):pts.append(Vector2(a[i],a[i+1]))
	draw_colored_polygon(pts,bg)
	pts.append(pts[0])
	draw_polyline(pts,edge,8,true)
	draw_polyline(pts,gold,4,true)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-18),Vector2(8,0),Vector2(0,17),Vector2(-8,0)]),glint)
	draw_line(Vector2(-14,-4),Vector2(14,-4),light,4,true)
	draw_line(pts[0],pts[1],light,2,true)
