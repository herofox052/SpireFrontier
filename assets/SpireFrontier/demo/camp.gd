extends RefCounted
const Native=preload("res://SpireFrontier/demo/native.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
const Layout=preload("res://SpireFrontier/demo/camp_layout.gd")
const Hotspot=preload("res://SpireFrontier/demo/hotspot.gd")
const ART="res://SpireFrontier/demo/art/camp/"
const ZONES=["铸造工坊","药草庭","旅人营火","先古圣所","月栖营地"]
const TASKS=["锻造与修复   ·   兽印台   ·   拜访铁匠","酿制药水   ·   炼制精华   ·   拜访药师与巡林人","整备牌组   ·   学习与升级卡牌   ·   拜访旅人","拜访先古之民   ·   查阅居民名册"]
const HEROES=["铁甲战士","静默猎手","储君","观者","亡灵契约师","愚者","故障机器人"]
const FACES=["ironclad","silent","regent","watcher","necrobinder","fool","defect"]
const ANCIENTS={"捏奥":"neow","达弗":"darv","诺奴佩普":"nonupeipe","欧洛巴斯":"orobas","佩尔":"pael","坦克斯":"tanx","特兹卡塔拉":"tezcatara","瓦库":"vakuu"}
const DOORS={"forge":0,"garden":1,"hearth":2,"temple":3}
const BENCHES={"armor":0,"print":1,"relic":2,"brew":3,"alchemy":4}
const SMITH="铁匠·烬锤"
const QUICK={"imprint":"兽印台","stash":"仓库","bag":"行囊","deck":"牌组","repair":"修复台","crew":"居民名册"}
var v
var native
var stage
var painting
var hint
var message=""
var names={}
var sparks={}
var crests={}
var focus=""
var shade
var watcher_native=false
var soft_edge

class SpiritButton extends BaseButton:
	func _has_point(p):
		return (p/size-Vector2(.5,.5)).length_squared()<=.25


func _init(view):
	v=view
	native=Native.new(v)

static func path(zone):
	return ART+Layout.PLATES[zone]+".png"

func draw():
	var z=v.district
	var page=v.book
	stage=Control.new()
	stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(stage,0,0,Layout.SIZE.x,Layout.SIZE.y)
	stage.scale=v.V/Layout.SIZE
	v.book=stage
	painting=v.texture(path(z))
	var canvas=Motion.sprite(stage,painting,Layout.SIZE*.5,Layout.SIZE)
	canvas.stretch_mode=TextureRect.STRETCH_SCALE
	canvas.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	light_scene(canvas,z)
	match z:
		4:
			for entry in Layout.VILLAGE:landmark(entry)
		0:
			for entry in Layout.SMITHY:landmark(entry)
		1:
			for entry in Layout.GARDEN:landmark(entry)
		2:
			for entry in Layout.CAMPFIRE:landmark(entry)
			for seat in Layout.SEATS:traveller(seat)
		3:
			landmark(Layout.POOL)
			for position in Layout.HALL:spirit(position)
	v.book=page
	if v.resident in names and v.g.Jobs.present(v.s,v.resident):
		v.contact()
	hint=native.caption(message,134,694,1172,43,18,v.GOLD,5)
	refresh_names()

func light_scene(canvas,z):
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://SpireFrontier/demo/camp_light.gdshader")
	mat.set_shader_parameter("area",z)
	canvas.material=mat
	var gradient=Gradient.new()
	gradient.colors=PackedColorArray([Color("100b18ef"),Color("100c1a90"),Color("110c2000")])
	gradient.offsets=PackedFloat32Array([0.,.58,1.])
	shade=GradientTexture2D.new()
	shade.gradient=gradient
	shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(.5,.5)
	shade.fill_to=Vector2(1.,.5)
	match z:
		4:
			motes(1149,742,93,16,"ffaf40",121)
			motes(390,541,85,8,"ffcf67",93)
			motes(1485,451,193,8,"deff8f",110)
		0:
			motes(332,673,114,12,"71fbd6",119)
			motes(331,446,360,29,"ffbb55",246)
			motes(1403,369,98,10,"dda3ff",102)
		1:
			motes(166,326,235,16,"d9ff65",176)
			motes(900,592,790,18,"e8ff8f",135)
		2:motes(977,537,139,32,"ffb24b",201)
		3:
			motes(852,617,312,17,"a2ffff",151)
			motes(881,361,885,20,"ffe6ab",130)

func motes(x,y,spread,n,tint,rise):
	for i in n:
		var p=Vector2(x+sin(i*2.4)*spread*.5,y+cos(i*3.2)*10)
		var star=Motion.sprite(stage,v.texture(Motion.SPARK if i%6==0 else Motion.DUST),p,Vector2.ONE*(5+i%5*2))
		star.modulate=Color(tint)
		var life=1.7+.27*(i%8)
		var t=star.create_tween().set_parallel().set_loops()
		t.tween_property(star,"position",star.position+Vector2(17+sin(i)*36,-rise*(.55+.05*(i%10))),life).from(star.position)
		t.tween_property(star,"modulate:a",.86,.24*life).from(0.)
		t.tween_property(star,"modulate:a",0.,.68*life).set_delay(.32*life)
		t.custom_step(life*fmod(.618*i,1.0))

func shadow(x,y,width):
	var spot=Motion.sprite(stage,shade,Vector2(x,y),Vector2(width*1.21,width*.24))
	spot.stretch_mode=TextureRect.STRETCH_SCALE
	spot.modulate.a=.83

func title(key):
	if key in DOORS:return ZONES[DOORS[key]]
	if key in v.g.Jobs.WORK and key not in v.s.crew:return "寻访 · "+key
	if key in BENCHES:
		var i=BENCHES[key]
		return v.g.world.benches[i][0]+"   "+str(v.s.bench[i])+" 级"
	if key=="back":return "营地总览"
	return QUICK.get(key,key)

func detail(k):
	if k in DOORS:return TASKS[DOORS[k]]
	if k in BENCHES:return v.g.world.benches[BENCHES[k]][1]
	if k=="imprint":return "用带回营地的兽牙，将怪物的力量凝成卡牌。"
	if k in v.g.Jobs.WORK and not v.g.Jobs.present(v.s,k):return k+"    ·    查看寻访任务"
	if k==SMITH:
		if v.resident!=SMITH:return "跟烬锤聊聊兽牙。"
		var speech=v.g.world.npc[k][0]
		if v.g.can_learn("FeralBite"):speech="两颗牙都在。看到左边那本书了吗？把牙嵌进去，等它自己合上。"
		elif v.s.nibbit_tooth>0:speech="小啃兽的牙够锋利了。再带一颗蛮兽的牙回来，记住咬合的力道。"
		elif v.s.mawler_tooth>0:speech="蛮兽的牙够沉。还缺一颗小啃兽的牙，去密林小径找找。"
		elif (v.s.deck+v.s.stash).any(func(card):return v.g.simple(card)=="FeralBite:0"):
			speech="撕咬要快，收势要稳。牌磨坏了就放在右边的修复台上。"
		return "烬锤   「"+speech+"」"
	if k=="repair":return "修复一张卡牌    ·    石材 ×1"
	if k in QUICK or k=="back":return ""
	if k in ANCIENTS and k!="捏奥":return k+"   ·   "+v.g.Jobs.WORK[k][0]
	if not v.s.crew.has(k):return k+"   ·   尚未回营"
	var data=v.g.world.npc[k]
	return k+"   「"+data[0]+"」    "+data[1]+(" +"+str(data[2]) if k!="捏奥" else "")

func use(key):
	if key in DOORS:v.change_zone(DOORS[key])
	elif key=="back":v.change_zone(4)
	elif key in BENCHES:v.open_work(BENCHES[key])
	elif key in QUICK:v.go(key)
	else:select(key)

func select(k):
	if not (k in ANCIENTS or v.g.world.npc.has(k)):return
	if not v.g.Jobs.present(v.s,k):
		v.resident=""
		v.wanted=k
		v.go("journal")
		return
	v.resident=k
	v.render()

func dismiss():
	v.resident=""
	v.render()

func landmark(spec):
	var key=spec[0]
	var path_points=PackedVector2Array()
	for xy in spec[3]:path_points.append(Vector2(xy[0],xy[1]))
	var button=Hotspot.new()
	v.put(button,0,0,Layout.SIZE.x,Layout.SIZE.y)
	button.configure(painting,path_points)
	button.mouse_entered.connect(button.illuminate.bind(true))
	button.mouse_exited.connect(button.illuminate.bind(false))
	button.button_down.connect(button.flash)
	button.pressed.connect(use.bind(key))
	v.sound_button(button)
	bind_name(key,button,Vector2(spec[1],spec[2]),true)

func bind_name(key,button,p,painted=false):
	button.set_meta("camp_key",key)
	var width=clampf(39+title(key).length()*24,144.,340.)
	var title_pos=clampf(p.x-width*.5,2.,1670-width)
	if key in ANCIENTS:
		var id=ANCIENTS[key]
		var source="res://images/ui/run_history/"+id+".png"
		var crest=Motion.sprite(stage,v.texture(source),Vector2(p.x-13*key.length(),p.y),Vector2.ONE*35)
		crest.z_index=11
		crests[key]=crest
		title_pos+=24
	var text=native.caption(title(key),title_pos,p.y-22,width,45,23,"ffe2a4",6)
	text.z_index=11
	names[key]=text
	if painted:
		var dot=Motion.sprite(stage,v.texture(Motion.SPARK),p,Vector2.ONE*25)
		dot.modulate=Color("ffe5a1b5")
		dot.z_index=3
		sparks[key]=dot
		var t=dot.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		t.tween_property(dot,"modulate:a",.98,.84)
		t.tween_property(dot,"modulate:a",.3,1.37)
		t.custom_step(fmod(p.x*.02,2.21))
	button.mouse_entered.connect(over.bind(key))
	button.mouse_exited.connect(out.bind(key))

func refresh_names():
	for key in names:
		var on=(v.camp_names or focus==key or v.resident==key) and not v.g.Jobs.present(v.s,v.resident)
		names[key].visible=on
		if key in crests:crests[key].visible=on
		if key in sparks:sparks[key].visible=not on and not v.g.Jobs.present(v.s,v.resident)

func over(k):
	focus=k
	refresh_names()
	if is_instance_valid(hint):hint.text=detail(k)
func out(k):
	if focus!=k:return
	focus=""
	refresh_names()
	if is_instance_valid(hint):hint.text=message

func actor_hit(k,actor,x,foot,width,height):
	var b
	if k in ANCIENTS:
		b=SpiritButton.new()
		v.put(b,x-width*.5,foot-height-2,width,height+10)
		b.focus_mode=Control.FOCUS_NONE
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.pressed.connect(select.bind(k))
		v.sound_button(b)
	else:
		b=native.hit("席位 "+k,x-width*.48,foot-height,width*.96,height+9,select.bind(k))
	Motion.bind(b,actor,1.062)
	bind_name(k,b,Vector2(x,foot+19))

func traveller(seat):
	var i=seat[0]
	var id=FACES[i]
	var k=HEROES[i]
	var x=seat[1]
	var foot=seat[2]+seat[7]
	var width=seat[5]
	var height=seat[7]-seat[6]
	var body=null
	# The optional scene is resolved only if the game already mounted it.
	# Never load another mod from disk or run its rest-site controller.
	var file="rest_site/characters/"+id+"_rest_site"
	if ClassDB.class_exists("SpineSprite") and ResourceLoader.exists(Native.SC+file+".tscn"):
		body=native.scene(file)
		if body and id=="watcher" and not body.get_node_or_null("SpineSprite"):
			body.free()
			body=null
	shadow(x,foot-5,width)
	var actor=Node2D.new()
	stage.add_child(actor)
	actor.position=Vector2(x,foot)
	if body:
		native.hide_all(body,["ControlRoot"])
		native.place(actor,body,0,-seat[7],0,0,seat[3])
		body.scale.x*=seat[4]
		if id=="watcher":watcher_native=true
	else:
		var image=ART+"pilgrim.png" if id=="watcher" else "res://images/packed/character_select/char_select_"+id+".png"
		var face=Motion.sprite(actor,v.texture(image),Vector2(0,-height*.5),Vector2(width,height))
		face.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	actor.modulate=Color("ffedd6") if v.s.crew.has(k) else Color("6d789587")
	actor_hit(k,actor,x,foot,width,height)

# Custom camp portraits are optional cosmetics. They are loaded only from
# the local mod folder and never become part of a save or a network message.
func local_portrait(id):
	var path=v.portrait_dir.path_join(id+".png")
	if v.tex_cache.has(path):return v.tex_cache[path]
	var tex=null
	if FileAccess.file_exists(path):
		var png=FileAccess.open(path,FileAccess.READ)
		if png and png.get_length()<=8388608 and png.get_length()>24:
			png.big_endian=true
			png.seek(16)
			var w=png.get_32()
			var h=png.get_32()
			png.seek(0)
			if w>0 and h>0 and w<=2048 and h<=2048:
				var img=Image.new()
				if img.load_png_from_buffer(png.get_buffer(png.get_length()))==OK:
					img.generate_mipmaps()
					tex=ImageTexture.create_from_image(img)
		if not tex:push_warning("Invalid optional camp art: "+id)
	v.tex_cache[path]=tex
	return tex

func spirit(entry):
	var k=entry[0]
	var id=ANCIENTS[k]
	var x=entry[1]
	var foot=entry[2]
	var bounds=Vector2(entry[3],entry[4])
	var portrait=local_portrait(id)
	var standee=portrait!=null
	var size=bounds
	if standee:
		size=portrait.get_size()
		size*=minf(bounds.x/size.x,bounds.y/size.y)
	else:
		size.y=minf(bounds.y,1110.*bounds.x/Layout.PREVIEWS[id][2])
	var glow=ColorRect.new()
	glow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	glow.material=ShaderMaterial.new()
	glow.material.shader=preload("res://SpireFrontier/demo/shrine_light.gdshader")
	glow.material.set_shader_parameter("tint",Color(entry[5]))
	glow.material.set_shader_parameter("phase",x*.03)
	shadow(x,foot-4,bounds.x*.85)
	v.put(glow,x-bounds.x*.63,foot-bounds.y*.83,bounds.x*1.26,bounds.y)
	var actor=Node2D.new()
	stage.add_child(actor)
	actor.position=Vector2(x,foot)
	var lift=0. if standee else 1.
	var model
	if standee:
		model=Motion.sprite(actor,portrait,Vector2(0,-size.y*.5-lift),size)
		model.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		model=host_preview(actor,id,size,lift)
	if id=="orobas":
		var drift=model.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		var rest=model.position.y
		drift.tween_property(model,"position:y",rest-5.,1.64+x*.0004)
		drift.tween_property(model,"position:y",rest,1.64+x*.0004)
		drift.custom_step(x*.002)
	if k not in v.s.crew:actor.modulate=Color("737e9a90")
	actor_hit(k,actor,x,foot,maxf(size.x,bounds.x*.66),size.y+lift)

# Present a compact version of the host's own event view when the
# player has not provided a separate portrait. All clipping is UI-only.
func vignette():
	if soft_edge:return soft_edge
	var fade=Gradient.new()
	fade.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(1.,1.,1.,.63),Color(1.,1.,1.,0.)])
	fade.offsets=PackedFloat32Array([0.,.47,.72,1.])
	var edge=GradientTexture2D.new()
	edge.gradient=fade
	edge.width=192
	edge.height=160
	edge.fill=GradientTexture2D.FILL_RADIAL
	edge.fill_from=Vector2(.5,.5)
	edge.fill_to=Vector2(1.,.5)
	soft_edge=edge
	return soft_edge

