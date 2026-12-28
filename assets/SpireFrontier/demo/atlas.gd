extends Control
# One drawable map surface keeps the overview cheap even with hundreds of nodes.
const LEGEND={"exit":"撤离","weak":"遭遇","normal":"遭遇","rest":"营火","elite":"精英","cache":"搜刮","plain":"空地","echo":"力量回响","event":"事件","boss":"首领"}
const SYMBOL={"exit":"shop","weak":"monster","normal":"monster","rest":"rest","elite":"elite","echo":"unknown","event":"unknown","plain":"node_background","cache":"chest","boss":"chest_boss"}
const BiomeArt=preload("res://SpireFrontier/demo/biome_art.gd")
func zone_id(i):return g.Route.zone(m,i)
func zone_name(z):return "强盗营地" if z==6 else m.generator.biomes[z].name if z>=0 else m.title
func zone_color(i):return "a83622" if zone_id(i)==6 else m.generator.biomes[zone_id(i)].color if zone_id(i)>=0 else "634938"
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
var pins={}
var supply_zones=[]
var hint
var summary
var search_button
var pointer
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

var paintings=[]
func landscape():
	var layer=Control.new()
	layer.clip_contents=true
	layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(layer,0,60,1440,660)
	var columns=BiomeArt.columns(g.s.map)
	var art=BiomeArt.sheet(v,g.s.map)
	if not art:return
	for z in 7:
		var bounds=Rect2()
		var revealed=[]
		var active=false
		for i in m.nodes.size():
			if zone_id(i)!=z:continue
			if bounds.size==Vector2.ZERO:bounds=Rect2(coords[i],Vector2.ONE)
			else:bounds=bounds.expand(coords[i])
			if known.has(i):
				revealed.append(i)
				if lit.has(i):active=true
		if revealed.is_empty():continue
		var span=bounds.size+Vector2(218,161)
		var w=maxf(span.x,span.y*1.13)
		var h=maxf(span.y,span.x*.69)
		var origin=bounds.get_center()-Vector2(w,h)*.5
		var points=PackedVector2Array()
		for i in revealed:points.append(coords[i]-origin)
		points.resize(32)
		var sheet=TextureRect.new()
		sheet.mouse_filter=Control.MOUSE_FILTER_IGNORE
		sheet.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		sheet.stretch_mode=TextureRect.STRETCH_SCALE
		sheet.texture=art
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://SpireFrontier/demo/biome_ink.gdshader")
		mat.set_shader_parameter("columns",float(columns))
		mat.set_shader_parameter("tile",Vector2(z%columns,int(z/columns)))
		mat.set_shader_parameter("spots",points)
		mat.set_shader_parameter("count",mini(32,revealed.size()))
		mat.set_shader_parameter("opacity",.46 if active else .32)
		mat.set_shader_parameter("span",Vector2(w,h))
		sheet.material=mat
		layer.add_child(sheet)
		paintings.append([sheet,origin,Vector2(w,h),z,bounds.get_center(),revealed])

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
	landscape()
	supply_zones=material_targets()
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

# Only expose a broad search area, never individual terrain or roaming enemies.
func material_targets():
	if not m.has("biomes"):return []
	var rows=[]
	for key in g.s.contracts:rows.append(g.Chronicle.task(g,key))
	for k in g.s.taking:rows.append(g.Chronicle.story(g,k))
	var needs={}
	for row in rows:
		for id in row.get("cost",{}):
			var mat=g.world.materials[id]
			if mat.has("chance"):continue
			needs[id]=needs.get(id,0)+row.cost[id]
	for id in needs.keys():
		var safe=g.s.safe.filter(func(k):return g.material_id(k)==id)
		var have=g.s[g.world.materials[id].stock]+g.carried(id)
		for item in safe:have+=g.amount(item)
		if have>=needs[id]:needs.erase(id)
	if not needs:return []
	var found=[]
	for z in m.generator.biomes.size():
		var b=m.generator.biomes[z]
		var area=[]
		var sources={}
		for i in m.nodes.size():
			if zone_id(i)!=z:continue
			area.append(coords[i])
			if m.nodes[i][3]=="cache" and not cleared(i):
				for id in m.cache_materials.get(b.name,[]):sources[id]=true
			if m.nodes[i][3] in g.BATTLES and not g.boss_cleared(i):
				for group in g.encounter_pool(i):
					for enemy in group.ids:
						for id in m.trophies.get(enemy,[]):sources[id]=true
		var names=[]
		for id in needs:
			if sources.has(id):names.append(g.world.materials[id].name)
		if not names or not area:continue
		var bounds=Rect2(area[0],Vector2.ZERO)
		for p in area:bounds=bounds.expand(p)
		var mid=bounds.get_center()
		var radius=0.
		for p in area:radius=maxf(radius,p.distance_to(mid))
		found.append([mid,radius+51,"、".join(names)])
	return found

