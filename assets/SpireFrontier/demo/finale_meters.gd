extends Node2D

# Meters report the same state used to resolve attacks. Hits and block are
# explicitly labelled so a condition can never be mistaken for a second HP pool.
const BRASS=Color("ffcf76")
const CREAM=Color("fff3d3")
const OCEAN=Color("78ece4")
const RED=Color("f46351")
const INK=Color("0e1019")
const POS={
	0:[Vector2(-184,-399),Vector2(169,-399)],
	2:[Vector2(-189,-65),Vector2(-171,-402),Vector2(183,-81)],
	3:[Vector2(-169,-400),Vector2(-175,-46),Vector2(182,-215)],
	4:[Vector2(-169,-398),Vector2(177,-380),Vector2(-165,-56)],
	5:[Vector2(-187,-277),Vector2(184,-276),Vector2(44,-406)],
	6:[Vector2(-180,-390),Vector2(182,-399),Vector2(-200,-140),Vector2(183,-128)],
	8:[Vector2.ZERO,Vector2(-193,-370)],
	13:[Vector2(181,-260),Vector2(-172,-94)]}
const NAMES={0:["左角","右角"],2:["骷髅","渡船","暗炉"],3:["城墙","炮台","蜂巢"],4:["千足","喉囊","地脉甲"],5:["关城","绿洲","沙漏"],6:["冷却管","供电塔","机炮","培养罐"]}
var face
var hover=-1
var active=0
var rows=[]
var marks=[]
var boxes={}
var connecting=true
var epoch=-1
var age=0.

func meter(i,anchor,spot,name,rest,maximum,unit=""):
	var hp=clampi(rest,0,maximum)
	var condition=unit!=""
	var desc=name+"  "+(str(hp)+"/"+str(maximum) if not condition else ("还需命中%d次"%hp if unit=="次" and hp else "已完成" if unit=="次" else "剩余%d点格挡"%hp))
	var d=Vector2(172 if name.ends_with("校准") or unit=="格挡" else 148 if condition else 136,31)
	var box=Rect2(spot-d*.5,d)
	boxes[i]=box
	var trail=float(hp)
	for r in marks:
		if r.i==i and r.name==name and r.hp>hp:
			trail=float(r.hp)
			break
	rows.append({"i":i,"anchor":anchor,"box":box,"name":name,"desc":desc,"hp":hp,"max":maximum,"trail":trail,"special":condition})

func update_parts(form,parts,choice,round_no,font):
	face=font
	active=choice
	hover=-1
	boxes={}
	marks=rows if epoch==round_no else []
	epoch=round_no
	rows=[]
	var zones=parts.targets()
	var data=parts.state
	if form in NAMES:
		if form==3:active=parts.map_choice(choice)
		for i in zones:
			var pt=zones[i]
			var a=Vector2(pt.x,pt.y)
			var name=NAMES[form][i]
			if form==3 and not data[i]:
				meter(i,a,POS[form][i],name+"校准",data[5+i],parts.CALIBRATION)
				continue
			meter(i,a,POS[form][i],name,data[i],parts.MAX_HP[form][i])
	else:
		for i in zones:
			var z=zones[i]
			var a=Vector2(z.x,z.y)
			match form:
				8:meter(i,a,POS[8][i],"猎旗",data[4]-data[3],data[4],"次")
				11:
					var spot=[Vector2(115,-390),Vector2(-191,-265),Vector2(181,-262)][data[1]]
					meter(i,a,spot,"铆钉",data[3]-data[2],data[3])
				13:
					if i==0:meter(i,a,POS[13][i],"手腕",3-data[1],3,"次")
					else:meter(i,a,POS[13][i],"刀背",1-data[2],1,"次")
				14:
					if data[1]==1:meter(i,a,Vector2(-174,-378),"制冷层",data[6],maxi(parts.cooling_block(),data[6]),"格挡")
					else:
						var limit=parts.repair_limit()
						meter(i,a,Vector2(163,-305),"实验体",limit-data[3],limit)
	age=0.
	queue_redraw()
func _process(dt):
	if age>.68:return
	age+=dt
	queue_redraw()
func _draw():
	if not face:return
	for row in rows:
		var rect=row.box
		var y=rect.position.y
		var x=rect.position.x
		var h=rect.size.y
		var w=rect.size.x
		var focus=row.i==(active if hover<0 else hover)
		var line=OCEAN if focus and hover>=0 else BRASS if focus else Color("b69a72")
		if row.hp<=0:line=Color("8f929c")
		var dir=(rect.get_center()-row.anchor).normalized()
		var point=row.anchor+dir*19.
		if connecting:
			draw_line(rect.get_center(),point,Color(INK,.82),3.0,true)
			draw_line(rect.get_center(),point,line,1.35,true)
			draw_circle(point,3,line)
		var plate=PackedVector2Array([Vector2(x+6,y),Vector2(x+w-6,y),Vector2(x+w,y+h*.5),Vector2(x+w-6,y+h),Vector2(x+6,y+h),Vector2(x,y+h*.5),Vector2(x+6,y)])
		draw_colored_polygon(plate,Color("0b1520f2"))
		draw_polyline(plate,line,2.2 if focus else 1.2,true)
		var txt_color=CREAM if row.hp else Color("b0b5bd")
		draw_string(face,Vector2(x+3,y+17),row.desc,HORIZONTAL_ALIGNMENT_CENTER,w-6,14 if row.desc.length()>10 else 15,txt_color)
		var p=Vector2(x+9,y+21)
		draw_rect(Rect2(p,Vector2(w-18,6)),Color("4b2c31"))
		var fill=(w-18)/maxf(1,row.max)
		var end=lerpf(row.trail,float(row.hp),smoothstep(.13,.58,age))
		draw_rect(Rect2(p,Vector2(end*fill,6)),CREAM)
		draw_rect(Rect2(p,Vector2(row.hp*fill,6)),OCEAN if row.special else RED)
		draw_rect(Rect2(p,Vector2(row.hp*fill,1.5)),Color("ffffff84"))
