extends Node2D

# In token order, from left to right. The caption is a drawing, not a control:
# it follows native intent visibility, never receives input or moves the damage label.
const INK=preload("res://SpireFrontier/demo/element.gdshader")
const NAMES={"wind":"风","water":"水","earth":"土","fire":"火","ice":"冰","volt":"雷",
	"dark":"暗","poison":"毒","light":"光","dust":"星尘","doom":"灾厄"}
const COLORS={"wind":Color("21e9db"),"water":Color("4089ff"),"earth":Color("e9a452"),
	"fire":Color("ff612d"),"ice":Color("a6eaff"),"volt":Color("ffcf16"),"dark":Color("c26aff"),
	"poison":Color("98ef27"),"light":Color("fff293"),"dust":Color("8e92ff"),"doom":Color("fa3957")}
static var face:SystemFont
var tags:=PackedStringArray()
var signature:=""

func paint(tag:String):
	var icon:=get_parent() as Sprite2D
	if signature==tag and icon.material!=null:return
	signature=tag
	tags=tag.split("+",false)
	if tags.is_empty() or tags.size()>3 or not Array(tags).all(func(k):return k in COLORS):
		icon.material=null
		hide()
		return
	var ink=ShaderMaterial.new()
	ink.shader=INK
	ink.set_shader_parameter("channels",tags.size())
	for i in tags.size():ink.set_shader_parameter(["tone_a","tone_b","tone_c"][i],COLORS[tags[i]])
	icon.material=ink
	visible=tags.size()>1
	if not visible:return
	if not face:
		face=SystemFont.new()
		face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
		face.font_weight=700
		face.oversampling=2.
	queue_redraw()

func _draw():
	if tags.size()<2:return
	var size:=16 if tags.size()==3 else 18
	var width:=0.
	for tag in tags:width+=face.get_string_size(NAMES[tag],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+6
	var x:=-roundf(width*.5)
	var top:=-54.
	var plate:=StyleBoxFlat.new()
	plate.bg_color=Color("161421ed")
	plate.set_corner_radius_all(6)
	plate.set_border_width_all(1)
	plate.border_color=Color("96856b")
	draw_style_box(plate,Rect2(x-2,top,width+4,25))
	for tag in tags:
		var word:String=NAMES[tag]
		var color:Color=COLORS[tag]
		draw_string(face,Vector2(x+3,top+19),word,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color.lerp(Color.WHITE,.31))
		x+=face.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+6

static func apply_to(icon:Sprite2D,tag:String):
	var badge=icon.get_node_or_null("SfElements")
	if not badge:
		if tag.is_empty():return
		badge=new()
		badge.name="SfElements"
		icon.add_child(badge)
	badge.paint(tag)
