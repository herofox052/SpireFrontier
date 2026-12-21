extends RefCounted

# Shared with the fight. First six cells use the same order as SfGate.Trophy.
# The source atlases are kept intact, including their original transparency.
const SHEETS = ["res://SpireFrontier/demo/art/finale/organic_props_a.png",
	"res://SpireFrontier/demo/art/finale/organic_props_b.png"]
const HOOK = 6
const BEARERS = 7
const GRAVE = 8
const THRONE = 9
const MOTH = 10
const HUSK = 11
const REGIONS = [
	Rect2(44,1,333,394),
	Rect2(455,14,346,375),
	Rect2(868,2,346,394),
	Rect2(7,405,406,385),
	Rect2(443,399,361,411),
	Rect2(833,411,419,383),
	Rect2(65,793,312,460),
	Rect2(406,810,425,435),
	Rect2(849,795,381,452),
	Rect2(22,0,582,632),
	Rect2(615,82,639,457),
	Rect2(0,677,633,548),
	Rect2(636,632,618,622)]
static var _tiles = {}

static func prop(index: int) -> AtlasTexture:
	if not _tiles.has(index):
		var tex = AtlasTexture.new()
		tex.atlas = load(SHEETS[0 if index < THRONE else 1])
		tex.region = REGIONS[index]
		tex.filter_clip = true
		_tiles[index] = tex
	return _tiles[index]

# Position the attachment point rather than the sprite center. The suspension
# ring stays on its chain and the hands keep contact with the ground.
func _hinge(s,index,position,height,angle,color,pivot,scale=Vector2.ONE):
	var tex = prop(index)
	var dim = tex.get_size() * (float(height)/tex.get_height())
	s.draw_set_transform(position, angle, scale)
	s.draw_texture_rect(tex, Rect2(-pivot*dim, dim), false, color)
	s.draw_set_transform(Vector2.ZERO)


# Both clocks come from the stage. Negative r is an indefinitely holdable tableau.
func paint(s, i, t, r):
	match i:
		0: _thicket(s, t, r)
		2: _cortege(s, t, r)
		4: _coronation(s, t, r)

func _ease(a, b, x):
	return smoothstep(a, b, x)

func _shape(s, points, color):
	s.draw_colored_polygon(PackedVector2Array(points), color)

func _ink(s, points, color, width):
	s.draw_polyline(PackedVector2Array(points), color, width, true)

func _oval(s, p, rx, ry, color):
	s.draw_set_transform(p, 0.0, Vector2(rx, ry))
	s.draw_circle(Vector2.ZERO, 1.0, color)
	s.draw_set_transform(Vector2.ZERO)

