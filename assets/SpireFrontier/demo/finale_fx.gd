extends Node2D
# The HUD reports completed state changes, including repeated damage previews.
# These clocks only animate the drawing. No game timers, input or turn hooks.
const SEA=Color("7be6ff")
const BLUE=Color("1c61a4")
const GILT=Color("ffcf71")
const VELLUM=Color("fff1c1")
const RUBY=Color("ff5448")
const NIGHT=Color("091931")
const DOORS=["密林","暗港","腐败荒原","星界坟场","巢穴","灼热沙漠","构装体工厂","先古遗迹"]
const TINT=["b8ff9b","6ce9ff","e8eab9","ddacff","ffb750","ff7956","98cbff","ffe5a2"]
const RULES=["提前交工","砌墙","复写","改道"]
const OLD=["建筑师在敌方回合攻击","首张牌正常结算","首次攻击只结算一次","双方立即获得全部格挡"]
const NEW=["打出第3张牌时建筑师攻击","首张牌结算后会被封入墙内","双方的首次攻击都结算两次","双方有一半格挡推迟到下回合"]
const ORIGIN=Vector2(704,435)
var durability=PackedInt32Array()
var font:Font
var last_message=""
var t=0.
var redraw=0.
var phase=0
var title=""
var turn=0
var choices=[]
var choice=-1
var pinned=""
var law=-1
var ink=""
var sheets=[]
var original=[]
var missing={}
var lit=""
var align_at=-10.
var reveal_at=-10.
var cross_at=-10.
var blaze_at=-10.
var rise_at=-10.
var burst_at=-10.
var seal_at=-10.
var note=""
var note_at=-10.
var accent=GILT

func reset():
	last_message=""
	phase=0
	t=0.
	title=""
	turn=0
	choices=[]
	choice=-1
	pinned=""
	ink=""
	sheets=[]
	original=[]
	missing={}
	lit=""
	note=""
	law=-1
	align_at=-10.
	reveal_at=-10.
	cross_at=-10.
	blaze_at=-10.
	rise_at=-10.
	burst_at=-10.
	seal_at=-10.
	note_at=-10.
	queue_redraw()

# Ignore the action verbs and damage descriptions around each region name.
func region_in(text):
	for id in DOORS:
		if id in text:return id
	return ""

func present(heading,detail,options,selected,round_number,form):
	if form not in [16,17]:
		if phase:reset()
		return
	var arriving=title!=heading or turn!=round_number
	title=heading
	turn=round_number
	var previous=choices
	choices=Array(options).duplicate()
	choice=selected
	hover_plan=-1
	if form==17:
		hover_door=-1
		if phase!=3:
			phase=3
			align_at=t
		# Use the actual order opened by this player, not geographical order.
		var doors=choices.map(region_in).filter(func(k):return k!="")
		if original.is_empty() and (doors or title=="封顶"):
			if durability.size()==8:
				for k in durability:
					if k>=0 and k<8 and DOORS[k] not in original:original.append(DOORS[k])
			if original.size()!=8:original=doors.duplicate()
			for k in DOORS:
				if not k in original:
					original.append(k)
					missing[k]=t-2.
		for k in original:
			if not k in doors and not missing.has(k):missing[k]=t
		lit=doors[choice] if choice>=0 and choice<doors.size() else ""
		return
	for i in RULES.size():
		if RULES[i] not in heading:continue
		if phase!=2 or law!=i or arriving:align_at=t
		phase=2
		law=i
		if arriving:ink=""
		if choices and choices[0].begins_with("已使用"):ink=choices[0].trim_prefix("已使用")
		return
	if phase==2:return
	phase=1
	if arriving:
		align_at=t
		sheets=[]
		pinned=""
	if choices.size()>=3 and heading.ends_with("图纸"):sheets=choices.slice(1,3)
	if choices.size()==1 and heading.ends_with("图纸") and "已固定" in detail:
		pinned=region_in(detail)
		if sheets.is_empty() and pinned:sheets=[pinned]
		if previous.size()>1:burst_at=t
	if heading=="墙上的嘴被打破了" and arriving:burst_at=t

func say(message,color=GILT):
	note=message
	accent=color
	note_at=t

