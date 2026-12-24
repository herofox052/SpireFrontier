extends Node2D

# All dimensions are relative to the combatant's foot, including the anchors
# painted on the creature. Motion is local. Progress comes only from the host.
const BOAT=preload("res://SpireFrontier/demo/art/lantern/props.png")
const BATTLE=preload("res://SpireFrontier/demo/art/finale/battle_props.png")
const Organic=preload("res://SpireFrontier/demo/threshold_organic.gd")
const Machine=preload("res://SpireFrontier/demo/threshold_machine.gd")
enum Prop { NAIL, WRAITH, HEART, SHEARS, COCOON, STAR, GLASS, SABER, STRIKE, GUARD, LAMP, EMBER }
# Hand-aligned alpha bounds. The cards and the wraith have different widths.
const CROPS=[
	Rect2(110,4,169,353),Rect2(394,1,289,357),Rect2(766,4,287,354),Rect2(1124,1,288,357),
	Rect2(60,362,242,354),Rect2(373,367,340,328),Rect2(785,363,237,352),Rect2(1094,363,341,347),
	Rect2(47,724,269,355),Rect2(408,724,271,355),Rect2(770,724,272,355),Rect2(1134,724,272,355)]
const INK=Color("130e21")
const BRASS=Color("ad6a35")
const GOLD=Color("ffbc40")
const LIGHT=Color("fff9c4")
const MIST=Color("55f7dd")
const WATER=Color("63cfff")
const BLOOD=Color("ff3753")
const FIRE=Color("ff7131")
const LEAF=Color("b2fa75")
const VIOLET=Color("d595ff")
const SKULLS=[Vector2(-71,-354),Vector2(-30,-346),Vector2(13,-344),Vector2(69,-346),Vector2(115,-339),Vector2(171,-337)]
const RIVETS=[Vector2(-8,-304),Vector2(-99,-193),Vector2(78,-196)]
const PARTS=[Vector2(-52,-376),Vector2(-88,-320),Vector2(-17,-266)]
const VOID=Vector2(0,-209)
const WRIST=Vector2(26,-205)
const BLADE=Vector2(-103,-145)

var ident=-1
var turn=0
var chosen=0
var hover=-1
var form=-1
var state=PackedInt32Array()
var old=PackedInt32Array()
var before=PackedInt32Array()
var clock=0.0
var round_age=9.0
var age=9.0
var hurt=0.0
var swing=0.0
var select_age=9.0
var water_y=-24.0
var impact=VOID
var nail_font:Font
var pieces=[]

func _ready():
	nail_font=SystemFont.new()
	nail_font.font_names=PackedStringArray(["Microsoft YaHei UI","Noto Sans CJK SC","PingFang SC"])
	for region in CROPS:
		var tile=AtlasTexture.new()
		tile.atlas=BATTLE
		tile.region=region
		tile.filter_clip=true
		pieces.append(tile)

func _show_item(tex,p,h,angle=0.,tint=Color.WHITE):
	if h<=.01 or tint.a<=.01:return
	var size=tex.get_size()*(float(h)/tex.get_height())
	draw_set_transform(p,angle)
	var dst=Rect2(-size*.5,size)
	draw_texture_rect(tex,Rect2(dst.position+Vector2(2,3),size),false,Color(.04,.02,.09,tint.a*.58))
	draw_texture_rect(tex,dst,false,tint)
	draw_set_transform(Vector2.ZERO)

func sync(id,round_id,choice,shape,values):
	var incoming=PackedInt32Array(values)
	if not state.is_empty():
		if incoming!=state:
			old=state
			age=0.0
		if turn!=round_id:
			round_age=0.0
			before=state
			hover=-1
		if chosen!=choice:select_age=0.0
	else:
		old=incoming
		before=incoming
		if incoming.size()>1:water_y=-27.-incoming[1]*44.
	ident=9 if id==18 else id
	turn=round_id
	chosen=choice
	form=shape
	state=incoming
	queue_redraw()

func preview(option):
	if hover!=option:select_age=0.0
	hover=option
	queue_redraw()

func _flag():
	return Vector2(-152,-275)

