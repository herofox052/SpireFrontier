extends RefCounted

# The two machines both began as helpers. Use the damaged flagship and the
# three working poses of the assembly servitor from the expedition bestiary.
const ROOT="res://SpireFrontier/demo/art/wildlife/"
const WHITE=Color("fff7db")
const BLUE=Color("61ecff")
const GOLD=Color("ffc25d")
const VIOLET=Color("a493ff")
const RED=Color("fd6845")
const BRASS=Color("a36637")
# Bounds include a small transparent gutter, never the neighbouring cell.
# Battle actors use the same source textures and centres as the interludes.
const CAST=preload("res://SpireFrontier/demo/art/finale/machine_props.png")
const ORACLES=preload("res://SpireFrontier/demo/art/finale/machine_props_echo.png")
const ITEMS={
	"bolt":Rect2(10,125,494,286),
	"permit":Rect2(531,140,481,245),
	"foot":Rect2(1030,26,504,461),
	"floor":Rect2(9,701,493,140),
	"support":Rect2(598,514,339,492),
	"post":Rect2(598,514,339,93),
	"pier":Rect2(598,607,252,399),
	"pendant":Rect2(831,607,104,235),
	"stamp":Rect2(1100,520,357,489)}
const CHARMS={
	"sun":Rect2(2,5,508,487),
	"sun_left":Rect2(2,5,251,487),
	"sun_right":Rect2(255,5,255,487),
	"seal":Rect2(516,2,503,487),
	"fire":Rect2(1035,137,490,297),
	"desk":Rect2(2,523,507,453),
	"sheath":Rect2(516,654,505,170),
	"spike":Rect2(1155,513,254,490)}
static var _props={}
static func prop(key):
	if not _props.has(key):
		var art=AtlasTexture.new()
		art.atlas=CAST if key in ITEMS else ORACLES
		art.region=ITEMS[key] if key in ITEMS else CHARMS[key]
		art.filter_clip=true
		_props[key]=art
	return _props[key]

const PIERS=[Vector2(-11,-141),Vector2(-146,23),Vector2(116,19)]
var atlas={}

func paint(s,i,t,r):
	if i==3:_distress(s,t,r)
	elif i==6:_inspection(s,t,r)
	elif i==8:_summit(s,t,r)

func _frame(sheet,region):
	if not atlas.has(region):
		var part=AtlasTexture.new()
		part.atlas=load(ROOT+sheet+".png")
		part.region=region
		part.filter_clip=true
		atlas[region]=part
	return atlas[region]

func _line(s,a,b,c,w=2.):
	s.draw_line(a,b,c,w,true)

func _poly(s,points,c):
	s.draw_colored_polygon(PackedVector2Array(points),c)

func _glint(s,p,d,c,a=1.):
	if a<=0.:return
	s.halo(p,d*3.,Color(c,.34*a))
	for b in [Vector2(d,0),Vector2(0,d*.73)]:
		var h=b.orthogonal()*.105
		_poly(s,[p-b,p+h,p+b,p-h],Color(c,.87*a))
	s.draw_circle(p,d*.129,Color(WHITE,a))

func _sparks(s,p,time,c,d):
	if time<0. or time>1.1:return
	for j in 33:
		var u=clampf(time*(1.1+(j%6)*.14),0.,1.)
		var v=Vector2.from_angle(2.39996*j)*d*(.7+.118*(j%8))
		var q=p+v*u+Vector2(0,d*.77*u*u)
		_line(s,q,q+(v+Vector2(0,d*1.54*u))*.09*(1.-u),Color(WHITE if j%4==0 else c,1.-u),1.+j%3)
	_glint(s,p,78.,c,maxf(0.,1.-time*3.7))

func _discharge(s,start,end,t,c,brightness):
	if brightness<.01:return
	var wire=PackedVector2Array()
	var perp=(end-start).normalized().orthogonal()
	for n in 18:
		var u=n/17.
		var jitter=sin(n*43.8+floor(t*21.)*5.1)*sin(u*PI)
		wire.append(start.lerp(end,u)+perp*jitter*15.)
	s.draw_polyline(wire,Color(c,brightness*.23),12.,true)
	s.draw_polyline(wire,Color(c,brightness*.71),4.,true)
	s.draw_polyline(wire,Color(WHITE,brightness),1.6,true)

