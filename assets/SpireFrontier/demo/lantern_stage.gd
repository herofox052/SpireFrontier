extends Node2D
signal reached
signal finished
const PIER=preload("res://SpireFrontier/demo/art/lantern/pier.png")
const TEETH=preload("res://SpireFrontier/demo/art/lantern/teeth.png")
const SEA=preload("res://SpireFrontier/demo/art/lantern/sea.png")
const MAW=preload("res://SpireFrontier/demo/art/lantern/maw.png")
const Tower=preload("res://SpireFrontier/demo/lantern_tower.gd")
const SFX={
	"sea":preload("res://SpireFrontier/demo/art/lantern/sea.wav"),
	"foot":preload("res://SpireFrontier/demo/art/lantern/foot.wav"),
	"match":preload("res://SpireFrontier/demo/art/lantern/match.wav"),
	"bell":preload("res://SpireFrontier/demo/art/lantern/bell.wav"),
	"roar":preload("res://SpireFrontier/demo/art/lantern/roar.wav")}
const N=Color("070d1b")
const GOLD=Color("ffce70")
const INK=Color("090816")
const SKY=Color("87dfdd")
const V=Vector2(1440,810)
var font
var battle=false
var teeth_only=false
var level=0
var fleet=0
var approach=false
var t=0.
var wind=0.
var waiting=false
var closed=false
var swallow=-1.
var fired=-1.
var volley=0
var sailed=-1.
var ram=false
var sea_player
var tower=Tower.new()
var manual=false
var paused=false
var rate=1.
func seek(time):
	if battle or closed:return
	t=clampf(time,0.,21.97)
	wind=t
	waiting=false
	queue_redraw()

func tone(sound,pitch=1.,db=0.):
	if manual:return
	var audio=AudioStreamPlayer.new()
	add_child(audio)
	audio.stream=SFX[sound]
	audio.pitch_scale=pitch
	audio.volume_db=db
	audio.finished.connect(audio.queue_free)
	audio.play()
	return audio

func _process(dt):
	if closed or manual:return
	if paused:
		if is_instance_valid(sea_player):sea_player.stream_paused=true
		return
	if is_instance_valid(sea_player):sea_player.stream_paused=false
	dt*=rate
	wind+=dt
	if not battle:
		var prev=t
		if not waiting:t+=minf(dt,.065)
		if prev<8.8 and t>=8.8:
			t=8.8
			waiting=true
			reached.emit()
		if not is_instance_valid(sea_player) and t<14:sea_player=tone("sea",1.,-2.)
		if t>=14 and is_instance_valid(sea_player):sea_player.queue_free()
		if t>3. and t<8.15 and floor((prev-3)*4)!=floor((t-3)*4):tone("foot",1.+.05*sin(t*10),-4.)
		if prev<9.43 and t>=9.43:tone("match")
		if prev<9.74 and t>=9.74:tone("bell",1.23,-3)
		if prev<16. and t>=16.:tone("roar",.84)
		if prev<19.24 and t>=19.24:tone("bell",.74)
		if t>=22.:
			closed=true
			finished.emit()
	else:
		if swallow>=0.:swallow+=dt
		if fired>=0.:fired+=dt
		if sailed>=0.:sailed+=dt
	queue_redraw()

func ignite():
	if waiting:
		waiting=false
		t=8.801

func sail(crash):
	approach=false
	sailed=0.
	ram=crash
	tone("bell",.96 if crash else 1.14,-5)
func blast(order):
	if order in [1,2,3]:
		fired=0.
		volley=order
		tone("roar" if order==1 else "bell",1.45 if order!=3 else .75,-4.)
func gulp():
	swallow=0.
	approach=false
	tone("roar",1.18)
	tone("bell",.73)

func poly(points,c):draw_colored_polygon(PackedVector2Array(points),c)
func ray(a,b,c,w):draw_line(a,b,c,w,true)
func glow(p,r,c,power=1.):
	for i in range(14,0,-1):
		draw_circle(p,r*float(i)/14.,Color(c,.055*power*(1.-float(i)/16.)))
func ink(text,x,y,w,size,col):
	draw_string(font,Vector2(x+2,y+3),text,HORIZONTAL_ALIGNMENT_CENTER,w,size,Color(N,col.a))
	draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER,w,size,col)