func host_preview(actor,id,size,lift):
	var mask=Motion.sprite(actor,vignette(),Vector2(0,-size.y*.5-lift),size)
	mask.stretch_mode=TextureRect.STRETCH_SCALE
	mask.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	var anchor=Layout.PREVIEWS[id]
	var zoom=size.x/anchor[2]
	var at=size*.5-Vector2(anchor[0],anchor[1])*zoom
	event_view(mask,id,at,zoom,true)
	return mask

func event_view(parent,id,at,zoom,compact=false):
	if id=="vakuu":
		var icon=Motion.sprite(parent,v.texture("res://images/ancients/vakuu_angry.png"),at+Vector2(960,540)*zoom,Vector2(1920,1080)*zoom)
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if compact:icon.self_modulate=Color(1.68,1.62,1.57)
		return
	var scene=native.scene("events/background_scenes/"+id)
	if not scene:return
	if compact:
		if id=="darv":scene.modulate=Color(1.28,1.25,1.24)
		var figure_only=id=="neow" and scene.has_node("SpineSprite")
		for layer in scene.get_children():
			if (layer is TextureRect and not figure_only) or layer.is_class("SpineSprite"):continue
			layer.free()
	native.place(parent,scene,at.x,at.y,1920,1080,zoom)

# Stage portraits reuse the camp's existing actors, the installed ancient
# event views, and the same craftsperson paintings as the outdoor scene.
func portrait(k,speech):
	var plate=v.panel(88,98,748,414,"102029f4","93774f",15)
	plate.name="Speaker"
	var frame=Control.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.clip_contents=true
	v.put(frame,92,102,740,406)
	if k in ANCIENTS:
		var local=local_portrait(ANCIENTS[k])
		if local:Motion.sprite(frame,local,Vector2(370,202),Vector2(680,394))
		else:event_view(frame,ANCIENTS[k],Vector2(0,-5),740./1920.)
	elif k in HEROES:
		var base=Motion.sprite(frame,v.texture(path(2)),Vector2(370,203),Vector2(740,406))
		base.modulate=Color("8b8680")
		base.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var index=HEROES.find(k)
		var seat=Layout.SEATS.filter(func(row):return row[0]==index)[0]
		var file="rest_site/characters/"+FACES[index]+"_rest_site"
		var actor=native.scene(file) if ClassDB.class_exists("SpineSprite") and ResourceLoader.exists(Native.SC+file+".tscn") else null
		if actor and index==3 and not actor.has_node("SpineSprite"):
			actor.free()
			actor=null
		if actor:
			native.hide_all(actor,["ControlRoot"])
			var magnify=359./(seat[7]-seat[6])
			native.place(frame,actor,370,388-seat[7]*magnify,0,0,seat[3]*magnify)
			actor.scale.x*=seat[4]
		else:
			var source=ART+"pilgrim.png" if index==3 else "res://images/packed/character_select/char_select_"+FACES[index]+".png"
			Motion.sprite(frame,v.texture(source),Vector2(370,203),Vector2(652,395))
	else:
		var source=v.texture(path(0 if k==SMITH else 1))
		var center={SMITH:Vector2(605,403),"药师·芦苇":Vector2(605,503),"巡林人·萨因":Vector2(1273,432)}[k]
		var scale=0.96 if k==SMITH else 1.05
		Motion.sprite(frame,source,Vector2(370,203)+(Layout.SIZE*.5-center)*scale,Layout.SIZE*scale)
	Motion.appear(frame,0.,12)
	v.panel(88,525,748,153,"101e2bfa","a38a5b",14).name="Dialogue"
	native.caption(k,115,536,690,38,22,v.GOLD)
	v.tx(speech,131,579,662,78,19,v.IVORY,1,true)