func _thicket(s, t, r):
	# Coordinates follow the individual furrows and branches painted in great_tree.
	var lens = 1.01+.038*_ease(0.,3.8,t)+.035*_ease(0.,4.4,r)
	var bg_origin = Vector2(720,405)*(1.-lens)+Vector2(0.,6.*cos(t*.44))
	var trails = [
		[Vector2(129,566),Vector2(297,590),Vector2(441,657),Vector2(709,703)],
		[Vector2(1530,606),Vector2(1427,660),Vector2(1140,718),Vector2(940,714)],
		[Vector2(201,744),Vector2(392,829),Vector2(490,734),Vector2(775,723)],
		[Vector2(1427,533),Vector2(1332,620),Vector2(1251,630),Vector2(1000,696)],
		[Vector2(395,550),Vector2(514,627),Vector2(653,627),Vector2(793,690)],
		[Vector2(1198,541),Vector2(1155,617),Vector2(1020,651),Vector2(909,689)]]
	var near = _ease(0.0, 2.25, r)
	var wake = _ease(1.95, 2.9, r)
	var flare = _ease(2.7, 3.06, r)
	s.draw_rect(Rect2(0,0,1440,810),Color(.023,.027,.046,.17 + .39 * near))
	for j in 6:
		var v = trails[j]
		var tick = t - .4 * j
		if tick < 0: continue
		var k = _ease(0, 1.22, tick)
		var p = bg_origin + v[0] * (.861*lens)
		for q in range(1,22):
			var u = q * k / 21.0
			var a = bg_origin + v[0].bezier_interpolate(v[1],v[2],v[3],u) * (.861*lens)
			var edge = (.22 + .14 * sin(t * 2.0 - j)) * (1.0 - near)
			s.draw_line(p,a,Color(.71,.18,.045,edge),6,true)
			s.draw_line(p,a,Color(1,.58,.16,edge+.45*(1.0-k)*(1.0-near)),1.7,true)
			p = a
		s.halo(p, 39, Color(1,.34,.07, (1.0 - k) * .72))
	var root = Vector2(856, 478)
	s.halo(root + Vector2(0,-72),360,Color(.74,.16,.038,.14+.56*wake))
	_oval(s,root+Vector2(0,24),180,23,Color(.03,.016,.012,.58))
	var rise = _ease(1.55,2.66,r)
	var hg = 184 + 147*rise
	var shadow = Color(.058,.049,.048,.78).lerp(Color.WHITE,wake)
	s.sprite(s.boss,root + Vector2(-13*rise,37 - hg*.44 + sin(t*2)*2.5),hg,shadow, .095 * (1-rise))
	# Seven different lengths of chain. The last one holds a shred of cloth.
	var limbs = [Vector2(261,116),Vector2(392,121),Vector2(531,120),Vector2(647,80),Vector2(1054,139),Vector2(1218,104),Vector2(458,116)]
	for j in 7:
		var u = r - j*.18
		if u < 0: continue
		var f = _ease(0.0,.72,u)
		var swing = .09*sin(t*1.76+j*1.8) + .18*sin(u*9.0)*exp(-u*1.9)
		var a = bg_origin + limbs[j]*lens
		var length = [142,104,144,107,122,178,239][j]
		var b = a + Vector2(sin(swing),cos(swing))*(length*f+11*sin(11*u)*exp(-2*u))
		var lit = _ease(.02,.36,u)
		_ink(s,[a,b],Color(.06,.037,.033,lit),5.2)
		_ink(s,[a+Vector2(-1,0),b+Vector2(-1,0)],Color(.67,.47,.25,.82*lit),1.35)
		for link in int(a.distance_to(b)/11.0):
			var knot = a.move_toward(b,link*11+5)
			s.draw_line(knot-Vector2(3,-1),knot+Vector2(3,-1),Color(.21,.135,.082,lit),2.6)
		if j < 6:
			s.halo(b,56,Color(.84,.12,.045,.32*f))
			_trophy(s,b,swing,lit,j,flare)
		else:
			s.halo(b+Vector2(-5,54),111,Color(1,.45,.11,.65*lit))
			_hook(s,b,swing,t,lit)
	var stride = _ease(.02,1.47,r)
	var player = Vector2(380+177*stride,579-58*stride-abs(sin(PI*4*stride))*6)
	_oval(s,player+Vector2(0,69),67,8,Color(0,0,0,.61))
	s.sprite(s.hero,player,168-33*stride,Color(.82,.78,.74),.037*sin(8*PI*stride))
	for j in 63:
		var u = fposmod(t*(.063+.009*(j%6))+.2931*j,1)
		var p = Vector2(fposmod(j*121.5+145*u+near*183+flare*220,1490)-25,100+u*600+16*sin(t+j))
		var v = Vector2(6+j%5,0).rotated(t*2+j)
		_shape(s,[p-v,p+v.orthogonal()*.42,p+v,p-v.orthogonal()*.2],Color(.74,.24,.08,.71*sin(PI*u)))
	if r >= 1.28: s.sound("bell")
	if r >= 2.75: s.sound("roar")
	if r >= 2.56:
		s.caption("第七只钩子上，挂着你斗篷的一角。")
	elif r >= .42:
		s.caption("六颗首级在树上摇晃。树下的猎人却没有头。")
	else:
		s.caption("六处巢穴都空了。地上的拖痕，汇在同一棵树下。")

func _trophy(s,p,angle,alpha,j,lit):
	var h = [98,79,93,86,87,102][j]
	var ink = Color(.77,.72,.68,alpha).lerp(Color(1.15,1.03,.93,alpha),lit)
	var pivot = Vector2([.493,.497,.515,.505,.499,.499][j],[.067,.086,.078,.078,.074,.358][j])
	var a = -angle*1.32
	_hinge(s,j,p,h,a,ink,pivot)
	if lit > 0:
		var eyes = p + Vector2(0,h*[.526,.416,.415,.387,.454,.258][j]).rotated(a)
		s.halo(eyes,h*.29,Color(1,.27,.08,.31*alpha*lit))

