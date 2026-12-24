extends RefCounted
# Disposable run, reached only by the dedicated command line switch.
# Avoid loading large backgrounds and sprites in a normal campaign.
var Scene
var SEA
var v
var developer=OS.get_cmdline_args().has("--sf-lantern-dev")
var checkpoint=0
var offset=0.
var counter
var speed_button
var stop_button
var last_screen=0
var mode=""
var pending=false
var stage
var key=""
var order=0
var phase=-1
var ships=0
var water=0
var msg=""
var win=false
var buttons=[]
var status_line
var pick

func _init(view):v=view
func begin():
	if v.inside_engine or not v.launch_engine.is_valid() or v.fatal!="":return
	if v.net.live or v.net.guest or v.net.hosting or v.net.running:return
	if v.can_open.is_valid() and not v.can_open.call():return
	if Scene==null:
		Scene=load("res://SpireFrontier/demo/lantern_stage.gd")
		SEA=load("res://SpireFrontier/demo/art/lantern/sea.png")
	pending=false
	mode="index" if developer else "intro"
	v.opened=true
	v.launcher.hide()
	v.render()

func leave():
	if mode=="duel":return
	mode=""
	v.opened=false
	v.book.hide()
	v.book.queue_free()
	v.book=v.field
	v.launcher.show()

func active():return developer or OS.get_cmdline_args().has("--sf-lantern")

func draw():
	var block=ColorRect.new()
	block.color=Color("020609")
	v.put(block,-3000,-3000,7440,6810)
	if mode=="index":
		menu()
	elif mode=="intro":
		stage=Scene.new()
		stage.font=v.font
		v.book.add_child(stage)
		print("[SpireFrontier] Lamp trial: ascent")
		pick=null
		stage.reached.connect(at_lamp.bind(stage))
		stage.finished.connect(intro_done.bind(stage))
		if developer:
			stage.seek(offset)
			timeline()
		v.button("跳过序幕   ›",1277,22,134,40,fight,3,16)
	elif mode=="result":
		var sea=TextureRect.new()
		sea.texture=SEA
		sea.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		sea.modulate=Color(.48,.58,.62)
		sea.mouse_filter=Control.MOUSE_FILTER_IGNORE
		v.put(sea,0,0,1440,810)
		v.tx("暗   港     /     沉   钟   之   门",260,191,920,40,21,v.GOLD,1)
		v.tx("万船归港" if win else "潮声未息",200,245,1040,98,62,v.IVORY,1)
		v.tx(msg,260,358,920,78,21,v.IVORY,1,true)
		v.button("重看序幕",395,522,190,56,segment.bind(0.),0,20)
		v.button("再战灯母",625,522,190,56,fight,1,20)
		v.button("选择环节" if developer else "返回主菜单",855,522,190,56,index if developer else leave,3,20)
		v.tx("独立试炼    ·    不结算远征收益",260,704,920,44,16,v.IVORY,1)

# The previous page stays alive until the end of this frame. Ignore its
# pending signals after a seek, replay or jump back to the selection page.
func intro_done(source):
	if mode=="intro" and source==stage:fight()

func at_lamp(source):
	if mode!="intro" or source!=stage:return
	if is_instance_valid(pick):
		pick.show()
		return
	print("[SpireFrontier] Lamp trial: awaiting spark")
	pick=v.button("点燃引航灯    空格",595,653,250,56,light,1,20)

func light():
	if mode!="intro" or not is_instance_valid(stage) or not stage.waiting:return
	if stage.paused:pause_clip()
	stage.ignite()
	print("[SpireFrontier] Lamp trial: lit")
	if is_instance_valid(pick):pick.hide()

func fight():
	if mode not in ["intro","result","index"]:return
	mode="duel"
	key=Crypto.new().generate_random_bytes(12).hex_encode()
	var request=v.g.tide_request(key)
	request.encounter="SfLampFight"
	if developer:request.checkpoint=checkpoint
	request.map="underdocks"
	request.hp=76
	request.max=76
	v.inside_engine=true
	v.book.hide()
	v.book.queue_free()
	v.book=Control.new()
	v.book.size=v.V
	v.book.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.field.add_child(v.book)
	stage=Scene.new()
	stage.battle=true
	stage.font=v.font
	v.book.add_child(stage)
	if developer:
		v.button("选段    F6",19,96,129,38,index,3,15)
		v.button("截图    F9",19,141,129,38,mark,3,15)
		if checkpoint>=3:stage.swallow=3.
	phase=-1
	v.launch_engine.call(JSON.stringify(request))

func mount(screen):
	stage.process_mode=Node.PROCESS_MODE_PAUSABLE
	stage.reparent(screen,false)
	stage.scale=screen.size/v.V

