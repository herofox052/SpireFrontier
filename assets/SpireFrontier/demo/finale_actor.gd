extends Node2D
const DIR="res://SpireFrontier/demo/art/"
const BANK=["wild_a","wild_b","gate_a","gate_b","maker"]
const TINT=["acdc88","6ff3ee","afce74","eda2ff","ffb94d","ff9030","70cafa","ffe4aa"]
var index=-1
var t=0.
var hurt=0.
var motion
var staff_lock=0
var birth=0.
var lamp
var painting
var pigment
var parts
var meters
var architect
var skeleton
var idle=""
const ORIGIN=Vector2(0,-209)
const SCENE="res://scenes/creature_visuals/architect.tscn"

# The reference is the player's masked Architect. Let the installed client
# resolve its matching Spine rig, staff trails and flame. Nothing is extracted.
static func native_figure():
	if not ClassDB.class_exists("SpineSprite") or not ResourceLoader.exists(SCENE):return null
	var prefab=load(SCENE)
	if not prefab:return null
	var figure=prefab.instantiate()
	var body=figure.get_node_or_null("Visuals")
	if not body or not body.has_method("get_animation_state"):
		figure.free()
		return null
	var bounds=figure.get_node_or_null("Bounds")
	if bounds:bounds.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return figure

static func loop_track(body):
	if not body:return ""
	var data=body.get_skeleton_data_res()
	var state=body.get_animation_state()
	if not data or not state:return ""
	for track in ["idle_loop","idle","Idle","idle_1_loop","Idle_Loop","idle_1"]:
		if data.find_animation(track):
			state.set_animation(track,true,0)
			return track
	return ""

func move_rig(action,windup):
	if action!="Hit" and Time.get_ticks_msec()<staff_lock:return
	if not is_instance_valid(skeleton):return
	var data=skeleton.get_skeleton_data_res()
	var state=skeleton.get_animation_state()
	if not data or not state:return
	var tracks=["hit","Hit","hurt","damage"] if action=="Hit" else ["attack","Attack","attack_1","cast"]
	for track in tracks:
		if data.find_animation(track):
			var entry=state.set_animation(track,false,0)
			if action!="Hit" and entry:
				# The staff crests at .55 seconds on the installed 1.5s track.
				staff_lock=Time.get_ticks_msec()+int(1000*windup)
				entry.set_time_scale(1.72 if windup>.2 else 3.44)
				if windup<=0.:entry.set_track_time(.55)
			if idle!="" and state.has_method("add_animation"):state.add_animation(idle,0.,true,0)
			return

func sync(turn,choice,values):
	if index in [16,17]:return
	var id=9 if index==18 else index
	if not parts:
		var path="res://SpireFrontier/demo/"+("finale_gate_fx.gd" if id>=8 else "finale_wild_fx.gd")
		if not ResourceLoader.exists(path):return
		parts=load(path).new()
		add_child(parts)
	parts.sync(id,turn,choice,index,values)

func show_meters(font,turn,choice):
	if not parts:return
	if not meters:
		meters=preload("res://SpireFrontier/demo/finale_meters.gd").new()
		add_child(meters)
	meters.update_parts(index,parts,choice,turn,font)

func zones():
	if not parts:return {}
	return parts.targets()

func aims_body():
	return parts!=null and parts.has_body_target()

# Coordinates are converted through the creature canvas, including native
# camera zoom, recoil, resolution scaling and multiplayer layout changes.
func aim_at(viewport_point):
	if not parts or not is_instance_valid(painting):return -1
	var targets=zones()
	if targets.is_empty():return -1
	var local=parts.get_global_transform_with_canvas().affine_inverse()*viewport_point
	if meters:
		for i in targets:
			if meters.boxes.has(i) and meters.boxes[i].has_point(local):return i
	var uv=painting.get_global_transform_with_canvas().affine_inverse()*viewport_point/painting.texture.get_size()+Vector2(.5,.5)
	if index<8:
		for i in targets:
			if i<parts.hulls.size() and Geometry2D.is_point_in_polygon(uv,parts.hulls[i]):return i
	else:
		var closest=-1
		var weight=1.
		for i in targets:
			var c=targets[i]
			var ratio=local.distance_to(Vector2(c.x,c.y))/c.z
			if ratio<=weight:
				weight=ratio
				closest=i
		if closest>=0:return closest
	if aims_body() and Rect2(0,0,1,1).has_point(uv):return 0
	return -1

func preview(i):
	if parts:parts.preview(i)
	if meters:
		meters.hover=parts.map_choice(i) if index==3 else i
		meters.queue_redraw()


const INTEGRATED=[0,2,3,4,5,6,8,11]

