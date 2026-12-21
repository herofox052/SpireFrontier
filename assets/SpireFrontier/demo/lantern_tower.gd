extends RefCounted
# Tower-local coordinates. Both the stairs and the two ankle targets follow
# this helix. One boot is planted while the other clears the next tread.
const BODY=preload("res://SpireFrontier/demo/art/lantern/cloak.png")
const PROP=preload("res://SpireFrontier/demo/art/lantern/props.png")
const BEACON=preload("res://SpireFrontier/demo/art/lantern/tower.png")
const INK=Color("060d19")
const AQUA=Color("74c8c7")
const BRASS=Color("c18c4a")
const FIRE=Color("ffbc46")
const WARM=Color("fff6bd")
const RED=Color("dd742d")
func stair(i):
	var a=2.96-i*.089
	return Vector2(cos(a)*(162.-i*1.4),(20.-i)*19.+sin(a)*16.-19.)

func lens(d,p,amount,w,r):
	d.glow(p,r*4,FIRE,amount*(1.5+.24*sin(w*6.2)))
	d.draw_circle(p,r+5,INK)
	d.draw_arc(p,r+2.,0.,TAU,40,BRASS,3.,true)
	if amount<.03:return
	d.draw_circle(p,r,Color("b64c22",amount))
	for i in range(1,12):
		var y=r*.15*(i-6.)
		var extent=sqrt(r*r-y*y)
		d.ray(p+Vector2(-extent,y*amount),p+Vector2(extent,y*amount),FIRE,amount*r*.16)
	d.draw_circle(p,r*.61*amount,WARM)
	d.ray(p-Vector2(0,r*.67*amount),p+Vector2(0,r*.67*amount),Color("361117",amount),r*.22*amount)
	d.draw_circle(p+Vector2(5,-7),3,Color.WHITE)

func paint(d,k,t,w,opening):
	d.draw_texture_rect(BEACON,Rect2(-307,-252,614,921),false)
	for i in 3:d.glow(Vector2(0,74+i*151),34,FIRE,.67+.21*sin(w*4+i))
	for j in 2:
		var a=Vector2(0,-214.+j*6)
		var b=a+Vector2(-87-j*22,sin(5*w+j)*6+10+j*11)
		for i in 16:
			var u=i/16.
			var v=(i+1)/16.
			var m=a.lerp(b,u)+Vector2(0,sin(5*w-6*u)*4*u)
			var n=a.lerp(b,v)+Vector2(0,sin(5*w-6*v)*4*v)
			var col=(RED if j==0 else Color("631f28")).lightened(.072*sin(w*5.-u*6.))
			d.poly([m,n,n+Vector2(0,11*(1-v)),m+Vector2(0,11*(1-u))],col)
			d.ray(m,n,Color("ecae51") if j==0 else INK,.85)
	var lit=smoothstep(9.36,9.94,t)
	var p=Vector2(0,-53)
	if lit>0:
		for side in [-1,1]:
			var q=Vector2(2020*side,135.*sin(w+side))
			d.poly([p,p+q+Vector2(0,-237),p+q+Vector2(0,136)],Color(FIRE,.14*lit*opening))
		for j in 35:
			var u=fposmod(j*.38+w*.44,1)
			d.draw_circle(p+Vector2(62*sin(j*51+u*2)-43*u,-118*u),1.+j%2,Color(WARM,lit*(1.-u)))
	lens(d,p,lit*opening,w,32)
	var base=stair(0)
	d.ray(base+Vector2(-46,8),base+Vector2(63,8),INK,16)
	d.ray(base+Vector2(-46,1),base+Vector2(63,1),BRASS,3)
	for x in [-34,-2,32]:
		d.ray(base+Vector2(x,11),base+Vector2(x+16,220),INK,11)
		d.ray(base+Vector2(x-4,13),base+Vector2(x+10,210),Color("425562"),2)
	for i in range(21):
		var a=stair(i)
		d.draw_texture_rect_region(PROP,Rect2(a-Vector2(32,1),Vector2(65,23)),Rect2(0,1140,1024,300))
		if i%2==0:
			d.ray(a+Vector2(14,10),a+Vector2(-10,42),INK,6.)

	for i in range(0,19,2):
		var a=stair(i)+Vector2(-11,-32)
		d.ray(a,a+Vector2(0,34),INK,5)
		d.ray(a+Vector2(1,0),a+Vector2(1,34),Color("996943"),1.3)
		d.draw_circle(a,4,BRASS)
		var b=stair(i+2)+Vector2(-11,-32)
		var c=a.lerp(b,.5)+Vector2(0,7)
		d.ray(a,c,INK,3)
		d.ray(c,b,INK,3)
		d.ray(a-Vector2(0,1),c-Vector2(0,1),Color("936841"),1)
		d.ray(c-Vector2(0,1),b-Vector2(0,1),Color("936841"),1)

	draw_pilgrim(d,k,t,w,lit)

