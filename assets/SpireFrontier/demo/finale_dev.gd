extends RefCounted

# Only a disposable session may opt in. A bare --sf-fight never enables it.
const F=preload("res://SpireFrontier/demo/finale.gd")
const Actor=preload("res://SpireFrontier/demo/finale_actor.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
const HEALTH=220
const DECK=[
	"DemonForm:3+","Footwork:3+","Barricade:3+","TwinStrike:3+","SwordBoomerang:1+",
	"DaggerSpray:1+","PommelStrike:2+","Backflip:1+","ShrugItOff:1+","Impervious:2+",
	"WayfarerElixir:2~i+","WayfarerElixir:2~i+","CrushingSweep:2~i+","TwinStrike:1+",
	"ShrugItOff:1+","LegSweep:1+","Backflip:1+","Adrenaline:1+"]
const EQUIPMENT=[
	"anchor:3","vajra:3","oddly_smooth_stone:3","bag_of_preparation:1","bag_of_marbles:2",
	"lantern:1","strawberry:1","seed_heart:2","bark_gate:2","bone_horn:2"]
var v
var developer=OS.get_cmdline_args().has("--sf-finale-dev")
var pending=developer
var menu=false
var first=true
var selection=0
var message=""
var preview
var model
var title
var place
var clue

func _init(view):v=view
func active():return developer

static func requested(args):
	for arg in args:
		if arg.begins_with("--sf-fight="):
			var str_id=arg.trim_prefix("--sf-fight=")
			if str_id.is_valid_int() and int(str_id)>=0 and int(str_id)<=16:return int(str_id)
	return -1

func begin():
	if not active() or v.inside_engine or v.net.live or v.net.running:return
	if v.can_open.is_valid() and not v.can_open.call():
		pending=true
		return
	pending=false
	v.opened=true
	v.launcher.hide()
	v.tab=""
	v.start_error=""
	v.engine_queued=false
	v.finale.mode=""
	menu=true
	if first:
		first=false
		var direct=requested(OS.get_cmdline_args())
		if direct>=0 and not v.fatal and v.g.native_engine:
			choose(direct,true)
			return
	v.render()

static func outfit(g,i):
	g.fresh()
	var s=g.s
	s.quest="done"
	s.lv=42
	s.armor=8
	s.crew.append_array(["铁甲战士","静默猎手","药师·芦苇","坦克斯","故障机器人"])
	s.rep["坦克斯"]=g.Chronicle.XP[20]
	s.deck=DECK.duplicate()
	s.relics=EQUIPMENT.duplicate()
	s.potions=["blood_potion:3","energy_potion:3","block_potion:3","strength_potion:3"]
	s.fed=maxi(0,HEALTH-g.maxhp())
	s.map=F.MAPS[i%8] if i<16 else "ruins"
	s.finale.keys=F.MAPS.duplicate()
	s.finale.heard=true
	if i<8:
		s.finale.keys.erase(s.map)
		s.finale.lines[s.map]=g.world.maps[s.map].generator.biomes.map(func(z):return z.name)
	elif i==16:s.finale.gates=F.MAPS.duplicate()
	s.news=""

func choose(i,quick=false):
	if not active() or not menu or v.inside_engine or i<0 or i>16:return
	if not v.g.native_engine or v.fatal:return
	selection=i
	message=""
	menu=false
	v.finale.ending_done=false
	outfit(v.g,i)
	var blocked=v.g.launch_issue()
	if blocked:
		message=blocked
		begin()
		return
	print("[SpireFrontier] Finale trial ",i," · ",name_for(i))
	if i>=8:
		if quick:
			v.finale.at=i-8
			v.finale.launch()
		else:v.finale.enter(i-8)
		return
	if v.g.act("launch") and F.can_wild(v.g):
		if quick:v.act("hidden")
		else:v.finale.story(i)
		return
	message=v.g.reason if v.g.reason else "无法挑战隐藏首领。"
	begin()

func result(response):
	if not active():return
	var error=response.get("error","")
	if error:message=error
	elif response.get("retry",false):message="已退出本场试炼。"
	elif not v.g.settle(response):message="战斗结果与本次试炼不符，请重新选择首领。"
	else:
		message="你击败了%s，剩余%d点生命。"%[name_for(selection),response.hp] if response.win else "挑战失败。你可以重新挑战这名首领，也可以选择其他首领。"
		if (selection==16 or v.s.get("key_story","")!="") and response.win:
			v.render()
			return
	begin()

static func name_for(i):return "建筑师" if i==16 else F.GUARDS[i-8] if i>=8 else F.WILD[i]

func show_boss(i):
	if not menu or not is_instance_valid(preview):return
	if is_instance_valid(model):model.visible=i==16
	if i==16 and not is_instance_valid(model) and ClassDB.class_exists('SpineSprite'):
		model=Actor.native_figure()
		if model:
			v.book.add_child(model)
			model.position=Vector2(1160,491)
			model.scale=Vector2.ONE*.52
			Actor.loop_track(model.get_node("Visuals"))
	preview.visible=not (i==16 and is_instance_valid(model))
	preview.texture=Actor.portrait(i)
	preview.material=Actor.cutout(i)
	title.text=name_for(i)
	place.text="塔顶    /    第九扇门" if i==16 else v.g.world.maps[F.MAPS[i%8]].title+"    /    "+("隐藏首领" if i<8 else F.DOORS[i-8])
	clue.text="在剧情模式中击败该首领\n可获得门钥「"+F.KEYS[i]+"」。" if i<8 else v.finale.HINTS[i-8]

func pick_button(i,x,y,width,kind):
	var btn=v.button("%02d    %s"%[i,name_for(i)],x,y,width,50,choose.bind(i),kind,18)
	btn.name="FinaleTrial"+str(i)
	btn.mouse_entered.connect(show_boss.bind(i))
	btn.disabled=not v.g.native_engine

func browse_stories():
	menu=false
	v.finale.read_memory(7)

func draw():
	var block=ColorRect.new()
	block.color=Color("060b18")
	v.put(block,-3000,-3000,7440,6810)
	if v.fatal:
		push_warning("[SpireFrontier] Finale selector unavailable: "+v.fatal)
		v.tx(v.fatal,160,258,1120,148,24,v.RED,1,true)
		v.button("返回",620,501,200,55,v.close_game)
		return
	v.finale.scene(v.finale.SKY,"061023bc")
	v.tx("第九扇门",66,35,358,63,39,v.GOLD)
	v.tx("独立试炼每次都会重置卡组和装备，不会读取或修改你的角色档案。",67,95,1040,34,17,v.IVORY)
	v.button("查看门钥故事",969,51,200,46,browse_stories,3,17)
	v.button("返回主菜单",1203,51,173,46,v.close_game,5,17)
	v.panel(56,151,852,607,"091528e8","8a7658",16)
	v.tx("地  图",71,166,158,35,18,v.DIM,1)
	v.tx("隐藏首领",230,166,312,35,19,v.TEAL,1)
	v.tx("守门首领",558,166,320,35,19,"dfbaff",1)
	for i in 8:
		var y=211+i*59
		v.tx(v.g.world.maps[F.MAPS[i]].title,71,y,158,50,18,v.IVORY,1)
		pick_button(i,230,y,312,3)
		pick_button(i+8,558,y,320,4)
	v.tx("塔  顶",71,682,158,50,18,v.GOLD,1)
	pick_button(16,230,682,648,1)
	v.panel(935,151,450,607,"0d1424c9","8a7658",16)
	place=v.tx("",953,174,414,38,17,v.GOLD,1)
	preview=Motion.sprite(v.book,null,Vector2(1160,358),Vector2(407,278))
	title=v.tx("",947,503,426,52,25,v.IVORY,1)
	clue=v.tx("",974,557,372,68,17,v.TEAL,1,true)
	v.tx("42级游荡者    生命上限%d点"%HEALTH,955,645,410,35,18,v.GOLD,1)
	v.tx("%d张已升级的卡牌    ·    %d件遗物    ·    4瓶药水"%[DECK.size(),EQUIPMENT.size()],952,682,416,36,16,v.IVORY,1)
	show_boss(selection)
	if v.g.native_engine:
		var ready=0
		for node in v.book.get_children():
			if node is BaseButton and node.name.begins_with("FinaleTrial") and not node.disabled:ready+=1
		print("[SpireFrontier] Finale selector ready ",ready,"/17")
	var text=message if v.g.native_engine else "请使用独立游戏副本进入试炼。"
	if text:v.tx(text,62,763,1316,40,18,v.GOLD,1)