func draw_targets(wave):
	for mark in supply_zones:
		var p=MID+(mark[0]-v.camera)*v.zoom
		var radius=mark[1]*v.zoom
		draw_circle(p,radius,Color("e68fff17"))
		draw_arc(p,radius,0,TAU,112,Color("492449dc"),6,true)
		draw_arc(p,radius,0,TAU,112,Color("f89eff"),3+wave*.5,true)
		var tag="任务材料  ·  "+mark[2]
		var w=v.font.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+28
		var pos=p-Vector2(0,radius)
		draw_rect(Rect2(pos-Vector2(w*.5,15),Vector2(w,30)),Color("311e40ed"))
		stamp(tag,pos,15,"ffceff")

func sync_fog():
	for patch in paintings:
		patch[0].position=MID+(patch[1]-v.camera)*v.zoom
		patch[0].size=patch[2]*v.zoom
	fog.set_shader_parameter("camera",v.camera)
	fog.set_shader_parameter("zoom",v.zoom)
	if is_instance_valid(search_button):place_search()

func place_search():
	var p=screen(g.s.pos)+position
	var here=Rect2(0,60,1440,660).has_point(p)
	var w=search_button.size.x
	var h=search_button.size.y
	if not here:
		# A panned-away cache is still accessible without moving the camera.
		search_button.position=Vector2(1076-w,745)
		pointer.hide()
		return
	var clearance=clampf(20*v.zoom,7,31)+22
	if not v.net.at_place(g.s.pos).is_empty():clearance+=20
	var above=p.y-clearance-h>=119
	var y=p.y-clearance-h if above else p.y+clearance+24
	var x=clampf(roundf(p.x-w*.5),12,1428-w)
	if not above and x<283:x=283
	search_button.position=Vector2(x,roundf(y))
	pointer.visible=p.x>=x and p.x<=x+w
	pointer.position=Vector2(clampf(p.x-x,18,w-18),h-2 if above else 2)
	pointer.scale.y=1 if above else -1

func node_action(exit_here=false):
	var count=g.s.floor.size()
	var text="安全撤离" if exit_here else "搜刮  ·  %d"%count if count else "查看空箱"
	search_button=v.button(text,0,0,136,42,v.act.bind("exit" if exit_here else "search_cache"),1,19)
	search_button.name="SafeExit" if exit_here else "SearchCache"
	search_button.tooltip_text="带回战利品并结束本次远征" if exit_here else "可反复查看，最后一人离开后清空。"
	var edge=Color("115042" if exit_here else "622d16")
	var fill=Color("71ffbf" if exit_here else "ffbe30" if count else "91c2bf")
	for state in ["normal","hover","pressed"]:
		var color=fill if state=="normal" else fill.lightened(.29) if state=="hover" else fill.darkened(.16)
		var style=v.box(color,edge,14)
		style.set_border_width_all(3)
		style.shadow_color=Color("4cf9b79c" if exit_here else "ffac28ac" if count else "14363c99")
		style.shadow_size=8
		search_button.add_theme_stylebox_override(state,style)
		if state=="normal" and (exit_here or count):
			var pulse_tween=search_button.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			pulse_tween.tween_property(style,"shadow_size",14,.72)
			pulse_tween.tween_property(style,"shadow_size",7,.72)
	for key in ["font_color","font_hover_color","font_pressed_color"]:search_button.add_theme_color_override(key,Color("342013"))
	search_button.add_theme_color_override("font_outline_color",Color("ffefa895"))
	search_button.add_theme_constant_override("outline_size",2)
	pointer=Polygon2D.new()
	pointer.polygon=PackedVector2Array([Vector2(-12,0),Vector2(12,0),Vector2(0,13)])
	pointer.color=edge
	search_button.add_child(pointer)
	var gem=Polygon2D.new()
	gem.polygon=PackedVector2Array([Vector2(-9,-2),Vector2(9,-2),Vector2(0,9)])
	gem.color=fill
	pointer.add_child(gem)
	place_search()

