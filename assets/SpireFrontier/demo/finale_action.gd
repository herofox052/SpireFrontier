extends Sprite2D
# Every key is a new drawing. Frames are registered to the floor of the
# encounter, so feet, towers and suspended props need not slide with a lunge.
const TABLES=[
	preload("res://SpireFrontier/demo/action_wild_a.gd"),
	preload("res://SpireFrontier/demo/action_wild_b.gd"),
	preload("res://SpireFrontier/demo/action_gates.gd"),
	preload("res://SpireFrontier/demo/action_other.gd")
]
const BASE="res://SpireFrontier/demo/art/finale/action_%d.png"
# End of ready / coil / anticipation / contact / follow-through / recovery.
# Frame 3 spans the .32 s impact. Heavy attacks hold the anticipation longer.
const BEATS={
	0:[.06,.175,.275,.37,.52,.675], 1:[.06,.16,.27,.4,.51,.64],
	2:[.075,.19,.285,.385,.53,.72], 3:[.08,.195,.26,.4,.545,.66],
	4:[.055,.165,.265,.355,.455,.575], 5:[.065,.165,.29,.42,.56,.73],
	6:[.09,.175,.275,.37,.49,.61], 7:[.05,.15,.25,.41,.53,.69],
	8:[.055,.165,.28,.355,.475,.615], 9:[.055,.175,.27,.37,.47,.655],
	10:[.055,.145,.295,.415,.58,.745], 11:[.08,.16,.255,.4,.525,.685],
	12:[.075,.185,.275,.37,.51,.665], 13:[.06,.14,.29,.355,.48,.645],
	14:[.055,.15,.29,.44,.585,.75], 15:[.05,.145,.275,.36,.465,.58],
	17:[.05,.15,.28,.39,.485,.6], 18:[.07,.16,.27,.39,.535,.72]
}
var ident=-1
var keys=[]
var elapsed=0.
var tempo=1.
var active=false
var key=-1
var ready_pose=false
var anchor=Vector2.ZERO
var follow=false

static func pose_list(i):
	for table in TABLES:
		var poses=table.frames(i)
		if not poses.is_empty():return poses
	return []

func configure(i):
	ident=i
	active=false
	follow=false
	hide()
	key=-1
	ready_pose=i in [1,7,9,10,17,18]
	keys=pose_list(i)
	texture=null
	if keys.is_empty():return
	texture=load(BASE%i)
	centered=false
	region_enabled=true
	region_filter_clip_enabled=true
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	# Bind the material only after the shader exists. Binding an empty material
	# first leaves this Sprite2D using the canvas default in the game renderer.
	var ink=ShaderMaterial.new()
	ink.shader=Shader.new()
	ink.shader.code="""shader_type canvas_item;
uniform float wash;
uniform bool wave;
void fragment(){
	vec4 texel=texture(TEXTURE,UV);
	float paper=smoothstep(.72,.89,min(min(texel.r,texel.g),texel.b));
	float cutoff=mix(wash,.975,paper*step(.6,wash));
	COLOR.a*=smoothstep(cutoff,mix(.86,.981,step(.6,wash)),texel.a);
	if(wave && UV.y>.5) COLOR.a*=smoothstep(0.,.044,UV.x);
}"""
	ink.set_shader_parameter("wash", {6:.905,7:.894,9:.916}.get(i,.24))
	ink.set_shader_parameter("wave", i==1)
	material=ink
	if ready_pose:sample(0)

func sample(n):
	var src=keys[n][0]
	var dst=keys[n][1]
	key=n
	region_rect=src
	scale=dst.size/src.size
	position=dst.position+anchor
	show()

func strike(windup):
	if keys.is_empty():return
	if active and elapsed<.36:
		# Several hits may arrive in one replica update. Never replay a windup
		# before its first contact is drawn.
		if elapsed>.10:follow=true
		return
	var repeat=active
	active=true
	tempo=1. if windup>.2 else 2.
	elapsed=.32 if windup<=0. else (.12 if repeat else 0.)
	advance(0.)

func advance(dt):
	if not active:
		if ready_pose:position=keys[0][1].position+anchor
		return
	elapsed+=dt*tempo
	var beats=BEATS[ident]
	if follow and elapsed>=beats[4]:
		follow=false
		elapsed=beats[1]
	var n=0
	while n<beats.size() and elapsed>=beats[n]:n+=1
	if n==6:
		active=false
		follow=false
		if ready_pose:sample(0)
		else:hide()
		return
	sample(n)
