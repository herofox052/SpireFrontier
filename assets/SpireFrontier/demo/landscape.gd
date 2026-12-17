extends Control

var mode="camp"
var game
var rng=RandomNumberGenerator.new()

func poly(pts,col):draw_colored_polygon(PackedVector2Array(pts),Color(col))
func line(a,b,col,w=2):draw_line(a,b,Color(col),w,true)
func glow(p,r,col):
	for i in range(14,0,-1):
		var c=Color(col)
		c.a=0.016+(14-i)*0.004
		draw_circle(p,r*i/14.0,c)
func star(p,w,col):
	poly([p+Vector2(0,-w),p+Vector2(w*.23,-w*.24),p+Vector2(w*.68,0),p+Vector2(w*.23,w*.24),p+Vector2(0,w),p+Vector2(-w*.23,w*.24),p-Vector2(w*.68,0),p-Vector2(w*.23,w*.24)],col)
func pine(p,h,col):
	line(p,p-Vector2(0,h),col,maxf(2,h*.036))
	for j in 6:
		var y=-h+j*h*.107
		var w=h*(.055+.025*j)
		var tip=p+Vector2(0,y)
		var end=tip+Vector2(0,h*.3)
		for side in [-1,1]:
			poly([tip,tip+Vector2(w*side*.5,h*.16),end+Vector2(w*side,0),end+Vector2(w*.27*side,-h*.035),end+Vector2(0,h*.014)],col)

func hut(x,y,scale_factor,n):
	draw_set_transform(Vector2(x,y),0,Vector2.ONE*scale_factor)
	line(Vector2(-99,4),Vector2(99,4),"#0a171a",15)
	var wall=["#6d4737","#755449","#885f47","#795554","#6f7358"][n]
	var roof=["#943f2c","#38686b","#a05535","#4d5367","#486456"][n]
	if n in [0,3]:
		draw_rect(Rect2(31,-164,22,84),Color("39343a"))
		draw_rect(Rect2(28,-165,28,8),Color("856253"))
		for j in 5:draw_circle(Vector2(43+j*6,-181-j*14),6+j*3,Color(.72,.83,.79,.13-j*.017))
	poly([Vector2(-86,0),Vector2(-86,-78),Vector2(-23,-157),Vector2(85,-68),Vector2(85,0)],wall)
	poly([Vector2(-23,-147),Vector2(85,-72),Vector2(85,0),Vector2(-21,0)],"#493436")
	for j in range(7):line(Vector2(-83,-j*10),Vector2(85,-j*10),"#362c2b",2)
	for j in [-84,-24,83]:line(Vector2(j,0),Vector2(j,-79),"#30262b",7)
	poly([Vector2(-114,-61),Vector2(-40,-161),Vector2(27,-154),Vector2(110,-56),Vector2(-29,-82)],"#281e25")
	poly([Vector2(-113,-74),Vector2(-39,-166),Vector2(30,-157),Vector2(110,-67),Vector2(-24,-90)],roof)
	poly([Vector2(-113,-74),Vector2(-39,-166),Vector2(-24,-90)],"#2a3940")
	for j in range(6):
		line(Vector2(-33+j*11,-162+j),Vector2(-24+j*21,-90+j*4),"#291d253e",3)
	line(Vector2(-113,-74),Vector2(-39,-166),"#c39159",4)
	line(Vector2(-39,-166),Vector2(30,-157),"#f0bc74",3)
	line(Vector2(-24,-89),Vector2(108,-68),"#dda056",3)
	for j in [-55,48]:
		var p=Vector2(j,-48)
		glow(p,45,"ffa453")
		draw_rect(Rect2(p-Vector2(15,17),Vector2(30,34)),Color("1b1b20"))
		draw_rect(Rect2(p-Vector2(12,14),Vector2(24,28)),Color("ffc569"))
		line(p-Vector2(0,15),p+Vector2(0,15),"#4d2b23",3)
		line(p-Vector2(15,0),p+Vector2(15,0),"#4d2b23",3)
	draw_rect(Rect2(-11,-56,35,56),Color("221e20"))
	line(Vector2(-11,-56),Vector2(24,-56),"#b58459",5)
	draw_circle(Vector2(14,-24),2.5,Color("f9c06b"))
	for j in 3:line(Vector2(-18-j*4,j*6),Vector2(31+j*4,j*6),"#775042",5)
	line(Vector2(-37,-165),Vector2(-37,-203),"#432d29",3)
	poly([Vector2(-37,-204),Vector2(-4,-199),Vector2(-12,-191),Vector2(-4,-185),Vector2(-37,-189)],"#ce6439")
	draw_set_transform(Vector2.ZERO)

