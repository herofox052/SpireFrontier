extends RefCounted
const F=preload("res://SpireFrontier/demo/finale.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
const Actor=preload("res://SpireFrontier/demo/finale_actor.gd")
const Stage=preload("res://SpireFrontier/demo/lantern_stage.gd")
const Threshold=preload("res://SpireFrontier/demo/threshold.gd")
const PROMPTS=["沿着拖痕走向巨树","点亮灯塔","查看棺盖上的遗物","回应救援信号","拉动王座上的金线","抬头望向太阳","递交停机栓","把手放在门上"]
const GateArt=preload("res://SpireFrontier/demo/door_art.gd")
const Door=preload("res://SpireFrontier/demo/ninth_door.gd")
const SKY=preload("res://SpireFrontier/demo/art/finale/summit.png")
const ROMAN=["I","II","III","IV","V","VI","VII","VIII","IX"]
const VERSES=[
	"林间没有一只鸟。每当你举起猎旗，树枝上就有一双死去的眼睛睁开。",
	"雾港的船队在等最后一盏灯。你往上爬了一层，潮水也跟着涨了一层。",
	"棺材里躺着你。送葬的队伍里，却有一颗心和你同时跳动。",
	"「望乡号，收到。我们已经……」\n回信被截断了。建筑师把一座门焊进了救援舰的腹舱。",
	"壳里又是一层壳。最深处，一只白蛾用尽全力，牵动了你指尖的金线。",
	"太阳还没升起，地上已经有了刀痕。他一刀斩向昨天，一刀留给明天。",
	"工厂曾造出一座会走的塔。建筑师在图纸背面写下了它最后的订单。验收自己。",
	"门后有人替你点了营火。他也穿着这件斗篷，也从涅奥的潮水中醒来。",
	"「我画下每一条路，给你留了八个入口。」\n他看了一眼你的行囊。「你还在找出口？」"]
const HINTS=[
	"把攻击牌拖到猎旗上，就能让箭雨转向猎物。留下的首级越多，反击树心时伤害越高。",
	"引导船只靠岸可以回复生命。让船只撞击灯母可以积攒舰炮，等水位涨满再敲响倒钟。",
	"用格挡阻止敌人钉牢棺盖。拔钉会放出怨魂，带着巨人心瓣可以替换棺中死者。",
	"恢复三条救援指令后，可以拆掉门框救出舰船。直接击败守门者也能通关。",
	"剪断旧壳的牵线，削弱女王的攻击。王蛹出现后，可以救出白蛾。",
	"攻击手腕可以减少下一轮的斩击次数。攻击刀背可以让斩日者砍伤自己。",
	"破坏机器的三个模块，让它无法通过验收。也可以直接击败守门者。",
	"留一张带有归火词条的牌，抹去对方准备模仿的招式。",
	"建筑师会用图纸改变战斗规则。击败本体后，溢出的伤害会传给执笔之手。"]
var v
var mode=""
var at=0
var stage
var door
var point
var ending_done=false
var following=false
var sharing=false
func _init(view):v=view
func active():return mode!=""
func known():
	var f=v.s.finale
	return not f.lines.is_empty() or not f.keys.is_empty()
func camp():
	if not v.g.native_engine or v.tutorial.step>=0 or v.g.Jobs.present(v.s,v.resident):return
	if v.district!=3 and (v.district!=4 or not known()):return
	var f=v.s.finale
	var txt="重返终章" if f.won else "选择终章关卡" if f.gates.size()==8 else "查看八道门   %d / 8"%f.gates.size() if f.keys.size()==8 else "查看门钥   %d / 8"%f.keys.size() if f.keys else "查看首领线索"
	var b=v.button(txt,628,83,241,44,open,1 if f.keys.size()==8 else 3,17)
	b.name="FinaleLedger"
	b.tooltip_text="前往先古圣所，查看各地首领留下的线索"
func field():
	if not v.g.native_engine or v.s.has("door"):return
	var i=F.MAPS.find(v.s.map)
	if i<0:return
	var ally=v.s.pos==0 and v.net.live and v.net.has_battle(0)
	if F.can_wild(v.g) or ally:
		var b=v.button("加入同伴的战斗" if ally else "挑战"+F.WILD[i],683,741,380,45,v.act.bind("hidden"),1,18)
		b.name="TraceBeyond"
		b.tooltip_text=F.ENTRIES[i]+"。击败隐藏首领后，即使阵亡也不会丢失门钥。"
	elif F.lines(v.g,i).size()>0 and v.s.map not in v.s.finale.keys:
		var n=F.lines(v.g,i).size()
		var all=F.total(v.g,i)
		var b=v.button("返回起点挑战隐藏首领" if n==all else "查看首领线索   %d / %d"%[n,all],856,744,218,43,open,3,16)
		b.tooltip_text="查看哪些群落的首领还没有被击败"
func open():
	at=maxi(0,F.MAPS.find(v.s.map))
	mode="hall"
	v.render()
func back():
	if mode=="preview":
		at=mini(7,at)
		mode="hall"
		v.render()
		return
	if mode=="climb":
		if following:return
		sharing=false
		v.net.cancel_intro()
		mode=""
		if v.finale_dev.active():v.finale_dev.begin()
		else:open()
		return
	mode=""
	v.render()
func keys(e):
	if not active() or not e is InputEventKey:return false
	if e.pressed and not e.echo:
		if mode=="ending":
			if e.keycode in [KEY_ENTER,KEY_SPACE] and is_instance_valid(door):door.finish()
		elif mode=="hear":
			if e.keycode in [KEY_ENTER,KEY_SPACE]:accept()
		elif e.keycode==KEY_ESCAPE:back()
		elif mode=="climb" and e.keycode in [KEY_ENTER,KEY_SPACE] and is_instance_valid(stage):ignite()
	return true
func scene(tex,dark):
	var bg=Motion.sprite(v.book,tex,v.V*.5,v.V)
	bg.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var shade=ColorRect.new()
	shade.color=Color(dark)
	v.put(shade,0,0,1440,810)
func draw():
	var s=v.s
	if s.stage!="report":ending_done=false
	if s.has("assist") or s.stage not in ["camp","report","map"] or (s.stage=="map" and mode!="hall"):
		mode=""
		return false
	if s.stage=="camp" and s.finale.keys and not s.finale.heard:mode="hear"
	if s.stage=="report":
		mode="ending" if not ending_done and s.finale.won and s.report.begins_with("第九扇门") else ""
	if mode=="":return false
	if mode=="climb":climb()
	elif mode=="hear":hearing()
	elif mode=="ending":end_screen()
	elif mode=="preview":preview()
	else:hall()
	return true
func hearing():
	scene(v.texture(v.Camp.path(3,v.s.crew)),"08132781")
	Motion.sprite(v.book,v.texture("res://SpireFrontier/demo/art/ancients/neow.png"),Vector2(373,449),Vector2(709,524))
	v.panel(693,205,654,405,"0c182bed","bea163",20)
	v.tx("涅奥",741,239,552,42,28,v.GOLD)
	v.tx("你带回了「%s」。我还以为，塔已经忘了它的名字。"%F.KEYS[F.MAPS.find(v.s.finale.keys[0])],741,306,549,82,23,v.IVORY,0,true)
	v.tx("每片土地都藏着一条通往这里的路。击败各地的群落首领，沿着刻痕回到出发的地方。八件门钥凑齐，我就送你去见画下这些路的人。",741,394,548,119,19,"d9dfdb",0,true)
	v.button("接下委托    ·    第九扇门",747,529,534,50,accept,1,20)
func accept():
	mode=""
	v.district=3
	v.act("hear_finale")
func hall():
	var f=v.s.finale
	var home=v.s.stage=="camp"
	scene(SKY,"070e23a8")
	v.tx("终章    ·    第九扇门",381,35,678,61,36,v.GOLD,1)
	v.tx("已获得 %d 把门钥      ·      已点亮 %d 扇门"%[f.keys.size(),f.gates.size()],414,99,612,34,19,v.IVORY,1)
	v.button("‹   返回"+("圣所" if v.district==3 else "营地") if home else "‹   返回地图",53,53,167,45,back,0,17)
	for i in 8:
		var id=F.MAPS[i]
		var x=989 if i>=4 else 51
		var y=164+(i%4)*141
		var done=id in f.gates
		var held=id in f.keys
		var name=v.g.world.maps[id].title
		var n=F.lines(v.g,i).size()
		var goal=F.total(v.g,i)
		var border="89e3d0" if done else "c79e5e" if held or at==i else "545570"
		v.panel(x,y,400,123,"0a1527f5",border,14)
		var icon=Motion.sprite(v.book,GateArt.portrait(i),Vector2(x+51,y+61),Vector2(79,107))
		if not held:icon.modulate=Color("818796")
		if done:icon.modulate=Color(1.12,1.22,1.16)
		v.tx(F.DOORS[i],x+103,y+12,147,32,21,v.GOLD if held else "ceced6")
		v.tx(name,x+239,y+12,142,32,16,"a9bfd6",2)
		var line="已点亮   ·   "+F.GUARDS[i] if done else F.KEYS[i] if held else "已击败 %d / %d 位群落首领"%[n,goal]
		v.tx(line,x+103,y+46,170,65,16,v.TEAL if held else v.IVORY,0,true)
		var label="再次挑战" if done else "查看关卡" if f.keys.size()==8 else "查看线索"
		v.button(label if home else "查看线索",x+279,y+55,102,42,pick.bind(i),1 if held and not done and home else 3,17)
	v.panel(479,440,482,264,"0d192bfa","b89664",16)
	var id=F.MAPS[at]
	var missing=[]
	for z in v.g.world.maps[id].generator.biomes:
		if z.name not in F.lines(v.g,at):missing.append(z.name)
	var found=id in f.keys or missing.is_empty()
	v.tx(F.WILD[at] if found else v.g.world.maps[id].title+"   ·   尚未收集全部线索",501,459,438,40,22,v.GOLD,1)
	var info="还需击败以下群落的首领\n"+"   ·   ".join(missing)
	if found:info="回到这张地图的出发点，挑战隐藏首领。\n"+F.ENTRIES[at]
	if id in f.keys:info="已获得门钥    ·    "+F.KEYS[at]+"\n"+("集齐其余门钥，打开圣所深处的通路。" if f.keys.size()<8 else "守门首领    ·    "+F.GUARDS[at])
	v.tx(info,510,504,420,108,18,v.IVORY,1,true)
	if f.gates.size()==8 and home:v.button("再次挑战建筑师" if f.won else "挑战建筑师",541,629,358,50,pick.bind(8),1,21)
	else:v.tx("首领线索和门钥可以跨远征保留" if f.keys.size()<8 else "点亮八扇门后即可挑战建筑师",495,629,449,42,16,v.TEAL,1)
	v.tx("你已击败建筑师。可以再次挑战任意关卡。" if f.won else "每张地图都有一位隐藏首领。击败当地所有群落首领后，回到出发点就能找到它。",310,734,820,43,19,v.IVORY,1)
func pick(i):
	at=i
	v.net.note=""
	if v.s.stage=="camp" and v.s.finale.keys.size()==8:mode="preview"
	v.render()
func preview():
	var i=at
	scene(SKY,"060b1cb0")
	var sprite=Motion.sprite(v.book,Actor.portrait(i+8),Vector2(366,432),Vector2(658,605))
	sprite.material=Actor.cutout(i+8)
	if i==8:
		var model=Actor.native_figure()
		if model:
			v.book.add_child(model)
			sprite.visible=false
			model.position=Vector2(381,704)
			model.scale=Vector2.ONE*1.1
			Actor.loop_track(model.get_node("Visuals"))
	v.panel(711,107,647,595,"0a1426f2","ae8a5e",18)
	v.tx(ROMAN[i]+"    /    "+(F.DOORS[i] if i<8 else "塔顶"),758,143,542,40,20,v.TEAL)
	v.tx(F.GUARDS[i] if i<8 else "建筑师",756,191,570,69,36,v.GOLD)
	v.tx(VERSES[i],759,278,526,127,22,v.IVORY,0,true)
	v.tx(HINTS[i],759,413,524,86,18,"c5e0ee",0,true)
	var issue=F.gate_issue(v.g,i)
	if v.net.guest:issue="请返回营地点击准备，等待队长选择关卡。"
	elif v.net.hosting and not v.net.can_start():issue="等待所有队友准备就绪。"
	if v.net.note!="":issue=v.net.note
	v.tx(issue if issue else "使用当前牌组和装备。挑战失败后保留装备，已用的药水不会返还。",758,513,536,69,16,"ffb097" if issue else v.TEAL,0,true)
	v.button("‹  返回选关",758,607,158,54,back,0,18)
	v.button("挑战"+(F.GUARDS[i] if i<8 else "建筑师"),937,607,371,54,enter.bind(i),1,20).disabled=v.net.guest or F.gate_issue(v.g,i)!="" or (v.net.hosting and not v.net.can_start())
func enter(i):
	at=i
	if i>=0 and i<8:
		if v.net.guest:return
		if v.net.hosting and not v.net.start_intro(i):
			v.render()
			return
		sharing=v.net.hosting
		mode="climb"
		v.render()
	else:launch()
func follow():
	# The party can be waiting at the gesture while another machine is
	# still loading the scene. Apply an early cue at the local pause.
	if sharing and v.net.intro<0:
		sharing=false
		mode="preview" if v.s.stage=="camp" else ""
		stage=null
	if v.net.guest and v.net.intro>=0 and v.s.stage=="camp":
		if not following or at!=v.net.intro:
			following=true
			at=v.net.intro
			mode="climb"
			v.render()
		elif v.net.triggered and is_instance_valid(stage) and stage.waiting:ignite()
	elif following:
		following=false
		mode=""
		stage=null

func launch():
	if following:return
	sharing=false
	mode=""
	v.act("gate",str(at))
	if v.s.stage=="camp":
		v.net.cancel_intro()
		mode="preview"
		v.render()
func climb():
	point=null
	stage=Stage.new() if at==1 else Threshold.new()
	if at==1:stage.font=v.font
	else:
		stage.configure(v,at)
		if following:stage.last_gate=v.net.last_door
	v.book.add_child(stage)
	stage.reached.connect(light.bind(stage))
	stage.finished.connect(skip.bind(stage))
	if following:
		v.tx("队长正在选择",1160,43,223,42,18,v.IVORY,2)
	else:v.button("跳过过场",1218,43,166,42,skip.bind(stage),0,16)
	if v.finale_dev.active():
		v.button("返回选关",49,43,138,42,back,0,16)
		v.button("重播过场",202,43,138,42,replay,3,16)
func replay():
	if mode=="climb" and v.finale_dev.active():v.render()
func light(source):
	if stage!=source or mode!="climb":return
	if following:
		if v.net.triggered:ignite()
		else:point=v.tx("等待队长"+PROMPTS[at],305,704,830,49,22,v.GOLD,1)
		return
	point=v.button(PROMPTS[at],537,673 if at==1 else 702,366,61,ignite,1,24)
func ignite():
	if mode!="climb" or not is_instance_valid(stage) or not stage.waiting:return
	if following and not v.net.triggered:return
	if sharing:v.net.cue_intro()
	if is_instance_valid(point):point.hide()
	stage.ignite()
func skip(source):
	if not following and source==stage and mode=="climb":
		stage=null
		launch()
func end_screen():
	scene(SKY,"050e21a9")
	v.tx("第九扇门",425,28,590,74,37,v.GOLD,1)
	v.tx("地上只剩下一支笔。建筑师没有为这里画下出口。",233,104,974,48,21,v.IVORY,1)
	door=Door.new()
	v.put(door,500,154,440,499)
	door.opened.connect(exit_lit)
	point=v.button("拖动光点画出门框，或点击这里自动绘制",486,695,468,55,door.finish,3,19)
func exit_lit():
	point.hide()
	v.sfx("gain")
	v.button("安全撤离",597,688,246,63,extract,1,25)
func extract():
	mode=""
	ending_done=true
	if v.finale_dev.active():v.finale_dev.begin()
	else:v.act("camp")
