extends Control
# Workshop silhouettes are drawn directly into the viewport at its native resolution.
var kind=0
var level=1
var rng=RandomNumberGenerator.new()
const INK="161622"
const BRASS="cb924c"
const LIGHT="ffda80"
func polygon(a,c,stroke=3.):
	var points=PackedVector2Array()
	for i in range(0,a.size(),2):points.append(Vector2(a[i],a[i+1]))
	draw_colored_polygon(points,Color(c))
	if stroke>0:
		points.append(points[0])
		draw_polyline(points,Color(INK),stroke,true)
func bar(x,y,x2,y2,c,w=2.):
	draw_line(Vector2(x,y),Vector2(x2,y2),Color(c),w,true)
func panel(x,y,w,h,c,b=2.):
	var r=Rect2(x,y,w,h)
	draw_rect(r,Color(c))
	if b:draw_rect(r,Color(INK),false,b,true)
func orb(x,y,r,c):
	draw_circle(Vector2(x,y),r,Color(c),true,-1,true)
func arc(x,y,r,start,end,c,w=2.):
	draw_arc(Vector2(x,y),r,start,end,66,Color(c),w,true)
func halo(x,y,r,c):
	for i in range(24,0,-1):
		var tint=Color(c)
		tint.a=.012+.002*(24-i)
		orb(x,y,r*i/24.,tint)
func base():
	draw_set_transform(Vector2(180,323),0,Vector2(1,.16))
	orb(0,0,179,"0a0e18b5")
	draw_set_transform(Vector2.ZERO)
	for i in 3:
		var x=20+11*i
		var y=311-13*i
		panel(x,y,360-2*x,15,["353041","494056","665665"][i],3)
		bar(x+2,y+2,358-x,y+2,"a48672")
		for k in 20:
			var a=rng.randi_range(x+3,326-x)
			bar(a,y+6,a+7,y+6,"28233690",1.)
		for j in 5:
			var seam=x+26+48*j+(i%2)*19
			bar(seam,y,seam-3,y+14,INK)
	for i in level:
		orb(180+(i-(level-1)/2.)*19,314,6,INK)
		orb(180+(i-(level-1)/2.)*19,313,4,LIGHT)
func torch(x,y,tint):
	bar(x,y-60,x,y,INK,3)
	halo(x,y,52,tint)
	polygon([x-12,y-12,x+12,y-12,x+9,y+11,x,y+20,x-9,y+11],tint)
	bar(x-5,y-9,x-3,y+10,"fff1ab",3)
	bar(x+5,y-9,x+3,y+10,"8f4326")
	panel(x-12,y-16,24,6,BRASS)
	panel(x-9,y+10,18,6,BRASS)
func forge():
	for col in [0,1]:
		var x=69+186*col
		var y=46+col*41
		polygon([x-10,230,x,y,x+40,y,x+51,230],"433747")
		for j in 6:
			panel(x-5,y+j*26,49,8,"755055")
			bar(x-4,y+j*26,x+42,y+j*26,BRASS)
		panel(x-9,y-9,57,16,"55404a")
		bar(x-7,y-7,x+45,y-7,"ff8850",4)
	polygon([35,283,51,159,111,126,140,65,223,65,251,138,306,159,329,283],"47313a",6)
	polygon([73,148,122,115,143,66,213,66,242,116,261,144],"805053")
	for i in 4:panel(132-i*7,73+13*i,96+i*14,10,"462e3b")
	for side in [0,1]:
		for i in 7:
			var x=50+side*208
			panel(x,158+18*i,54,18,["81524b","64414a","744748"][i%3])
			bar(x+12+i%2*19,158+18*i,x+10+i%2*19,175+18*i,INK)
		torch(51+side*258,218,"ffae44")
	orb(180,216,88,INK)
	panel(94,217,173,65,INK)
	orb(180,225,72,"7c2725")
	panel(108,224,144,57,"cb3c20",0)
	for i in 13:
		var a=i*PI/13.
		var b=(i+1)*PI/13.
		polygon([180+95*cos(a),218-95*sin(a),180+95*cos(b),218-95*sin(b),180+72*cos(b),218-72*sin(b),180+72*cos(a),218-72*sin(a)],["ae6c4c","7d4f44","975c45"][i%3])
	halo(180,239,126,"ff660d")
	for i in 15:
		var x=117+i*9
		polygon([x-8,275,x+3,rng.randi_range(185,264),x+13,275],["ff9625","ffda48","fff495"][i%3],0)
	polygon([112,225,267,225,253,239,212,245,203,259,228,279,147,279,164,254,155,242,125,240],"36303c",4)
	bar(116,226,263,226,LIGHT,4)
	for x in [82,252]:
		for i in 5:
			var y=158+18*i
			orb(x,y+10,4,"453239")
			orb(x-1,y+9,2,BRASS)
	for i in 5:
		var x=154+13*i
		polygon([x,113,x+5,120,x,127,x-5,120],"ffaa46",1)
