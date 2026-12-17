extends Control
# One drawable map surface keeps the overview cheap even with hundreds of nodes.
const LEGEND={"exit":"撤离","weak":"遭遇","normal":"遭遇","rest":"休息","elite":"精英","cache":"搜刮","plain":"空地","echo":"力量回响","event":"事件","boss":"首领"}
const SYMBOL={"exit":"shop","weak":"monster","normal":"monster","rest":"rest","elite":"elite","echo":"unknown","event":"unknown","plain":"node_background","cache":"chest","boss":"chest_boss"}
func zone_id(i):return m.biomes[i] if m.has("biomes") else -1
func zone_color(i):return m.generator.biomes[zone_id(i)].color if zone_id(i)>=0 else "634938"
const MID=Vector2(720,330)
var v
var g
var m
var coords=[]
var near=[]
var hover=-1
var pressed_at=Vector2.ZERO
var dragging=false
var moved=false
var preview=false
var hint
var summary
var icons={}
var pulse=0.
var lit={}
var known={}
var nearby={}
var fog
var scout
var lower=Vector2(INF,INF)
var upper=Vector2(-INF,-INF)
var overview=1.
# A single soft pigment stamp is shared by every visible patch.
static var wash:ImageTexture
static func pigment():
	if wash:return wash
	var image=Image.create(128,128,false,Image.FORMAT_RGBA8)
	var noise=FastNoiseLite.new()
	noise.frequency=.083
	for y in 128:
		for x in 128:
			var r=Vector2(x-63.5,y-63.5).length()/64.
			var n=noise.get_noise_2d(x,y)
			var density=(1.-smoothstep(.38,.91,r+.13*n))*(.85+.19*n)
			image.set_pixel(x,y,Color(1.,1.,1.,density))
	image.generate_mipmaps()
	wash=ImageTexture.create_from_image(image)
	return wash

func attach(view,inspect):
	v=view
	g=v.g
	m=g.region()
	preview=inspect
	near=g.neighbors()
	lit=g.Route.sight(m,g.s.pos)
	known=g.known_nodes(lit)
	nearby=g.visible_roamers(lit)
	for n in m.nodes:
		coords.append(Vector2(n[1],n[2]) if g.s.has("layout") else Vector2(155+n[1]*.94,70+n[2]*.96))
		lower=lower.min(coords.back())
		upper=upper.max(coords.back())
	if m.has("rings"):
		var span=upper-lower
		overview=minf(1320./maxf(1.,span.x),555./maxf(1.,span.y))
	fog=ShaderMaterial.new()
	fog.shader=preload("res://SpireFrontier/demo/mist.gdshader")
	fog.set_shader_parameter("clouds",v.texture("res://images/vfx/noise_cloud_seamless.png"))
	fog.set_shader_parameter("location",coords[g.s.pos])
	fog.set_shader_parameter("radius",float(m.get("sight",2)))
	if not m.has("rings"):fog.set_shader_parameter("unit_size",Vector2(185,157))
	var veil=ColorRect.new()
	veil.material=fog
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(veil,0,60,1440,660)
	for type in SYMBOL:icons[type]=v.texture(v.MAP+SYMBOL[type]+".tres")
	v.put(self,0,60,1440,660)
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():select(-1))
	if not v.camera_ready:
		v.camera_ready=true
		v.camera=coords[g.s.pos]
		v.zoom=1.
	clip_contents=true
	sync_fog()

func sync_fog():
	fog.set_shader_parameter("camera",v.camera)
	fog.set_shader_parameter("zoom",v.zoom)

func controls():
	v.panel(-1,720,1442,92,"0d1d27ee","493f36",0)
	summary=v.tx("",54,734,852,37,19,v.GOLD)
	hint=v.tx("",55,770,941,28,15,v.IVORY)
	v.button("调整牌组",1090,746,134,41,v.go.bind("field_deck"),3,17).disabled=preview
	if preview:v.button("返回战斗",1235,746,144,41,v.go.bind(""),1,17)
	elif m.nodes[g.s.pos][3]=="exit" and g.s.visited.size()>1:v.button("安全撤离",1235,746,144,41,v.act.bind("exit"),1,17)
	else:v.button("行囊",1235,746,144,41,v.go.bind("bag"),0,17)
	v.button("总览",1177,661,84,37,frame.bind(true),0,16)
	v.button("回到当前位置",1268,661,133,37,frame.bind(false),4,15)
	if g.tracking() and g.objective() in g.s.visited:
		v.tx("已找到线索   ·   安全撤离",43,123,300,41,17,v.GOLD)
	elif g.objective()>=0:
		v.button(task_title(),42,123,206,41,track,1,17).tooltip_text="定位"+site_name()
	select(-1)