# Option indices, kept in sync with SfGate.Plan(). The point is local to
# this node, not the viewport. Never claim strategy-only controls as targets.
func targets() -> Dictionary:
	if state.is_empty():return {}
	match ident:
		8:
			if state[5] and (state[1]>=0 or state[4]==2):
				var flag=_flag()
				return {1:Vector3(flag.x,flag.y,68)}
		11:
			var order=state[1]
			if state[2]<state[3] and (not state[4] or state[2]>0 or (state[0]&(1<<order))):
				var rivet=RIVETS[order]
				return {2:Vector3(rivet.x,rivet.y,42)}
		13:
			if state[4]==0:
				return {0:Vector3(WRIST.x,WRIST.y,42),1:Vector3(BLADE.x,BLADE.y,59)}
		14:
			var part=state[1]
			if state[2] and part in [1,2] and not (state[0]&(1<<part)) and not state[5]:
				var p=PARTS[part]
				return {1:Vector3(p.x,p.y,37)}
	return {}

func has_body_target() -> bool:
	if state.is_empty():return false
	match ident:
		8:return state[5]==1 and (state[1]>=0 or state[4]==2)
		11:return true
		14:return state[0]==7 or (state[2]==1 and state[1] in [1,2] and state[5]==0)
	return false

# Both conditions come from the same tower snapshot as the actual damage.
# Standalone previews can still supply the original, shorter array.
func cooling_block() -> int:
	return state[8] if state.size()>8 and state[8]>0 else 423

func repair_limit() -> int:
	return state[9] if state.size()>9 and state[9]>0 else 531

func perform(action):
	if action=="Hit":
		hurt=.36
		var hit=targets().get(chosen,Vector3(VOID.x,VOID.y,0))
		impact=Vector2(hit.x,hit.y)
	if action in ["Attack","Cast"]:swing=.83
	queue_redraw()

func _process(dt):
	clock+=dt
	round_age+=dt
	age+=dt
	select_age+=dt
	swing=maxf(0,swing-dt)
	hurt=maxf(0,hurt-dt)
	if ident==9 and state.size()>=2:
		water_y=lerpf(water_y,-27.-state[1]*44.,1.-exp(-dt*6.))
	queue_redraw()

func _draw():
	if state.is_empty():return
	match ident:
		8:_forest()
		9:_harbor()
		10:_procession()
		11:_ark()
		12:_queen()
		13:_sun()
		14:_tower()
		15:_other()
	if hurt>0.:_burst(impact,1.-hurt/.36,LIGHT,48.)

func _focus():
	return hover if hover>=0 else chosen

func _glow(pos,r,c,brightness=1.0):
	for k in range(7,0,-1):
		draw_circle(pos,r*k/7.,Color(c,(.135-k*.014)*brightness))

func _ray(a,b,c,w=2.):
	draw_line(a,b,c,w,true)

func _flare(p,r,c,alpha=1.):
	var col=Color(c,alpha)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-r,0),p+Vector2(-r*.19,-r*.16),p+Vector2(0,-r*1.3),p+Vector2(r*.19,-r*.16),p+Vector2(r,0),p+Vector2(r*.19,r*.16),p+Vector2(0,r*1.3),p+Vector2(-r*.19,r*.16)]),col)
	draw_circle(p,r*.22,Color(LIGHT,alpha))

# Trace details on the portrait itself. Temporary battle objects are separate
# from the original artwork and never replace the aim regions or their meters.
func _trace(xy,origin=Vector2.ZERO,scale_factor=422./623.):
	var points=PackedVector2Array()
	for j in range(0,xy.size(),2):
		points.append(VOID+(Vector2(xy[j],xy[j+1])-origin)*scale_factor)
	return points

func _ellipse(center,w,h,angle=0.):
	var points=PackedVector2Array()
	for i in 34:
		var off=Vector2.from_angle(i*TAU/34.)*Vector2(w,h)
		points.append(center+off.rotated(angle))
	return points

func _edge(points,c):
	if swing>.12:return
	var a=.74+.19*sin(clock*4.)
	draw_colored_polygon(points,Color(c,.12*a))
	var path=PackedVector2Array(points)
	path.append(path[0])
	draw_polyline(path,Color(c,.11*a),11.,true)
	draw_polyline(path,Color(c,.48*a),4.3,true)
	draw_polyline(path,Color(LIGHT if hover>=0 else c,a),1.7,true)
	var u=fposmod(clock*.71,path.size()-1)
	var spark=path[int(u)].lerp(path[int(u)+1],fposmod(u,1.))
	_glow(spark,12,c)
	draw_circle(spark,1.8,LIGHT)

