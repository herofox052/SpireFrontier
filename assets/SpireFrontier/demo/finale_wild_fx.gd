extends Node2D
# The sprite stays a single illustration. A per-pixel part mask is generated
# from its own coordinates, never from additional item sprites or billboards.
const ZERO=Vector2.ZERO
const CENTER=Vector2(0,-209)
const SIDE=422.
const GRID=512
const SIZE=[4,1,7,8,6,6,6,6]
const MAX_HP=[[378,336],[],[423,308,382],[364,420,322],[285,285,285],[268,268,362],[546,546,546,546],[]]
const CALIBRATION=168
const GREEN=Color("c7ee78")
const GOLD=Color("ffd778")
const SKY=Color("81efff")
const FIRE=Color("ff693d")
const VIOLET=Color("ec90ff")
var boss_id=-1
var round_no=0
var option_index=0
var hover=-1
var state=PackedInt32Array()
var hulls=[]
var marks=[]
var tint
var actor
var clock=0.
var surge=-20.
var change=-20.
var crack=[-20.,-20.,-20.,-20.]
var broken=[-20.,-20.,-20.,-20.]
var trace=[]
var remnant=[]

# Points are normalized to a 1000 x 1000 copy of the portrait. All interactions
# use the very same source coordinates as the shader mask.
func _part(x,y,r,coords):
	var poly=PackedVector2Array()
	for j in range(0,coords.size(),2):
		poly.append(Vector2(coords[j],coords[j+1])*.001)
	hulls.append(poly)
	marks.append(Vector3((x-500.)*.422,(y-500.)*.422-209.,r*.422))

func _layout():
	marks.clear()
	hulls.clear()
	match boss_id:
		0:
			_part(275,191,199,[0,0,584,0,627,150,590,213,574,260,534,279,489,289,460,326,429,324,384,390,367,402,331,421,293,390,264,375,222,383,251,485,100,468,0,402])
			_part(772,196,183,[376,399,436,328,490,292,534,282,584,262,595,182,592,66,641,63,653,0,1000,0,998,313,905,412,849,394,805,397,736,412,656,333,596,351,550,395,508,410,466,400,408,436])
		2:
			_part(277,785,178,[2,878,106,851,129,777,124,731,166,698,217,704,211,603,259,588,289,640,357,632,387,660,437,655,455,709,421,755,468,836,529,889,526,921,469,892,373,845,293,909,167,1000,113,1000,0,951])
			_part(214,182,146,[2,130,63,110,95,41,183,41,188,0,378,0,352,93,421,144,405,206,379,262,302,311,252,313,211,302,177,328,113,333,50,294])
			_part(672,713,170,[511,682,539,564,621,490,645,378,788,324,870,351,807,426,770,525,804,611,698,669,717,691,804,677,818,703,743,828,757,848,825,769,849,841,801,941,707,939,543,970,505,840])
		3:
			_part(293,184,166,[0,313,95,228,95,144,198,127,196,35,326,31,360,0,706,0,667,74,613,150,550,221,407,245,350,321,251,380,150,390,76,472,8,469])
			_part(241,728,138,[2,684,145,679,233,639,278,580,318,556,447,582,513,644,568,770,508,873,400,929,296,897,244,816,125,785,2,798])
			_part(809,434,177,[580,228,690,168,717,65,892,77,915,231,995,241,1000,582,934,667,905,832,797,917,752,733,608,640,558,600,595,537,670,508,661,438,723,390,624,324])
		4:
			_part(322,258,188,[72,217,95,148,166,82,318,6,412,38,513,57,566,153,540,302,450,417,381,458,228,462,125,421,66,314])
			_part(754,311,150,[564,285,611,167,693,113,817,86,918,142,953,237,926,369,822,484,756,517,677,440,600,412])
			_part(198,638,156,[24,564,103,484,172,462,322,480,405,566,375,686,309,803,248,871,138,832,68,772,16,627])
		5:
			_part(270,429,154,[0,626,56,437,50,247,100,232,225,168,156,97,339,0,373,118,426,110,444,263,429,303,460,373,434,455,428,561,378,631,305,703,185,608,87,653])
			_part(809,327,122,[719,137,783,23,834,16,894,139,931,239,908,402,905,540,836,608,736,566,717,455,720,290])
			_part(563,337,130,[426,85,505,48,556,0,646,63,699,148,670,274,685,403,695,550,658,624,579,687,442,642,458,553,437,434,479,344,434,255])
		6:
			_part(281,279,162,[66,326,111,213,185,168,294,142,457,184,421,282,371,345,257,434,130,468,59,397])
			_part(706,197,146,[492,153,574,71,735,0,863,92,953,156,952,344,881,384,715,356,587,371,550,255])
			_part(214,544,117,[0,510,47,484,196,498,291,445,365,444,431,529,424,615,330,640,252,642,180,594,6,613])
			_part(715,494,135,[550,447,593,365,693,344,883,376,897,471,883,569,850,624,635,621,563,592,521,542])

