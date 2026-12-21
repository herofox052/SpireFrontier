extends RefCounted

# All movement follows the stage clocks. The player can wait as long as they
# like without advancing the door or re-triggering the blade.
const TOWER=preload("res://SpireFrontier/demo/art/finale/summit.png")
const GOLD=Color("ffc767")
const LEMON=Color("fff6be")
const FLAME=Color("ff662b")
const INK=Color("17152b")
const AQUA=Color("89fff4")
const Props=preload("res://SpireFrontier/demo/threshold_machine.gd")
const MID=Vector2(720,353)
const DOWN=Vector2(0,1)

func paint(s,i,t,r):
	if i==5:_noon(s,t,r)
	elif i==7:_reflection(s,t,r)

func _poly(s,pts,c):
	s.draw_colored_polygon(PackedVector2Array(pts),c)

func _star(s,p,q,c):
	if q<.1:return
	s.halo(p,q*1.8,Color(c,c.a*.38))
	for v in [Vector2(q,0),Vector2(0,.7*q)]:
		var n=v.orthogonal()*.11
		_poly(s,[p-v,p-n,p+v,p+n],c)

func _pool(s,p,w,h,c):
	var pts=PackedVector2Array()
	for n in 40:pts.append(p+Vector2(w,h)*Vector2.from_angle(TAU*n/40.))
	s.draw_colored_polygon(pts,c)

# Both sides of the same painted star part along its original fault.
func _sun(s,p,radius,gap,t,alpha,angle=.35):
	if alpha<=.001:return
	s.halo(p,radius*2.16,Color(FLAME,.55*alpha))
	var normal=Vector2.from_angle(angle)
	var axis=normal.rotated(PI/2.)
	var h=radius*2.64
	for side in [-1,1]:
		var tile=Props.prop("sun_left" if side<0 else "sun_right")
		var opening=maxf(0.,gap-h*.032)
		var root=p+normal*gap*side
		var offset=normal*side*(h*tile.get_width()/tile.get_height()*.5+opening)
		var drift=sin(t*1.25+side)*radius*.012
		s.sprite(tile,p+offset+axis*drift,h,Color(1.,1.,1.,alpha),angle)
		s.halo(root,radius*1.04,Color(GOLD,.19*alpha))
		for j in 17:
			var f=fposmod(j*.738+t*.105,1.)
			var spot=root+axis*(f*2.-1.)*radius+normal*(side*3.+sin(j*7.+t*2.)*gap*.87)
			s.draw_circle(spot,1.+(j%3),Color(LEMON,alpha*sin(f*PI)))
	_star(s,p+axis*(radius*.64*sin(t*.8)),16.+6.*cos(t*2.),Color(LEMON,alpha))

# The metal mouth slides away from the hilt; a specular glint follows it.
func _sheath(s,pos,h,draw):
	if draw>=1:return
	var drop=Vector2(-.37*draw,.19*draw*draw)*h
	var tilt=.085-draw*.26
	var centre=pos+Vector2(-.235,.109)*h+drop
	var a=1.-smoothstep(.08,.87,draw)
	s.sprite(Props.prop("sheath"),centre,h*.176,Color(1.,.85,.77,a),tilt)
	_star(s,centre+Vector2(.237,-.064).rotated(tilt)*h,h*.067,Color(LEMON,a))

func _stroke(s,a,b,u,col):
	if u<=0 or u>=1:return
	var head=a.lerp(b,minf(1.,u*1.6))
	var tail=a.lerp(b,maxf(0.,u*1.6-.6))
	var n=(b-a).normalized().orthogonal()
	for j in range(3,0,-1):
		var tip=tail.lerp(head,.76)
		var w=n*(j*j+1.)*sin(u*PI)
		_poly(s,[tail,tip+w,head,tip-w],Color(col,.75/j))
	_star(s,head,48.*sin(u*PI),LEMON)
	for k in 19:
		var f=fposmod(.37*k,.96)
		var z=tail.lerp(head,f)+n*(sin(k*1.6)*106.*u)
		s.draw_line(z,z+n*(sin(k*1.6)*19.),Color(GOLD,sin(u*PI)),1.7,true)