func _fracture(p,r,phase,c):
	# Char the painted surface, then spread fissures outwards from the hit.
	var f=smoothstep(.0,.35,phase)
	var hole=PackedVector2Array()
	for j in 23:
		hole.append(p+Vector2.from_angle(j*TAU/23.)*(.83+.17*sin(j*29.2))*r)
	draw_colored_polygon(hole,Color("150b13",.83*f))
	for j in 6:
		var ray=Vector2.from_angle(1.03*j+r*.47)*r*f
		var arm=ray.orthogonal()
		var split=PackedVector2Array([p,p+ray*.5+arm*.12,p+ray*.59-arm*.05,p+ray*(1.02+.26*sin(j*4.3))])
		draw_polyline(split,Color(INK,f),4.4,true)
		draw_polyline(split,Color(c,f*(.48+.46*(1.-f))),1.4,true)
	_burst(p,phase*1.35,c,r*2.23)

func _pulse(p,c,alpha):
	_glow(p,23,c,1.4*alpha)
	draw_circle(p,3.,Color(LIGHT,alpha))

func _burst(p,u,c,r=58.):
	if u>=1. or u<0.:return
	_glow(p,r*(1.-u*.55),c,2.*(1.-u))
	for i in 19:
		var v=Vector2.from_angle(i*2.399)
		var q=p+v*r*(.4+(i%6)*.14)*sqrt(u)+Vector2(0,u*u*32.)
		_ray(q,q+v*(1.-u)*(11+i%6),Color(LIGHT if i%3==0 else c,1.-u),1.5+i%3)

func _forest():
	var lost=state[0]
	var mark=state[1]
	var heart=Vector2(53,-269)
	var flag=_flag()
	var root=state[4]==2
	var volley=state[5]==1
	var ready=state[3]>=state[4]
	var target=heart if root or mark<0 else SKULLS[mark]
	for k in 6:
		var p=SKULLS[k]
		if lost&(1<<k):
			_fracture(p,18.,8. if before[0]&(1<<k) else round_age,BLOOD)
		elif root and swing>0.:
			_pulse(p,LEAF,sin(swing*PI/.83))
	if volley and (_focus()==1 or ready):
		var cloth=_trace([157,665,160,844,144,858,126,912,133,1010,116,967,100,979,78,1057,53,1075,33,1172,24,1093,39,1004,56,947,8,998,29,886,9,910,32,801,12,808,22,745,58,725,92,714,121,702],Vector2(313.5,940.5))
		_edge(cloth,BLOOD)
		_edge(_ellipse(target,24,22),GOLD)
		# Display the trophy targeted by the next volley. The flag's meter
		# already counts hits, so a second row of progress dots is unnecessary.
		if not root and mark>=0:
			var apparition=Vector2(-290,-231+4.*sin(clock*2.))
			_glow(apparition,73.,BLOOD,.75)
			_show_item(Organic.prop(mark),apparition,100.,.045*sin(clock*2.),Color(1,.89,.82,.94))
		if old[3]<state[3]:_burst(flag,age*2,BLOOD)
	elif volley and _focus()==0:
		_edge(_trace([354,858,368,847,393,855,413,846,426,861,424,876,392,912,365,893],Vector2(313.5,940.5)),LEAF)
	if swing>0.:
		for i in 4:
			var u=clampf((.83-swing)*2.1-i*.16,0.,1.)
			var p=Vector2(-180-u*265.,-253+i*9+u*(i-1)*54)
			_ray(p,p+Vector2(89,0),Color(LEAF,sin(PI*u)),2.8)
	if round_age<1. and before[3]>=before[4]:
		var a=heart if before[4]==2 else SKULLS[maxi(0,before[1])]
		var p=flag.lerp(a,smoothstep(0.,.47,round_age))
		_glow(p,31,BLOOD,2.)
		_flare(p,12,LIGHT)
		_burst(a,(round_age-.38)*1.7,BLOOD,94)
		if before[4]==1 and before[1]>=0 and round_age>.37:
			var drop=clampf((round_age-.37)*1.68,0.,1.)
			_show_item(Organic.prop(before[1]),a+Vector2(-136*drop,179*drop*drop),50.+22.*drop,-drop*2.4,Color(1,1,1,1.-drop))

func _ship(p,size,fade,angle=0.):
	draw_set_transform(p,.034*sin(clock*2.3+p.x*.009)+angle,Vector2.ONE*size)
	draw_texture_rect_region(BOAT,Rect2(-99,-146,198,173),Rect2(0,0,1024,905),Color(1,1,1,fade))
	_glow(Vector2(-48,-41),32,GOLD,fade)
	draw_set_transform(Vector2.ZERO)