func _orbit(s,pos,r,angle,c,width,height=.53):
	# An ellipse in a tilted plane, with a travelling point of light.
	var curve=PackedVector2Array()
	for i in 93:
		var a=TAU*i/92.
		curve.append(pos+Vector2(r*cos(a),r*height*sin(a)).rotated(angle))
	s.draw_polyline(curve,c,width,true)

func _signal(s,p,t,a):
	for k in 3:
		var f=fposmod(.65*t+.3333*k,1.)
		var r=12.+f*136.
		for j in [-1,1]:
			var mid=-PI*.5+j*.92
			s.draw_arc(p,r,mid-.44,mid+.44,26,Color(BLUE,(1.-f)*a),2.3,true)
	_glint(s,p,11.+6.*cos(4.*t),BLUE,a)

func _space(s,t,center,warp,open):
	# Parallax through a field of stars. The vanishing point coincides with
	# the first light from the approaching rescue ship.
	for j in 137:
		var v=Vector2.from_angle(j*2.39996)
		var phase=fposmod(j*.09313+t*(.017+j%4*.002)+warp*.22,1.)
		var travel=12.+phase*phase*1180.
		var p=center+v*travel
		if p.x<0. or p.x>1440. or p.y<70. or p.y>662.:continue
		var a=.44+.34*sin(t*1.2+53.*j)
		var tint=VIOLET if j%4==1 else WHITE
		_line(s,p,p+v*(1.+warp*phase*101.),Color(tint,a),.9+j%3*.44)
		if j%13==0:_glint(s,p,4.+phase*3.,tint,a)
	if open<=.001:return
	s.halo(center,324.*open,Color(VIOLET,.36))
	for j in 3:
		var radius=(179.+j*43.)*open
		var phi=-.22+j*.18+.09*sin(t+j)
		_orbit(s,center,radius,phi,Color(BLUE,.27*open),2.,.61)
		var a=t*(.4+j*.11)+j*1.71
		_glint(s,center+Vector2(radius*cos(a),radius*.61*sin(a)).rotated(phi),10.,BLUE,open)