func result(r):
	if developer and (r.get("lampMenu",false) or r.get("retry",false)):
		mode="index"
		buttons.clear()
		v.render()
		return
	win=r.get("key")==key and r.get("win",false)
	msg="船钟一一应答。最后一艘船，终于靠岸了。   剩余生命  %d" % r.hp if win else "一盏引航灯漂回了岸边。"
	if r.get("retry",false):msg="已离开试炼。下次将从海面开始。"
	if r.get("error","")!="":msg=r.error
	mode="result"
	buttons.clear()
	v.render()

# Only the native monster's turn consumes an order. No damage from a UI callback.
func board(p,count,n):
	if mode!="duel":return
	phase=p
	ships=count
	water=n if p==3 else 0
	stage.level=water
	stage.fleet=ships
	var last=order
	order=0
	if phase==1:stage.sail(last==1)
	if phase==0:stage.approach=true
	for b in buttons:
		b.hide()
		b.queue_free()
	buttons.clear()
	var opts=[]
	var heading=""
	match phase:
		0:
			heading="引航  %d / 2     ·     结束回合时领航"%(n+1)
			opts=["留灯   回复 8 · 迎巨浪","投灯   撞击 12 · 引亡魂"]
		1:heading="沉钟  %d / 3    ·    "%n+("船已入腹   火炮 × %d     亡魂将至"%ships if last==1 else "补给已上岸     巨浪将至")
		2:heading="第三声钟响    ·    打出一张牌或结束回合，灯母将吞下港口"
		3:
			heading="重压前执行    ·    水位 %d / 3    ·    满潮叠加潮湿    ·    火炮 × %d"%[water,ships]
			opts=["蓄潮","齐射   24","开鳃   −2","倒鸣   %d"%(42+12*ships)]
	var w=580 if phase==3 else 504
	var box=v.panel(720-w*.5,82,w,86 if opts else 39,"071420eb","9f855b",8)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	buttons.append(box)
	status_line=v.tx(heading,720-w*.5,83,w,36,17,v.GOLD,1)
	buttons.append(status_line)
	for i in opts.size():
		var bw=(w-16.)/opts.size()
		var b=v.button(opts[i],728-w*.5+i*bw,120,bw-5,40,choose.bind(i),0,16)
		b.disabled=phase==3 and ((i==1 and ships<1) or (i==2 and water==0) or (i==3 and water<3))
		b.tooltip_text=(["恢复 8 点生命。下回合承受 12 点水属性攻击。","撞击灯母，留下 1 门火炮。下回合承受 4 × 3 点暗属性攻击。"] if phase==0 else ["静待水位上升。","消耗 1 门火炮，造成 24 点伤害。","结算涨潮前，降低 2 级水位。","水位满时排空腹海，造成 42 点伤害。每门剩余火炮再加 12 点，消耗所有火炮。"])[i]
		buttons.append(b)
	choose(0)

func choose(i):
	if phase not in [0,3] or i<0 or i+2>=buttons.size() or buttons[i+2].disabled:return
	order=i
	for j in range(2,buttons.size()):
		var b=buttons[j]
		v.Motion.skin(b,1 if j==2+i else 3)
		b.modulate=Color("ffdc8d") if j==2+i else (Color("647580") if b.disabled else Color.WHITE)
		b.text=("◆ " if j==2+i else "")+b.text.trim_prefix("◆ ")

func read_order():
	for b in buttons:
		if b is Button:b.disabled=true
	stage.blast(order if phase==3 else -1)
	return order

func swallow():
	for b in buttons:b.hide()
	stage.gulp()
	var jaws=Scene.new()
	jaws.battle=true
	jaws.process_mode=Node.PROCESS_MODE_PAUSABLE
	jaws.teeth_only=true
	jaws.swallow=0.
	v.book.add_child(jaws)

const CLIPS=[0.,3.,8.67,11.,15.85]
const TITLES=["远港","登塔","点灯","第二盏灯","灯母现身"]
const FIGHTS=["第一次引航","第二次引航","第三声钟","腹海齐射","满潮倒鸣"]
const CAPTURES="user://lamp-shots"