# Return false for any other kind of announcement so the standard banner
# remains available. Replica transitions can arrive as one combined cue.
func announce(message):
	last_message=message
	var compact=message.replace("　","").replace(" ","")
	if compact.begins_with("胜利"):
		note=""
		if compact.contains("作废"):
			if t-reveal_at>1.4:reveal_at=t-.9
			cross_at=t
		else:
			reveal_at=t
			cross_at=-10.
		return true
	if message.begins_with("涅奥「"):
		blaze_at=t
		note=""
		return true
	if message.contains("你自己认得路"):
		if t-blaze_at>2.:blaze_at=t-.85
		rise_at=t
		return true
	if message.begins_with("校订"):
		phase=2
		law=-1
		align_at=t
		say(message,SEA)
	elif message.begins_with("已使用"):
		ink=message.trim_prefix("已使用").trim_suffix("。")
		seal_at=t
		note=""
	elif message.begins_with("墙被打破"):
		burst_at=t
		say(message,SEA)
	elif "已封入墙内" in message or message.begins_with("停机栓") or message=="建筑师提前攻击！":
		say(message,GILT if message.begins_with("停机栓") else RUBY)
	elif message.begins_with("执笔之手"):
		say("执笔之手受到%d点额外伤害。"%message.to_int() if "裂伤" in message else "请选择要抹去的门。" if "选择" in message else message)
	elif message.begins_with("最后一") or message.begins_with("封顶"):
		say(message,RUBY)
	elif phase==3 and region_in(message):
		var id=region_in(message)
		if not missing.has(id):missing[id]=t
		var effect=message.get_slice(" · ",1)
		if effect.begins_with("剩余"):effect=effect.substr(effect.find("。")+1)
		say("建筑师抹去了"+id+"之门。"+effect,Color(TINT[DOORS.find(id)]))
	else:return false
	return true

func _process(dt):
	if not phase and t-reveal_at>2.7 and t-blaze_at>3.:return
	t+=dt
	redraw+=dt
	if redraw>=.03:
		redraw=fmod(redraw,.03)
		queue_redraw()

func fade(dt,life,edge=.28):
	return smoothstep(0.,.13,dt)*(1.-smoothstep(life-edge,life,dt))

func stroke(points,c,width=1.6):
	if points.size()>1:draw_polyline(PackedVector2Array(points),c,width,true)

func glyph(p,text,size,col,width):
	if not font or text=="":return
	var base=p+Vector2(-.5*width,(font.get_ascent(size)-font.get_descent(size))*.5)
	draw_string_outline(font,base,text,HORIZONTAL_ALIGNMENT_CENTER,width,size,4,Color(NIGHT,col.a*.9))
	draw_string(font,base,text,HORIZONTAL_ALIGNMENT_CENTER,width,size,col)

func flare(p,radius,c):
	for j in 6:
		var f=1.-j/6.
		draw_circle(p,radius*f,Color(c,c.a*(1.-f*.85)*.23))
	draw_circle(p,1.8,Color(VELLUM,c.a))

func diamond(p,r,c):
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r),p+Vector2(.55*r,0),p+Vector2(0,r),p-Vector2(.55*r,0)]),c)

const ATELIER=preload("res://SpireFrontier/demo/art/finale/atelier.png")
const PLANS=preload("res://SpireFrontier/demo/art/finale/plans.png")
const MOUTH=Rect2(12,0,739,329)
const LOCK=Rect2(781,0,741,321)
const VELLUM_SHEET=Rect2(16,340,739,311)
const EGG=Rect2(983,328,322,331)
const NIB=Rect2(145,659,571,363)
const DIAL=Rect2(866,661,558,362)
var hover_plan=-1

func quill(p,c):
	draw_texture_rect_region(ATELIER,Rect2(p+Vector2(-9,-63),Vector2(99,67)),NIB,Color(1.,1.,1.,c.a))
	flare(p,14,c)

func fragments(p,age,col):
	if age<0 or age>1.:return
	for j in 21:
		var dir=Vector2.from_angle(j*2.4)
		var size=1.+j%6
		var at=p+dir*(age*(34.+(j*73)%98))+Vector2(0,84*age*age)
		diamond(at,size*(1.-age*.57),Color(col,1.-age))