func _distress(s,t,elapsed):
	# Hold the camera on the rescue before the lock strikes. The blue lights
	# follow broken fleet sections into the lifeboat bays, then turn hostile.
	var r=elapsed if elapsed<0. else elapsed*.4 if elapsed<=4.8 else 1.92+(elapsed-4.8)*.52

	var ping=smoothstep(.65,1.75,t)
	var push=smoothstep(.14,1.96,r)
	var warp=sin(PI*smoothstep(.22,2.1,r))
	var star=Vector2(1007,296)
	var wait=1.-smoothstep(.54,1.87,r)
	var cut=smoothstep(1.87,3.,r)
	var flash=0.
	for k in 3:
		flash=maxf(flash,maxf(0.,1.-absf(r-(2.01+k*.37))*6.))
	var drift=Vector2(4.*sin(t*47.),2.*sin(t*58.))*flash
	var center=star.lerp(Vector2(893,357),push)+drift
	var height=lerpf(38.,519.,push)
	_space(s,t,star,warp,ping*(1.-cut))
	# A flickering identification beacon is still running over the bridge.
	var h=lerpf(287.,183.,smoothstep(.0,2.65,t))*lerpf(1.,.55,push)
	var hull=Vector2(794.-398.*smoothstep(.0,2.65,t)-176.*push,328.+67.*push+6.*sin(t))
	var tilt=-.09+.017*sin(t*1.14)-.14*push
	var antenna=hull+Vector2(.17,-.34).rotated(tilt)*h
	var turbine=hull+Vector2(1.205,.11).rotated(tilt)*h
	s.halo(turbine,h*.51,Color(BLUE,.21*wait))
	for k in 3:
		var tail=turbine+Vector2(0,(k-1)*h*.154).rotated(tilt)
		_line(s,tail,tail+Vector2(120+37*sin(t*11+k),0).rotated(tilt),Color(BLUE,.23*wait),2.5)
	if wait>.01:
		s.sprite(_frame("flagship",Rect2(20,850,1213,391)),hull,h,Color(1,1,1,wait),tilt)
		for k in 3:
			var fire=hull+Vector2(.48+k*.16,.27-k*.17).rotated(tilt)*h
			s.halo(fire,33.+8.*sin(11*t+k),Color(RED,.5*wait))
		_signal(s,antenna,t,ping*wait)
		if ping>.05:
			var cable=PackedVector2Array()
			for j in 52:
				var u=j/51.
				var p=antenna.lerp(star,u)+Vector2(0,-95.*sin(PI*u))
				cable.append(p)
			s.draw_polyline(cable,Color(BLUE,.38*ping*wait),1.5,true)
			var f=fposmod(t*.62,1.)
			_glint(s,cable[int(51.*f)],13.,BLUE,ping*wait)
	if r<0.:
		_glint(s,star,30.+6.*sin(t*2.9),GOLD,ping)
		if t<2.15:s.caption("望乡号的求救信号已经发出了很久。今天，有人回信了。")
		elif t<4.75:s.caption("「望乡号，这里是救援单位。请报告生还者人数。」","救援单位")
		elif t<5.55:s.caption("……")
		else:s.caption("「未收到答复。将按满员准备接引。」","救援单位")
		return
	if r>.11:s.sound("bell")
	if r>1.89:s.sound("spark")
	if r>2.73:s.sound("roar")
	if r<1.05:
		var packet=antenna.lerp(star,smoothstep(.0,.83,r))
		_glint(s,packet,41.,WHITE,1.-smoothstep(.6,1.,r))
	var ship_alpha=smoothstep(.15,.85,r)
	var bank=-.32*(1.-push)
	s.halo(center,355.*push,Color(VIOLET,.29*push))
	s.sprite(s.boss,center,height,Color(1,1,1,ship_alpha),bank)
	var arrival=1.-smoothstep(4.4,5.15,elapsed)
	if arrival>.001:
		# Mask the brass catches until the attack. Debris from the frigate
		# drifts along the same vectors that the gold nails will use later.
		var parts=[Rect2(12,719,480,259),Rect2(515,722,492,238),Rect2(1023,707,511,255)]
		for j in 3:
			var lock=center+PIERS[j].rotated(bank)*height/623.
			var u=smoothstep(.27+.58*j,2.8+.53*j,elapsed)
			var shift=[Vector2(397,-220),Vector2(-833,-77),Vector2(587,357)][j]
			var point=lock+shift*(1.-u)+Vector2(0,61.*sin(u*PI))
			s.halo(lock,height*.13,Color(BLUE,.81*arrival*ship_alpha))
			_signal(s,lock,t+j,.69*arrival*u)
			s.sprite(_frame("frigate",parts[j]),point,71.-25.*u,Color(.68,.91,1.,arrival),(.5-j)*.5*(1.-u))
		if elapsed>2.58:
			var amount=smoothstep(2.58,3.94,elapsed)
			for j in 7:
				var arc=PI*(1.15+.117*j)
				var spot=center+Vector2.from_angle(arc)*height*(.92-.46*amount)
				s.sprite(_frame("astral4",Rect2(17,369,309,387)),spot,46.,Color(.67,.91,1.,amount*arrival),arc+PI*.5)
			_orbit(s,center,height*.5,-.09,Color(BLUE,amount*arrival*.82),4.3,.74)
	var portal=center+Vector2(-14,23)*height/623.
	if push>.75:
		# Light first emerges from the rescue entrance, then three hydraulic
		# locks strike the three rivets actually painted into the hull.
		s.halo(portal,138.,Color(GOLD,.28+.21*sin(t*3.)))
		for k in 3:
			var strike_age=r-2.01-k*.37
			var aim=center+PIERS[k]*height/623.
			var origin=aim+Vector2(0,-344) if k==0 else aim+Vector2(-402 if k==1 else 402,-180)
			var reach=smoothstep(-.28,0.,strike_age)
			if reach>0. and strike_age<.34:
				var tip=origin.lerp(aim,reach)
				var shaft=(aim-origin).normalized()
				var pin=124.-78.*smoothstep(.0,.32,strike_age)
				var fade=1.-smoothstep(.15,.34,strike_age)
				_line(s,origin,tip,Color(GOLD,.23*fade),12.)
				s.sprite(prop("spike"),tip-shaft*pin*.485,pin,Color(1.,1.,1.,fade),shaft.angle()-PI*.5)
				_glint(s,tip,18.,GOLD)
			if strike_age>=0.:
				_sparks(s,aim,strike_age,GOLD,115.)
				_discharge(s,aim,portal,t,GOLD,maxf(.0,1.-strike_age*1.81))
				s.draw_arc(aim,41.,-PI*.5,TAU*smoothstep(0.,.46,strike_age)-PI*.5,52,Color(GOLD,.71),2.8,true)
	if flash>.0:s.draw_rect(Rect2(0,0,1440,810),Color(GOLD,flash*.13))
	var last=smoothstep(2.7,3.87,r)
	if last>0.:
		var hero=Vector2(333,589)
		s.sprite(s.hero,hero-Vector2(0,97),194.,Color(1,1,1,last))
		for k in 3:
			var source=center+PIERS[k]*height/623.
			var trace=hero-Vector2(0,245-last*138+k*13)
			_line(s,source,trace,Color(RED,last*.38),1.8)
			_glint(s,source,18.,RED,last)
	if elapsed<2.58:s.caption("一头星海巨兽赶来救援。它收集沿途的断舰，为整支舰队搭起船坞。")
	elif elapsed<4.86:s.caption("它把星神残骸裹在外面，替即将登船的人挡住辐射。")
	elif elapsed<7.4:s.caption("建筑师截住了它，用三颗金色铆钉把归航之门钉进它的胸腔。")
	else:s.caption("救生舱的对接口转向了你。它们现在成了炮口。")

