extends RefCounted
const Native=preload("res://SpireFrontier/demo/native.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
const Target=preload("res://SpireFrontier/demo/hotspot.gd")
const ZONES=["月栖营地","药草庭","旅人营火","先古圣所"]
const HEROES=["铁甲战士","静默猎手","储君","观者","亡灵契约师","愚者","故障机器人"]
const FACES=["ironclad","silent","regent","","necrobinder","fool","defect"]
const ANCIENTS={"捏奥":"neow","达弗":"darv","诺奴佩普":"nonupeipe","欧洛巴斯":"orobas","佩尔":"pael","坦克斯":"tanx","特兹卡塔拉":"tezcatara","瓦库":"vakuu","兹拉提尔":"zlatir"}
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

# Polygons follow the brushwork. The highlight samples the original picture
# at the same UVs and leaves the perspective of the rest of the scene intact.
func painting(zone):
	var art=v.texture("res://SpireFrontier/demo/art/"+("haven" if zone==0 else "garden")+".png")
	var panel=Motion.sprite(v.book,art,Vector2(720,376),Vector2(1440,600))
	panel.stretch_mode=TextureRect.STRETCH_SCALE
	if zone==0:
		var places=[
			[[120,350],[117,241],[219,211],[236,196],[236,123],[291,126],[291,198],[328,197],[328,133],[371,135],[371,200],[454,184],[554,276],[553,358],[141,368]],
			[[23,663],[109,505],[249,411],[371,404],[513,481],[506,573],[552,596],[557,673],[365,728],[100,686]],
			[[658,268],[735,221],[736,146],[763,133],[788,65],[931,14],[1034,76],[1004,143],[1036,315],[922,335],[738,319],[673,312]],
			[[1098,354],[1101,249],[1163,152],[1220,162],[1305,152],[1413,200],[1442,331],[1301,356]],
			[[1190,534],[1366,439],[1407,366],[1466,361],[1500,427],[1515,384],[1559,393],[1556,445],[1718,533],[1682,696],[1390,718],[1203,673]],
			[[736,626],[804,484],[897,410],[1051,490],[1113,625],[971,636]]]
		for i in places.size():
			var point=[Vector2(352,367),Vector2(337,709),Vector2(884,342),Vector2(1269,356),Vector2(1439,715),Vector2(913,643)][i]*panel.size/art.get_size()+panel.position
			var text=v.g.world.benches[i][0]+"  "+str(v.s.bench[i])+" 级" if i!=5 else "修复台"
			var action=v.open_work.bind(i) if i!=5 else v.go.bind("repair")
			target(panel,places[i],point,text,action,building_hint.bind(i))
		var fire=Motion.sprite(v.book,v.texture("res://images/rooms/rest_sites/overgrowth/fire_light.png"),Vector2(750,559),Vector2(142,110))
		fire.modulate=Color("ffb34780")
		Motion.pulse(fire,1.24)
		var campfire=native.hit("旅人营火",674,531,148,72,v.change_zone.bind(2),"探访旅人营火")
		campfire.mouse_entered.connect(explain.bind("营火"))
		campfire.mouse_exited.connect(reset)
		for source in [Vector2(308,287),Vector2(733,145),Vector2(1154,475),Vector2(754,566)]:
			for j in 9:
				var spark=Motion.sprite(v.book,v.texture(Motion.DUST),source+Vector2(sin(j*91)*28,cos(j*17)*9),Vector2.ONE*(4+j%4*2))
				spark.modulate=Color("adf6ff" if source.y<200 else "8cf885" if source.x>900 else "ffc573")
				var t=spark.create_tween().set_parallel().set_loops()
				t.tween_property(spark,"position",spark.position+Vector2(sin(j)*11,-60),1.6).from(spark.position)
				t.tween_property(spark,"modulate:a",0.,1.6).from(.93)
				t.custom_step(j*.175)
	else:
		for i in 2:
			var k=["药师·芦苇","巡林人·萨因"][i]
			var points=[[[366,765],[397,673],[354,645],[368,473],[409,370],[365,294],[412,163],[434,97],[505,79],[535,188],[563,213],[594,355],[552,375],[583,652],[544,669],[572,738],[491,739],[465,687],[418,775]],
			[[1253,523],[1358,256],[1316,133],[1382,147],[1426,44],[1508,21],[1581,161],[1669,165],[1623,307],[1641,562],[1592,653],[1609,725],[1496,727],[1482,545],[1417,767],[1367,751],[1382,643],[1318,709]]][i]
			target(panel,points,Vector2(351 if i==0 else 1093,596),k+("  ·  在营" if v.s.crew.has(k) else "  ·  待营救"),select.bind(k),explain.bind(k))
		v.button("返回营地",610,478,220,47,v.change_zone.bind(0),4)
func target(panel,coords,point,text,action,over):
	var path=PackedVector2Array()
	for xy in coords:path.append(Vector2(xy[0],xy[1])*panel.size/panel.texture.get_size())
	var zone=Target.new()
	v.put(zone,0,panel.position.y,1440,600)
	zone.configure(panel.texture,path)
	zone.pressed.connect(action)
	v.sound_button(zone)
	var width=176 if text.length()>8 else 151
	var tag=v.button(text,point.x-width*.5,point.y-14,width,34,action,4,16)
	for widget in [zone,tag]:
		widget.mouse_entered.connect(zone.illuminate.bind(true))
		widget.mouse_exited.connect(zone.illuminate.bind(false))
		widget.mouse_entered.connect(over)
		widget.mouse_exited.connect(reset)
		widget.button_down.connect(zone.flash)
func draw():
	var z=v.district
	if z<=1:painting(z)
	else:background(z)
	if z<2:
		v.panel(0,637,1440,104,"0b1924ec","0b192400",0)
		for i in 4:v.button(ZONES[i],35+i*155,644,150,36,v.change_zone.bind(i),1 if z==i else 0,17)
	else:
		for i in 4:v.button(ZONES[i],276+i*224,94,211,55,v.change_zone.bind(i),1 if z==i else 0,21)
	message=["点击建筑进入工坊，点击营火探访旅人。","点选人物查看营救状态和能力。","护送旅人回营，点击角色可查看营地加成。","点击捏奥交谈。其余席位留给日后到来的先古之民。"][z]
	if v.resident!="":message=detail(v.resident)
	if z==2:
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
	elif z==3:
		var i=0
		for k in ANCIENTS:
			var x=720 if i==0 else (142 if i<5 else 1298)
			var y=449 if i==0 else 211+(i-1)%4*101
			person(k,Motion.UI+"map/ancients/ancient_node_"+ANCIENTS[k]+".tres",x,y,94 if i==0 else 72)
			i+=1
	if z<=1:
		hint=v.tx(message,665,641,750,42,16,v.GOLD,1,true)
		return
	v.panel(183,588,1074,44,"07121ed6","91714db8",13)
	hint=v.tx(message,196,588,1048,44,18,v.GOLD,1)
func detail(k):
	if k=="营火":return "旅人营火 · 点击拜访营地居民"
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
	if i==5:
		if is_instance_valid(hint):hint.text="修复台  ·  用 1 矿石修满一张出战牌或仓库牌的耐久。"
		return
	if is_instance_valid(hint):hint.text=v.g.world.benches[i][0]+"   ·   "+v.g.world.benches[i][1]+"     /     工作台等级 "+str(v.s.bench[i])