func _cut(mask,poly,channel):
	var color=Color(0.,0.,0.,0.)
	color[channel]=1.
	var intersections=[]
	for row in GRID:
		var y=(row+.5)/GRID
		intersections.clear()
		var a=poly[-1]
		for b in poly:
			if (a.y>y)!=(b.y>y):
				intersections.append(clampi(roundi(GRID*(a.x+(y-a.y)*(b.x-a.x)/(b.y-a.y))),0,GRID))
			a=b
		if intersections.size()>1:
			intersections.sort()
			for k in range(1,intersections.size(),2):
				var width=intersections[k]-intersections[k-1]
				if width>0: mask.fill_rect(Rect2i(intersections[k-1],row,width,1),color)

func _install():
	actor=get_parent().get("painting")
	if not is_instance_valid(actor) or not actor.texture or (hulls.is_empty() and boss_id!=7): return
	var buffer=Image.create(GRID,GRID,false,Image.FORMAT_RGBA8)
	buffer.fill(Color(0,0,0,0))
	for i in hulls.size(): _cut(buffer,hulls[i],i)
	tint=ShaderMaterial.new()
	tint.shader=Shader.new()
	tint.shader.code=OUTLINE
	tint.set_shader_parameter("zones",ImageTexture.create_from_image(buffer))
	tint.set_shader_parameter("frame_size",actor.texture.get_size())
	tint.set_shader_parameter("snap_off",boss_id==0)
	tint.set_shader_parameter("wash",boss_id in [5,6,7])
	actor.material=tint

func _has(n,i):
	return (n&(1<<i))!=0

func targets() -> Dictionary:
	var hits={}
	if boss_id<0 or state.size()<SIZE[boss_id]:return hits
	for i in marks.size():
		var live=state[i]>0
		match boss_id:
			2:
				if i==0 and state[6]!=0: live=false
				if i==1 and state[6]==3: live=false
			3: live=not _has(state[3],i)
			4: live=live and round_no<=3 and not _has(state[3],i)
			5: live=live and not state[5] and (i!=2 or not state[4])
			6: live=live and not state[5] and not _has(state[4],i)
		if live:
			var m=marks[i]
			var point=Vector2(m.x,m.y)
			if is_instance_valid(actor): point=CENTER+(point-CENTER).rotated(actor.rotation)
			hits[i]=Vector3(point.x,point.y,m.z)
	return hits

func has_body_target() -> bool:
	if state.size()<4:return false
	return (boss_id==0 and state[0]+state[1]==0) or (boss_id==3 and state[3]==7)

func _aim():
	return map_choice(hover if hover>=0 else option_index)

func map_choice(target):
	if boss_id==3 and target>=3:
		var n=3
		for i in 3:
			if state[i]==0 and not _has(state[3],i):
				if target==n:return i
				n+=1
	return target

func _point(i):
	var m=marks[i]
	return Vector2(m.x,m.y)

