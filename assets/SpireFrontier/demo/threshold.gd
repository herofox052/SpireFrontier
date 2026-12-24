extends Node2D
# Combat is committed only after the player finishes or skips the interlude.
# Before that, all visible items are references to the camp loadout.
signal reached
signal finished
const Actor=preload("res://SpireFrontier/demo/finale_actor.gd")
const Wanderer=preload("res://SpireFrontier/demo/wanderer.gd")
const Lamp=preload("res://SpireFrontier/demo/lantern_stage.gd")
const F=preload("res://SpireFrontier/demo/finale.gd")
const DIR="res://SpireFrontier/demo/art/"
const PLATES=["finale/great_tree","lantern/sea","waste_field","astral_field","hive_field","dune_field","factory_field","ruins_field","finale/summit"]
const TINT=["ffd883","7bdafc","bce3a0","77e6ff","ffc855","ffb44e","9bf5ee","ffce9b","ffdc86"]
const SIZE=Vector2(1440,810)
const CUE=3.8
const REVEAL=4.4
var cue_at=CUE
var reveal_time=REVEAL
var idx=0
var last_gate=false
var font
var hero
var boss
var relics=[]
var backdrop
var director
var heard={}
var waiting=false
var closed=false
var t=0.
var r=-1.
var text=""
var speaker=""
var glow
var mist

func configure(v,i):
	idx=i
	if i==3:
		cue_at=6.3
		reveal_time=9.9
	elif i==8:
		cue_at=7.6
		reveal_time=6.2
	font=v.font
	backdrop=load(DIR+PLATES[idx]+".png")
	hero=part(load(Wanderer.SHEET),Wanderer.POSES[0])
	boss=Actor.portrait(idx+8)
	# Resolve the two ink washes once with the combat sprite's own shader.
	# Other canvas commands (halos, dialogue, etc.) retain their alpha.
	var ink=Actor.cutout(idx+8)
	var rig=Actor.native_figure() if i==8 else null
	if rig:
		# Use the same actor as the battle, rendered behind the moving pages.
		var canvas=SubViewport.new()
		canvas.transparent_bg=true
		canvas.disable_3d=true
		canvas.size=Vector2i(664,666)
		canvas.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(canvas)
		canvas.add_child(rig)
		rig.position=Vector2(344,614)
		rig.scale=Vector2.ONE*1.23
		Actor.loop_track(rig.get_node("Visuals"))
		boss=canvas.get_texture()
	elif ink:
		var canvas=SubViewport.new()
		canvas.transparent_bg=true
		canvas.disable_3d=true
		canvas.size=Vector2i(boss.get_size())
		canvas.render_target_update_mode=SubViewport.UPDATE_ONCE
		add_child(canvas)
		var cutout=Sprite2D.new()
		cutout.centered=false
		cutout.texture=boss
		cutout.material=ink
		canvas.add_child(cutout)
		boss=canvas.get_texture()
	last_gate=i<8 and v.s.finale.gates.size()==7 and F.MAPS[idx] not in v.s.finale.gates
	if i in [2,7]:
		for k in v.s.relics:
			var picture=relic(v,k)
			if picture:relics.append(picture)
	if i in [0,2,4]:director=preload("res://SpireFrontier/demo/threshold_organic.gd").new()
	elif i in [3,6,8]:director=preload("res://SpireFrontier/demo/threshold_machine.gd").new()
	else:director=preload("res://SpireFrontier/demo/threshold_echo.gd").new()
	glow=ramp([Color.WHITE,Color(1,1,1,.44),Color(1,1,1,.1),Color(1,1,1,0)])
	mist=ramp([Color(0,0,0,0),Color(0,0,0,.04),Color(0,0,0,.3),Color(0,0,0,.96)])
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func ramp(colors):
	var tex=GradientTexture2D.new()
	tex.width=256
	tex.height=256
	tex.fill=GradientTexture2D.FILL_RADIAL
	tex.fill_from=Vector2(.5,.5)
	tex.fill_to=Vector2(1.,.5)
	tex.gradient=Gradient.new()
	tex.gradient.colors=PackedColorArray(colors)
	tex.gradient.offsets=PackedFloat32Array([0.,.32,.68,1.])
	return tex

static func part(sheet,region):
	var tile=AtlasTexture.new()
	tile.atlas=sheet
	tile.region=region
	tile.filter_clip=true
	return tile