func _bolt(s,p,angle,scale_factor):
	s.sprite(prop("bolt"),p,45.*scale_factor,Color.WHITE,angle)
	s.halo(p+Vector2(-34.,0.).rotated(angle)*scale_factor,14.*scale_factor,Color(BLUE,.54))

func _floor(s,origin,angle,scale_factor,t,release):
	# Three painted belt sections shrink into a tread. Their shadow lifts
	# from the ground as the tower takes its first step.
	var plant=smoothstep(.48,.9,release)
	var belt=1.-smoothstep(.57,.96,release)
	var sole=origin+Vector2(-3.,-33.).rotated(angle)
	if plant>.001:
		var h=lerpf(180.,103.,plant)
		s.sprite(prop("foot"),sole,h,Color(1.,1.,1.,plant),angle-.09*(1.-plant))
		s.halo(sole+Vector2(.27,.2).rotated(angle)*h,25.,Color(BLUE,.5*plant))
	if belt>.001:
		for j in range(-1,2):
			var center=origin+Vector2(j*365.,35.).rotated(angle)*scale_factor
			s.sprite(prop("floor"),center,107.*scale_factor,Color(1.,1.,1.,belt),angle)
			for signum in [-1,1]:
				var bulb=center+Vector2(133.*signum,-5.).rotated(angle)*scale_factor
				var flicker=.35+.15*cos(t*5.+j*3.+signum)
				s.halo(bulb,29.*scale_factor,Color(RED if release>.25 else GOLD,flicker*belt))

func _permit(s,p,amount):
	var angle=-.125
	s.sprite(prop("permit"),p,136.*amount,Color.WHITE,angle)
	# Keep the approval text crisp at any resolution on the empty ticket.
	s.draw_set_transform(p,angle,Vector2.ONE*amount)
	s.draw_string(s.font,Vector2(-115,13),"准予通行",HORIZONTAL_ALIGNMENT_CENTER,221,35,Color("842316"))
	s.draw_set_transform(Vector2.ZERO)
	var imprint=p+Vector2(101,34).rotated(angle)*amount
	s.sprite(prop("stamp"),imprint,86.*amount,Color.WHITE,angle+.36)