func _noon(s,t,r):
	var pan=smoothstep(1.,3.65,t)
	var lift=smoothstep(0.,1.22,r)
	var split=smoothstep(.72,2.45,r)
	var flash=sin(PI*smoothstep(.65,1.3,r))
	var gap=17.+11.*pan+34.*lift+2.5*sin(t*2.)
	var sky=Vector2(720,322.-117.*pan+33.*lift)
	s.draw_rect(Rect2(0,0,1440,810),Color("46152c",.32))
	_sun(s,sky,184.-76.*pan+32.*lift,gap,t,1.-split)
	if split>.01:
		for signum in [-1,1]:
			var anchor=sky+Vector2(signum*(80.+249.*split),44.)
			_sun(s,anchor,91.,14.,t,split*(1.-split)*2.2,signum*.43)
	# Wind carries sand across the foreground and through the diagonal cut.
	for j in 52:
		var depth=.15+fposmod(j*.79,.79)
		var x=fposmod(143.*j+t*(42.+depth*148.),1740.)-150.
		var y=594.-fposmod(j*37.,215.)+sin(j+t*1.7)*15.
		s.draw_line(Vector2(x,y),Vector2(x+depth*103.,y-4.-8.*cos(j*.81)),Color(GOLD,depth*.25),1.+depth,true)
	var y=576.+132.*(1.-pan)
	var height=293.+44.*lift+44.*split
	var pos=Vector2(720,y-height*.5+2.*sin(2.7*t))
	if split>0:
		for side in [-1,1]:
			var p=pos+Vector2(side*341.*split,-5.+sin(t*2.+side)*5.)
			var shade=Color("ffc873") if side<0 else Color("d5acff")
			_pool(s,p+DOWN*144.,132.,17.,Color(INK,.7*split))
			s.halo(p,190.,Color(shade,.3*split))
			s.sprite(s.boss,p,316.,Color(shade,.72*split))
			var point=p+Vector2(0,179)
			s.draw_line(point-Vector2(80,0),point+Vector2(80,0),Color(shade,split*.78),1.8,true)
			_star(s,point,11.*split,shade)
	if pan>0.:
		var appear=smoothstep(.0,.36,pan)
		var draw=smoothstep(.26,.78,r)
		_pool(s,Vector2(720,y-6.),height*.45,19.,Color(INK,.74*appear))
		s.halo(pos,246.,Color(FLAME,.22*appear))
		s.sprite(s.boss,pos,height,Color(Color("4a303a").lerp(Color.WHITE,draw),appear))
		if appear>.94:_sheath(s,pos,height,draw)
		for j in 56:
			var f=fposmod(j*.288+t*.24,1.)
			var x=162.+fposmod(101.*j+f*384.,1115.)
			var z=Vector2(x,y+44.-87.*f+25.*cos(j+t))
			s.draw_line(z,z+Vector2(4.+j%4,-2.),Color(GOLD,sin(PI*f)*appear*.92),1.6,true)
	if flash>.01:s.draw_rect(Rect2(0,0,1440,810),Color(LEMON,flash*.32))
	_stroke(s,Vector2(202,547),Vector2(1270,157),smoothstep(.27,.99,r),LEMON)
	_stroke(s,Vector2(1356,558),Vector2(184,230),smoothstep(1.16,1.92,r),FLAME)
	_stroke(s,Vector2(220,536),Vector2(1265,402),smoothstep(1.96,2.68,r),GOLD)
	if r>.26:s.sound("spark")
	if r>1.24:s.sound("roar")
	if r<0:s.caption("太阳已经被劈成两半，可斩日者的刀还没有出鞘。")
	elif r<2.23:s.caption("建筑师把这一刀留在了昨天、今天和明天。")
	else:s.caption("三个时刻的斩日者同时现身，共用同一条生命。")