func controls():
	v.panel(-1,720,1442,92,"0d1d27ee","493f36",0)
	summary=v.tx("",54,734,852,37,19,v.GOLD)
	hint=v.tx("",55,770,863,28,15,v.IVORY)
	hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.mouse_filter=Control.MOUSE_FILTER_PASS
	if not preview:
		v.finale.field()
		if g.at_cache():node_action()
		elif m.nodes[g.s.pos][3]=="exit" and (g.s.visited.size()>1 or g.s.get("hidden_won",false)):node_action(true)
		if g.fires_left():
			v.button("调整牌组   ·   营火修理 ×%d"%g.fires_left(),965,746,254,41,v.go.bind("field_deck"),1,17)
		else:v.button("牌组与耐久",1090,746,134,41,v.go.bind("field_deck"),3,17)
	if preview:v.button("返回事件" if v.s.stage=="event" else "返回战斗",1235,746,144,41,v.close_chart if v.inside_engine else v.go.bind(""),1,17)
	else:v.button("行囊",1235,746,144,41,v.go.bind("bag"),0,17)
	v.button("总览",1177,661,84,37,frame.bind(true),0,16)
	v.button("回到当前位置",1268,661,133,37,frame.bind(false),4,15)
	var top=124
	if not preview:
		v.button("任务簿",42,top,114,39,v.diary.open,0,16)
		if g.Chronicle.box_size(g.s):v.button("安全箱",163,top,114,39,v.go.bind("locker"),3,16)
		top+=47
	if g.tracking() and g.objective() in g.s.visited:
		v.tx("已找到线索   ·   安全撤离",43,top,300,41,17,v.GOLD)
		top+=44
	elif g.objective()>=0:
		var title="寻访"+g.s.invite if g.tracking() else "寻找铁甲战士"
		pins[g.objective()]=[title,"到达后安全撤离，带回线索" if g.tracking() else "与被围困的战士并肩作战"]
	var action_added=false
	for k in g.s.taking:
		var row=g.Chronicle.story(g,k)
		var where=g.Chronicle.target(g,k)
		if where>=0:
			var hint_text=g.Chronicle.objective_text(g,row)
			var label=row.title
			if row.has("step"):
				label+="  ·  第%d段"%row.step
				hint_text="新线索　"+row.prompt+"\n任务目标　"+hint_text
			if pins.has(where):
				pins[where][1]+="    ·    "+hint_text
				pins[where][0]=label+" 等"
			else:pins[where]=[label,hint_text]
			if where==g.s.pos and row.has("site") and not preview and not action_added:
				action_added=true
				v.button(row.action,467,643,499,53,v.act.bind("inspect_site",g.Chronicle.LINES.find(k)),1,19)
		elif k in g.s.found:
			v.tx("已取得   ·   "+row.proof,42,top,355,41,17,v.GOLD)
			top+=44
	for job in g.s.get("blue_jobs",[]):
		var node=g.Hunts.target(g,job)
		if node<0:continue
		var name=g.plan_name(job.plan)
		var tip="在%s击败%s，必定掉落「%s」蓝图。"%[m.nodes[node][0],g.world.monsters[job.enemy][0],name]
		pins[node]=["蓝图 · "+name,tip]
	for target in pins:
		v.button(pins[target][0],42,top,234,40,track.bind(target),1,16).tooltip_text=pins[target][1]
		top+=46
	select(-1)