func task_title():return "寻访"+g.s.invite if g.tracking() else "寻找铁甲战士"
func site_name():return m.nodes[g.objective()][0] if g.tracking() else "强盗营地"
func track():
	v.camera=coords[g.objective()]
	v.zoom=1.
	select(g.objective())
	queue_redraw()
func frame(all):
	v.camera=(lower+upper)*.5 if all else coords[g.s.pos]
	v.zoom=overview if all else 1.
	select(-1)
	queue_redraw()
func scout_pool(i):
	var groups=g.encounter_pool(i)
	if groups.is_empty():return
	var total=0
	for group in groups:total+=group.weight
	var local=groups[0]
	var ids=[]
	for k in local.ids:
		if not ids.has(k):ids.append(k)
	var w=484
	var x=908 if screen(i).x<720 else 48
	var height=108+46*ids.size()+68*(groups.size()-1)
	scout=v.panel(x,139,w,height,"0c202cfb","ac895c",14)
	scout.pivot_offset=Vector2(0 if x<720 else w,0)
	scout.scale=Vector2.ONE*.86
	scout.clip_contents=true
	scout.z_index=20
	var previous=v.book
	v.book=scout
	var kind=m.nodes[i][3]
	var title="首领池" if kind=="boss" else local.name+"  ·  怪物池"
	v.panel(20,15,44,44,"ecd6ad","ab8756",22)
	v.image(v.MAP+SYMBOL[kind]+".tres",23,18,38,38)
	v.tx(title,76,11,270,34,22,v.GOLD)
	if g.surge(i)>0:v.tx("强敌出没",312,11,148,34,18,"ff9775",2)
	v.tx(LEGEND[kind],76,43,230,29,16,v.DIM)
	if groups.size()>1:v.tx("本地 %d%%"%roundi(local.weight*100./total),320,43,140,29,16,v.IVORY,2)
	for j in ids.size():
		var k=ids[j]
		var y=84+j*46
		var rate=local.weight*100.*local.ids.count(k)/(total*local.ids.size())
		v.panel(17,y,450,41,"183543","294654",6)
		v.tx(g.world.monsters[k][0],29,y,213,40,17,v.IVORY)
		v.panel(248,y+16,130,9,"0a1c26","0a1c26",4)
		v.panel(248,y+16,1.3*rate,9,"e7bc68","e7bc68",4)
		v.tx(("%.1f"%rate).trim_suffix(".0")+"%",380,y,74,40,17,v.GOLD,2)
	for j in range(1,groups.size()):
		var group=groups[j]
		var names=[]
		for k in group.ids:
			var name=g.world.monsters[k][0]
			if name not in names:names.append(name)
		var y=92+46*ids.size()+(j-1)*68
		v.panel(17,y,450,62,"183543","294654",6)
		v.tx(group.name+"乱入   %.1f%%"%(group.weight*100./total),29,y+1,422,28,16,v.TEAL)
		v.tx("、".join(names),29,y+27,427,30,15,v.IVORY)
	v.book=previous
	v.Motion.appear(scout,0.,5)
func select(i):
	sync_fog()
	if not is_instance_valid(hint):return
	if i>=0 and i==g.objective() and not known.has(i):
		hover=i
		if is_instance_valid(scout):scout.hide()
		summary.text=task_title()+"   ·   "+site_name()
		hint.text="到达后安全撤离，带回线索" if g.tracking() else "穿过密林，与被围困的战士并肩作战"
		queue_redraw()
		return
	if not known.has(i):i=-1
	if hover!=i and i>=0:v.sfx("hover")
	if is_instance_valid(scout):
		scout.hide()
		scout.queue_free()
	hover=i
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if i in near else Control.CURSOR_DRAG
	var j=i if i>=0 else g.s.pos
	var n=m.nodes[j]
	var label=m.generator.biomes[zone_id(j)].name if zone_id(j)>=0 else m.title
	var line=label+"   ·   "+n[0]+"     "+LEGEND[n[3]]
	var combat=n[3] in g.BATTLES
	if combat:
		if i>=0 and not ally_fighting(i):scout_pool(j)
		if g.surge(j)>0:line+="    ·    强敌出没"
	if n[3]=="echo" and not cleared(j):line+="    ·    "+m.events[n[4]].choices[0].mentor
	if i>=0 and i!=g.s.pos and cleared(i):line+="  ·  已探索"
	if nearby.has(j):line+="    ·    "+"、".join(nearby[j])
	summary.text=line
	if i<0:hint.text=g.s.news
	elif i==g.s.pos:hint.text="当前位置"
	elif not lit.has(i):hint.text="视野外   ·   已记录地形"
	else:
		var move="行动 −1" if i in near else "未相邻"
		if i in near and ally_fighting(i):move="增援同伴   ·   下个回合加入"
		hint.text=move
	queue_redraw()