static func portrait(i):
	var cell=INTEGRATED.find(i)
	if cell!=-1:
		var art=AtlasTexture.new()
		art.atlas=load(DIR+"finale/integral_"+("a" if cell<4 else "b")+".png")
		var row=599 if cell<4 else 627
		var top=(row+(12 if i==4 else 0)) if cell%4>=2 else 0
		var end=1254 if cell%4>=2 else row
		art.region=Rect2((cell%2)*627+2,top+3,622,end-top-7)
		art.filter_clip=true
		return art
	if i==9 or i==18:return load(DIR+"lantern/"+("maw" if i==9 else "bell")+".png")
	var a=AtlasTexture.new()
	a.atlas=load(DIR+"finale/"+BANK[int(i/4)]+".png")
	var half=Vector2(a.atlas.get_width()*.5,a.atlas.get_height()*(1. if i>=16 else .5))
	var off=Vector2(i%2,int((i%4)/2))*half
	a.region=Rect2(off+Vector2.ONE*2,half-Vector2.ONE*4)
	a.filter_clip=true
	return a

static func cutout(i):
	if i not in [5,6,7,8,11]:return null
	# Suppress the translucent paper wash on the four ink drawings at render time.
	var mat=ShaderMaterial.new()
	mat.shader=Shader.new()
	var low="0.32" if i==7 else "0.79"
	mat.shader.code="shader_type canvas_item; void fragment(){ COLOR.a *= smoothstep("+low+",0.945,texture(TEXTURE,UV).a); }"
	return mat

func form(i):
	if i==index:return
	index=i
	birth=.4
	if i==9 or i==18:
		if not lamp:
			lamp=preload("res://SpireFrontier/demo/lamp_actor.gd").new()
			add_child(lamp)
		lamp.form(i)
		return
	pigment=Color(TINT[i%8] if i<16 else "ffcc67")
	if not painting:
		painting=Sprite2D.new()
		painting.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(painting)
		motion=preload("res://SpireFrontier/demo/finale_action.gd").new()
		add_child(motion)
	motion.configure(i)
	if architect:
		architect.hide()
		architect.queue_free()
		architect=null
		skeleton=null
	if i==16:
		architect=native_figure()
		if architect:
			add_child(architect)
			architect.scale=Vector2.ONE*1.04
			skeleton=architect.get_node("Visuals")
			idle=loop_track(skeleton)
			print("[SpireFrontier] Tower rig loaded, idle ",idle)
	painting.visible=architect==null and not motion.visible
	painting.texture=portrait(i)
	painting.material=cutout(i)
	painting.scale=Vector2(422.,422.)/painting.texture.get_size()

func perform(action,windup=.32):
	if parts:parts.perform(action)
	if architect:move_rig(action,windup)
	if lamp:
		lamp.perform(action,windup)
		return
	if action=="Hit":hurt=.23
	elif action in ["Attack","Cast"] and not architect:
		motion.strike(windup)
		painting.visible=not motion.visible

func _process(dt):
	if not painting:return
	t+=dt
	hurt=maxf(0.,hurt-dt)
	birth=maxf(0.,birth-dt)
	var drift=4.*sin(t*1.6) if index in [1,3,7,11,12,17] else 0.
	var offset=Vector2(9.*sin(hurt*44)*hurt*4.,drift)
	painting.position=ORIGIN+offset
	painting.rotation=.018*sin(t*2.) if index in [3,11,17] else 0.
	painting.modulate=Color(1.+hurt*2.,1.-hurt,1.-hurt*1.6,1.-birth*birth)
	motion.anchor=offset
	motion.advance(dt)
	motion.modulate=painting.modulate
	painting.visible=not motion.visible and architect==null
	if architect:
		architect.modulate=painting.modulate
	if parts:parts.position=offset
	if meters:
		meters.position=parts.position
		if meters.connecting==motion.active:
			meters.connecting=not motion.active
			meters.queue_redraw()
	queue_redraw()

func _draw():
	if not painting:return
	draw_set_transform(Vector2(0,0),0,Vector2(1,.13))
	for r in range(7):draw_circle(Vector2.ZERO,186-r*17,Color(.02,.01,.05,.09))
	draw_set_transform(Vector2.ZERO)
	var pos=painting.position
	if index>=16:
		for k in 3:
			var a=(1 if k!=1 else -1)*t*(.2+k*.08)
			for j in 6:
				var arc=a+j*PI/3.
				draw_arc(pos,221-k*14,arc,arc+.93,54,Color(pigment,.54),1.75,true)
				draw_circle(pos+Vector2.from_angle(arc)*(221-k*14),3,Color(pigment,.8))
	for k in 39:
		var phase=fposmod(t*(.19+k%4*.04)+k*.381,1.)
		var p=Vector2(sin(k*13.1)*222+sin(phase*6.+k)*22,-426*phase)
		var a=sin(phase*PI)
		draw_line(p,p+Vector2(2,3+k%4),Color(pigment,a*.79),1.2+k%3,true)
