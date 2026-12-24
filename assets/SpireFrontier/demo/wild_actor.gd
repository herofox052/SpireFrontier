extends Node2D
# Each pose is painted separately. Keep ground contact fixed, then move the
# whole actor along the step, leap or recoil trajectory. Times are seconds.
const BOX={
	"breeze_wisp":[[107,25,321,430],[534,49,424,375],[1078,39,397,406]],
	"oak_walker":[[35,524,440,446],[531,529,476,441],[1063,527,446,444]],
	"bramble_bear":[[36,79,442,365],[511,52,498,407],[1086,40,417,411]],
	"blight_oak":[[21,526,459,451],[491,533,517,461],[1088,530,431,456]],
	"grove_warden":[[40,12,393,460],[484,79,539,390],[1101,14,399,455]],
	"air_elemental":[[18,518,414,483],[471,532,539,465],[1081,530,430,467]],
	"gale_sentinel":[[12,22,432,440],[487,58,557,392],[1091,40,417,423]],
	"cyclone_engine":[[51,537,384,451],[490,545,529,444],[1097,536,412,452]],
	"sylph_crown":[[52,10,357,482],[452,34,565,445],[1080,23,429,467]],
	"viper":[[33,611,382,354],[475,612,539,355],[1086,577,423,389]],
	"widow":[[26,121,444,341],[528,65,454,399],[1073,109,435,348]],
	"bog_toad":[[22,639,443,313],[501,601,518,366],[1065,587,454,385]],
	"husk_centipede":[[56,63,368,391],[511,51,466,404],[1126,68,355,393]],
	"scorpion_regent":[[18,533,438,444],[504,534,509,427],[1073,531,438,430]],
}
const ROOT="res://SpireFrontier/demo/"
static var models={}
var key=""
var kind=""
var px=0.
var phase=0.
var elapsed=0.
var event=""
var element=""
var pose=-1
var foot=0.
var ratio=1.
var art:Sprite2D
var shadow:Sprite2D
var anchor=Vector2.ZERO
const OVERLAP={
	"chaos_caller":Vector3(280,314,1270),"bone_sentry":Vector3(267,282,1250),
	"bone_king":Vector3(300,332,960),"plague_bishop":Vector3(288,314,945),
	"under_soldier":Vector3(260,293,873)
}
var motions=0
var frames=[]
const Layout=preload("res://SpireFrontier/demo/wild_layout.gd")
var layout={}
var footprint=Vector2.ZERO

func configure(id,span,scene="",seat=""):
	if models.is_empty():models=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"wildlife.json"))
	var data=models[id]
	key=id
	kind=data.style
	px=float(span)
	var boxes=data.boxes if data.has("boxes") else BOX["sylph_crown" if id=="echo_wind" else id]
	ratio=px/maxf(boxes[0][2],boxes[0][3])
	var lift=px*.19 if kind=="float" else 0.
	# Atlas previews pass their own exact scale. Only native combat and its
	# replicas request a battlefield slot and matching target bounds.
	if scene!="":
		layout=Layout.plan(id,data,span,Vector2(boxes[0][2],boxes[0][3]),scene,seat)
		ratio=layout.ratio
		px=maxf(layout.body.x,layout.body.y)
		lift=layout.lift
	anchor=Vector2(0,-lift)
	phase=fmod(px*.18,TAU)
	var slope=Gradient.new()
	slope.colors=PackedColorArray([Color("160d1bd0"),Color("21192b91"),Color("100a2200")])
	slope.offsets=PackedFloat32Array([0.,.48,1.])
	var ao=GradientTexture2D.new()
	ao.gradient=slope
	ao.fill=GradientTexture2D.FILL_RADIAL
	ao.fill_from=Vector2(.5,.5)
	ao.fill_to=Vector2(1.,.5)
	shadow=Sprite2D.new()
	shadow.texture=ao
	var shadow_span=layout.body.x if layout else px
	shadow.scale=Vector2(shadow_span*1.21,minf(px*.23,shadow_span*.28))/ao.get_size()
	shadow.position.y=-px*.012
	add_child(shadow)
	if id=="night_machine":add_to_group("sf_dark_machine")
	if id in ["charge_module","ward_module","slay_module"]:add_to_group("sf_dark_module")
	var sheet=load(ROOT+"art/wildlife/"+data.sheet+".png")
	for rect in boxes:
		var sub=AtlasTexture.new()
		sub.atlas=sheet
		sub.region=Rect2(rect[0],rect[1],rect[2],rect[3])
		sub.filter_clip=true
		frames.append(sub)
	art=Sprite2D.new()
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.scale=Vector2.ONE*ratio
	art.material=ShaderMaterial.new()
	art.material.shader=preload("res://SpireFrontier/demo/forest_ink.gdshader")
	add_child(art)
	change(0)
	art.position=anchor
	queue_redraw()
	return layout.get("bounds",Vector2.ZERO)

func complete_golem():
	if key!="building_golem":return
	change_form("black_golem")

func change_shell():
	if key=="glass_moth":change_form("shell_moth")