func hall():
	polygon([58,286,58,135,181,63,304,135,304,286],"663940",5)
	panel(82,144,196,143,"2c2432")
	for j in 4:
		for i in 16:
			var x=91+i*11
			var h=rng.randi_range(16,28)
			var y=184+31*j-h
			panel(x,y,10,h,["9a4c37","29767c","985673","775b37","3e526c"][rng.randi()%5],1)
			bar(x+2,y+4,x+8,y+4,LIGHT,1)
		panel(76,182+31*j,209,6,"845047")
	for x in [55,284]:
		panel(x,116,20,171,"6d3633")
		bar(x+6,128,x+6,280,"b4714b",4)
		for y in [145,262]:panel(x-4,y,29,12,BRASS)
	for j in [0,1]:
		var y=148-j*63
		var lo=7+j*65
		polygon([lo,y-31,lo+33,y-20,142,y-62,180,y-94,220,y-62,327-j*65,y-20,360-lo,y-31,329-j*65,y+8,180,y-11,31+j*65,y+8],"22475c",5)
		for n in range(1,6-j*2):
			for f in [-1,1]:
				bar(180+f*n*18,y-64+n*6,180+f*(n*26),y-15+n*3,"427585",4)
		bar(lo+24,y+5,180,y-14,BRASS,5)
		bar(180,y-14,336-j*65,y+5,BRASS,5)
	orb(180,24,11,LIGHT)
	for x in [38,322]:torch(x,211,"ffbb4d")
	panel(118,224,125,58,"703837")
	panel(106,218,149,14,BRASS)
	for x in [125,228]:bar(x,233,x,279,BRASS,4)
	for j in 3:
		panel(136,237+13*j,86,12,"603139")
		bar(138,239+13*j,221,239+13*j,"ad704e")
		orb(180,243+13*j,3,LIGHT)
	for i in range(12):
		var x=88+i*15
		panel(x,109+int(absf(i-6)*2.5),12,10,"356078",1)
func shrine():
	for x in [72,288]:
		polygon([x-23,284,x-12,174,x,97,x+12,174,x+23,284],"414364",4)
		polygon([x,110,x,274,x+18,274],"676780",0)
		for k in [196,244,271]:panel(x-20,k,40,9,BRASS)
		orb(x,142,9,"9dedee")
		halo(x,142,43,"50daf4")
	for r in [116,111,84]:
		arc(180,147,r,0,TAU,INK,10)
		arc(180,147,r,0,TAU,BRASS,5)
	for i in 24:
		var d=Vector2.from_angle(i*PI/12.)
		draw_line(Vector2(180,147)+d*92,Vector2(180,147)+d*(108 if i%3==0 else 99),Color(LIGHT),3,true)
		if i%3==0:
			var p=Vector2(180,147)+d*116
			orb(p.x,p.y,12,INK)
			orb(p.x,p.y,8,"89e7e7")
	halo(180,146,115,"3b9ace")
	polygon([118,282,144,232,111,216,112,203,248,203,249,216,216,232,242,282],"494566",5)
	for i in 4:bar(146+20*i,232,142+22*i,278,"8981a2",5)
	bar(118,211,242,211,LIGHT,5)
func brewer():
	panel(57,125,249,158,"31505b",4)
	panel(80,149,204,113,"192839")
	for y in [197,247]:
		panel(71,y,219,9,"986143")
	for i in 9:
		var a=25+i*34
		var b=76+i*23
		var c="2a8885" if i%2 else "d9b477"
		polygon([a,124,b,58,b+23,58,a+34,124],c)
		orb(a+17,124,18,INK)
		orb(a+17,124,15,c)
	panel(68,46,225,18,"874d36")
	for i in [49,307]:torch(i,193,"ffd562")
	panel(41,256,279,29,"784935")
	bar(42,259,319,259,BRASS,5)
func cauldron():
	for x in [58,300]:
		panel(x-12,113,24,168,"755032")
		arc(x,115,30,PI,TAU,"bc7247",15)
		for y in [133,224,259]:panel(x-17,y,34,12,BRASS)
	for j in [0,1,2]:
		arc(180,123,83-j*17,PI,TAU,"342536",19)
		arc(180,123,83-j*17,PI,TAU,"ad6542",12)
		arc(180,123,83-j*17,PI*1.15,PI*1.45,"ffc17b",4)
	orb(180,195,92,INK)
	orb(180,195,87,"2e3a4a")
	arc(180,195,76,.71,2.65,"516479",9)
	panel(80,146,200,42,"263444")
	panel(72,138,217,23,BRASS)
	halo(180,132,114,"20ff9d")
	bar(86,140,272,140,"aaff9a",10)
	for i in 14:orb(rng.randi_range(115,247),rng.randi_range(64,138),rng.randi_range(2,8),"8bffae")
	arc(180,213,37,0,TAU,LIGHT,5)
func _draw():
	rng.seed=405+kind
	base()
	match kind:
		0:forge()
		1:hall()
		2:shrine()
		3:brewer()
		4:cauldron()