func _refresh():
	if not tint or state.size()<SIZE[boss_id]:return
	var selected=Vector4.ZERO
	var missing=Vector4.ZERO
	var injury=Vector4.ZERO
	var shine=Vector4.ZERO
	var target=_aim()
	var live=targets()
	for i in marks.size():
		selected[i]=1. if live.has(i) and i==target else 0.
		if boss_id==3 and state[3]==7: selected[i]=0.
		if boss_id==4 and _has(state[3],i):missing[i]=.84
		if boss_id==5 and i<2 and state[3]!=i:missing[i]=.45
		if state[i]<=0:missing[i]=1.
		if boss_id==3 and state[i]==0 and live.has(i):missing[i]=.68
		injury[i]=clampf(1.-float(state[i])/MAX_HP[boss_id][i],0.,1.)
		shine[i]=clampf(1.-(clock-crack[i])*4.2,0.,1.)
	tint.set_shader_parameter("focused",selected)
	tint.set_shader_parameter("broken",missing)
	tint.set_shader_parameter("wear",injury)
	tint.set_shader_parameter("flash",shine)
	tint.set_shader_parameter("edge",SKY if hover>=0 and option_index!=hover else GOLD)

func sync(id,turn,choice,_form,values):
	if id<0 or id>7:return
	var current=PackedInt32Array(values)
	if current.size()<SIZE[id]:return
	var fresh=boss_id!=id or state.is_empty()
	if fresh:
		boss_id=id
		_layout()
		_install()
	if fresh or turn!=round_no:
		hover=-1
		change=clock if not fresh else -20.
		remnant.clear()
		if not fresh and id==7:
			for pair in range(state[0],current[0]):
				remnant.append(pair*2+(0 if _has(current[1],pair) else 1))
	if not fresh:
		for i in marks.size():
			if current[i]<state[i]:
				crack[i]=clock
				if current[i]==0:broken[i]=clock
	state=current
	option_index=choice
	round_no=turn
	_refresh()
	queue_redraw()

func preview(index):
	hover=index
	_refresh()
	queue_redraw()

func perform(action):
	if action=="Hit":
		if targets().has(option_index): crack[option_index]=clock
	elif action=="Attack" or action=="Cast":surge=clock
	queue_redraw()

func _process(delta):
	if boss_id<0:return
	clock+=delta
	for stamp in crack:
		if clock-stamp<.48:
			_refresh()
			break
	queue_redraw()

func _bloom(p,r,c):
	for k in range(5,0,-1):
		draw_circle(p,r*k*.2,Color(c,c.a*.11))

func _spark(p,r,c):
	draw_colored_polygon([p-Vector2(r,0),p-Vector2(0,r*.23),p+Vector2(r,0),p+Vector2(0,r*.23)],c)
	draw_colored_polygon([p-Vector2(0,r*1.42),p-Vector2(r*.19,0),p+Vector2(0,r*1.42),p+Vector2(r*.19,0)],c)

func _embers(p,count,r,c):
	for k in count:
		var f=fposmod(clock*(.45+.08*(k%5))+k*.618,1.)
		var dy=f*r
		var point=p+Vector2(sin(k*1.91+f*3.)*r*.32,-dy)
		var alpha=Color(c,c.a*sin(PI*f))
		_bloom(point,6,alpha)
		_spark(point,2.6,alpha)

func _fragment(p,at,r,accent):
	var f=(clock-at)/.7
	if f<0 or f>=1.:return
	for i in 17:
		var dir=Vector2.from_angle(i*2.399+p.x*.023)
		var q=p+dir*r*f*(.65+.22*(i%4))+Vector2(0,48*f*f)
		var n=dir.orthogonal()*4*(1.-f)
		var c=Color(accent if i%3 else Color("241729"),1.-f)
		draw_colored_polygon([q+n,q-n,q+dir*15*(1.-f)],c)
	_bloom(p,58*(1.-f),Color(accent,.95*(1.-f)))

func _stream(a,b,bend,c,f):
	if f<=0. or f>=1.:return
	var head=ZERO
	var points=PackedVector2Array()
	for i in 11:
		var u=maxf(0.,f-(10-i)*.019)
		head=a.lerp(b,u)+bend*sin(u*PI)
		points.append(head)
	draw_polyline(points,Color(c,sin(f*PI)*.23),7.,true)
	draw_polyline(points,Color(c,sin(f*PI)*.92),1.6,true)
	_bloom(head,12,c)
	_spark(head,7.,c)