func change_form(form):
	key=form
	var finished=models[key]
	frames.clear()
	for box in finished.boxes:
		var frame=AtlasTexture.new()
		frame.atlas=load(ROOT+"art/wildlife/"+finished.sheet+".png")
		frame.region=Rect2(box[0],box[1],box[2],box[3])
		frame.filter_clip=true
		frames.append(frame)
	if layout:
		# A completed golem and an emerged moth keep their original target.
		var form_size=Layout.frame(key,0,frames[0].get_size()).size
		ratio=minf(layout.body.x/form_size.x,layout.body.y/form_size.y)
	pose=-1
	change(0)

func change(index):
	if pose==index:return
	pose=index
	art.texture=frames[index]
	if key in OVERLAP:
		var cut=OVERLAP[key]
		var omit=Vector4.ZERO
		if index==0:omit=Vector4(cut.x,0.,cut.y,cut.z)
		if index==1:omit=Vector4(cut.x,cut.z,cut.y,1500.)
		art.material.set_shader_parameter("omit",omit)
	if layout:
		var size=art.texture.get_size()
		var crop=Layout.frame(key,index,size)
		# Keep long weapons in the attack frame, but do not let a recoil or
		# casting pose take over the neighbouring creature's entire slot.
		var cap=layout.limit*Vector2(1.36 if index==1 else 1.14,1.12)
		var scale_factor=minf(ratio,minf(cap.x/crop.size.x,cap.y/crop.size.y))
		art.scale=Vector2.ONE*scale_factor
		footprint=crop.size*scale_factor
		art.offset=size*.5-Vector2(crop.get_center().x,crop.end.y)
		if kind=="float":
			art.offset.y+=minf(-anchor.y,(footprint.y-layout.body.y)*.5)/scale_factor
		return
	art.offset=Vector2(0,-art.texture.get_height()*.5+3)
	if kind=="float":art.offset.y=(art.texture.get_height()-frames[0].get_height())*.5+art.offset.y

func perform(action,tag=""):
	if event=="Dead" or not art:return
	event=action
	motions+=1
	element=tag
	elapsed=0.
	if action=="Hit" or action=="Dead":change(2)
	if action=="Attack":change(0)
	queue_redraw()

func _process(dt):
	if not art:return
	phase+=dt
	elapsed+=dt
	var pos=anchor
	var flash=0.
	var turn=0.
	var t=elapsed
	if kind=="float":pos+=Vector2(4.*sin(phase*1.9),7.*cos(phase*2.45))
	if event=="Dead":
		var r=clampf(t/.44,0.,1.)
		art.modulate.a=1.-r*(.65 if key=="mobius" else 1.)
		shadow.modulate.a=1.-r
		turn=.27*r
		pos+=Vector2(18*r,px*.19*r*r)
		flash=.4*(1.-r)
		if r>=1.:set_process(false)
	elif event=="Hit":
		var r=clampf(t/.32,0.,1.)
		var impulse=sin(pow(r,.54)*PI)
		pos+=Vector2(px*.124*impulse,-px*.042*impulse)
		turn=impulse*.099
		flash=maxf(0.,1.-r*2.3)
		if r>.78:change(0)
		if r>=1.:event=""
	elif event=="Attack":
		var windup=.105
		var r=clampf((t-windup)/.41,0.,1.)
		var thrust=sin(PI*pow(r,.65))
		if models[key].sheet in ["flagship","frigate"]:
			pos.x+=px*.05*thrust
		else:pos.x+=px*(.068*sin(PI*clampf(t/windup,0.,1.))-thrust*(.31 if kind=="heavy" else .53))
		if kind=="jump":pos.y-=px*.39*4.*r*(1.-r)
		if kind=="float":pos.y+=thrust*px*.09
		turn=(.09 if t<windup else -.035)*sin(PI*clampf(t/.5,0.,1.))
		change(1 if t>=windup and r<.79 else 0)
		if r>=1.:event=""
	elif event=="Cast":
		if models[key].sheet.begins_with("waste") or models[key].sheet.begins_with("astral") or models[key].sheet.begins_with("hive") or models[key].sheet.begins_with("dune") or models[key].sheet.begins_with("factory") or models[key].sheet.begins_with("ruins") or models[key].sheet in ["frigate","flagship"]:change(1 if t>.09 and t<.41 else 0)
		turn=-.045*sin(PI*clampf(t/.52,0.,1.))
		flash=.38*sin(PI*clampf(t/.52,0.,1.))
		if t>=.52:event=""
	else:
		turn=sin(phase*2.)*(.016 if kind=="heavy" else .028)
		if pose!=0:change(0)
	if layout:
		var right_edge=footprint.x*.5+footprint.y*absf(sin(turn))
		pos.x=minf(pos.x,layout.right-right_edge)
	art.position=pos
	art.rotation=turn
	art.material.set_shader_parameter("impact",flash)
	shadow.position.x=pos.x*.86
	if event!="Dead":shadow.modulate.a=clampf(1.+pos.y/px,.38,1.)
	queue_redraw()