func draw_ellipse(pos,rx,ry,col):
	draw_set_transform_matrix(get_transform_for(pos,rx,ry))
	draw_circle(Vector2.ZERO,1,Color(col))
	draw_set_transform(Vector2.ZERO)

func get_transform_for(pos,rx,ry):
	return Transform2D(Vector2(rx,0),Vector2(0,ry),pos)

func landscape():
	for j in range(95):
		var t=j/94.0
		var col=Color("0d223b").lerp(Color("6dacad"),t).lerp(Color("e59e6e"),t*t*t*.96)
		draw_rect(Rect2(0,j*5,1440,6),col)
	for i in 95:
		var p=Vector2(rng.randf_range(0,1440),rng.randf_range(60,288))
		if i%9==0:star(p,rng.randf_range(2,6),"#ffe5ad")
		else:draw_circle(p,rng.randf_range(.4,1.6),Color("ffe5ad"))
	var sun=Vector2(964,210)
	glow(sun,166,"ffdb8a")
	draw_circle(sun,73,Color("ffdf9e"))
	draw_arc(sun,85,0,TAU,72,Color("fed18e88"),1.6,true)
	for j in 3:
		var pts=[Vector2(0,610)]
		for i in 49:
			var y=265+55*j+57*sin(i*.43+j)+rng.randf_range(-25,25)
			pts.append(Vector2(i*30,y))
		pts.append(Vector2(1440,610))
		poly(pts,["4e757e","305565","213947"][j])
	# The distant spire is drawn from tapering rock shelves.
	for i in 8:
		var x=758+sin(i*.7)*8
		var y=349-i*28
		var w=65-i*7.6
		poly([Vector2(x-w,y+20),Vector2(x-w*.8,y-22),Vector2(x+w,y-26),Vector2(x+w*.85,y+20)],"203648")
		line(Vector2(x-w-4,y-19),Vector2(x+w+4,y-23),"#32485a",5)
		draw_circle(Vector2(x+2,y-8),2,Color("edb475"))
	for i in 3:
		for j in 42:
			var y=457+i*33-68*absf(j/21.0-1)+rng.randf_range(-26,30)
			pine(Vector2(j*36,y),rng.randf_range(65,230-i*12),["234856","163743","112734"][i])
	poly([Vector2(0,409),Vector2(325,447),Vector2(747,426),Vector2(1110,429),Vector2(1440,399),Vector2(1440,810),Vector2(0,810)],"182f32")
	for i in range(190):
		var p=Vector2(rng.randf_range(0,1440),rng.randf_range(434,738))
		line(p,p+Vector2(rng.randf_range(6,37),-2),"#70947f38",rng.randf_range(1,4))
	for x in [4,1433]:pine(Vector2(x,657),537,"#0a1f29")
	if mode=="camp":
		for i in 5:
			var p=Vector2([178,437,717,996,1254][i],[510,460,440,460,510][i])
			line(p,Vector2(716,638),"#72544080",21)
			hut(p.x,p.y,[1.06,.89,.99,.89,1.06][i],i)
		glow(Vector2(720,597),165,"#ffa843")
		for j in 9:
			var x=720+rng.randf_range(-30,30)
			poly([Vector2(x-13,617),Vector2(x+rng.randf_range(-16,21),rng.randf_range(529,605)),Vector2(x+15,617)],["ff7232","ffad35","ffe096"][j%3])
		for j in 36:draw_circle(Vector2(rng.randf_range(655,785),rng.randf_range(497,613)),rng.randf_range(.7,2.6),Color("ffdb82"))
		for i in [-1,1]:line(Vector2(720+38*i,608),Vector2(720-40*i,627),"#37272b",11)
		for i in range(24):pine(Vector2(rng.randf_range(-45,205) if i%2 else rng.randf_range(1235,1490),742),rng.randf_range(100,230),"#0a1a24")

func _draw():
	rng.seed=57091
	draw_rect(Rect2(0,0,1440,810),Color("0d1a22"))
	landscape()
	if mode!="camp":draw_rect(Rect2(0,0,1440,810),Color("07151de1"))