func _works(s,t,q):
	if q>.999:return
	var a=1.-smoothstep(.66,.99,q)
	for side in [-1,1]:
		var foot=Vector2(720.+side*(437.+346.*q),518.+127.*q)
		var k=1.03+.26*q
		var ink=Color(.76,.72,.82,a)
		var top=foot+Vector2(-side*72.5,-445.5)*k
		s.sprite(prop("pier"),foot+Vector2(-side*29.,-199.5)*k,399.*k,ink,0.,side>0)
		s.sprite(prop("post"),top,93.*k,ink,0.,side>0)
		# Suspend the lantern at its chain ring; only this prop swings.
		var pivot=foot+Vector2(-side*188.,-399.)*k
		var swing=side*(.031*sin(t*1.61+side)+.18*sin(PI*q))
		var drop=Vector2.DOWN.rotated(swing)*k
		s.sprite(prop("pendant"),pivot+drop*117.5,235.*k,Color(1.,1.,1.,a),swing,side>0)
		var bulb=pivot+drop*159.
		s.halo(bulb,110.*k,Color(GOLD,a*(.38+.06*sin(t*5.))))
		_glint(s,bulb,10.,GOLD,a*.68)

func _inspection(s,t,r):
	# All pre-click movement settles to a loop. The inspection, stamp and
	# forced recall are driven only by elapsed time since the interaction.
	var zoom=smoothstep(1.55,3.37,r)
	var stage_tilt=-.22*smoothstep(1.32,2.14,r)+.27*smoothstep(2.18,3.38,r)
	var stamp=smoothstep(.67,.97,r)
	var quake=maxf(0.,1.-absf(r-1.03)*5.)
	var stomp=maxf(0.,1.-absf(r-3.43)*3.3)
	var shake=Vector2(sin(t*63.),cos(t*71.))*(quake*5.+stomp*12.)
	var tower=Vector2(947,342)+shake+Vector2(0,-39*sin(PI*smoothstep(2.2,3.44,r)))
	var tower_h=lerpf(1520.,506.,zoom)
	var eye=tower+Vector2(-17,-57)*tower_h/422.
	var reveal=smoothstep(1.73,2.92,r)
	var sole=tower+Vector2(-142,174)*tower_h/422.
	var floor_pos=Vector2(720.,533.).lerp(sole,zoom)+shake*(1.-zoom)
	var scale_factor=lerpf(1.,.119,zoom)
	var take=smoothstep(1.93,3.1,r)
	var emerge=smoothstep(.17,1.73,t)
	var reaching=t>2.2 and r<1.05
	var pose=2 if take>.0 else 1 if reaching else 0
	var box=[Rect2(28,23,275,304),Rect2(359,77,388,251),Rect2(807,11,258,317)][pose]
	if r>.84:s.sound("bell")
	if r>1.64:s.sound("roar")
	if r>3.08:s.sound("spark")
	if reveal>0.:
		s.halo(eye,179.,Color(BLUE,.34*reveal))
		s.sprite(s.boss,tower,tower_h,Color(.58+.42*zoom,.68+.32*zoom,.83+.17*zoom,reveal),-.061*(1.-zoom))
	_works(s,t,zoom)
	for j in 59:
		var f=fposmod(t*(.095+j%3*.081)+j*.718,1.)
		var mote=Vector2(115+fposmod(j*111.13,1210.)+28.*sin(t+j),592.-f*472.)
		var speed=Vector2(1.+sin(t+j)*4.,-4.-j%6)
		_line(s,mote,mote+speed,Color(GOLD,.64*sin(PI*f)),1.+j%2)
	_floor(s,floor_pos,stage_tilt,scale_factor,t,zoom)
	var hero=Vector2(430,536)+Vector2(-47.*zoom,39.*zoom)
	hero.y+=66.*sin(PI*zoom)
	var hero_h=lerpf(231.,190.,zoom)
	s.sprite(s.hero,hero+shake-Vector2(0,hero_h*.5),hero_h,Color.WHITE,-.08*sin(PI*zoom))
	var servo_h=[229.,192.,213.][pose]
	var machine=floor_pos+Vector2(355.-119.*emerge,-servo_h*.5-9.).rotated(stage_tilt)*scale_factor
	var bot=machine.lerp(eye,take)+Vector2(121.*sin(take*PI),-85.*sin(take*PI))
	var bot_h=servo_h*lerpf(1.,.46,zoom)*(1.-take*.96)
	if take<.998:
		s.sprite(_frame("factory2",box),bot,bot_h,Color(1,1,1,1.-take*.43),stage_tilt+take*4.4)
		var lens=bot+Vector2(-.16 if pose==0 else -.036,.03).rotated(stage_tilt+take*4.4)*bot_h
		s.halo(lens,32.*(1.-take),Color(RED,.67))
		if reaching:
			var rail=Vector2(595.,350.+cos(t*1.7)*9.)
			if r>=0.:rail=rail.lerp(Vector2(822,393),smoothstep(.0,.65,r))
			_line(s,lens,rail,Color(RED,.8),1.5)
	if r<1.1:
		var issue=smoothstep(1.56,2.85,t)
		var transfer=smoothstep(.0,.73,r)
		var bolt=Vector2(464.,439.).lerp(Vector2(596.,350.+cos(t*1.7)*9.),issue)
		bolt=bolt.lerp(Vector2(822,393),transfer)+Vector2(0,-41.*sin(PI*transfer))
		s.halo(bolt,66.,Color(GOLD,.28*issue))
		_bolt(s,bolt,-.46+transfer*TAU,lerpf(.01,1.37,issue))
	if r<0.:
		s.caption("入口处，终检官伸出机械臂，等你递交零号机的停机栓。")
		return
	if r>.75 and r<1.93:
		var amount=stamp*(1.-smoothstep(1.63,1.93,r))*(1.+.16*quake)
		_permit(s,Vector2(713.,224.)+shake,maxf(.01,amount))
	if r>.97:_sparks(s,Vector2(822.,392),r-.97,GOLD,76.)
	if take>0.:
		_discharge(s,eye,bot,t,BLUE,sin(PI*take))
		if take>=.94:_sparks(s,eye,r-3.,BLUE,121.)
		for k in 3:
			var light=tower+[Vector2(-17,-57),Vector2(-88,-111),Vector2(-52,-167)][k]*tower_h/422.
			_glint(s,light,38.+6.*sin(t*4+k),BLUE,smoothstep(2.86+k*.23,3.12+k*.23,r))
	if r>3.43:
		_sparks(s,sole,r-3.43,GOLD,143.)
		for k in 12:
			var d=r-3.43
			var dust=sole+Vector2((k-5.5)*(13.+32.*d),-d*(28.+k%4*19.))
			s.halo(dust,34.+23*d,Color(BRASS,.32*(1.-d)))
	s.caption("「停机栓已验明。准予通行。」" if r<1.6 else "厂房猛地抬起。你刚刚走过的地面，是这座塔的一只脚。")