func draft_hp(at,amount,maximum):
	var p=at-Vector2(58,0)
	draw_rect(Rect2(at+Vector2(-41,7),Vector2(82,24)),Color("071125d9"))
	draw_rect(Rect2(p-Vector2(1,1),Vector2(118,9)),NIGHT)
	draw_rect(Rect2(p,Vector2(116,7)),Color("64343b"))
	draw_rect(Rect2(p,Vector2(116.*amount/maximum,7)),Color("ff7352"))
	glyph(at+Vector2(0,21),str(amount)+" / "+str(maximum),16,VELLUM,131)

func plan_at(viewport_point):
	if phase!=1 or choices.size()<2:return -1
	var p=get_global_transform_with_canvas().affine_inverse()*viewport_point-ORIGIN
	if sheets:
		if absf(p.y+18.)<109. and absf(absf(p.x)-89.)<=77.:return 1 if p.x<0 else 2
	elif turn==1 and Rect2(-162,-99,324,198).has_point(p):return 1
	elif durability.size()==2 and durability[0]>0 and Rect2(-132,-110,264,212).has_point(p):return 1
	return -1

func drafting(age):
	var amount=smoothstep(0.,.66,age)
	if turn==1:
		if title=="墙上的嘴被打破了":
			fragments(ORIGIN,t-burst_at,GILT)
			return
		var marked=choice==1 or hover_plan==1
		draw_set_transform(ORIGIN+Vector2(0,-7.-22.*(1.-amount)))
		var color=SEA if hover_plan==1 else GILT if choice==1 else VELLUM
		flare(Vector2.ZERO,165.,Color(color,.68 if marked else .13))
		var bounds=Rect2(-174,-82,348,156)
		draw_texture_rect_region(ATELIER,bounds,MOUTH,Color(1.,1.,1.,amount))
		for j in range(16):
			var f=fposmod(t*.56+j*.204,1.)
			var p=Vector2(sin(j*1.6)*90.+f*7.,10.-(27.+j*2)*f)
			draw_circle(p,1.8,Color(GILT,sin(PI*f)*amount))
		if durability.size()==2:
			var wear=1.-float(durability[0])/durability[1]
			for j in range(int(10.*wear)):
				var pos=Vector2(-127+29*j,-54+90*(j%2))
				stroke([pos,pos+Vector2(6,11),pos+Vector2(-3,15),pos+Vector2(6,29)],Color("170f21"),2.6)
			draft_hp(Vector2(0,77),durability[0],durability[1])
		if amount<1:quill(Vector2(-135+amount*270,41),color)
	elif durability.size()==2 and durability[0]>0:
		var count=ceili(3.*durability[0]/durability[1])
		draw_set_transform(ORIGIN)
		for j in count:
			var pos=Vector2((j-(count-1.)*.5)*88.,-19.+6.*sin(t*2.+j))
			flare(pos,69.,Color(GILT,.82 if choice==1 or hover_plan==1 else .36))
			draw_texture_rect_region(ATELIER,Rect2(pos-Vector2(52,54),Vector2(104,108)),EGG)
		glyph(Vector2(0,54),"即将孵化 %d 只追兵"%count,17,VELLUM,239)
		draft_hp(Vector2(0,74),durability[0],durability[1])
	elif sheets:
		for j in sheets.size():
			var side=2*j-1 if sheets.size()==2 else 0
			var item=region_in(sheets[j])
			var index=DOORS.find(item)
			if index<0:continue
			var center=ORIGIN+Vector2(side*(66+amount*23),-24)
			if pinned!="" and item!=pinned:
				fragments(center,t-burst_at,SEA)
				continue
			var marked=choice==j+1 or hover_plan==j+1
			var color=SEA if hover_plan==j+1 else GILT if marked or pinned==item else VELLUM
			draw_set_transform(center,side*(.046+(1.-amount)*.35))
			var dim=Vector2(131,174)*(1.045 if marked else 1.)
			var source=Rect2((index%4)*384+2,int(index/4)*512+2,380,508)
			if marked or pinned:flare(Vector2.ZERO,127.,Color(color,.61))
			draw_texture_rect_region(PLANS,Rect2(-dim*.5,dim),source)
			draw_rect(Rect2(-67,-dim.y*.5-10,134,24),Color("071125e0"))
			glyph(Vector2(0,2-dim.y*.5),item+"图纸",17,color,154)
			if pinned=="" and durability.size()==3:draft_hp(Vector2(0,96),durability[j],durability[2])
			if pinned==item:glyph(Vector2(0,103),"已固定，无法撕毁",16,GILT,178)
	draw_set_transform(Vector2.ZERO)

