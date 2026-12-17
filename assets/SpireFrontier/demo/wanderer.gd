extends Node2D

# The four drawings share a ground plane. Each pivot is between the boots.
const POSES=[Rect2(12,8,470,582),Rect2(534,80,718,510),Rect2(1,650,573,576),Rect2(614,642,603,584)]
const PIVOTS=[Vector2(249,568),Vector2(318,494),Vector2(335,559),Vector2(320,567)]
const SHEET="res://SpireFrontier/demo/art/wanderer.png"
var span=0.
var body:Sprite2D
var frames=[]
var time=0.
var elapsed=0.
var action=""
var motions=0

static func portrait():
	var head=AtlasTexture.new()
	head.atlas=load(SHEET)
	head.region=Rect2(147,9,206,206)
	head.filter_clip=true
	return head

func configure(height,partner=false):
	span=float(height)
	var sheet=load(SHEET)
	for rect in POSES:
		var frame=AtlasTexture.new()
		frame.atlas=sheet
		frame.region=rect
		frame.filter_clip=true
		frames.append(frame)
	body=Sprite2D.new()
	body.centered=false
	body.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if partner:body.modulate=Color(.83,.96,1.14)
	add_child(body)
	show_pose(0)
	_process(0.)

func show_pose(i):
	body.texture=frames[i]
	body.offset=-PIVOTS[i]

func _draw():
	draw_set_transform(Vector2(0,-span*.014),0,Vector2(1,.165))
	for i in 6:draw_circle(Vector2.ZERO,span*(.49-i*.046),Color(.04,.035,.09,.105))

func perform(trigger):
	if action=="Dead" and trigger!="Revive":return
	if trigger=="Idle" and action!="":return
	action=trigger
	if trigger=="Revive":body.modulate.a=1.
	elapsed=0.
	motions+=1
	match trigger:
		"Attack","Attack2":show_pose(1)
		"Hit","Dead":show_pose(2)
		"Cast","Skill","PowerUp","Buff":show_pose(3)
		"Defend":show_pose(0)
		_:
			action=""
			show_pose(0)
	_process(0.)

func _process(dt):
	if not body:return
	elapsed+=dt
	time+=dt
	var ratio=span/553.
	body.rotation=0
	body.position=Vector2.ZERO
	body.scale=Vector2(ratio,ratio*(1.+.008*sin(time*2.9)))
	if action=="":return
	var t=clampf(elapsed/(.64 if action=="Dead" else .28 if action=="Hit" else .46),0.,1.)
	if action=="Dead":
		body.rotation=-.95*t*t
		body.position.y=span*.19*t
		body.modulate.a=1.-.74*t
		return
	body.modulate.a=1.
	if action=="Hit":
		body.position.x=-span*.10*sin(PI*pow(t,.57))
		body.rotation=-.085*sin(PI*t)
	elif action=="Defend":
		body.scale.y=ratio*(1.-.09*sin(PI*t))
		body.rotation=.095*sin(PI*t)
		body.position.x=-span*.033*sin(PI*t)
	elif action.begins_with("Attack"):
		body.position.x=span*.22*sin(PI*pow(t,.68))
		body.position.y=-span*.035*sin(PI*t)
	else:
		body.position.y=-span*.025*sin(PI*t)
	if t>=1.:
		action=""
		show_pose(0)