func ally_fighting(i):
	return g.native_engine and v.net.live and v.net.ally.get("pos",-1)==i and v.net.ally.get("stage")=="battle"
func cleared(i):return m.nodes[i][3] in ["cache","rest","event","echo"] and (i in g.s.visited or i in g.s.claimed)
func screen(i):return MID+(coords[i]-v.camera)*v.zoom
func locate(p):
	var target=g.objective()
	if target>=0 and screen(target).distance_to(p)<maxf(13,35*v.zoom):return target
	var best=-1
	var d=clampf(42.*v.zoom,11,51)
	for i in known:
		var dist=screen(i).distance_to(p)
		if dist<d:
			best=i
			d=dist
	return best
func _gui_input(event):
	if v.travel:return
	var p=event.position if event is InputEventMouse else Vector2.ZERO
	if event is InputEventMouseMotion:
		if dragging:
			if pressed_at.distance_to(p)>5:moved=true
			if moved:
				v.camera-=(p-pressed_at)/v.zoom
				v.camera=v.camera.clamp(lower,upper)
				pressed_at=p
				select(-1)
				return
		var i=locate(p)
		if hover!=i:select(i)
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var old=v.zoom
			v.zoom=clampf(old*(1.2 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.2),minf(overview,.218),1.6)
			v.camera+=(p-MID)*(1./old-1./v.zoom)
			select(locate(p))
		if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
		if event.pressed:
			dragging=true
			moved=false
			pressed_at=p
		elif dragging:
			dragging=false
			var i=locate(p)
			if moved or i<0 or event.button_index!=MOUSE_BUTTON_LEFT:return
			if v.zoom<.60:
				v.camera=coords[i]
				v.zoom=1.
				select(i)
			elif i in near and not preview:v.walk(i,screen(i)+position,screen(g.s.pos)+position)
func _process(delta):
	pulse+=delta
	if pulse>.055:
		pulse=0.
		queue_redraw()
func stamp(text,center,px,col):
	var x=v.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	var baseline=center+Vector2(-x,px*.36)
	draw_string_outline(v.font,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("271f22"))
	draw_string(v.font,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(col))