func menu():
	print("[SpireFrontier] Lamp developer: ready")
	var sea=TextureRect.new()
	sea.texture=SEA
	sea.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sea.modulate=Color(.7,.82,.91)
	sea.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(sea,0,0,1440,810)
	var fish=TextureRect.new()
	fish.texture=Scene.MAW
	fish.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	fish.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(fish,39,179,666,444)
	v.tx("暗   港     /     沉 钟 之 门",82,56,520,36,20,v.GOLD)
	v.tx("万船灯母",80,90,630,73,53,v.IVORY)
	v.panel(708,67,661,668,"061423ed","a68858",17)
	v.tx("开发者模式",755,99,310,53,31,v.IVORY)
	v.tx("独立试炼    ·    单人",1067,108,253,40,17,v.GOLD,2)
	v.tx("过场选段",757,178,232,39,20,v.GOLD)
	v.tx("原版战斗",1049,178,236,39,20,v.GOLD)
	for i in 5:
		var sec=CLIPS[i]
		v.button("0%d   %s"%[i+1,TITLES[i]],757,230+i*61,267,49,segment.bind(sec),1 if i==0 else 0,18)
		v.button("%02d   %s"%[i+6,FIGHTS[i]],1048,230+i*61,270,49,encounter.bind(i),0 if i<3 else 3,18)
	v.tx("战斗选段使用初始牌组。跳过的船只按投灯处理。",757,540,565,40,16,v.IVORY)
	v.tx("F6 返回选段     F9 保存画面     空格点灯",757,578,565,34,16,v.IVORY)
	v.tx("截图目录",757,620,110,32,16,v.GOLD)
	var path=LineEdit.new()
	path.name="CapturePath"
	path.text=ProjectSettings.globalize_path(CAPTURES)
	path.editable=false
	path.select_all_on_focus=true
	path.tooltip_text=path.text
	path.add_theme_font_override("font",v.font)
	path.add_theme_font_size_override("font_size",15)
	v.put(path,757,657,345,42)
	v.button("返回主菜单",1120,654,198,48,leave,3,17)
	v.button("从头体验    ›",81,658,259,60,segment.bind(0.),1,22)

func segment(sec):
	if v.inside_engine:return
	offset=sec
	checkpoint=0
	mode="intro"
	v.render()

func encounter(i):
	if mode!="index":return
	checkpoint=i
	fight()

func index():
	if not developer:return
	if v.inside_engine:
		if phase<0 or not is_instance_valid(stage) or (stage.swallow>=0 and stage.swallow<2.06):
			toast("换景结束后可以返回")
			return
		if not v.leave_lamp.is_valid() or not v.leave_lamp.call():toast("请在玩家出牌时返回")
		return
	mode="index"
	v.render()

func timeline():
	counter=v.tx("",43,755,205,48,17,v.GOLD)
	v.button("‹  1 秒",264,764,98,36,step.bind(-1.),3,15)
	stop_button=v.button("暂停   P",374,764,120,36,pause_clip,0,15)
	v.button("1 秒  ›",506,764,98,36,step.bind(1.),3,15)
	speed_button=v.button("1.0 ×",619,764,105,36,rate,3,16)
	v.button("重播本段",745,764,137,36,segment.bind(offset),3,16)
	v.button("选段  F6",1115,764,130,36,index,3,15)
	v.button("截图  F9",1255,764,130,36,mark,3,15)

func tick():
	if developer and mode=="intro" and is_instance_valid(counter) and is_instance_valid(stage):
		counter.text="%05.2f s    %s"%[stage.t,clip_name()]
func clip_name():
	if mode=="intro":
		for i in range(4,-1,-1):
			if stage.t>=CLIPS[i]:return TITLES[i]
	if mode=="duel":
		match phase:
			0:return "引航"
			1:return "巨浪与亡魂"
			2:return "吞港"
			3:return "腹海水位%d"%water
	return "选段" if mode=="index" else "落幕"

func step(dt):
	if mode!="intro":return
	stage.seek(stage.t+dt)
	if is_instance_valid(pick):pick.hide()
	tick()
func rate():
	stage.rate=.5 if stage.rate==1. else (.25 if stage.rate==.5 else 1.)
	speed_button.text=str(stage.rate)+" ×"
func pause_clip():
	stage.paused=not stage.paused
	stop_button.text="继续   P" if stage.paused else "暂停   P"

func keys(e):
	if not e is InputEventKey or not e.pressed or e.echo:return false
	match e.keycode:
		KEY_F6:index()
		KEY_F9:mark()
		_:
			if mode!="intro":return false
			match e.keycode:
				KEY_P:pause_clip()
				KEY_LEFT:step(-.041667 if stage.paused else -1.)
				KEY_RIGHT:step(.041667 if stage.paused else 1.)
				KEY_ESCAPE:index()
				_:return false
	return true

func mark():
	if last_screen>0 and Time.get_ticks_msec()-last_screen<400:return
	last_screen=Time.get_ticks_msec()
	var stamp=Time.get_datetime_string_from_system().replace(":","-")
	var moment="%05.2fs"%stage.t if mode=="intro" else "入口%02d"%(checkpoint+6)
	var fname="%s-%s-%s-%03d.png"%[stamp,clip_name(),moment,last_screen%1000]
	DirAccess.make_dir_recursive_absolute(CAPTURES)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(v) or not is_instance_valid(v.book) or mode=="":return
	var img=v.get_viewport().get_texture().get_image()
	var ok=img!=null and img.save_png(CAPTURES.path_join(fname))==OK
	toast("截图已保存    "+fname if ok else "保存失败，请检查截图目录")

func toast(text):
	var label=v.tx(text,277,695,886,52,18,v.GOLD,1)
	label.add_theme_color_override("font_outline_color",Color("050b16"))
	label.add_theme_constant_override("outline_size",7)
	var tw=label.create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(label,"modulate:a",0.,.3)
	tw.tween_callback(label.queue_free)