static func relic(v,k):
	var id=k.get_slice(":",0)
	if not v.g.active_item(k):
		return v.texture("res://images/atlases/relic_atlas.sprites/"+v.g.relic_model(id)+".tres")
	var spec=v.g.world.active[id]
	var sheet=v.gear_ui.sheet_for(id)
	var cell=int(spec.cell)
	var rect=spec.get("rect",[])
	if rect:return part(sheet,Rect2(rect[0],rect[1],rect[2],rect[3]))
	var dim=sheet.get_size()/Vector2(6,3)
	return part(sheet,Rect2(Vector2(cell%6,int(cell/6))*dim,dim))

func _process(delta):
	if closed:return
	var dt=minf(delta,.1)
	t+=dt
	if r>=0.:
		r+=dt
		if r>=reveal_time:
			closed=true
			finished.emit()
			return
	elif not waiting and t>=cue_at:
		waiting=true
		reached.emit()
	queue_redraw()

func ignite():
	if waiting and not closed:
		waiting=false
		r=0.

func sound(cue):
	if heard.has(cue):return
	heard[cue]=true
	var id=cue if Lamp.SFX.has(cue) else "match"
	play_once.call_deferred(id)

func play_once(id):
	if closed or not is_inside_tree():return
	var p=AudioStreamPlayer.new()
	add_child(p)
	p.stream=Lamp.SFX[id]
	p.pitch_scale=[.82,1.,.65,1.2,1.4,.9,.74,.83,1.][idx]
	p.volume_db=-5.
	p.finished.connect(p.queue_free)
	p.play()

func sprite(tex,pos,height,color=Color.WHITE,angle=0.,flip=false):
	if not tex or height<=0:return
	var size=tex.get_size()*(float(height)/tex.get_height())
	draw_set_transform(pos,angle,Vector2(-1 if flip else 1,1))
	draw_texture_rect(tex,Rect2(-size*.5,size),false,color)
	draw_set_transform(Vector2.ZERO)

func halo(pos,radius,color):
	if radius<=0:return
	draw_texture_rect(glow,Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2.),false,color)

func caption(line,who=""):
	text=line
	speaker=who

func _draw():
	draw_rect(Rect2(-2500,-2000,6500,5200),Color("030713"))
	var wide=maxf(SIZE.x/backdrop.get_width(),SIZE.y/backdrop.get_height())
	var lens=1.01+.038*smoothstep(0.,CUE,t)+.035*smoothstep(0.,REVEAL,r)
	var dim=backdrop.get_size()*wide*lens
	var center=SIZE*.5+Vector2(0.,6.*cos(t*.44))
	draw_texture_rect(backdrop,Rect2(center-dim*.5,dim),false)
	draw_rect(Rect2(Vector2.ZERO,SIZE),Color("040b1b",.15 if idx==0 else .42))
	text=""
	speaker=""
	director.paint(self,idx,t,r)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(mist,Rect2(-268,-112,1976,1034),false,Color("050917bd"))
	for j in 20:
		var d=j*7.
		draw_rect(Rect2(0,d,1440,7),Color("060916",.78*pow(1.-j*.05,1.8)))
		draw_rect(Rect2(0,803.-j*11,1440,11),Color("060912",.92*(1.-smoothstep(7.,20.,float(j)))))
	if font:
		var accent=Color(TINT[idx])
		var title="塔顶 · 建筑师" if idx==8 else F.DOORS[idx]
		draw_string(font,Vector2(0,63),title,HORIZONTAL_ALIGNMENT_CENTER,1440,26,accent)
		for side in [-1,1]:
			var dot=Vector2(720+side*85,53)
			draw_circle(dot,3.,accent)
			draw_line(dot,dot+Vector2(75*side,0),Color(accent,.6),1.4,true)
		if speaker:
			draw_string_outline(font,Vector2(58,629),speaker,HORIZONTAL_ALIGNMENT_CENTER,1324,21,6,Color("080911"))
			draw_string(font,Vector2(58,629),speaker,HORIZONTAL_ALIGNMENT_CENTER,1324,21,accent)
		if text:
			var size=24 if text.length()<=48 else 20
			draw_string_outline(font,Vector2(58,672),text,HORIZONTAL_ALIGNMENT_CENTER,1324,size,6,Color("080911"))
			draw_string(font,Vector2(58,672),text,HORIZONTAL_ALIGNMENT_CENTER,1324,size,Color("fff3d5"))
	var veil=maxf(1.-smoothstep(0.,.37,t),smoothstep(reveal_time-.44,reveal_time,r))
	if veil>0:draw_rect(Rect2(Vector2.ZERO,SIZE),Color("030611",veil))