const PLANS=preload("res://SpireFrontier/demo/art/finale/plans.png")
const TOOLS=preload("res://SpireFrontier/demo/art/finale/atelier.png")
const PAGES=["密林","暗港","腐败荒原","星界坟场","巢穴","灼热沙漠","构装体工厂","先古遗迹"]
func _summit(s,t,r):
	# One painted plan per chart. The ink trail traces a real flight path
	# from the fourth chart into the reading lamp, then the quill draws the wall.
	var dim=smoothstep(.1,1.8,t)
	var rise=smoothstep(2.45,4.9,t)
	var withdraw=smoothstep(.36,1.95,r)
	var stroke=smoothstep(1.74,3.53,r)
	var bite=smoothstep(3.6,4.74,r)
	var lamp=Vector2(1068,266)
	s.halo(Vector2(704,384),414.,Color(BLUE,.24*dim))
	var seated=Vector2(1156,343)+Vector2(-110,-12)*withdraw
	s.sprite(s.boss,seated,486.+73.*withdraw,Color(.74+.26*rise,.78+.22*rise,.89+.11*rise,dim))
	s.sprite(s.hero,Vector2(213,507),241.,Color(1,1,1,dim))
	s.draw_set_transform(Vector2(697.,426.).lerp(Vector2(966.,558.),withdraw),0.,Vector2.ONE*(1.-.86*withdraw))
	# The workbench is wider than its depth. Keep the plans in reading order.
	s.draw_texture_rect(prop("desk"),Rect2(-405,-297,810,507),false,Color(1.,1.,1.,1.-withdraw))
	for j in 8:
		var k=smoothstep(.18+.2*j,.79+.2*j,t)
		if k<=0. or withdraw>.997:continue
		var page=Vector2((j%4-1.5)*135.,-154.+153.*int(j/4))
		var tint=Color(1.,1.,1.,k*(1.-withdraw))
		var cell=Rect2((j%4)*384+2,int(j/4)*512+2,380,508)
		s.draw_texture_rect_region(PLANS,Rect2(page-Vector2(58,77)+Vector2(0.,-87.*(1.-k)),Vector2(116,154)),cell,tint)
		if s.font and k>.97:
			s.draw_string_outline(s.font,page+Vector2(-63,56),PAGES[j],HORIZONTAL_ALIGNMENT_CENTER,126,16,5,Color("0b1625",1.-withdraw))
			s.draw_string(s.font,page+Vector2(-63,56),PAGES[j],HORIZONTAL_ALIGNMENT_CENTER,126,16,Color(WHITE,1.-withdraw))
	s.draw_set_transform(Vector2.ZERO)
	if t>2.24:
		var source=Vector2(900,268)
		s.sprite(prop("pendant"),lamp-Vector2(0,45),128.,Color.WHITE)
		var star=source.lerp(lamp,rise)-Vector2(0.,93.*sin(PI*rise))
		_glint(s,star,23.+3.*sin(t*3.),WHITE)
		s.halo(star,62.+rise*173.,Color(GOLD,.59))
		if t>4.1:s.sound("bell")
		for j in 24:
			var f=fposmod(.22*t+j*.618,1.)
			s.draw_circle(star+Vector2(sin(j*13.+t)*38.,-128.*f),2.,Color(GOLD,rise*(1.-f)))
	if r<0:
		if t<2.45:s.caption("建筑师的桌上，摊着你走过的八张地图。")
		elif t<5.1:s.caption("他从星界坟场的图纸上取下一颗星，点亮了桌边的灯。")
		else:s.caption("「你走过了八个世界，但是对我来说，它们只是这座塔的八种材料。」","建筑师")
		return
	if r>1.17:
		var start=Vector2(448,445)
		var to=Vector2(874,445)
		var nib=start.lerp(to,stroke)+Vector2(0.,-122.*(1.-smoothstep(1.17,1.76,r)))
		if stroke>.003:
			_line(s,start,nib,Color(GOLD,1.-bite),6.)
			for j in 7:
				var u=smoothstep(1.95+j*.2,2.48+j*.2,r)
				var pos=start.lerp(to,(j+.5)/7.)-Vector2(0,42.*u)
				if u>.01:s.draw_texture_rect_region(TOOLS,Rect2(pos-Vector2(32,84*u),Vector2(64,168*u)),Rect2(790+j*102,0,102,321),Color(1,1,1,1.-bite))
		s.draw_texture_rect_region(TOOLS,Rect2(nib+Vector2(-9,-110),Vector2(177,117)),Rect2(145,659,571,363),Color(1.,1.,1.,1.-bite))
		if bite>.0:
			s.sound("roar")
			var size=Vector2(438,196)*Vector2(1.,.62+.38*bite)
			s.draw_texture_rect_region(TOOLS,Rect2(Vector2(661,403)-size*.5,size),Rect2(12,0,739,329),Color(1.,1.,1.,bite))
			for j in 14:
				_glint(s,Vector2(661,399)+Vector2.from_angle(j*2.4)*(103.+60.*bite),8.,GOLD,1.-bite)
	if r<1.91:s.caption("建筑师抬起笔。")
	elif r<3.89:s.caption("他在你们之间画了一条线。墨迹落地，砌成了一堵墙。")
	else:s.caption("墙上长出一张嘴，朝你咬来。")