func _depths():
	var eye=Vector2(-9,-187)
	var salvaged=_aim()
	var places=[Vector2(-163,-187),Vector2(154,-284),Vector2(74,-314)]
	var wave=clampf((clock-surge)/.88,0.,1.)
	for i in 3:
		var p=places[i]
		var safe=i==salvaged
		var c=GOLD if safe else SKY
		if safe:
			_bloom(p,32,Color(GOLD,.35+.16*sin(4*clock)))
			_embers(p,7,39,c)
		else:
			for j in 2:
				_stream(p,eye,Vector2((i-1)*37,18-i*17),SKY,fposmod(clock*.71+j*.5+i*.23,1.))
		if state[0]>=0 and i!=state[0]:
			_stream(eye,Vector2(-578,-173.-37*i),Vector2(-25,33.+i*22.),SKY,wave)
	for k in 7:
		var start=k*TAU/7.+clock*1.72
		var radius=41.+8.*sin(clock*2.+k)+17.*sin(PI*wave)
		draw_arc(eye,radius,start,start+.88,16,Color(SKY,.48),1.2,true)
		_spark(eye+Vector2.from_angle(start)*radius,3.1,SKY)

func _blessings():
	# Eight features painted into the composite figure. Returning a blessing
	# sends its glow away; retained traits burn brighter on their active beat.
	var anchors=[Vector2(59,-259),Vector2(-100,-365),Vector2(148,-108),Vector2(-92,-262),
		Vector2(-123,-197),Vector2(63,-343),Vector2(38,-285),Vector2(-51,-196)]
	var colors=[GOLD,VIOLET,SKY,Color("ff9ba8"),GREEN,FIRE,Color("ff9c34"),GOLD]
	var spread=state[2]!=0
	var final=state[3]>0
	for i in 4:
		var answered=i<state[0]
		if not answered and not spread and i>state[0]:break
		var first=_has(state[1],i) if answered else (_has(_aim(),i-state[0]) if spread else _aim()==0)
		var kept=i*2+(1 if first else 0)
		var p=anchors[kept]
		var nominal=colors[kept]
		var active=final and ((state[3]==1 and i<2) or (state[3]==2 and i>=2))
		if not answered or active:
			_bloom(p,41.+6*sin(clock*3.),Color(nominal,.86))
			_embers(p,9,41,nominal)
			if active:
				_stream(p,Vector2(-540,-182-i*26),Vector2(-42,-70.+i*29),nominal,(clock-surge)/.71)
		else:
			_bloom(p,20,Color(nominal,.57))
		if not answered:
			var leaving=anchors[i*2+(0 if first else 1)]
			_stream(leaving,leaving+Vector2(21,-52),Vector2(-14,-4),Color(SKY,.95),fposmod(clock*.94,1.))
	for i in remnant:
		_stream(anchors[i],Vector2(-314.,-342.+i*26),Vector2(15,-77),colors[i],(clock-change)/1.2)
	if final and _has(state[1],3) and state[4]==0:
		_spark(anchors[7],4.+sin(clock*5.)*2,GOLD)

func _draw():
	if boss_id<0 or state.size()<SIZE[boss_id]:return
	if is_instance_valid(actor):
		draw_set_transform_matrix(Transform2D(actor.rotation,CENTER-CENTER.rotated(actor.rotation)))
	if boss_id==1: _depths()
	elif boss_id==7: _blessings()
	else:
		var pigment=[GREEN,SKY,Color("c7ee78"),VIOLET,GOLD,FIRE,SKY,GOLD][boss_id]
		for i in marks.size():
			var p=_point(i)
			var f=(clock-crack[i])/.26
			if f>=0. and f<1.:
				var d=Vector2(32,-42)*sin(PI*f)
				draw_line(p-d,p+d,Color(GOLD,1.-f),4.,true)
				_bloom(p,31,Color(pigment,1.-f))
			_fragment(p,broken[i],marks[i].z,pigment)
		if boss_id==0 and state[0]+state[1]==0:_embers(Vector2(-91,-284),10,52,FIRE)
		if boss_id==3 and state[3]==7:_bloom(Vector2(-26,-244),46.+7.*sin(clock*3.),Color(VIOLET,.64))
		if boss_id==4 and round_no<=3 and state[4]>=0:
			_stream(_point(state[4]),CENTER,Vector2(0,37),GOLD,fposmod(clock*.79,1.))
		if boss_id==5 and state[4]==0 and state[5]==0:
			_stream(_point(2),_point(state[3]),Vector2(0,49),GOLD,fposmod(clock*.65,1.))
		if boss_id==6 and state[5]!=0:
			for i in 4:
				if not _has(state[4],i):
					_stream(_point(i),CENTER,Vector2(12,-31),SKY,fposmod(clock*.88+i*.24,1.))
	draw_set_transform(ZERO)

