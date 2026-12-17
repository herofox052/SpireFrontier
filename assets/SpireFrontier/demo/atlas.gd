extends Control
# One drawable map surface keeps the overview cheap even with hundreds of nodes.
const LEGEND={"exit":"撤离","weak":"遭遇","normal":"遭遇","rest":"休息","elite":"精英","rescue":"营救","cache":"补给","boss":"首领"}
const SYMBOL={"exit":"shop","weak":"monster","normal":"monster","rest":"rest","elite":"elite","rescue":"unknown","cache":"chest","boss":"chest_boss"}
const COLORS=["5d51a6","428650","b45423"]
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
var scout
var native

func attach(view,inspect):
	v=view
	g=v.g
	m=g.region()
	preview=inspect
	near=g.neighbors()
	for n in m.nodes:coords.append(Vector2(n[1],n[2]))
	for type in SYMBOL:icons[type]=v.texture(v.MAP+SYMBOL[type]+".tres")
	v.put(self,0,60,1440,660)
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():select(-1))
	if v.last_node!=g.s.pos:
		v.last_node=g.s.pos
		v.camera=coords[g.s.pos]
		v.zoom=1.
	clip_contents=true

func controls(scene):
	native=scene
	v.panel(0,720,1440,90,"0e1e28fb","916b40",0)
	summary=v.tx("",27,725,953,38,20,v.GOLD)
	hint=v.tx("",27,763,1000,36,16,v.IVORY)
	v.button("调整牌组",1045,741,164,48,v.go.bind("field_deck"),3,19).disabled=preview
	if preview:v.button("返回战斗",1219,741,188,48,v.go.bind(""),1)
	elif m.nodes[g.s.pos][3]=="exit" and g.s.visited.size()>1:v.button("安全撤离",1219,741,188,48,v.act.bind("exit"),1,20)
	else:v.button("行囊",1219,741,188,48,v.go.bind("bag"))
	v.panel(19,620,312,84,"101d28ed","957349",10)
	for i in 3:
		v.tx(m.generator.biomes[i].name,24+i*101,625,98,30,16,["c8bcff","a7eda2","ffb77e"][i],1)
	v.tx("滚轮缩放   ·   拖动地图   ·   点击金圈移动",22,658,305,39,15,v.IVORY,1)
	v.button("全图",1166,658,113,46,frame.bind(true))
	v.button("回到当前位置",1280,658,141,46,frame.bind(false),4,16)
	select(-1)
func frame(all):
	v.camera=coords[0 if all else g.s.pos]
	v.zoom=.218 if all else 1.
	select(-1)
	queue_redraw()
func scout_enemy(i,k,effect,intruder):
	if not ClassDB.class_exists("SpineSprite"):return
	var units=g.world.preview_groups.get(k,[k])
	var px=955 if screen(i).x<720 else 65
	scout=v.panel(px,139,416,239,"0d1f2afa","bc9760",13)
	scout.clip_contents=true
	scout.z_index=20
	var old=v.book
	v.book=scout
	v.tx(("乱入 · " if intruder else "")+g.world.monsters[k][0],5,9,406,39,21,v.GOLD,1)
	v.tx("生命   /   格挡   /   攻击     "+effect,8,194,400,35,17,v.TEAL,1)
	for j in units.size():
		native.creature(scout,units[j],208+(j-(units.size()-1)*.5)*minf(160.,354./units.size()),180,mini(124,356/units.size()),false)
	v.book=old
	v.Motion.appear(scout,0.,6)
func select(i):
	if not is_instance_valid(hint):return
	if hover!=i and i>=0:v.sfx("hover")
	if is_instance_valid(scout):
		scout.hide()
		scout.queue_free()
	hover=i
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if i in near else Control.CURSOR_DRAG
	var j=i if i>=0 else g.s.pos
	var n=m.nodes[j]
	var biome=m.generator.biomes[m.biomes[j]]
	var effect="%.1f 倍"%(g.danger(j)/100.)
	var label="林心" if j==0 else biome.name
	var line=label+"    /    "+n[0]+" · "+LEGEND[n[3]]+"    /    第 %d 圈    %s"%[m.rings[j],effect]
	var k=g.s.encounters.get(str(j),"")
	if k!="":
		var intruder=n[3]!="boss" and not k in biome.get(n[3],[])
		if i>=0 and not cleared(i):scout_enemy(i,k,effect,intruder)
		line+="    /    "+("乱入 · " if intruder else "")+g.world.monsters[k][0]
	if i>=0 and i!=g.s.pos and cleared(i):line+="  ·  已探索"
	summary.text=line
	if i<0:hint.text=g.s.news
	elif i==g.s.pos:hint.text="当前位置"
	else:
		var move="相邻地点，可前往" if i in near else "沿相连路线抵达"
		if k!="" and not cleared(i):move+="    ·    生命、格挡与攻击伤害均按 "+effect+" 计算。可先调整牌组。"
		hint.text=move
	queue_redraw()