var signals=0
var bite=false
var edict=""

func tell(hits,move):
	if key=="court_clerk":edict=move
	elif key=="choir_newt":
		signals=clampi(hits-1,0,3) if move.begins_with("惊涛") else 0
	elif key in ["crystal_mantis","mirage_blade"]:
		signals=clampi(hits-1,0,2)
	elif key=="threadling":
		bite=move=="坠丝"
	queue_redraw()

func _draw():
	if edict and event!="Dead":
		var font=ThemeDB.fallback_font
		var at=Vector2(-70,-px*.92)
		draw_string_outline(font,at,edict,HORIZONTAL_ALIGNMENT_CENTER,140,18,6,Color("180f20"))
		draw_string(font,at,edict,HORIZONTAL_ALIGNMENT_CENTER,140,18,Color("ffe092"))
	if event!="Dead" and signals>0:
		for j in signals:
			var p=Vector2((j-(signals-1)*.5)*24.,9.)
			draw_circle(p,10.,Color("173140"),true,-1.,true)
			draw_circle(p,7.,Color("61ffdb") if key=="choir_newt" else Color("95daff"),true,-1.,true)
			draw_circle(p+Vector2(-2,-2),2.6,Color("fff9c5"),true,-1.,true)
	if key=="threadling" and event!="Dead":
		draw_line(Vector2(0,-px*.89),Vector2(0,-px*(1.3 if bite else 2.4)),Color("e1d8f0b3"),1.8,true)
	if not art:return
	if key=="night_machine" and event!="Dead":
		for other in get_tree().get_nodes_in_group("sf_dark_module"):
			if other.event=="Dead" or not other.art:continue
			var a=art.position-Vector2(0,px*.46)
			var b=to_local(other.to_global(other.art.position-Vector2(0,other.px*.46)))
			if a.distance_to(b)<px*.8:continue
			var wire=PackedVector2Array()
			for i in range(2,15):
				var u=float(i)/16.
				wire.append(a.lerp(b,u)+Vector2(0.,sin(PI*u)*29.))
			draw_polyline(wire,Color("291834"),7.,true)
			draw_polyline(wire,Color("9750c1"),2.4,true)
			draw_circle(wire[int(phase*7.)%wire.size()],3.5,Color("e2aaff"))

	var flying=kind=="float"
	if flying and event!="Dead":
		for i in 3:
			var time=fmod(phase*.57+.33*i,1.)
			var pt=Vector2(sin(time*4.+i*3.1)*.36,-.58*time)*px
			draw_circle(pt,1.9,Color(.64,1.,.93,.7*sin(PI*time)),true,-1.,true)
	if event=="":return
	var t=clampf((elapsed-.085)/.36,0.,1.)
	var tone=Color("fff087") if element=="light" else Color("9787ff") if element=="dust" else Color("ff506a") if "doom" in element else Color("548bff") if element=="water" else Color("c276ff") if element=="dark" else Color("65e7fa") if element=="wind" else Color("c1ff52") if element=="poison" else Color("ffdb92")
	if event=="Attack" and t>0. and t<1.:
		var src=Vector2(-.28,-.48)*px
		if element in ["wind","water"]:
			for j in 3:
				var trace=PackedVector2Array()
				for a in 18:
					var u=a/17.
					trace.append(src+Vector2(-2.1*t-.35*sin(PI*u)-.1*j,-.42+.78*u-.1*j)*px)
				draw_polyline(trace,Color(tone,sin(PI*t)*(.83-.21*j)),maxf(1.,px*.022-j),true)
		elif element in ["poison","dark","dust","light","light+dust"] or "doom" in element or "+" in element or element in ["fire","earth"]:
			for j in 7:
				var center=src+Vector2(-(1.65+.2*sin(j*1.7))*t,-(.6+.085*j)*t+.97*t*t)*px
				var palette={"fire":"ff6026","earth":"dca356","water":"548bff","wind":"65e7fa","poison":"b3ff43","dark":"c276ff"}
				var tags=element.split("+")
				var tag=tags[j%tags.size()]
				if palette.has(tag):tone=Color(palette[tag])
				if element=="light+dust":tone=Color("fff087") if j%2==0 else Color("8a9fff")
				var radius=px*(.019+.006*(j%3))
				draw_circle(center,radius,Color(tone,sin(PI*t)),true,-1.,true)
				draw_circle(center-Vector2.ONE*radius*.29,radius*.34,Color(1.,1.,.75,sin(PI*t)))
	if event in ["Cast","Dead","Hit"]:
		var progress=clampf(elapsed/(.24 if event=="Hit" else .5),0.,1.)
		for i in 9:
			var base=Vector2(-.26,-.48) if event=="Hit" else Vector2(0,-.3)
			var angle=i*2.4
			var a=Vector2.from_angle(angle)
			var point=(base+a*(.08+.25*progress)+Vector2(0,-.42*progress+.38*progress*progress))*px
			draw_line(point,point+a*px*.065,Color(tone,1.-progress),2.8,true)