func revision(age):
	var live=not (title.begins_with("下") or "预告" in title)
	var scan=smoothstep(0.,.68,age)
	var a=.95-.18*smoothstep(1.,2.1,age)
	var has_wall=durability.size()==2 and durability[0]>0
	var middle=ORIGIN-Vector2(0,55 if has_wall else 0)
	draw_set_transform(middle+Vector2(0,16*(1.-scan)),-.012-.042*(1.-scan))
	draw_texture_rect_region(ATELIER,Rect2(-252,-103,504,206),VELLUM_SHEET)
	var column=Vector2(-123,0)
	draw_texture_rect_region(ATELIER,Rect2(-196,-48,148,96),DIAL)
	var pivot=column+Vector2.from_angle(PI*(1.33+.95*scan))*39.
	draw_line(column,pivot,Color(GILT,a),1.5,true)
	flare(pivot,11,Color(GILT,a))
	glyph(column,["I","II","III","IV"][law] if law>=0 else "✦",25,Color(GILT,a),65)
	if law>=0:
		var left=-44.
		var right=152.
		var heading=RULES[law]+("  ·  已生效" if live else "  ·  下回合生效")
		glyph(Vector2(54,-42),heading,16,Color(SEA,a),236)
		glyph(Vector2(54,-15),OLD[law],16,Color(VELLUM,a),226)
		var pen=Vector2(lerpf(left,right,scan),-8.-15.*scan)
		draw_line(Vector2(left,-8),pen,Color(RUBY,a),2.8,true)
		draw_line(Vector2(left+4,-18),pen+Vector2(1,7),Color(RUBY,a*.6),1.,true)
		if scan<1.:quill(pen,Color(GILT,a))
		var text=NEW[law]
		if law==0:
			if "鹿角" in ink:text="打出第6张牌时建筑师攻击"
			if "停机栓" in ink:text="打出第3张牌时反弹攻击"
		if law==2:
			if "影子" in ink:text="建筑师的第二击推迟一回合"
			if "判印" in ink:text="建筑师不再追加第二击"
		if law==3:
			if "钟舌" in ink:text="双方立即获得全部格挡"
			if "坐标" in ink:text="你夺取建筑师的29点格挡"
		glyph(Vector2(54,14),text,16,Color(GILT,a*scan),238)
		if ink:
			var u=clampf((t-seal_at)*3.,0.,1.)
			draw_rect(Rect2(-54,29,216,26),Color(SEA,u*a*.17))
			glyph(Vector2(54,42),"已使用"+ink,16,Color(SEA,a),223)
		else:
			draw_line(Vector2(left,40),Vector2(right,40),Color(SEA,a*.49))
			diamond(Vector2(lerpf(left,right,scan),40),5.,Color(GILT,a))
	if has_wall:
		draw_texture_rect_region(ATELIER,Rect2(-100,74,200,86),LOCK)
		draft_hp(Vector2(0,161),durability[0],durability[1])
	if scan<1.:
		var x=-186+372*scan
		draw_line(Vector2(x,-66),Vector2(x,66),Color(SEA,.78),2.,true)
	draw_set_transform(Vector2.ZERO)
	fragments(ORIGIN,t-burst_at,SEA)

# Use the same eight paintings as the sanctuary. A slot stays empty
# after erasure so a player's next click never silently selects a neighbour.
const GateArt=preload("res://SpireFrontier/demo/door_art.gd")
var hover_door=-1
func door_center(j):
	return Vector2(703+(j%4-1.5)*108,321+int(j/4)*133)