# A pointed arch whose leaves turn about the outside jambs. Project the two
# moving edges separately so the near and far sides open in opposite depth.
func _jamb(v,x,y,u):
	# The statues are solid jambs. Only the inner panels swing open.
	var hinge=.39
	if x<=hinge:return MID+Vector2(v*176.*(1.-x),y)
	var z=1.-.15*v*(x-hinge)*sin(u*1.42)
	return MID+Vector2(v*176.*(1.-hinge-(x-hinge)*cos(1.42*u)),y*z)

const GateArt=preload("res://SpireFrontier/demo/door_art.gd")

func _leaf(s,v,t,u):
	# Two painted leaves rotate in opposite directions about their jambs.
	# Project narrow strips to retain perspective at the near and far edges.
	var rect=GateArt.cell(7)
	var sections=40
	for j in sections:
		var x0=j/float(sections)
		var x1=(j+1.)/sections
		var xa=_jamb(v,x0,0.,u).x
		var xb=_jamb(v,x1,0.,u).x
		var top=_jamb(v,(x0+x1)*.5,-245.,u).y
		var base=_jamb(v,(x0+x1)*.5,242.,u).y
		var a=(x0 if v<0 else 2.-x1)*.5
		var slice=Rect2(rect.position.x+rect.size.x*a,rect.position.y,rect.size.x/(2.*sections),rect.size.y)
		s.draw_texture_rect_region(GateArt.SHEET,Rect2(minf(xa,xb),top,absf(xb-xa)+.45,base-top),slice)
	var edge=_jamb(v,1.,0.,u)
	s.halo(edge+DOWN*sin(t*.85)*143.,66.,Color(AQUA,.15+.39*u))

func _stamp(s,p,h,t,intensity):
	s.halo(p,h*2.5,Color(AQUA,.36*intensity))
	var angle=.07*sin(t*1.2)
	s.sprite(Props.prop("seal"),p,h*2.48,Color.WHITE,angle)
	for j in 8:
		var glow=maxf(0.,cos(t*2.6-j*PI*.25))
		var d=Vector2.from_angle(angle+j*PI*.25)
		_star(s,p+d*h*.87,glow*h*.17,Color(AQUA,intensity))
	s.draw_arc(p,h*1.09,t*1.9,t*1.9+1.01,25,Color(AQUA,intensity*.74),2.,true)

func _coals(s,p,t,r):
	var burn=smoothstep(1.35,3.9,r)
	var centre=p-DOWN*15.
	_pool(s,p,78,14,Color(INK,.66))
	s.sprite(Props.prop("fire"),centre,104.,Color("9582a3").lerp(Color.WHITE,burn))
	s.halo(centre,63.+65.*burn,Color(FLAME,.16+burn*.44))
	for j in 4:
		var q=centre+Vector2(j*13.-23.,cos(j*4.)*6.)
		s.halo(q,16.+10.*sin(t*5.+j),Color(GOLD,.22+.34*burn))
	for j in 46:
		var f=fposmod(t*(.26+.015*(j%7))+j*.223,1.)
		var wind=sin(j*4.2+t*2.)*(11.+f*33.)
		var z=p+Vector2((j%9-4)*8.+wind,-12.-f*(69.+147.*burn))
		var c=GOLD if j%3 else FLAME
		s.draw_circle(z,1.+j%2,Color(c,(.3+.68*burn)*sin(f*PI)))