const OUTLINE="""
shader_type canvas_item;
uniform sampler2D zones : filter_linear, repeat_disable;
uniform vec2 frame_size;
uniform vec4 focused;
uniform vec4 broken;
uniform vec4 wear;
uniform vec4 flash;
uniform vec4 edge : source_color;
uniform bool snap_off;
uniform bool wash;
varying vec2 pos;
void vertex() {
	pos=VERTEX/frame_size+vec2(.5);
}
float crack(vec2 v){
	vec2 cell=floor(v);
	vec2 cell_uv=fract(v);
	float nearest=2.0;
	float second=2.0;
	for(int y=-1;y<=1;y++){
		for(int x=-1;x<=1;x++){
			vec2 delta=vec2(float(x),float(y));
			vec2 w=cell+delta;
			vec2 rnd=fract(sin(vec2(dot(w,vec2(127.1,311.7)),dot(w,vec2(269.5,183.3))))*43758.5453);
			float dist=length(delta+rnd-cell_uv);
			second=min(second,max(nearest,dist));
			nearest=min(nearest,dist);
		}
	}
	return second-nearest;
}
void fragment() {
	vec4 mask=texture(zones,pos);
	float selected=dot(mask,focused);
	float lost=dot(mask,broken);
	float wounds=dot(mask,wear);
	vec4 pigment=COLOR;
	if(wash) {
		vec4 raw=texture(TEXTURE,UV);
		float white=smoothstep(.80,.94,min(raw.r,min(raw.g,raw.b)));
		pigment.a*=smoothstep(.78,.94,raw.a)*(1.-white*(1.-smoothstep(.9,.96,raw.a)));
	}
	if(pigment.a>.025) {
		if(lost>.02) {
			float ash=dot(pigment.rgb,vec3(.22,.57,.21));
			pigment.rgb=mix(pigment.rgb,vec3(.07,.054,.10)+vec3(.28,.25,.33)*ash,lost);
			if(snap_off) pigment.a*=1.-smoothstep(.13,.78,lost);
		}
		if(wounds>.01 && !snap_off) {
			float chips=crack(pos*vec2(16.,22.));
			float k=1.-smoothstep(.008,.015+.062*wounds,chips);
			pigment.rgb=mix(pigment.rgb,vec3(.025,.014,.023),k*wounds*.9);
			pigment.rgb+=vec3(.93,.28,.058)*wounds*(1.-smoothstep(.002,.011,chips));
		}
		pigment.rgb+=dot(mask,flash)*vec3(.65,.23,.08);
		if(selected>.01) {
			float boundary=0.;
			vec2 step_uv=vec2(3./422.);
			for(int i=0;i<8;i++) {
				float phase=float(i)*.785398163;
				vec2 shift=vec2(cos(phase),sin(phase))*step_uv;
				float m=dot(texture(zones,pos+shift),focused);
				float a=texture(TEXTURE,UV+shift*frame_size*TEXTURE_PIXEL_SIZE).a;
				boundary=max(boundary,1.-m*smoothstep(.18,.7,a));
			}
			float pulse=.8+.2*sin(TIME*5.);
			pigment.rgb+=edge.rgb*.12*pulse*selected;
			pigment.rgb=mix(pigment.rgb,edge.rgb*1.25,boundary*pulse*selected);
		}
	}
	COLOR=pigment;
}
"""
