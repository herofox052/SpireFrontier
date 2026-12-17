extends RefCounted
const Native=preload("res://SpireFrontier/demo/native.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
const ART="res://SpireFrontier/demo/art/"
const RELIC="res://images/relics/"
const ZONES=["铸造工坊","药草庭","旅人营火","先古圣所","月栖营地"]
const TASKS=["锻造胸甲   ·   修复卡牌   ·   制作遗物","酿制药水   ·   炼制精华   ·   拜访药师与巡林人","整备牌组   ·   制作与升级卡牌   ·   拜访旅人","拜访先古之民   ·   查阅居民名册"]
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
	if zone==4:zone=2
	var scene_path=["rest_site/glory_rest_site","rest_site/underdocks_rest_site","rest_site/overgrowth_rest_site","events/background_scenes/neow"][zone]
	if zone==3 and v.resident=="瓦库":
		var mural=Motion.sprite(v.book,v.texture("res://images/ancients/vakuu_angry.png"),Vector2(720,405),Vector2(1440,810))
		mural.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		return
	if zone==3 and v.resident=="兹拉提尔":scene_path="rest_site/underdocks_rest_site"
	if zone==3 and v.resident in ANCIENTS and ANCIENTS[v.resident] not in ["zlatir","vakuu"]:
		scene_path="events/background_scenes/"+ANCIENTS[v.resident]
	var bg=native.scene(scene_path)
	if bg:
		native.place(v.book,bg,0,0,1920,1080,.75)
		if scene_path.begins_with("rest_site/"):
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
	if z!=4:v.button("‹   营地总览",59,88,152,40,v.change_zone.bind(4),0,17)
	native.caption(ZONES[z],462,79,516,52,30,v.GOLD)
	v.ornament(720,141,320)
	match z:
		4:overview()
		0:
			station(0,"intimidating_helmet",300,355,180)
			prop("修复台","toolbox",720,391,161,v.go.bind("repair"),"修复卡牌     石材 ×1")
			station(2,"prismatic_gem",1140,355,171)
		1:
			station(3,"potion_belt",519,319,154)
			station(4,"cauldron",921,319,154)
			for i in 2:
				var k=["药师·芦苇","巡林人·萨因"][i]
				var x=217+i*1006
				var actor=Motion.sprite(v.book,v.texture(ART+["reed","sain"][i]+".svg"),Vector2(x,404),Vector2(174,220))
				if not v.s.crew.has(k):actor.modulate=Color(.71,.74,.81,.82)
				var hit=native.hit(k,x-82,294,164,218,select.bind(k))
				Motion.bind(hit,actor,1.068)
				hit.mouse_entered.connect(explain.bind(k))
				hit.mouse_exited.connect(reset)
				placard(k,x,518)
		2:travellers()
		3:shrine()
	if v.resident!="":message=detail(v.resident)
	hint=native.caption(message,163,604,1114,48,18,v.GOLD)
func overview():
	var points=[Vector2(226,405),Vector2(517,277),Vector2(923,277),Vector2(1214,405)]
	var symbols=["gnarled_hammer","cauldron","miniature_tent","tezcataras_candle"]
	for i in 4:
		var p=points[i]
		prop(ZONES[i],symbols[i],p.x,p.y,176 if i in [0,3] else 160,v.change_zone.bind(i),TASKS[i])
		native.caption(["锻造   修复   遗物","酿药   炼金","刻印   整备","先古   居民"][i],p.x-142,p.y+159,284,30,16,"ecd8b4")
func station(i,id,x,y,d):
	var bench=v.g.world.benches[i]
	prop(bench[0]+"   "+str(v.s.bench[i])+" 级",id,x,y,d,v.open_work.bind(i),bench[1])
func prop(title,id,x,y,d,action,info):
	var p=Vector2(x,y)
	var halo=GradientTexture2D.new()
	halo.gradient=Gradient.new()
	halo.gradient.colors=PackedColorArray([Color("fff5ccad"),Color("ffe38a00")])
	halo.fill=GradientTexture2D.FILL_RADIAL
	halo.fill_from=Vector2(.5,.5)
	halo.fill_to=Vector2(1,.5)
	var light=Motion.sprite(v.book,halo,p,Vector2(d*1.9,d*1.65))
	light.modulate=Color(["f4b27089","72faae80","ffcb799c","9bd5efa7","e4ba8380"][v.district])
	Motion.pulse(light,1.09)
	Motion.sprite(v.book,v.texture(ART+"plinth.svg"),p+Vector2(0,d*.40),Vector2(261,84))
	var icon=Motion.sprite(v.book,v.texture(RELIC+id+".png"),p,Vector2.ONE*d)
	var tween=icon.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_property(icon,"position:y",icon.position.y-5,1.6)
	tween.tween_property(icon,"position:y",icon.position.y,1.6)
	tween.custom_step(fmod(x*.02,3.2))
	var tile=native.hit(title,x-124,y-d*.57,248,d*1.16,action)
	var b=v.button(title,x-99,y+108,198,45,action,4,19)
	Motion.bind(tile,icon,1.115)
	for btn in [tile,b]:
		btn.mouse_entered.connect(say.bind(info))
		btn.mouse_exited.connect(reset)
func travellers():
	for i in HEROES.size():
		var id=FACES[i]
		var x=[158,328,493,720,947,1112,1282][i]
		var k=HEROES[i]
		var py=[416,313,405,289,388,320,416][i]
		var body=null
		if id!="" and ClassDB.class_exists("SpineSprite"):
			body=native.scene("rest_site/characters/"+id+"_rest_site")
		if body:
			native.hide_all(body,["ControlRoot"])
			native.place(v.book,body,x,py,0,0,.297 if i not in [4,5] else .258)
			body.scale.x*=1 if i<3 else -1
		else:
			var file=ART+"pilgrim.svg" if not id else "res://images/packed/character_select/char_select_"+id+".png"
			body=Motion.sprite(v.book,v.texture(file),Vector2(x,py-45),Vector2(141,157))
			if not id:Motion.pulse(body,1.026)
		if not v.s.crew.has(k):body.modulate=Color(.65,.69,.80,.77)
		var touch=native.hit("席位 "+k,x-76,py-123,152,192,select.bind(k))
		Motion.bind(touch,body,1.07)
		touch.mouse_entered.connect(explain.bind(k))
		touch.mouse_exited.connect(reset)
		placard(k,x,[520,400,487,322,508,359,519][i])
	v.button("刻印台   "+str(v.s.bench[1])+" 级",632,556,176,39,v.open_work.bind(1),4,17)
	var fire=native.hit("刻印台",657,422,126,129,v.open_work.bind(1))
	fire.mouse_entered.connect(say.bind(v.g.world.benches[1][1]))
	fire.mouse_exited.connect(reset)
func shrine():
	var i=0
	for k in ANCIENTS:
		var id=ANCIENTS[k]
		var x=720 if i==0 else (177 if i<5 else 1263)
		var y=492 if i==0 else 176+(i-1)%4*124
		var tile=Control.new()
		tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
		v.put(tile,x-72,y-45,144,90)
		tile.pivot_offset=Vector2(72,45)
		tile.clip_contents=true
		var path="res://images/ui/run_history/"+id+".png"
		if id=="zlatir":path=Motion.UI+"map/ancients/ancient_node_zlatir.tres"
		Motion.sprite(tile,v.texture(path),tile.pivot_offset,Vector2.ONE*88)
		var active=v.resident==k or (not v.resident and i==0)
		if not active:tile.modulate=Color(.88,.91,1)
		var btn=native.hit(k,x-72,y-45,144,90,select.bind(k))
		Motion.bind(btn,tile,1.09)
		btn.mouse_entered.connect(explain.bind(k))
		btn.mouse_exited.connect(reset)
		placard(k,x,y+37)
		i+=1
	if v.resident=="兹拉提尔":
		Motion.sprite(v.book,v.texture(Motion.UI+"map/ancients/ancient_node_zlatir.tres"),Vector2(720,293),Vector2.ONE*226)
func say(text):
	if is_instance_valid(hint):hint.text=text
func detail(k):
	if k in ANCIENTS and k!="捏奥":return k+"   ·   尚未现身"
	if not v.s.crew.has(k):return k+"   ·   尚未回营"
	var data=v.g.world.npc[k]
	return k+"   「"+data[0]+"」    "+data[1]+(" +"+str(data[2]) if k!="捏奥" else "")
func select(k):
	v.resident=k
	if v.district==3:
		v.render()
		return
	message=detail(k)
	hint.text=message
	Motion.burst(v,v.field.get_local_mouse_position())
func explain(k):
	if is_instance_valid(hint):hint.text=detail(k)
func reset():
	if is_instance_valid(hint):hint.text=message
func placard(k,x,y):
	var b=v.button(k,x-74,y,148,35,select.bind(k),4 if v.resident==k or (v.s.crew.has(k) and (v.district!=3 or v.resident=="")) else 0,16)
	b.mouse_entered.connect(explain.bind(k))
	b.mouse_exited.connect(reset)