func waves(y,amp,opacity,col,surge=0.):
	var edge=PackedVector2Array()
	for i in range(-2,124):
		var x=i*12.
		var f=x*.019+wind*1.8
		var dy=amp*(sin(f)*.52+sin(f*.52+wind)*.51+.21*cos(f*3.8)+.11*sin(f*6.+wind))
		dy-=surge*pow(abs(sin(f*.35)),6)
		edge.append(Vector2(x,y+dy))
	draw_polyline(edge,Color(SKY,.46*opacity),3,true)
	for i in range(2,120,5):
		ray(edge[i]+Vector2(0,6),edge[i+2]+Vector2(4,5),Color(SKY,.25*opacity),1.5)
	edge.append(Vector2(1490,1030))
	edge.append(Vector2(-24,1030))
	draw_colored_polygon(edge,Color(col,opacity))

func spray(power):
	if power<=0:return
	for i in 193:
		var u=fposmod(wind*(.5+.11*(i%5))+i*.382,1.)
		var side=1 if i%2 else -1
		var x=720+side*(i%397*2.9+120*u)
		var y=675-(45.+i%19*16.)*4*u*(1-u)*power
		var p=Vector2(x,y)
		ray(p,p+Vector2(3*side,(2*u-1.)*15),Color(SKY,.71*power*(1-u)),1.+i%4)

func vessel(pos,s,opacity=1.):
	draw_set_transform(pos,.045*sin(2.3*wind+pos.x*.008),Vector2.ONE*s)
	draw_texture_rect_region(Tower.PROP,Rect2(-99,-146,198,173),Rect2(0,0,1024,905),Color(1,1,1,opacity))
	glow(Vector2(-48,-41),26,GOLD,.74*opacity)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if battle:
		combat()
		return
	var zoom=smoothstep(1.75,3.52,t)*(1-smoothstep(10.65,13.52,t))
	var rise=smoothstep(15.88,19.36,t)
	var shake=(1.-smoothstep(18.2,20.,t))*smoothstep(15.9,17.3,t)
	var shock=Vector2(sin(t*61.),cos(43*t))*shake*6
	var scale_bg=1.02+zoom*.23
	draw_texture_rect(SEA,Rect2((1.-scale_bg)*V*.5+shock+Vector2(0,zoom*45*(t/6.-1.)),V*scale_bg),false)
	for i in 54:
		var p=Vector2(fposmod(i*472.7-wind*14,1440),fposmod(i*123.4+wind*3.,685))
		draw_circle(p,.75+i%2,Color(SKY,.16+.12*sin(i+wind*3)))
	var framing=smoothstep(10.55,13.8,t)
	var core=Vector2(604-138*framing,260+103*framing+3*sin(wind*1.6))
	var s=lerpf(.89,.59,framing)
	var steps=clampf((t-3.)*4.,0,20)
	var follow=tower.stair(steps)
	follow=follow.lerp(Vector2(40,-55),smoothstep(7.4,8.73,t))
	core=core.lerp(Vector2(720,455)-follow*2.12,zoom)
	s=lerpf(s,2.12,zoom)
	var eye=smoothstep(12.5,13.75,t)
	var open=1.-smoothstep(14.,14.15,t)+smoothstep(14.45,14.63,t)-smoothstep(15.13,15.24,t)+smoothstep(15.5,15.79,t)
	var huge=smoothstep(17.95,21.64,t)
	var width=1160.+huge*940.
	var corner=Vector2(570-460*rise+55*huge,721.-rise*707.-huge*378.)+shock
	if t>15.9:
		draw_texture_rect(MAW,Rect2(corner,Vector2(width,width*2./3.)),false)
		for q in [Vector2(.066,.126),Vector2(.104,.205)]:
			glow(corner+q*width,width*.069,GOLD,1.4+.5*sin(7*wind))
	if t<17.63:
		var plunge=smoothstep(15.87,17.63,t)
		core+=Vector2(-136*plunge,680*plunge)+shock
		draw_set_transform(core,-.29*plunge,Vector2.ONE*s)
		tower.paint(self,steps,t,wind,open)
		draw_set_transform(Vector2.ZERO)
		if eye>0.:
			var p=Vector2(994-70*eye,723-399*eye+641*plunge)
			for j in 36:
				var f=j/35.
				var point=p+Vector2(52*sin(f*3+wind*.49)*f,14*j)
				draw_circle(point,10+f*16,Color("0a1224"))
				draw_circle(point+Vector2(-6,0),5+f*10,Color("144250"))
				if j%3==1:draw_circle(point+Vector2(-8,0),2,SKY)
			draw_texture_rect_region(MAW,Rect2(p-Vector2(58,60),Vector2(116,119)),Rect2(40,125,135,136))
			for k in 4:
				var q=p+Vector2(25-k*5,-54-k*4)
				ray(q,q+Vector2(19,-1),Color("7d4723"),7-k)
				ray(q,q+Vector2(16,-2),GOLD,1)
			tower.lens(self,p,eye*open,wind,26.)
	if zoom<1:
		waves(669,14,.65*(1-zoom),Color("082336"),shake*64.)
		waves(711,20,.47*(1-zoom),Color("0a182b"),shake*46.)
		spray(.13*(1-zoom)+shake*.84)
		waves(753,23,.59*(1-zoom),N)
	if t<4.:
		var a=smoothstep(.3,1.25,t)*(1-smoothstep(2.22,3.1,t))
		ink("暗   港    /    沉 钟 之 门",765,361,450,22,Color(GOLD,a))
		ink("万 灯 将 熄",765,426,450,46,Color("fff0d0",a))
	if t>18.:
		var a=smoothstep(18.4,19.34,t)
		draw_rect(Rect2(0,535,1440,152),Color(N,.58*a))
		ink("沉   钟   之   门",0,581,1440,21,Color(GOLD,a))
		ink("万 船 灯 母",0,658,1440,61,Color("fff1ce",a))
	for i in 22:
		var black=Color("030812",(1.-float(i)/22.)*.19)
		draw_rect(Rect2(0,48+i*4,1440,4),black)
		draw_rect(Rect2(0,758-i*4,1440,4),black)
	draw_rect(Rect2(0,0,1440,54),N)
	draw_rect(Rect2(0,756,1440,54),N)
	draw_rect(Rect2(0,0,1440,810),Color("010407",1.-smoothstep(0.,.88,t)+smoothstep(21.12,22.,t)))

