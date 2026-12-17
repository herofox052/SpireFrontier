extends RefCounted
const Native=preload("res://SpireFrontier/demo/native.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
const Facility=preload("res://SpireFrontier/demo/facility.gd")
const ZONES=["炉火街","药草庭","旅人营火","先古圣所"]
const HEROES=["铁甲战士","静默猎手","储君","观者","亡灵契约师","愚者","故障机器人"]
const FACES=["ironclad","silent","regent","","necrobinder","fool","defect"]
const ANCIENTS={"捏奥":"neow","达弗":"darv","诺奴佩普":"nonupeipe","欧洛巴斯":"orobas","佩尔":"pael","坦克斯":"tanx","特兹卡塔拉":"tezcatara","瓦库":"vakuu","兹拉提尔":"zlatir"}
const EMBLEMS=["war_hammer","arcane_scroll","prismatic_gem","ink_bottle","undying_sigil"]
var v
var native
var hint
var message=""
func _init(view):
	v=view
	native=Native.new(v)
func background(zone):
	var scene_path=["rest_site/glory_rest_site","rest_site/underdocks_rest_site","rest_site/overgrowth_rest_site","events/background_scenes/neow"][zone]
	var bg=native.scene(scene_path)
	if bg:
		native.place(v.book,bg,0,0,1920,1080,.75)
		if zone<3:
			var plate=bg.get_node("RestSiteBG")
			plate.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			plate.position=Vector2(-414,-112)
			plate.size=Vector2(2765,1296)
			plate.material=null
			plate.modulate=Color(1.2,1.2,1.2)
			for n in bg.get_children():
				if str(n.name).begins_with("RestSiteForeground"):n.hide()
				if zone!=2 and ("Log" in str(n.name) or n.name=="RestSiteLighting"):n.hide()
				if n.name=="RestSiteLighting":n.position=Vector2(-942,-507)
		if zone==2:Motion.ambient(v)
	v.panel(-1,76,1442,95,"081723af","08172300",0)
	if zone!=3:
		for i in 18:
			var p=Vector2(82+(i*193)%1273,229+(i*137)%348)
			var mote=Motion.sprite(v.book,v.texture(Motion.SPARK),p,Vector2.ONE*(7+i%4*4))
			mote.modulate=Color("ffe2909b")
			var t=mote.create_tween().set_loops().set_parallel()
			var life=2.3+i%5*.7
			t.tween_property(mote,"position",mote.position+Vector2(18*sin(i),-68),life).from(mote.position)
			t.tween_property(mote,"modulate:a",.88,life*.5).from(0.)
			t.tween_property(mote,"modulate:a",0.,life*.5).set_delay(life*.5)
			t.custom_step(fmod(.618*i,1.0)*life)

func draw():
	var z=v.district
	background(z)
	native.caption("月栖营地",27,82,207,55,31,v.GOLD)
	native.caption("常驻 %d 人   ·   胸甲 +%d"%[v.s.crew.size(),v.s.armor],22,131,224,28,16,v.IVORY)
	for i in ZONES.size():
		var b=v.button(ZONES[i],279+i*224,94,211,55,v.change_zone.bind(i),1 if z==i else 0,21)
		if z==i:
			var marker=Motion.sprite(v.book,v.texture(Motion.SPARK),Vector2(314+i*224,120),Vector2(28,28))
			marker.modulate=Color(v.GOLD)
			Motion.pulse(marker,1.35)
	v.button("‹",1195,97,66,51,v.change_zone.bind(posmod(z-1,4)),0,32)
	v.button("›",1272,97,66,51,v.change_zone.bind((z+1)%4),0,32)
	message=["选择建筑进入工坊，升级可解锁更高档的制作配方。","药师和巡林人的驻地在庭院两侧。","营救并带回旅人后，席位会点亮。点击查看他们的营地加成。","点击捏奥交谈。其余席位留给日后到来的先古之民。"][z]
	if v.resident!="":message=detail(v.resident)
	if z==0:
		build(0,277,222,1.03)
		build(1,722,192,1.05)
		build(2,1160,218,1.03)
		reserve(64,452)
		reserve(1376,452)
	elif z==1:
		build(3,473,211,1.08)
		build(4,955,201,1.1)
		person("药师·芦苇","res://images/relics/leafy_poultice.png",146,372,108)
		person("巡林人·萨因","res://images/relics/golden_compass.png",1292,371,108)
	elif z==2:
		for i in HEROES.size():
			var id=FACES[i]
			var x=[158,328,493,720,947,1112,1282][i]
			var y=[365,277,365,240,365,277,365][i]
			var k=HEROES[i]
			if id!="" and v.s.crew.has(k) and ClassDB.class_exists("SpineSprite"):
				var body=native.scene("rest_site/characters/"+id+"_rest_site")
				if body:
					native.hide_all(body,["ControlRoot"])
					var scale=.297 if i not in [4,5] else .258
					var py=[416,313,405,240,388,320,416][i]
					native.place(v.book,body,x,py,0,0,scale)
					body.scale.x*=1 if i<3 else -1
					var touch=native.hit("席位 "+k,x-76,py-105,152,175,select.bind(k),detail(k))
					touch.mouse_entered.connect(explain.bind(k))
					touch.mouse_exited.connect(reset)
					placard(k,x,[520,400,487,282,508,359,519][i])
					continue
			person(k,"res://images/packed/character_select/char_select_"+id+".png" if id else "res://images/relics/ornamental_fan.png",x,y,104)
	else:
		var i=0
		for k in ANCIENTS:
			var x=720 if i==0 else (142 if i<5 else 1298)
			var y=449 if i==0 else 211+(i-1)%4*101
			person(k,Motion.UI+"map/ancients/ancient_node_"+ANCIENTS[k]+".tres",x,y,94 if i==0 else 72)
			i+=1
	v.panel(183,588,1074,44,"07121ed6","91714db8",13)
	hint=v.tx(message,196,588,1048,44,18,v.GOLD,1)
func reserve(x,y):
	var b=v.button("＋",x-31,y,62,52,select.bind("预留地"),0,22)
	b.tooltip_text="待扩建的空地"
	b.mouse_entered.connect(explain.bind("预留地"))
	b.mouse_exited.connect(reset)
func detail(k):
	if k=="预留地":return "工坊预留地 · 尚未建造"
	if k in ANCIENTS and k!="捏奥":return k+"   ·   先古之民的预留席位，暂未开放邀请。"
	if not v.s.crew.has(k):return k+"   ·   尚未回营。前往密林的问号地点营救，并带领其安全撤离。"
	var data=v.g.world.npc[k]
	return k+"   「"+data[0]+"」    "+data[1]+(" +"+str(data[2]) if k!="捏奥" else "")
func select(k):
	v.resident=k
	message=detail(k)
	hint.text=message
	Motion.burst(v,v.field.get_local_mouse_position())
func explain(k):
	if is_instance_valid(hint):hint.text=detail(k)
func reset():
	if is_instance_valid(hint):hint.text=message
func person(k,file,x,y,d):
	var tile=Control.new()
	tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(tile,x-d*.5,y-d*.5,d,d)
	tile.pivot_offset=Vector2.ONE*d*.5
	var icon=Motion.sprite(tile,v.texture(file),tile.pivot_offset,Vector2.ONE*d)
	if not v.s.crew.has(k):
		icon.modulate=Color("a4a6b7d8")
	else:
		Motion.pulse(icon,1.04)
	var b=native.hit(k,x-d*.5,y-d*.5,d,d,select.bind(k),detail(k))
	Motion.bind(b,tile,1.17)
	b.mouse_entered.connect(explain.bind(k))
	b.mouse_exited.connect(reset)
	placard(k,x,y+d*.42)
func placard(k,x,y):
	var b=v.button(k,x-79,y,158,40,select.bind(k),1 if v.s.crew.has(k) else 0,17)
	b.mouse_entered.connect(explain.bind(k))
	b.mouse_exited.connect(reset)
func building_hint(i):
	if is_instance_valid(hint):hint.text=v.g.world.benches[i][0]+"   ·   "+v.g.world.benches[i][1]+"     /     工作台等级 "+str(v.s.bench[i])
func build(i,x,y,factor):
	var house=Facility.new()
	house.kind=i
	var surface=ShaderMaterial.new()
	surface.shader=preload("res://SpireFrontier/demo/patina.gdshader")
	surface.set_shader_parameter("glow_color",Color(["ff862b","ffbb53","58bcff","64cdbc","77ef9e"][i]))
	surface.set_shader_parameter("glow_center",Vector2(180,[228,174,141,170,139][i]))
	house.material=surface
	house.level=v.s.bench[i]
	house.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(house,x-180,y,360,328)
	house.pivot_offset=Vector2(180,324)
	house.scale=Vector2.ONE*factor
	var pos=[Vector2(223,187),Vector2(180,187),Vector2(180,142),Vector2(180,102),Vector2(180,212)][i]
	var icon=Motion.sprite(house,v.texture("res://images/relics/"+EMBLEMS[i]+".png"),pos,Vector2.ONE*[89,113,126,84,74][i])
	var float_tween=icon.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	float_tween.tween_property(icon,"position:y",icon.position.y-7,.92)
	float_tween.tween_property(icon,"position:y",icon.position.y,.92)
	if i==0:
		var fire=Motion.sprite(house,v.texture("res://images/rooms/rest_sites/overgrowth/fire_light.png"),Vector2(180,219),Vector2(165,132))
		fire.modulate=Color("ffab533e")
		Motion.pulse(fire,1.17)
	if i==3:
		var bottles=["energy_potion","poison_potion","fire_potion","heart_of_iron","skill_potion","bone_brew","cosmic_concoction","attack_potion","ambergris","blood_potion","block_potion","dexterity_potion"]
		for j in 12:
			var bottle=Motion.sprite(house,v.texture("res://images/atlases/potion_atlas.sprites/"+bottles[j]+".tres"),Vector2(96+33*(j%6),180+50*int(j/6)),Vector2(34,40))
			bottle.rotation=.07*sin(float(j*37))
	if i in [0,2,4]:
		for j in 14:
			var center=[Vector2(180,223),Vector2.ZERO,Vector2(177,150),Vector2.ZERO,Vector2(177,139)][i]
			var spark=Motion.sprite(house,v.texture(Motion.SPARK),center+Vector2(sin(j*49)*70,cos(j)*29),Vector2.ONE*(10+j%4*4))
			spark.modulate=Color(["ff9b3f","ffffff","8ed6ff","ffffff","a4ffc1"][i])
			var t=spark.create_tween().set_parallel().set_loops()
			var life=1.12+j%3*.3
			t.tween_property(spark,"position:y",spark.position.y-77,life).from(spark.position.y)
			t.tween_property(spark,"modulate:a",1.,.26).from(0.)
			t.tween_property(spark,"modulate:a",0.,life-.26).set_delay(.26)
			t.custom_step(fmod(j*.47,1.)*life)
	if i==0:
		for j in 10:
			var soot=Motion.sprite(house,v.texture(Motion.DUST),Vector2(86 if j%2 else 273,42 if j%2 else 83),Vector2.ONE*10)
			soot.modulate=Color("f8a056")
			var t=soot.create_tween().set_parallel().set_loops()
			t.tween_property(soot,"position",soot.position+Vector2(12*sin(j*22),-64),1.6).from(soot.position)
			t.tween_property(soot,"modulate:a",0.,1.6).from(.9)
			t.custom_step(.16*j)
	var action=native.hit("工坊"+str(i),x-173,y+12,346,308,v.open_work.bind(i),v.g.world.benches[i][1])
	Motion.bind(action,house,1.035)
	var button=v.button("%s  Lv.%d"%[v.g.world.benches[i][0],v.s.bench[i]],x-122,y+315,244,51,v.open_work.bind(i),4,21)
	for n in [action,button]:
		n.mouse_entered.connect(building_hint.bind(i))
		n.mouse_exited.connect(reset)
	Motion.appear(house,.04*(i%3),22)