func _sea(level,alpha):
	for k in 2:
		var trace=PackedVector2Array()
		for j in 78:
			var h=sin(j*.43+clock*4+k)*4.+cos(j*.21-clock*2)*5.
			trace.append(Vector2(-457+9.5*j,minf(-10.,level+8*k+h)))
		draw_polyline(trace,Color(MIST,alpha*(.86-k*.2)),2.3,true)
		trace.append(Vector2(275,-3))
		trace.append(Vector2(-457,-3))
		draw_colored_polygon(trace,Color("095277",alpha*.48))
	for j in 14:
		var p=Vector2(-450+51*j,level+9.+sin(2.6*clock+j*2.1)*7.)
		_ray(p,p+Vector2(13+j%4*4,0),Color(LIGHT,.58*alpha),1.6)

func _harbor():
	var guns=state[0]
	var inside=state[3]==1 or form==18
	var mouth=Vector2(-214,-189)
	if not inside:
		var boat=Vector2(-373,-53+6.*sin(clock*2.8))
		_sea(-26.,.7)
		if turn in [1,3]:
			var ram=_focus()==1
			var target=mouth if ram else Vector2(-444,-48)
			var c=BLOOD if ram else GOLD
			_ship(boat,.89,1.)
			_glow(target,58,c)
			_edge(_ellipse(target,40,29),c)
			if ram:
				var p=(boat+Vector2(13,-74)).lerp(target,fposmod(clock*.75,1.))
				_flare(p,12,FIRE)
		elif turn in [2,4]:
			var u=smoothstep(0.,1.04,round_age)
			var wreck=state[2]==1
			var dest=mouth if wreck else Vector2(-514,-52)
			var p=boat.lerp(dest,u)+Vector2(0,-35.*sin(PI*u))
			_ship(p,.9-.33*u,1.-u*u,.67*u if wreck else 0.)
			if wreck:
				_burst(mouth,(round_age-.58)*1.12,FIRE,116.)
				for k in 3:
					var ph=fposmod(.3*clock+k*.31,1.)
					var q=Vector2(-360+k*38.+sin(ph*4.)*17,-56-183*ph)
					_glow(q,24,VIOLET,sin(PI*ph)*1.6)
					_flare(q,10,VIOLET,sin(PI*ph))
		else:
			_glow(mouth,94,GOLD,1.6)
			_glow(mouth,66,FIRE)
		for i in guns:
			_flare(Vector2(-84+i*51,-311+i*18),9,GOLD)
		return
	# The inverted bell fills the entire belly portrait. Keep a contour on
	# its painted rim, including the notch in the lower edge by its eye.
	var bell=Vector2(0,-225)
	var drift=0.
	var stage=get_parent().get("lamp")
	if stage and stage.motion:
		bell=Vector2(0,-215)+stage.motion.anchor
	var toll=before[1]==3 and state[4]==3 and round_age<1.3
	var gill=bell+Vector2(-61,31).rotated(drift)
	if _focus()==2:
		_edge(_ellipse(gill,29,18,drift-.24),MIST)
	if _focus()==3:
		var border=_trace([345,660,413,521,444,398,530,316,604,294,686,299,760,347,810,456,841,575,897,689,900,717,816,710,749,738,718,691,645,648,523,632,396,675,336,699],Vector2(627,627),443./1254.)
		for j in border.size():border[j]=bell+(border[j]-VOID).rotated(drift)
		_edge(border,GOLD)
	for i in guns:
		var p=Vector2(-374+i*117,water_y-6+sin(clock*3.+i)*7.)
		_ship(p,.73-.055*i,1.)
		if _focus()==1:_glow(p-Vector2(0,50),59,GOLD)
	_sea(water_y,.8)
	if before[0]>guns or toll:
		for k in (5 if toll else 1):
			var x=round_age*1.42-k*.18
			if x<0. or x>=1.3:continue
			var point=Vector2(-346+(k%2)*71,water_y-54).lerp(bell,minf(1.,x))
			point.y-=116.*sin(PI*minf(1.,x))
			_glow(point,23,FIRE,2.)
			draw_circle(point,5.,LIGHT)
			_burst(bell,(x-.78)*2,GOLD)
	if toll:
		draw_arc(bell,18.+round_age*125.,0,TAU,65,Color(MIST,maxf(0,1.-round_age)),4,true)
	if state[4]==2 and round_age<1.:
		for k in 29:
			var a=Vector2(-130.-k*5.,-218+4*k)
			var p=gill.lerp(a,round_age)+Vector2(0,168*round_age*round_age)
			_ray(p,p+Vector2(-5,10),Color(MIST,1.-round_age),2.5)