func _hook(s,p,angle,t,alpha):
	var swing = -angle + .048*sin(t*3.63)
	_hinge(s,HOOK,p,138,swing,Color(1.13,1,.92,alpha),Vector2(.388,.053))

func _cortege(s,t,r):
	# Keep the studs fixed to the painted lid while the camera leans over it.
	var approach = _ease(.04,3.6,t)
	var lean = _ease(0,1.46,r)*(1.0-_ease(2.7,3.96,r))
	var strike = _ease(2.6,2.84,r)
	var beat = fposmod(t*.94,1)
	var step = (1-lean)*(1-approach*.65)*sin(beat*PI)
	var lift = 9.0*step
	var h = 315 + 220*approach + 786*lean + 75*strike
	var center = Vector2(777+161*lean + 8*sin(t*2.95)*(1-lean),357 - lift - 18*lean + 18*strike)
	var scale = h/627.0
	var origin = center - Vector2(313,313)*scale
	s.draw_rect(Rect2(0,0,1440,810),Color(.02,.033,.044,.49))
	s.halo(center,540,Color(.22,.73,.58,.17+.14*approach))
	# Distant grave markers and low green vapour.
	for j in 21:
		var x = 720+(j-10)*(73+approach*8+lean*60)
		var y = 533+31*sin(j*7.47)
		var height = 82 + 26*sin(j*3.8)+19*(j%4)
		var shade = Color(.27,.36,.43,.79).lerp(Color(.12,.19,.25,.91),.5+.5*cos(j*3.8))
		if x > -135 and x < 1575:
			_hinge(s,GRAVE,Vector2(x,y),height,.18*sin(j*14.83),shade,Vector2(.5,.94),Vector2(1.-2*(j%2),1))
	for j in 6:
		var x = fposmod(240*j+t*23,1670)-100
		s.halo(Vector2(x,480+sin(j*12+t)*43),240,Color(.19,.58,.5,.15))
	_oval(s,center+Vector2(0,h*.437),h*.54,31,Color(.02,.034,.023,.69))
	# Pallbearers pass the weight to the next row of hands in waves.
	for j in 8:
		var v = (j+.5)/8.0
		var pulse = PI*(t*1.88+v*4)
		var base = origin + Vector2(19+v*583,513+73*sin(v*PI))*scale
		var tilt = .23*sin(pulse)+.34*(v-.5)
		var lift_h = 104+26*abs(cos(pulse)) + (j%3)*14
		var tint = Color(.73,.69,.81,.96).lerp(Color(.97,.94,1,.98),.5+.5*sin(pulse))
		_hinge(s,BEARERS,base,lift_h*scale,tilt,tint,Vector2(.5,.96),Vector2(1.-2*(j%2),1))
	s.sprite(s.boss,center,h,Color(1,1,1,1))
	var smoke = _ease(2.28,3.22,r)
	for bell in [Vector2(170,209),Vector2(311,144),Vector2(473,186)]:
		var loc = origin+bell*scale
		var ring = fposmod(t*.82+bell.y*.007,1)
		s.halo(loc,81*scale,Color(.29,1,.69,.47*(1.0-ring)))
		s.draw_arc(loc,scale*(9+49*ring),0,TAU,47,Color(.60,1,.79,.55*(1.0-ring)),1.7,true)
	var n = s.relics.size()
	var cols = mini(12,maxi(1,n))
	var rows = maxi(1,ceili(float(n)/cols))
	var size = minf(45.0,minf(208.0/cols,59.0/rows)*.97)*scale
	var count = maxi(1,n)
	for j in count:
		var u = (j%cols+.5)/float(mini(cols,count-floori(float(j)/cols)*cols))
		var v = (floori(float(j)/cols)+.5)/rows
		var front = Vector2(55,394).lerp(Vector2(366,319),u)
		var back = Vector2(138,313).lerp(Vector2(308,286),u)
		var p = origin+back.lerp(front,.17+.72*v)*scale
		var age = _ease(.45,1.53,r-j*.49/count)
		var pin = _ease(.05,.64,t-j*1.36/count)
		var vanish = _ease(2.32,2.99,r-j*.45/count)
		var opacity = pin*(.53+.47*age)*(1.0-vanish)
		var echo = p + Vector2(22*sin(3*j+t*3),-140-76*sin(j*1.3))*vanish
		s.halo(echo,size*.98,Color(.36,1,.68,.72*opacity))
		var stud = p + Vector2(-size*.16,-size*.46)
		s.draw_circle(stud,3.4*scale,Color(.15,.13,.09,pin))
		s.draw_circle(stud,1.9*scale,Color(.89,.76,.56,pin))
		if n > 0:
			s.sprite(s.relics[j],echo,size,Color(.72,1,.88,opacity),-.22)
		else:
			s.sprite(s.hero,echo,size*1.27,Color(.12,.25,.2,opacity),-.22)
		if vanish > 0 and vanish < 1:
			s.draw_line(p,echo,Color(.28,1,.77,opacity*.32),1.7,true)
	for j in 53:
		var f = fposmod(j*.719+t*(.13+j%7*.016),1)
		var p = Vector2(fposmod(131*j,1360)+40+22*sin(t*2+j),608-f*(210+smoke*240))
		s.draw_line(p,p-Vector2(1,7),Color(.52,1,.73,.76*sin(f*PI)),1.9,true)
	if t > .41: s.sound("bell")
	if r > 1.04: s.sound("spark")
	if r > 2.91: s.sound("roar")
	if r > 2.42:
		s.caption("倒影散去了。棺材里还缺一个人。")
	elif r > .26:
		if n == 0: s.caption("空荡荡的棺盖上，映出了你的影子。")
		else: s.caption("钉在棺盖上的是你带来的遗物，一件也不少。")
	else:
		s.caption("城墙离开了地面。无数只手抬着一口棺材向你走来。")