func cleared(i):return i in g.s.visited or i in g.s.claimed
func screen(i):return MID+(coords[i]-v.camera)*v.zoom
func locate(p):
	var best=-1
	var d=clampf(42.*v.zoom,11,51)
	for i in coords.size():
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
				v.camera=v.camera.clamp(Vector2(-1216,-827),Vector2(2656,1637))
				pressed_at=p
				select(-1)
				return
		var i=locate(p)
		if hover!=i:select(i)
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var old=v.zoom
			v.zoom=clampf(old*(1.2 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.2),.218,1.6)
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
			if v.zoom<.60 or not i in near:
				v.camera=coords[i]
				v.zoom=1.
				select(i)
			elif not preview:v.walk(i,screen(i)+position,screen(g.s.pos)+position)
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
	var positions=[]
	var visible_ids=[]
	for i in coords.size():
		var p=screen(i)
		positions.append(p)
		if not rect.has_point(p):continue
		visible_ids.append(i)
		var tint=Color(COLORS[m.biomes[i]],.235 if i else .04)
		var poly=PackedVector2Array()
		var origin=MID+(Vector2(720+round((coords[i].x-720)/88.)*88,405+round((coords[i].y-405)/112.)*112)-v.camera)*z
		for j in 6:
			var a=PI/6.+j*PI/3.
			poly.append(origin+Vector2(102*cos(a),75*sin(a))*z)
		draw_colored_polygon(poly,tint)
		# Small ink drops, leaves and claw marks on the game parchment.
		if z>.64 and i%3==0:
			var mark=p+Vector2(51,-25)*z
			tint.a=.44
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
	var wave=sin(Time.get_ticks_msec()*.004)
	for edge in m.edges:
		var a=positions[edge[0]]
		var b=positions[edge[1]]
		if not rect.has_point(a) and not rect.has_point(b):continue
		var hot=g.s.pos in edge
		var color=Color("ae3e15" if hot else "452718a6")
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
		var mate=v.net.ally.get("pos",-1)==i
		var done=cleared(i)
		var radius=clampf(23*z,6,33)*(1.17 if i==hover else 1.)
		if live or here or mate or i==hover:
			var col=Color("b12719" if here else "2175ad" if mate else "ffc14c")
			draw_circle(p,radius+5.+wave,col)
			draw_arc(p,radius+6.+wave,0,TAU,30,Color("5a3019"),1.8,true)
		draw_circle(p,radius,Color("ecd6ad" if not done or here else "ad967f"))
		draw_arc(p,radius,0,TAU,30,Color(COLORS[m.biomes[i]]),maxf(1,3*z),true)
		var icon=icons[kind]
		if kind=="boss":icon=v.texture("res://images/ui/run_history/"+("ceremonial_beast" if n[4]=="ceremonial_beast" else "the_kin")+"_boss.png")
		if icon:draw_texture_rect(icon,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color.WHITE if not done or here else Color("635443a4"))
		if mate:stamp("队友",p+Vector2(0,-radius-15),15,"83e8ff")
		if z<.61 and not (kind in ["exit","boss"] or here):continue
		var k=g.s.encounters.get(str(i),"")
		if here or kind in ["boss","exit"] or z>.8 or live or hover==i:
			var text=(g.world.monsters[k][0] if k!="" and not done else n[0])
			if here:text="你在这里"
			elif done:text="✓ "+n[0]
			if k!="" and not done:text+="  %.1f倍"%(g.danger(i)/100.)
			stamp(text,p+Vector2(0,radius+16),mini(15 if z>.8 else 12,maxi(11,int(159*z/maxi(1,text.length()-2)))),"ffdd77" if live or here else "fff3cd" if kind!="boss" else "ff9882")