func track(target):
	v.camera=coords[target]
	v.zoom=1.
	select(target)
	queue_redraw()
func frame(all):
	v.camera=(lower+upper)*.5 if all else coords[g.s.pos]
	v.zoom=overview if all else 1.
	select(-1)
	queue_redraw()
const ScoutActor=preload("res://SpireFrontier/demo/scout_actor.gd")
func scout_pool(i):
	var ids=g.scout_ids(i)
	# These are combat slots on a single background creature.
	var crab="crusher" in ids and "rocket" in ids and "crusher" in g.s.seen and "rocket" in g.s.seen
	if crab:ids.erase("rocket")
	if ids.is_empty():return
	# The elemental sanctuary can have 14 candidates. Keep every row above
	# the bottom controls even with the party banner visible.
	var compact=ids.size()>9
	var cols=4 if compact else mini(3,ids.size())
	var pitch=110 if compact else 142
	var header=62 if compact else 70
	var w=536 if compact else maxi(322,cols*154+32)
	var x=1392-w if screen(i).x<854 else 316
	var height=header+(6 if compact else 18)+pitch*ceili(ids.size()/float(cols))
	scout=v.panel(x,152 if v.net.live and x>720 else 132,w,height,"0b1c28fa","b99a68",14)
	scout.pivot_offset=Vector2(0 if x<720 else w,0)
	scout.clip_contents=true
	scout.z_index=20
	var previous=v.book
	v.book=scout
	var kind=m.nodes[i][3]
	v.panel(19,17,42,42,"ecd6ad","ab8756",21)
	v.image(v.MAP+SYMBOL[kind]+".tres",22,20,36,36)
	var fixed=g.fixed_encounter(i)
	v.tx("固定遭遇" if fixed else "可能出现的敌人",74,12,148,44,20,v.GOLD)
	if g.surge(i)>0:v.tx("强敌出没",w-110,14,94,40,16,"ff9775",1)
	var native=v.Native.new(v)
	var width=float(w-30)/cols
	for j in ids.size():
		var id=ids[j]
		var y=header+int(j/cols)*pitch
		var caption_y=y+pitch-46
		var cx=15+(j%cols+.5)*width
		var frame=v.panel(cx-width*.5+4,y,width-8,pitch-8,"162d38","354c53",10)
		frame.clip_contents=true
		if id not in g.s.seen:
			v.image(v.MAP+"unknown.tres",cx-30,y+(pitch-106)*.5,60,60)
			v.tx("未知",cx-width*.5,caption_y,width,31,16,v.DIM,1)
			continue
		if not ScoutActor.show_actor(native,frame,id):
			v.image(v.MAP+"unknown.tres",cx-30,y+(pitch-106)*.5,60,60)
		var label=g.world.scout_names[id] if g.world.scout_names.has(id) else g.world.monsters[id][0]
		if crab and id=="crusher":label="帝皇蟹"
		var label_size=clampi(floori((width-12)/maxi(1,label.length())),10,15)
		v.tx(label,cx-width*.5,caption_y,width,31,label_size,v.IVORY,1)
	v.book=previous
	v.Motion.appear(scout,0.,5)