func _procession():
	var last=-1
	for i in 3:
		if state[i+1]>0 and (last<0 or state[i+1]>state[last+1]):last=i
	var nails=[Vector2(-150,-176),Vector2(-111,-186),Vector2(-56,-195)]
	var bells=[Vector2(-97,-283),Vector2(0,-323),Vector2(107,-300)]
	var heart=Vector2(-77,-169)
	var swap=state[5]==1 or (_focus()==2 and state[6]==1)
	if (swap or _focus()==0) and state[0]!=7:
		var chest=_trace([56,1024,79,979,139,947,245,913,353,918,383,977,360,1030,215,1057,87,1074],Vector2(313.5,940.5))
		_edge(chest,LEAF if swap else GOLD)
	for i in 3:
		var pierce=state[i+1]
		var done=state[0]>2*i
		var p=nails[i]
		var pull=last==i and _focus()==1
		if pull:
			_edge(_ellipse(p,13,17),BLOOD)
			_edge(_ellipse(bells[i],20,21),BLOOD)
		if done and pierce>0:
			var hammer=1.-smoothstep(.0,.29,age) if old[i+1]==0 else 0.
			var height=61. if pull else 49.
			var lift=Vector2(5,-21) if pull else Vector2.ZERO
			_show_item(pieces[Prop.NAIL],p+lift+Vector2(3,-13-54.*hammer),height,.19)
			_pulse(p,BLOOD,.74)
			var record="%d 点"%pierce
			var offset=bells[i]+Vector2(-34,-23)
			draw_string_outline(nail_font,offset,record,HORIZONTAL_ALIGNMENT_CENTER,68,17,6,INK)
			draw_string(nail_font,offset,record,HORIZONTAL_ALIGNMENT_CENTER,68,17,LIGHT)
		if done and old[i+1]>pierce:
			_burst(p,age*1.6,VIOLET)
			var fly=smoothstep(.0,.59,age)
			_show_item(pieces[Prop.NAIL],p+Vector2(-65*fly,-106*fly),51.,-fly*4.,Color(1,1,1,1.-fly))
		if done and old[i+1]<pierce:_burst(bells[i],age*1.6,BLOOD)
	if swap:
		_glow(heart,54,LEAF,1.+.4*sin(clock*5.))
		var place=smoothstep(.0,.58,round_age) if state[5] else 0.
		var start=Vector2(-287,-134+3.*sin(clock*2.))
		_show_item(pieces[Prop.HEART],start.lerp(heart,place),92.-38.*place+5.*sin(clock*5.),-.16*(1.-place))
		if state[5]!=before[5]:_burst(heart,round_age,BLOOD,114)
	for i in state[4]:
		var v=clock*1.71+i*1.89
		var perch=Vector2(-269-49*i+7*sin(v),-246+31.*i+9*cos(v))
		var flight=1.-smoothstep(.0,.75,age) if i>=old[4] else 0.
		var p=perch.lerp(heart,flight)
		_glow(p,44,MIST,.64)
		_show_item(pieces[Prop.WRAITH],p,85.,.09*cos(v),Color(.86,1,1,.91))