func _draw():
	if not v:return
	var z=v.zoom
	var rect=Rect2(-135,-85,1710,830)
	var positions={}
	var visible_ids=[]
	for i in known:
		var p=screen(i)
		positions[i]=p
		if not rect.has_point(p):continue
		visible_ids.append(i)
		if zone_id(i)<0:continue
		var tint=Color(zone_color(i),.43 if lit.has(i) else .32)
		var spread=Vector2(181,124)*z
		draw_texture_rect(pigment(),Rect2(p-spread,2.*spread),false,tint)
		if lit.has(i) and z>.64 and i%3==0:
			var mark=p+Vector2(51,-25)*z
			tint.a=.72
			match m.biomes[i]:
				0:
					draw_circle(mark,8*z,tint)
					draw_circle(mark+Vector2(11,-9)*z,3*z,tint)
					draw_circle(mark+Vector2(-7,10)*z,2*z,tint)
				1:
					draw_colored_polygon(PackedVector2Array([mark+Vector2(-8,9)*z,mark+Vector2(-6,-5)*z,mark+Vector2(12,-11)*z,mark+Vector2(6,4)*z]),tint)
					draw_line(mark-Vector2(12,-13)*z,mark+Vector2(6,-6)*z,tint,2)
				2:
					for j in 3:
						draw_line(mark+Vector2(j*5,-9)*z,mark+Vector2(j*5-8,9)*z,tint,2.4*z,true)
				3:
					for j in 5:
						var d=Vector2.from_angle(j*TAU/5.)*z
						draw_colored_polygon(PackedVector2Array([mark,mark+d.rotated(.5)*7,mark+d*14,mark+d.rotated(-.5)*7]),tint)
				4:
					for j in 3:
						var start=mark+Vector2(-11,j*7-6)*z
						draw_line(start,start+Vector2(15,0)*z,tint,2*z,true)
						draw_arc(start+Vector2(15,-3)*z,3*z,-PI,PI*.5,10,tint,2*z,true)
				5:
					for j in [Vector2(-7,-7),Vector2(7,-5),Vector2(0,7)]:
						draw_arc(mark+j*z,5*z,0,TAU,14,tint,2*z,true)
	var wave=sin(Time.get_ticks_msec()*.004)
	for edge in m.edges:
		if not known.has(edge[0]) or not known.has(edge[1]):continue
		var a=positions[edge[0]]
		var b=positions[edge[1]]
		if not rect.has_point(a) and not rect.has_point(b):continue
		var hot=g.s.pos in edge
		var color=Color("ae3e15" if hot else "452718a6")
		if not lit.has(edge[0]) or not lit.has(edge[1]):color=Color("acb7b5bb")
		if hot and hover in edge:color=Color("ffcf54")
		var direction=(b-a).normalized()
		if z<.60:draw_line(a,b,color,2 if hot else 1,true)
		else:draw_dashed_line(a+direction*21*z,b-direction*21*z,color,(5.+wave if hot else 3.)*z,6*z,true,true)
	for i in visible_ids:
		var p=positions[i]
		var n=m.nodes[i]
		var kind=n[3]
		var live=i in near
		var here=i==g.s.pos
		var remembered=not lit.has(i)
		var mate=v.net.ally.get("pos",-1)==i
		var done=cleared(i)
		var radius=clampf((10 if kind=="plain" and not here else 20)*z,5,31)*(1.17 if i==hover else 1.)
		if live or here or mate or i==hover:
			var col=Color("b12719" if here else "2175ad" if mate else "ffc14c")
			draw_circle(p,radius+5.+wave,col)
			draw_arc(p,radius+6.+wave,0,TAU,30,Color("5a3019"),1.8,true)
		draw_circle(p,radius,Color("91a7ad" if not lit.has(i) else "ecd6ad" if not done or here else "ad967f"))
		draw_arc(p,radius,0,TAU,30,Color("647d86" if remembered else zone_color(i)),maxf(1,3*z),true)
		if kind=="echo" and not done and not remembered:
			draw_arc(p,radius+2*z,0,TAU,32,Color("34e0d5"),maxf(1.,3*z),true)
		var icon=icons[kind]
		if icon and kind!="plain":draw_texture_rect(icon,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color.WHITE if not done or here else Color("635443a4"))
		if nearby.has(i):
			draw_circle(p+Vector2(-.8,-.85)*radius,maxf(4.,8*z),Color("ffb865"))
		if g.surge(i)>0:
			var danger_mark=p+Vector2(.84,-.77)*radius
			draw_circle(danger_mark,maxf(4,11*z),Color("fbd17a"))
			draw_circle(danger_mark,maxf(3,9.8*z),Color("ac3220"))
			if z>.5:stamp("!",danger_mark,roundi(16*z),"fff1bf")
		if mate:stamp("队友",p+Vector2(0,-radius-15),15,"83e8ff")
		if z<.61 and not (kind in ["exit","boss"] or here):continue
		if here or kind in ["boss","exit"] or hover==i or (z>.7 and kind!="plain" and (live or not done)):
			var text=n[0] if kind in ["exit","boss"] or hover==i else LEGEND[kind]
			if here:text="你在这里"
			elif kind=="boss":text=n[0]
			elif kind in g.BATTLES:text="强敌" if g.surge(i)>0 else LEGEND[kind]
			elif done:text="✓ "+text
			stamp(text,p+Vector2(0,radius+16),15 if z>.8 else 12,"b9ced6" if remembered else "ffdd77" if live or here else "fff3cd" if kind!="boss" else "ff9882")

	# The objective is a separate marker, never a reveal of terrain or actors.
	var target=g.objective()
	if target>=0:
		var spot=screen(target)
		var pin=spot.clamp(Vector2(66,76),Vector2(1370,571))
		if not Rect2(14,14,1412,632).has_point(spot):
			var along=(spot-pin).normalized()
			var arrow=pin+along*23
			var side=along.orthogonal()*11
			draw_colored_polygon(PackedVector2Array([arrow,pin+side,pin-side]),Color("ffcf69"))
			stamp(site_name(),pin-along*26,16,"ffde89")
			return
		pin=spot
		var r=clampf(34*z,14,44)
		draw_arc(pin,r,0,TAU,48,Color("ffcf69"),3,true)
		var tip=pin+Vector2(0,-r)
		draw_circle(tip,13,Color("66311a"))
		draw_arc(tip,13,0,TAU,24,Color("ffda83"),2,true)
		stamp("!",tip,19,"ffde89")
		stamp(site_name(),pin+Vector2(0,-r-28 if pin.y>r+40 else r+30),16,"ffde89")