func _coronation(s,t,r):
	var focus = _ease(.08,3.25,t)
	var tug = _ease(0,.63,r)
	var dress = _ease(1.85,3.04,r)
	var rise = _ease(1.54,2.8,r)
	var flash = _ease(2.03,2.51,r) * (1-_ease(2.55,3.12,r))
	var spot = Vector2(719,290 - 93*rise + sin(t*1.7)*3)
	var throne = Vector2(720,296)
	s.draw_rect(Rect2(0,0,1440,810),Color(.046,.02,.055,.65))
	s.halo(throne,357,Color(.95,.49,.12,.24 + focus*.19))
	# Silk cords converge behind the throne. They tighten as the player pulls.
	for d in [-1,1]:
		for j in 8:
			var a = Vector2(720 + d*(127+j*98),36+9*j)
			var b = throne+Vector2(61*d,77)
			var m = (a+b)*.5 + Vector2(-48*d,157-141*tug+14*sin(t+j))
			var strand = []
			for k in 19: strand.append(a.bezier_interpolate(m,m,b,k/18.0))
			_ink(s,strand,Color(.96,.68,.35,(.14+.36*tug)*(1-.8*dress)),1.4)
	if dress < 1.:
		var altar = 343. + 17.*focus
		var sway = .008*sin(16.*r)*tug
		_hinge(s,THRONE,throne+Vector2(0,121),altar,sway,Color(.90,.83,.84,1.0-dress),Vector2(.5,.985))
	# Cast-off carapaces, arranged as a floor in one-point perspective.
	for row in 6:
		var depth = row/5.0
		for col in range(-5,6):
			var start = Vector2(720+col*(94+117*depth),422+row*43+64*depth*depth)
			var side = -1 if col<0 or (col==0 and row%2==0) else 1
			var wait = .26+.14*row+.062*abs(col)
			var k = _ease(wait,wait+1.61,r)
			var fly = sin(k*PI)
			var fold = Vector2(720+side*(45+row*28),315+row*38)
			var control = start.lerp(fold,.5) + Vector2(side*(194+19*row),-306-depth*175)
			var p = start.bezier_interpolate(control,control,fold,k)
			var scale = (.61+.78*depth+.045*sin(col*7.3+row*5.4))*(1.0-.23*k)
			var pitch = (.077*col+.105*cos(col*7.8+row*4.2))*(1-k) + side*(1.72*fly+(.7-depth*.4)*k)
			if p.x < -160 or p.x > 1600: continue
			if dress < 1.:
				var variant = HUSK + int(abs(col+row)%2)
				var width = (189 if variant==HUSK else 169)*scale
				var height = width / prop(variant).get_width() * prop(variant).get_height()
				var ash = Color(.69,.55,.62).lerp(Color(1,.88,.76),depth*.64)
				var shade = ash.lerp(Color(1.2,1.09,.92),fly)
				shade.a = (1.-dress)*(.79+.21*focus)
				_hinge(s,variant,p,height,pitch,shade,Vector2(.5,.5),Vector2(side,.46+.58*fly))
				if fly > .05: s.draw_line(p,spot,Color(1,.75,.33,.37*fly*(1-dress)),1.7,true)
	if dress > 0:
		var h = 431+88*dress+sin(PI*dress)*29
		var center = spot + Vector2(33,213)*h/627.0
		s.halo(center,345,Color(.91,.41,.11,.52*dress))
		s.sprite(s.boss,center,h,Color(1,1,1,dress))
	# A single brilliant thread, from the moth down to the player's hand.
	var end = Vector2(354-75*tug,600+30*tug)
	var bend = end.lerp(spot,.5)+Vector2(56-48*tug,102-94*tug+sin(t*2)*7)
	var points = []
	for j in 39: points.append(end.bezier_interpolate(bend,bend,spot,j/38.0))
	_ink(s,points,Color(.88,.45,.055,.37*(1-dress)),6)
	_ink(s,points,Color(1,.85,.45,.97*(1-dress)),2.1)
	var u = tug if r>=0 else fposmod(t*.5,1)
	var glint = end.bezier_interpolate(bend,bend,spot,u)
	s.halo(glint,46+24*tug,Color(1,.77,.16,.95*(1-dress)))
	s.halo(spot,77+145*flash,Color(1,.81,.29,.78*(1-dress)))
	if dress < 1:
		var flap = .5+.5*sin(t*6.0+maxf(0,r)*10.0)
		_moth(s,spot,.064*sin(t*2),.74+focus*.26,flap,1-dress)
		s.draw_set_transform(Vector2.ZERO)
	for j in 76:
		var life = fposmod(t*.23+j*.813,1)
		var a = j*.421+t*.43
		var p = spot + Vector2(cos(a),sin(a))*(32+life*(120+328*tug))
		s.draw_circle(p,1+j%3*.53,Color(1,.83,.34,.88*sin(life*PI)))
	s.draw_rect(Rect2(0,0,1440,810),Color(1,.74,.33,.5*flash))
	if r > .06: s.sound("spark")
	if r > 2.24: s.sound("bell")
	if r > 2.53: s.caption("一根金线，让白蛾披上了整座王庭。")
	elif r > .25: s.caption("脚下的地板翻了过来。那是历代虫后蜕下的壳。")
	else: s.caption("王座上只有一只白蛾，还没有你的指甲大。")