func door_at(viewport_point):
	if phase!=3 or t-reveal_at<2.23 or t-blaze_at<2.74:return -1
	var pos=get_global_transform_with_canvas().affine_inverse()*viewport_point
	for j in original.size():
		var id=original[j]
		if id in missing:continue
		if Rect2(door_center(j)-Vector2(48,53),Vector2(96,122)).has_point(pos):
			return choices.find("抹去"+id+"之门")
	return -1

func doorway(j,region,dust,focused,over,age):
	var index=DOORS.find(region)
	var color=Color(TINT[index])
	var pos=door_center(j)
	var a=smoothstep(0.,.3,age)*(1.-smoothstep(.06,.76,dust))
	var size=Vector2(76,101)*(1.11 if focused or over else 1.)
	var p=pos-Vector2(0,5.+2.*sin(t*3.+j) if focused or over else 0.)
	if a>0:
		var light=SEA if over and not focused else GILT if focused else color
		flare(p,79. if focused or over else 51.,Color(light,(.89 if focused or over else .21)*a))
		var base=Rect2(p-size*.5,size)
		draw_texture_rect_region(GateArt.SHEET,Rect2(base.position+Vector2(1,4),size),GateArt.cell(index),Color(0,0,0,.83*a))
		draw_texture_rect_region(GateArt.SHEET,base,GateArt.cell(index),Color(Color.WHITE if focused or over else Color("c4c3cc"),a))
		if focused or over:
			for n in 12:
				var f=fposmod(.55*t+.082*n,1.)
				var at=p+Vector2(sin(n*7.4+f)*46.,47.-98.*f)
				draw_circle(at,1.6,Color(light,a*sin(PI*f)))
		draw_rect(Rect2(pos+Vector2(-45,45),Vector2(90,24)),Color(NIGHT,.88*a))
		glyph(pos+Vector2(0,57),region,16,Color(light if focused or over else VELLUM,a),104)
	if dust>0. and dust<1.:
		quill(pos+Vector2(34.-68.*dust,102.*dust-49.),Color(RUBY,a))
		for n in 6:
			if dust*8.<n:continue
			var d=Vector2(36,-46+n*17)
			draw_line(pos+d,pos+d-Vector2(72,-9),Color(RUBY,a),3.,true)
		fragments(pos,dust,color)

func erasing(age):
	if not original:return
	for j in original.size():
		var id=original[j]
		var marked=id==lit and not missing.has(id)
		var over=hover_door>=0 and hover_door<choices.size() and id==region_in(choices[hover_door])
		doorway(j,id,t-missing.get(id,t),marked,over,age)
	if note and t-note_at<1.84:return
	if lit and not missing.has(lit):
		draw_rect(Rect2(546,529,314,32),Color("071125e5"))
		glyph(Vector2(703,545),"回合结束时抹去"+lit+"之门",18,GILT,302)
	elif title=="封顶":glyph(Vector2(703,462),"建筑师将发动封顶，游荡者无法复生。",18,RUBY,380)

func proof():
	var age=t-reveal_at
	var crossed=t-cross_at
	if age<0 or age>2.45:return
	var a=fade(age,2.23,.54)
	if a<=0:return
	var mid=Vector2(717,422)
	var passed=smoothstep(1.64,2.25,age)
	var scale_factor=.89+.11*smoothstep(0.,.34,age)-.58*passed
	draw_set_transform(mid,passed*.06,Vector2.ONE*scale_factor)
	draw_rect(Rect2(-920,-109,1840,218),Color(NIGHT,.89*a))
	for side in [-1,1]:
		var y=105.*side
		draw_line(Vector2(-831,y),Vector2(831,y),Color(GILT,.63*a),2.)
		for j in 7:
			var v=Vector2(side*(218.+j*41.),0)
			diamond(v,14-j*1.65,Color(GILT,a*(1.-j*.11)))
	for j in 32:
		var d=Vector2.from_angle(t*.2+j*TAU/32.)
		var p=d*Vector2(196,79)
		draw_line(p,p*(1.07+.17*sin(j*13.)),Color(GILT,a*.57),2.,true)
	for j in 3:
		draw_arc(Vector2.ZERO,94.+j*10.,t*(.6-j*.5),t*(.6-j*.5)+PI*1.74,70,Color(GILT,a*.22),1.5,true)
	glyph(Vector2(0,-2),"胜　利",74,Color(VELLUM,a),360)
	if crossed>=0. and crossed<2.:
		var ink_done=clampf(crossed/.42,0.,1.)
		var path=PackedVector2Array()
		for j in range(1+int(68*ink_done)):
			var angle=-1.2+j*.107
			path.append(Vector2(cos(angle)*(163.-j*.2),sin(angle)*(68.+j*.12)-cos(angle)*11.))
		if path.size()>1:
			draw_polyline(path,Color("520e19",a),10.,true)
			draw_polyline(path,Color(RUBY,a),5.3,true)
		if ink_done<1.:quill(path[-1],Color(VELLUM,a))
		if crossed>.34:
			var stamp=smoothstep(.34,.51,crossed)
			var anchor=Vector2(131.,40.)
			draw_set_transform(mid+anchor*scale_factor,-.225,Vector2.ONE*scale_factor*(1.+.9*(1.-stamp)))
			draw_rect(Rect2(-82,-37,164,74),Color("8d1725",a*stamp))
			for j in [0,5]:
				draw_rect(Rect2(-82,-37,164,74).grow(-j),Color("ff9983",a*stamp),false,2. if j else 4.,true)
			glyph(Vector2.ZERO,"作 废",44,Color(VELLUM,a*stamp),150)
			fragments(Vector2.ZERO,crossed-.51,RUBY)
	draw_set_transform(Vector2.ZERO)