func _ark():
	var order=state[1]
	var restored=state[5]==1
	var gate=Vector2(-10,-194)
	var exit_ready=state[4]>0 and state[0]==7
	var available=state[6]>=state[7]
	var current=RIVETS[order]
	for i in 3:
		var p=RIVETS[i]
		if i!=order:
			if state.size()>=15 and state[9+i]>0:
				var ratio=clampf(float(state[9+i])/state[12+i],0.,1.)
				if ratio>=1.:_fracture(p,32.,8.,WATER)
				else:draw_arc(p,30.,-PI*.5,-PI*.5+ratio*TAU,30,WATER,2.,true)
			continue
		if state[2]>=state[3]:
			_fracture(p,32.,age,MIST)
		elif _focus()==2:
			_edge(_ellipse(p,33,33),GOLD)
		if state[2]>0 and not restored:
			var percent=clampf(float(state[2])/state[3],0.,1.)
			draw_arc(p,37.,-PI*.5,-PI*.5+percent*TAU,37,MIST,3.,true)
		if old[2]<state[2]:_burst(p,age*2.,GOLD)
	if _focus()==1:
		_edge(_ellipse(current,33,33),MIST if available else BLOOD)
		for j in state[7]:
			var spot=Vector2(-307+27.*(j-(state[7]-1)*.5),-147+4.*sin(clock*2.+j))
			_show_item(pieces[Prop.STAR],spot,25.,.13*sin(clock+j),Color.WHITE if j<state[6] else Color(.49,.4,.51,.74))
	if state[0]!=before[0] and round_age<.9:
		for j in 3:
			if not (state[0]&(1<<j)) or before[0]&(1<<j):continue
			var fly=smoothstep(.0,.86,round_age)
			if before[2]>=before[3]:
				_show_item(Machine.prop("spike"),RIVETS[j]+Vector2(-154.*fly,167.*fly*fly-46.*fly),96.,fly*3.2,Color(1,1,1,1.-fly))
			else:
				for k in before[7]:
					var star_pos=Vector2(-356+29.*k,-142).lerp(RIVETS[j],fly)
					_show_item(pieces[Prop.STAR],star_pos,27.,fly*2.8,Color(1,1,1,1.-fly))
	if _focus()==3 and exit_ready:
		_edge(_trace([870,1029,870,931,879,898,924,872,966,900,979,934,979,1029],Vector2(940.5,940.5)),MIST)
	if restored or exit_ready:
		_glow(gate,77,MIST,1.44)
		for j in 8:
			var ph=fposmod(clock*.61+j*.143,1.)
			_flare(gate+Vector2(22*sin(j*21.),58-94*ph),5.+3*sin(PI*ph),MIST,sin(PI*ph))
	if swing>0.:
		var lum=sin(swing/.83*PI)
		_ray(current,current+Vector2(-360,51),Color(BLOOD,lum*.35),13)
		_ray(current,current+Vector2(-360,51),Color(LIGHT,lum),3)

func _queen():
	var levels=state[0]
	var severed=state[1]
	var revealed=state[2]>0
	var bare=state[3]>0
	var moth=Vector2(-17,-343)
	var faces=[Vector2(-79,-95),Vector2(61,-197),Vector2(-15,-264)]
	for i in 3:
		var p=faces[i]
		var color=[GOLD,MIST,VIOLET][i]
		var shell=Vector2(-266.-64.*i,-67.-45.*i+6*sin(2.*clock+i))
		var broken=bool(state[5]&(1<<i)) if state.size()>=7 else i<severed
		var previous=bool(old[5]&(1<<i)) if old.size()>=7 else i<old[1]
		if broken:
			_fracture(p,23.,4. if previous else age,color)
			if not previous and age<.62:
				var fall=smoothstep(.0,.62,age)
				_show_item(Organic.prop(Organic.HUSK+i%2),shell+Vector2(-32*fall,49.*fall*fall),82.,-1.62*fall,Color(1,1,1,1.-fall))
				_burst(shell,fall,color)
			continue
		if i<levels:
			if i>=old[0]:
				_burst(p,age*1.5,color,75.)
				shell=p.lerp(shell,smoothstep(.0,.64,age))
			_show_item(Organic.prop(Organic.HUSK+i%2),shell,83.,.08*sin(clock*1.77+i),Color.WHITE.lerp(color,.17))
		if i==(state[6] if state.size()>=7 else severed) and i<levels and _focus()==1 and not revealed:
			_edge(_ellipse(p,28,27),BLOOD)
			var contact=shell.lerp(moth,.25)
			_ray(shell,moth,Color(GOLD,.72),1.5)
			_show_item(pieces[Prop.SHEARS],contact+Vector2(-22,18),83.,.83+.07*sin(clock*4.))
		if i<levels and swing>0.:
			var u=1.-swing/.83
			var dart=shell.lerp(Vector2(-448.,-218.+i*25.),u)
			_show_item(Organic.prop(Organic.HUSK+i%2),dart,70.+24.*u,-u*2.5,Color(color,sin(PI*u)))
	if not revealed and (_focus()==2 or (_focus()==0 and levels<3)):
		var wings=_trace([232,83,267,86,291,62,359,32,403,21,389,59,347,96,361,135,327,131,290,110,269,131,244,114],Vector2(313.5,313.5))
		_edge(wings,GOLD)
	if levels==3 and not revealed:
		var cocoon=Vector2(-273,-278+6.*sin(clock*1.7))
		if _focus()==2:_glow(cocoon,95.,GOLD,1.6)
		_show_item(pieces[Prop.COCOON],cocoon,111.,-.13+.057*sin(clock*2.3))
	if revealed:
		_glow(moth,56,MIST if bare else LIGHT,1.5)
		if old[2]==0 and age<1.:
			var unseal=smoothstep(.0,.91,age)
			var flight=Vector2(-273,-278).lerp(moth,unseal)+Vector2(0,-54.*sin(unseal*PI))
			_show_item(Organic.prop(Organic.MOTH),flight,86.+21.*sin(age*19.),-.22*sin(age*6.),Color(1,1,1,1.-smoothstep(.65,1.,unseal)))
			_burst(moth,(age-.48)*1.8,LIGHT,90)

