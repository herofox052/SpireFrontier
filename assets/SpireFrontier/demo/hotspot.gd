extends BaseButton
var outline=PackedVector2Array()
var light
var fade
func configure(art,path):
	outline=path
	focus_mode=Control.FOCUS_NONE
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	light=Polygon2D.new()
	light.polygon=path
	var uv=PackedVector2Array()
	for pt in path:uv.append(pt*art.get_size()/size)
	light.uv=uv
	light.texture=art
	light.material=CanvasItemMaterial.new()
	light.material.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	light.modulate.a=0.
	add_child(light)
func _has_point(point):
	return Geometry2D.is_point_in_polygon(point,outline)
func flash():
	light.modulate.a=.56
	illuminate(true)
func illuminate(active):
	if not is_inside_tree():return
	if fade and fade.is_valid():fade.kill()
	fade=create_tween().set_trans(Tween.TRANS_SINE)
	fade.tween_property(light,"modulate:a",.32 if active else 0.,.16)