func select(i):
	# Hiding a hovered map can emit mouse_exited after a return to camp.
	if not g.s.has("pos"):return
	sync_fog()
	if not is_instance_valid(hint):return
	if i>=0 and i in pins and not known.has(i):
		hover=i
		if is_instance_valid(scout):scout.hide()
		summary.text=pins[i][0]+"   ·   "+m.nodes[i][0]
		hint.tooltip_text=pins[i][1]
		hint.text=pins[i][1].split("\n")[-1]
		queue_redraw()
		return
	if not known.has(i):i=-1
	if hover!=i and i>=0:v.sfx("hover")
	if is_instance_valid(scout):
		scout.hide()
		scout.queue_free()
	hover=i
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if i in near and not preview else Control.CURSOR_DRAG
	var j=i if i>=0 else g.s.pos
	var n=m.nodes[j]
	var label=zone_name(zone_id(j))
	var line=label+"   ·   "+n[0]+"     "+LEGEND[n[3]]
	if g.boss_cleared(j):line+="   ·   已击败，可通行"
	var combat=n[3] in g.BATTLES and not g.boss_cleared(j)
	if combat:
		var fixed=g.fixed_encounter(j)
		if fixed:
			line+="   ·   固定遭遇"
			if g.world.monsters.has(fixed) and g.scout_ids(j).all(func(id):return id in g.s.seen):
				line+="   "+g.world.monsters[fixed][0]
		if i>=0 and not ally_fighting(i):scout_pool(j)
		if g.surge(j)>0:line+="    ·    强敌出没"
	if n[3]=="echo" and not cleared(j):line+="    ·    "+m.events[n[4]].choices[0].mentor
	if i>=0 and i!=g.s.pos and cleared(i):line+="  ·  已探索"
	if nearby.has(j):line+="    ·    "+"、".join(nearby[j])
	summary.text=line
	if preview and v.inside_engine:hint.text="战斗中仅供查看    ·    拖动平移，滚轮缩放"
	elif i<0:hint.text=g.s.news if g.s.news else g.Chronicle.lead_hint(g)
	elif i in pins:hint.text=pins[i][1]
	elif i==g.s.pos:hint.text="当前位置"
	elif not lit.has(i):hint.text="视野外   ·   已记录地形"
	else:
		var move="点击前往" if i in near else "未相邻"
		if i in near and i not in g.adjacent():move="飞行   ·   羽翼之靴剩余 %d 次"%g.s.gift.charges
		if i in near and ally_fighting(i):move="增援同伴   ·   下个回合加入"
		hint.text=move
	hint.tooltip_text=hint.text
	if "\n" in hint.text:hint.text=hint.text.split("\n")[-1]
	queue_redraw()
func ally_fighting(i):
	return g.native_engine and v.net.live and v.net.has_battle(i)
func cleared(i):
	if g.boss_cleared(i):return true
	if g.at_cache() and i==g.s.pos:return g.s.floor.is_empty()
	if m.nodes[i][3]=="cache" and v.net.live and v.net.at_place(i).any(func(player):return player.get("cache",false)):return false
	return m.nodes[i][3] in ["cache","rest","event","echo"] and (i in g.s.visited or i in g.s.claimed)