# The last threshold briefly looks into the actual summit. The sky and
# stairwell recede behind a wider view of the drawing table in the foreground.
func _desk(s,t,r):
	var a=smoothstep(2.03,3.55,r)
	if a<=.002:return
	var uv=PackedVector2Array()
	var hull=PackedVector2Array()
	for j in 37:
		var x=(j-18.)/18.
		var p=Vector2(x*172.,-101.-132.*sqrt(1.-absf(x)))
		hull.append(MID+p)
		uv.append(Vector2(.5+x*(.213-.016*a),.012+(p.y+233.)*.0015))
	for v in [1.,-1.]:
		for j in 4:
			var row=j if v>0 else 3-j
			hull.append(MID+Vector2(v*172.,[0.,92.,147.,232.][row]))
			uv.append(Vector2(.5+v*[.193,.29,.46,.499][row],[.375,.49,.61,.692][row]))
	s.draw_polygon(hull,PackedColorArray([Color(.88,.85,1.,a)]),uv,TOWER)
	var settle=smoothstep(2.33,3.93,r)
	var desk=MID+DOWN*(103.-settle*37.)
	s.halo(desk,166.,Color(GOLD,a*.35))
	s.sprite(Props.prop("desk"),desk,149.+101.*settle,Color(1.,1.,1.,settle))
	_star(s,desk+Vector2(.29,-.23)*(149.+101.*settle),settle*(11.+3.*sin(3.*t)),LEMON)
	s.halo(MID-DOWN*199.,81.,Color(GOLD,a*.51))
	_star(s,MID-DOWN*199.,a*(15.+7.*sin(t*3.)),LEMON)
	for j in 8:
		var f=fposmod(t*.21+j*.125,1.)
		var z=MID+Vector2(105.*cos(PI*1.65*f),206.-360.*f)
		s.halo(z,12.,Color(GOLD,a*sin(f*PI)))
		s.draw_circle(z,2.,Color(LEMON,a*sin(f*PI)))

func _reflection(s,t,r):
	var opening=smoothstep(.14,2.08,r)
	var touch=sin(PI*smoothstep(0.,1.06,r))
	var appear=smoothstep(.65,2.85,t)
	var turn=smoothstep(.55,1.64,r)
	var size=327.+appear*43.+6.*sin(t*1.9)
	var player=Vector2(339.-opening*27.,583.-size*.5)
	var other=Vector2(1440.-player.x,player.y)
	var heat=smoothstep(1.36,2.96,r)
	s.halo(MID,347.,Color(AQUA,.11+touch*.33+opening*.16))
	for v in [-1,1]:
		_leaf(s,v,t,opening)
		_pool(s,Vector2(720.+v*403.,576.),176.,18.,Color(INK,.75))
	s.sprite(s.hero,player,size,Color("fff1d2",appear))
	# The reflection initially has the player's exact size and equipment.
	# It disappears into smoke before a different traveller steps forward.
	if turn<1.:s.sprite(s.hero,other,size,Color("7cb8cf",appear*.69*(1.-turn)),0.,true)
	if turn>.0:
		s.halo(other,230.,Color(FLAME,.3*turn))
		s.sprite(s.boss,other+Vector2(0,8.*(1.-turn)),size*1.04,Color(Color("82a4cb").lerp(Color.WHITE,heat),turn))
	var count=mini(8,s.relics.size())
	for j in count:
		if not s.relics[j]:continue
		var f=smoothstep(.31+.19*j,2.03+.19*j,t)
		var a=sin(PI*f)*.9
		if a<=.001:continue
		var q=player.lerp(MID,f)-DOWN*(sin(PI*f)*(154.+j*7.))
		s.halo(q,41.,Color(GOLD,a*.49))
		s.sprite(s.relics[j],q,39.,Color(Color.WHITE,a),sin(f*PI)*.24)
		s.sprite(s.relics[j],Vector2(1440.-q.x,q.y),39.,Color(AQUA,a*.59),-sin(f*PI)*.24,true)
	var handoff=smoothstep(.46,2.19,r)
	var target=other+Vector2(-56.,-9.)
	var seal=MID.lerp(target,handoff)-DOWN*(sin(handoff*PI)*96.+sin(t*1.6)*3.)
	_stamp(s,seal,61.-handoff*42.,t,.7+.3*appear)
	if r>0:
		s.draw_arc(MID,179.*smoothstep(.0,1.,r),0,TAU,68,Color(AQUA,touch),2.7,true)
		s.sound("bell")
	if r>1.52:s.sound("spark")
	if s.last_gate:_desk(s,t,r)
	_coals(s,Vector2(720,590),t,r)
	if r<0:s.caption("门的另一侧站着一名游荡者。他也在等你开门。")
	elif r<2.05:s.caption("他接过空白判印。「他们给了他那么多东西。」")
	else:s.caption("「那你呢？离了他们，你还剩下什么？」")