func _sun():
	var center=Vector2(940.5,313.5)
	var disk=Vector2(-10,-335)
	var sunset=state[4]>0
	if not sunset:
		if _focus()==2 or state[3]>0:
			var glass=Vector2(-311,-237+6.*sin(clock*1.9))
			var spin=PI*smoothstep(.0,.49,age) if state[3]>0 else .0
			_glow(glass,83.,FIRE,1.03)
			_show_item(pieces[Prop.GLASS],glass,124.,spin+.07*sin(clock*2.))
			if state[3]!=old[3]:_burst(glass,age*1.55,GOLD)
		if _focus()==2:
			_edge(_trace([764,200,762,146,790,93,847,57,907,31,879,84,898,97,866,147,818,176,781,216],center),FIRE)
			_edge(_trace([943,35,1013,57,1062,105,1078,183,1044,169,1024,140,950,135,968,90,945,59],center),FIRE)
		elif _focus()==0:
			_edge(_trace([883,308,895,292,920,297,965,308,994,321,1006,334,992,355,971,349,947,326,911,324],center),GOLD)
			if old[1]<state[1]:_burst(WRIST,age*2,FIRE)
		else:
			_edge(_trace([648,356,670,382,697,397,739,404,801,395,839,389,940,351,948,371,886,400,799,425,748,432,706,426,674,408,658,390],center),GOLD)
		if state[3]!=old[3]:_burst(disk,age*1.7,MIST,99)
		if state[2] and not old[2]:_burst(BLADE,age*2,MIST,77)
	else:
		_glow(disk,107,FIRE,1.3)
		if old[4]==0:_burst(disk,age*1.2,GOLD,153.)
	if swing>0.:
		var count=state[5] if state[4]==1 else state[0]-state[2]
		if state[4]==2:count=5 if turn%2==0 else 1
		for i in count:
			var u=clampf((.83-swing)*2.5-i*.92/maxi(1,count),0.,1.)
			if u<=0. or u>=1.:continue
			var p=BLADE.lerp(Vector2(-396.,-289.+191.*i/maxi(1,count)),u)
			p.y-=73.*sin(PI*u)
			_glow(p,59.,FIRE,sin(PI*u))
			_show_item(pieces[Prop.SABER],p,114. if count<6 else 81.,-2.75+u*.79,Color(1,1,.9,sin(PI*u)))