func screen(i):return MID+(coords[i]-v.camera)*v.zoom
func locate(p):
	for target in pins:
		if screen(target).distance_to(p)<maxf(13,35*v.zoom):return target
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
		var tint=Color(zone_color(i),.19 if lit.has(i) else .14)
		var spread=Vector2(181,124)*z
		draw_texture_rect(pigment(),Rect2(p-spread,2.*spread),false,tint)
	for patch in paintings:
		var z_id=patch[3]
		var center=MID+(patch[4]-v.camera)*z
		if patch[5].size()<3 or not patch[5].any(func(i):return positions[i].distance_to(center)<178*z):continue
		var best=center
		var space=-1.
		for step in 12:
			var p=center+Vector2(75*z,52*z)*Vector2.from_angle(step*TAU/12.)
			var gap=INF
			for i in patch[5]:gap=minf(gap,minf(positions[i].distance_to(p),(positions[i]+Vector2(0,32*z)).distance_to(p)))
			if gap>space:
				space=gap
				best=p
		if space>47 and z>.5:stamp(zone_name(z_id),best,clampi(roundi(21*z),15,25),"f1d691")
	var wave=sin(Time.get_ticks_msec()*.004)
	draw_targets(wave)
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
		var mates=v.net.at_place(i)
		var mate=not mates.is_empty()
		var done=cleared(i)
		var radius=clampf((10 if kind=="plain" and not here else 20)*z,5,31)*(1.17 if i==hover else 1.)
		if kind=="exit":
			radius=maxf(radius,10.)
			draw_circle(p,radius+14+wave*2,Color("28ffac41"))
			draw_arc(p,radius+10+wave*2,0,TAU,48,Color("083b3b"),6,true)
			draw_arc(p,radius+10+wave*2,0,TAU,48,Color("76ffca"),3,true)
		if live or here or mate or i==hover:
			var col=Color("b12719" if here else "2175ad" if mate else "ffc14c")
			draw_circle(p,radius+5.+wave,col)
			draw_arc(p,radius+6.+wave,0,TAU,30,Color("5a3019"),1.8,true)
		draw_circle(p,radius,Color("87ffcd" if kind=="exit" else "91a7ad" if not lit.has(i) else "ecd6ad" if not done or here else "ad967f"))
		draw_arc(p,radius,0,TAU,30,Color("647d86" if remembered else zone_color(i)),maxf(1,3*z),true)
		if kind=="echo" and not done and not remembered:
			draw_arc(p,radius+2*z,0,TAU,32,Color("34e0d5"),maxf(1.,3*z),true)
		var icon=icons[kind]
		if icon and kind!="plain":draw_texture_rect(icon,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color.WHITE if not done or here else Color("635443a4"))
		if kind in ["normal","weak","elite"] and g.fixed_encounter(i):
			var mark=p+Vector2(-.83,-.73)*radius
			var r=clampf(9*z,3,13)
			draw_circle(mark,r+1.4,Color("102e35"))
			draw_circle(mark,r,Color("9dbaba" if remembered else "70e3dd"))
			if z>=.7:stamp("定",mark,clampi(roundi(r*1.25),10,16),"e8ffff")
		if i in g.s.get("gift",{}).get("marked",[]):stamp("1 HP",p-Vector2(0,radius+12),15,"ffbf91")
		if nearby.has(i):
			draw_circle(p+Vector2(-.8,-.85)*radius,maxf(4.,8*z),Color("ffb865"))
		if g.surge(i)>0 and not done:
			var danger_mark=p+Vector2(.84,-.77)*radius
			draw_circle(danger_mark,maxf(4,11*z),Color("fbd17a"))
			draw_circle(danger_mark,maxf(3,9.8*z),Color("ac3220"))
			if z>.5:stamp("!",danger_mark,roundi(16*z),"fff1bf")
		if mate:stamp(" ".join(mates.map(func(m):return str(m.slot+1)+"P")),p+Vector2(0,-radius-15),15,"83e8ff")
		if z<.61 and not (kind in ["exit","boss"] or here):continue
		if here or kind in ["boss","exit"] or hover==i or (z>.7 and kind!="plain" and (live or not done)):
			var text=n[0] if kind in ["exit","boss"] or hover==i else LEGEND[kind]
			if here:text="你在这里"
			elif kind=="boss":text="已击败" if done else n[0]
			elif kind=="exit":text="撤离" if z<.65 else "撤离 · "+n[0]
			elif kind in g.BATTLES:text="强敌" if g.surge(i)>0 else LEGEND[kind]
			elif done:text="✓ "+text
			stamp(text,p+Vector2(0,radius+16),15 if z>.8 else 12,"82ffce" if kind=="exit" else "b9ced6" if remembered else "ffdd77" if live or here else "fff3cd" if kind!="boss" else "ff9882")

	# The objective is a separate marker, never a reveal of terrain or actors.
	for target in pins:
		var spot=screen(target)
		var pin=spot.clamp(Vector2(94,76),Vector2(1346,571))
		if pin.x<315 and pin.y<257:pin.y=266
		if not Rect2(14,14,1412,632).has_point(spot):
			var along=(spot-pin).normalized()
			var arrow=pin+along*23
			var side=along.orthogonal()*11
			draw_colored_polygon(PackedVector2Array([arrow,pin+side,pin-side]),Color("ffcf69"))
			stamp(pins[target][0],pin-along*26,16,"ffde89")
			continue
		pin=spot
		var r=clampf(34*z,14,44)
		draw_arc(pin,r,0,TAU,48,Color("ffcf69"),3,true)
		var tip=pin+Vector2(0,-r)
		draw_circle(tip,13,Color("66311a"))
		draw_arc(tip,13,0,TAU,24,Color("ffda83"),2,true)
		stamp("!",tip,19,"ffde89")
		stamp(pins[target][0],pin+Vector2(0,-r-28 if pin.y>r+40 else r+30),16,"ffde89")