func boot(k,j):
	var start=floor((k-j)*.5)*2+j
	var u=smoothstep(.85,2.,k-start)
	var a=stair(clampf(start,0.,20.))
	var b=stair(clampf(start+2.,0.,20.))
	return a.lerp(b,u)-Vector2(0,sin(PI*u)*22.)

func draw_pilgrim(d,k,t,w,lit):
	var rest=smoothstep(7.93,8.37,t)
	var dir=-1. if t>8.08 else 1.
	var a=boot(k,0)
	var b=boot(k,1).lerp(a-Vector2(21,0),rest)
	var hip=(a+b)*.5-Vector2(-2*dir,48+sin(w*3)*1.1)
	var shoulder=hip+Vector2(dir*(6.-rest*4.),-32.)
	var head=shoulder+Vector2(3*dir,-15)
	var arm=smoothstep(8.88,9.45,t)*(1.-smoothstep(9.74,10.3,t))
	for f in [a,b]:
		var knee=(hip+f)*.5+Vector2(dir*sqrt(maxf(4.,930.-hip.distance_squared_to(f)*.25)),0)
		d.ray(hip,knee,INK,14)
		d.ray(knee,f-Vector2(0,4),INK,11)
		d.ray(f-Vector2(0,4),f+Vector2(dir*10,-4),INK,8)
		d.ray(knee+Vector2(-1,5),f-Vector2(0,8),Color("473740"),6)
		d.ray(f-Vector2(0,10),f-Vector2(0,13),BRASS,8)
		d.ray(hip,knee,Color("29263b"),10.)
		d.ray(hip+Vector2(2,0),knee+Vector2(2,0),Color("43445b"),4.)
		d.ray(f-Vector2(0,4),f+Vector2(dir*8,-4),Color("413744"),4)
		d.ray(f-Vector2(0,19),f-Vector2(0,16),Color("835638"),8)
	# The asymmetric hood, cape and scarf share one painted torso pivot.
	var sz=Vector2(132,117)
	d.draw_texture_rect(BODY,Rect2(hip+Vector2(-93 if dir>0 else -39,-78),Vector2(dir*sz.x,sz.y)),false)
	var palm=shoulder+Vector2(dir*(27+4*sin(k*PI)+arm*6),16+cos(PI*k)*7.+arm*17)
	var elbow=shoulder.lerp(palm,.44)+Vector2(0,15-arm*7)
	d.ray(shoulder,elbow,INK,15)
	d.ray(shoulder,elbow,Color("373349"),11)
	d.ray(elbow,palm,INK,13)
	d.ray(elbow,palm,Color("4e3941"),9)
	d.ray(elbow-Vector2(0,2),palm-Vector2(0,2),Color("91613f"),2)
	d.ray(palm.lerp(elbow,.24),palm.lerp(elbow,.36),BRASS,11)
	d.draw_circle(palm,7,INK)
	d.draw_circle(palm-Vector2(0,1),5,Color("5c4650"))
	var flame=palm+Vector2(dir*6,-12)
	d.ray(palm,flame,INK,4)
	d.glow(flame,34+5*sin(12*w),FIRE,1.63)
	d.poly([flame-Vector2(6,0),flame+Vector2(-5*dir,-18-3.*sin(w*22)),flame+Vector2(6,1)],FIRE)
	d.draw_circle(flame,5,WARM)
	if lit>0:d.glow(head+Vector2(-10,0),45,FIRE,lit*.79)