func _tower():
	var scrap=state[0]
	var unit=state[1]
	var test=state[2]==1
	var foot=Vector2(-111,-129)
	var removed=scrap!=before[0] and round_age<1.18
	var label=["雷炮","制冷层","零号实验体"][before[1] if removed else unit]
	var rejected=removed or test and state[5] and scrap!=7
	var ticket=Vector2(-323.,-231.+3.*sin(clock*1.6))
	var heading="最终验收" if scrap==7 and not removed else label
	var verdict="禁止生物通行" if scrap==7 and not removed else "验收不合格" if rejected else "正在验收" if test else "试运行"
	_show_item(Machine.prop("permit"),ticket,93.)
	draw_string(nail_font,ticket+Vector2(-76,0),heading,HORIZONTAL_ALIGNMENT_CENTER,152,18,INK)
	draw_string(nail_font,ticket+Vector2(-76,23),verdict,HORIZONTAL_ALIGNMENT_CENTER,152,16,Color("822719") if rejected else Color("5a3520"))
	if rejected:
		var pressure=1.-smoothstep(.0,.28,round_age if removed else select_age)
		var tag=ticket+Vector2(58,31.-42.*pressure)
		_show_item(Machine.prop("stamp"),tag,65.+22.*pressure,-.19)
		if removed:_burst(tag,round_age*2.5,GOLD)
	var bridge=_trace([351,962,393,956,521,1048,565,1098,620,1175,603,1201,522,1112,468,1052],Vector2(313.5,940.5))
	if scrap==7:
		if _focus()==1:_edge(bridge,GOLD)
		else:_edge(_ellipse(Vector2(-64,-216),31,34),FIRE)
	for j in 3:
		var p=PARTS[j]
		var c=[WATER,MIST,LEAF][j]
		if scrap&(1<<j):
			_fracture(p,22.,8. if before[0]&(1<<j) else round_age,c)
			continue
		if j!=unit:continue
		if j==0 and test:
			if _focus()==1:
				_edge(_ellipse(foot,36,34),WATER)
			else:
				_edge(_ellipse(p,25,26),WATER)
		elif j>0 and test and _focus()==1 and not state[5]:
			_edge(_ellipse(p,28,26,-.19),c)
		if j==1 and test and state[4]>0:
			_fracture(p,18.,8. if old[4]>0 else age,MIST)
		if j==2 and state[3]>0:
			var needed=repair_limit()
			if state[3]>=needed:
				_fracture(p,18.,8. if old[3]>=needed else age,FIRE)
			else:
				draw_arc(p,29.,-PI/2,TAU*minf(1.,float(state[3])/needed)-PI/2,48,FIRE,3,true)
				if old[3]<state[3]:_burst(p,age*1.5,FIRE)
		if j==0 and swing>0.:
			var bolt=PackedVector2Array()
			for k in 17:bolt.append(p+Vector2(-k*20.,k*8.+14*sin(clock*79+k*13.5)))
			draw_polyline(bolt,Color(WATER,.32),9,true)
			draw_polyline(bolt,LIGHT,2,true)
			_glow(p,56,WATER,1.8)

var copied_cards=[]
func mirror_hand(cards):
	copied_cards.clear()
	for path in cards:
		var local=path.begins_with("res://") and not path.contains("..") and path.get_extension() in ["png","tres","svg","webp"]
		var picture=load(path) if local and ResourceLoader.exists(path,"Texture2D") else null
		copied_cards.append(picture if picture is Texture2D else null)
	queue_redraw()

func _other():
	var center=Vector2(940.5,940.5)
	var fire=Vector2(-166,-66)
	var medallion=Vector2(-61,-227)
	var moves=[Vector2(-145,-123),medallion,Vector2(-61,-112)]
	if _focus()==1:
		_edge(_trace([660,1187,676,1158,682,1115,705,1156,712,1113,722,1156,744,1167,747,1192,685,1198],center),FIRE)
	else:
		_edge(_ellipse(medallion,18,22,.31),GOLD)
	if state.size()<7 and state[3] and old[3]==0:_burst(moves[0],age*1.6,GOLD,72.)
	if state.size()<7 and state[4] and round_age<1.:
		var sent=fire.lerp(Vector2(-455,-95),round_age)+Vector2(0,-68.*sin(PI*round_age))
		_show_item(pieces[Prop.GUARD],sent,85.,-.32*round_age,Color(1,1,1,1.-round_age))
	for j in (5 if state.size()>=7 else 3):
		var type=state[j]
		if not type:continue
		var tint=[BRASS,FIRE,WATER,VIOLET][type]
		var slot=Vector2(-441+j*62,-186.-17.*(j%2)+sin(clock*1.7+j)*6.)
		var deal=smoothstep(.0,.43,round_age-j*.095)
		var p=moves[j%3].lerp(slot,deal)
		var angle=(j-2)*.13
		var erased=state.size()<7 and j==0 and state[3]
		if erased:
			var burnt=smoothstep(.0,.42,age) if old[3]==0 else 1.
			_show_item(pieces[Prop.EMBER],p,91.,angle,Color(1,1,1,1.-burnt*.44))
			_burst(p,burnt,FIRE)
			continue
		var u=clampf((.83-swing)*2.-j*.18,0.,1.) if swing>0. else .0
		var shine=sin(PI*u)
		_glow(p,56,tint,.48+shine)
		_show_item(pieces[Prop.STRIKE+type-1],p,85.+15.*shine,angle)
		if j<copied_cards.size() and copied_cards[j]:
			draw_set_transform(p,angle)
			draw_texture_rect(copied_cards[j],Rect2(-20,-24,40,34),false)
			draw_set_transform(Vector2.ZERO)
		if shine>.0:
			var pos=p.lerp(Vector2(-445,-103+j*17),u)
			_flare(pos,21,tint,shine)
			_glow(pos,55,tint,shine)