func hearth():
	var age=t-blaze_at
	var second=t-rise_at
	var has_risen=rise_at>=blaze_at
	var a=fade(age,2.74,.78)
	var root=Vector2(351,512)
	var force=(.33+.67*smoothstep(.65,.96,age))*a
	for j in 5:
		draw_set_transform(root,0.,Vector2(1.,.16))
		draw_arc(Vector2.ZERO,55.+j*17.+sin(4.*age)*7,0,TAU,48,Color(GILT,.29*force),1.6,true)
	draw_set_transform(root)
	flare(Vector2(0,-34),116*force,Color(GILT,force))
	for j in 34:
		var f=fposmod(j*.754+t*(.41+.03*(j%5)),1.)
		var x=sin(f*8.+j*2.4)*force*(49.+j%9*6)
		var p=Vector2(x,-f*(113+150*force))
		diamond(p,2.+j%4,Color(GILT,sin(PI*f)*force))
	for j in 6:
		var points=PackedVector2Array()
		for k in 17:
			var f=k/16.
			var width=38.-j*5.
			var dx=sin(f*7.+t*7.+j*.77)*width
			points.append(Vector2(dx*force,-f*(150-j*11)*force))
		draw_polyline(points,Color(RUBY.lerp(VELLUM,j*.2),a*.58),1.5+(6-j)*2.,true)
	draw_set_transform(Vector2.ZERO)
	if has_risen and second<1.12:
		draw_arc(root-Vector2(0,80),50.+second*126.,0,TAU,70,Color(GILT,(1.-second/1.12)*.81),3.,true)
	var mid=Vector2(714,426)
	draw_rect(Rect2(mid.x-260,mid.y-54,520,112),Color(NIGHT,a*.9))
	glyph(mid-Vector2(0,18),"涅奥「上次是我把你捞回来的。」",22,Color(SEA,a),512)
	if has_risen:glyph(mid+Vector2(0,23),"「这次，你自己认得路了。」",25,Color(VELLUM,a*smoothstep(0.,.18,second)),512)

func _draw():
	if not font:return
	var age=t-align_at
	if t-reveal_at<2.23:
		proof()
		return
	if t-blaze_at<2.74:
		hearth()
		return
	match phase:
		1:drafting(age)
		2:revision(age)
		3:erasing(age)
	if note and t-note_at<1.84:
		var a=fade(t-note_at,1.84)
		var p=Vector2(704,553 if phase==3 else 340)
		var w=clampf(note.length()*19.+90.,305.,914.)
		draw_rect(Rect2(p-Vector2(w*.5,24),Vector2(w,48)),Color(NIGHT,a*.94))
		for side in [-1,1]:diamond(p+Vector2(side*(w*.5-15),0),8.,Color(accent,a))
		glyph(p,note,19 if note.length()<45 else 16,Color(accent,a),w-40.)