func _moth(s,center,angle,zoom,flap,alpha):
	# Each wing follows its own hinge, leaving the insect's center undistorted.
	var tex = prop(MOTH)
	var reg = tex.region
	var scale = zoom*72.0/reg.size.x
	var axis = 326.0
	var body = roundf(reg.size.x*.041)
	var upper = -reg.size.y*.5
	var under = reg.size.y
	for side in [-1,1]:
		var start = axis+body-1 if side>0 else 0
		var w = reg.size.x-start if side>0 else axis-body+1
		var src = Rect2(reg.position+Vector2(start,0),Vector2(w,under))
		var pivot = Vector2((body-1)*side*scale,0)
		var dest = Rect2(Vector2(0 if side>0 else -w,upper)*scale,src.size*scale)
		s.draw_set_transform(center+pivot.rotated(angle),angle-side*.12*flap,Vector2(.54+.46*flap,1.))
		s.draw_texture_rect_region(tex.atlas,dest,src,Color(1.05,1.04,.98,alpha))
	s.draw_set_transform(center,angle)
	var strip = Rect2(reg.position+Vector2(axis-body,0),Vector2(body*2,under))
	s.draw_texture_rect_region(tex.atlas,Rect2(Vector2(-body,upper)*scale,strip.size*scale),strip,Color(1,1,1,alpha))