func pier():
	draw_texture_rect(PIER,Rect2(-12,380,691,461),false)
	for p in [Vector2(50,490),Vector2(550,490)]:
		glow(p,57,GOLD,.6+.19*sin(5*wind))
	for j in 25:
		var a=fposmod(j*.627+wind*.31,1)
		var p=Vector2(50.+500*(j%2)+9*sin(j*13+a*6),484-75*a)
		draw_circle(p,1.+j%2,Color(GOLD,.72*(1.-a)))

func combat():
	if teeth_only:
		jaws()
		return
	if swallow<1.:
		waves(568,13,.52,Color("0d3445"))
		pier()
	if approach or (sailed>=0 and sailed<1.65):
		var tr=smoothstep(0.,1.58,sailed)
		vessel(Vector2(660+tr*(284 if ram else -250),488+tr*(-98 if ram else 20)+4*sin(wind*3)),.83,1.-smoothstep(1.1,1.65,sailed))
	if swallow<0:return
	var u=swallow
	if u>1.:
		var height=553.-level*29.
		waves(height,7,.38,Color("154064"))
		for i in fleet:vessel(Vector2(560+i*144,height+3*sin(wind+i)),.71)
		waves(height+11,6,.25,Color("10304c"))
		if fired>=0. and fired<1.1:
			var k=fired/1.1
			var target=Vector2(1000,367)
			if volley!=2:
				for i in (6 if volley==3 else 1):
					var p=Vector2(570+i*28,height).lerp(target,k)
					p.y-=sin(k*PI)*(120+18*i)
					glow(p,63,GOLD,2.)
					draw_circle(p,7,GOLD)
				glow(target,120*sin(k*PI),GOLD,2.)
			else:draw_arc(Vector2(735,height),k*218,0,TAU,56,Color(SKY,1-k),4,true)

func jaws():
	var u=swallow
	if u>2.1:
		queue_free()
		return
	var shut=smoothstep(.05,.84,u)*(1.-smoothstep(1.27,2.06,u))
	draw_rect(Rect2(0,0,1440,810),Color("030714",shut*.72))
	var travel=-422.+517.*shut
	draw_texture_rect(TEETH,Rect2(-20,travel,1480,520),false)
	draw_texture_rect(TEETH,Rect2(-38,290-travel,-1516,-520),false,Color(.77,.73,.76))
	if travel>0:
		draw_rect(Rect2(-30,0,1500,travel+5),N)
		draw_rect(Rect2(-30,805-travel,1500,travel+5),N)
	draw_rect(Rect2(-300,-300,2040,1410),Color("03040c",smoothstep(.64,.94,u)*(1-smoothstep(1.22,1.58,u))))
