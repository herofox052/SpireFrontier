extends RefCounted
const F=preload("res://SpireFrontier/demo/finale.gd")
const Motion=preload("res://SpireFrontier/demo/motion.gd")
const Actor=preload("res://SpireFrontier/demo/finale_actor.gd")
const Stage=preload("res://SpireFrontier/demo/lantern_stage.gd")
const Threshold=preload("res://SpireFrontier/demo/threshold.gd")
const PROMPTS=["沿着拖痕走向巨树","点亮灯塔","查看棺盖上的遗物","回应救援信号","拉动王座上的金线","抬头望向太阳","递交停机栓","把手放在门上","走到建筑师的桌前"]
const GateArt=preload("res://SpireFrontier/demo/door_art.gd")
const Door=preload("res://SpireFrontier/demo/ninth_door.gd")
const SKY=preload("res://SpireFrontier/demo/art/finale/summit.png")
const ROMAN=["I","II","III","IV","V","VI","VII","VIII","IX"]
# The ledger and the trial menu use the same records as the campaign.
const HISTORY=[
	"林心渡口的水下倒映着一座更古老的森林。鹿蹄印消失在水中，一头用兽骨拼成的巨鹿抬起头。左角的藤巢里，树人正挣扎着往外爬。右角的毒囊已被风吹得鼓了起来。",
	"你解开水下的缆绳，整座暗港随之偏转了一寸。泉水开始倒灌。闸门、沉船和白骨珊瑚正一起滑向海眼，留给你的时间只够救下一样。",
	"你把耳朵贴在地上。修道院的丧钟渐渐和脚下的心跳合在了一起。接着，整座城站了起来。一具巨尸正扛着诡城和修道院走向渡口。",
	"望乡号的星图上又出现了先子星。储君认得每一座城，却找不到一条能从王宫走回家的路。舰队丢失了母星坐标，只好用全体船员的记忆重建故乡。这是第七千次。",
	"你敲了敲甬道的墙壁，地下所有蛙鸣同时停止，整条甬道蜷缩起来。两只茧从头顶垂下。王庭深处，一枚巨卵正在等着吸收茧里的器官。",
	"你站到自己影子的另一端。太阳从脚下升起，一座倒悬的城沿天际线走来。沙漏翻转，城墙沉入绿洲，水里的倒影却把镜炮对准了你。",
	"你交出一张空白订单，停产的车间又传出了锤声。传送带送来一副空骨架。生产线正在制造当初造出它的那台机器。",
	"万卷法庭的第一份赐福记录上有八道签名，受赐者的名字却被反复涂改，已经看不清了。很久以前，一位旅人在塔里濒死。八位先古之民先后救过他，每一位都以为自己是第一个。"]
const GIFTS="涅奥给了他新的生命。达弗给他一条走不完的路。诺奴佩普让他不再匮乏。欧洛巴斯使他能看清一切。佩尔修补他的身体。坦克斯给他战胜敌人的力量。特兹塔卡拉为他留下一炉永不熄灭的火。瓦库拿走了他的恐惧。"
const VERSES=[
	"猎人跪在树下，六只猎物的头颅挂在树冠上。第七只钩子还空着，上面挂着一小块从你斗篷上撕下的布。",
	"沉船还在跟着灯火进港。你往灯塔上爬了一层，潮水也跟着涨了一层。",
	"亡者抬着一口棺材经过。你从没钉好的棺盖下看见了自己的脸。队伍里还有一个活人，心跳和你完全一样。",
	"一头星海巨兽听见了望乡号的求救。它沿途收集断舰，搭起能容纳整支舰队的船坞。还没抵达先子星，建筑师就截住了它。",
	"女王的旧壳一层套着一层。你顺着金线往里看，一只白蛾正拼命扯动线头，想让你把它放出去。",
	"三位刀客站在落日下，伤疤的位置一模一样。建筑师把同一个人出刀前、出刀时和收刀后的模样都留在了这里。",
	"这座塔能自行寻找落脚的地方，在那里造出一批新的怪物。建筑师放弃了这份设计，工厂却一直在等人来验收。",
	"营火旁坐着另一个你。他穿着和你一样的斗篷，手里拿着你的牌。你翻了翻，带有归火的牌一张也不在。",
	"你走完的八张地图都摊在桌上。建筑师从星界坟场的图纸上取下一颗星，用它点亮了桌边的灯。"]
const HINTS=[
	"把攻击牌拖到猎旗上，就能让箭雨转向猎物。留下的首级越多，反击树心时伤害越高。",
	"引导船只靠岸可以回复生命。让船只撞击灯母可以积攒舰炮，等水位涨满再敲响倒钟。",
	"用格挡阻止敌人钉牢棺盖。拔钉会放出怨魂，带着巨人心瓣可以替换棺中死者。",
	"恢复三条救援指令后，可以拆掉门框救出舰船。直接击败守门者也能通关。",
	"剪断旧壳的牵线，削弱女王的攻击。王蛹出现后，可以救出白蛾。",
	"攻击手腕可以减少下一轮的斩击次数。攻击刀背可以让斩日者砍伤自己。",
	"破坏机器的三个模块，让它无法通过验收。也可以直接击败守门者。",
	"他会复制你牌组中没有归火的牌。除了自己的招式，他每轮还会抽 5 张牌，用 5 点能量出牌。",
	"建筑师会用图纸改变战斗规则。击败本体后，溢出的伤害会传给执笔之手。"]
var v
var mode=""
var at=0
var stage
var door
var point
var ending_done=false
var returning=false
const KEY_NOTES=[
	"断口长出新芽，根须却伸向天空。",
	"只有浸没在水里，这枚钟舌才会响。",
	"一枚早已石化，却偶尔还会跳动的心瓣。",
	"坐标背面有一条望乡号从未收到的回信。",
	"琥珀中有一副与你相同的轮廓。",
	"一截能在烈日下握住的阴凉。",
	"这根停机栓出厂时就被磨掉了编号。",
	"八位先古之民都记得自己赐予了他什么。没有一位记得他的名字。"]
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
		var b=v.button("加入同伴的战斗" if ally else "挑战"+F.WILD[i],683,741,380,45,v.act.bind("hidden") if ally else story.bind(i),1,18)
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
	if mode in ["farewell","memory"]:
		close_memory()
		return
	if mode=="story":
		mode=""
		if v.finale_dev.active():v.finale_dev.begin()
		else:v.render()
		return
	if mode=="notice":
		acknowledge()
		return
	if mode=="congrats":
		resume_camp()
		return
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
		elif mode in ["congrats","notice","farewell","memory"]:
			if e.keycode in [KEY_ENTER,KEY_SPACE,KEY_ESCAPE]:back()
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
	if mode=="memory" and (v.finale_dev.active() or s.stage in ["map","camp"] and not s.has("assist")):
		memory()
		return true
	if s.stage=="map" and not s.has("assist") and s.get("key_story","")==s.map and s.map in s.finale.keys:
		at=F.MAPS.find(s.map)
		mode="farewell"
		memory()
		return true
	if mode in ["farewell","memory"]:mode=""
	if s.stage!="report":ending_done=false
	if s.has("assist") or s.stage not in ["camp","report","map"] or (s.stage=="map" and mode not in ["hall","story","notice"] and s.finale.get("notice")!=s.map):
		mode=""
		return false
	if s.stage=="map" and s.finale.get("notice")==s.map and mode=="":
		at=F.MAPS.find(s.map)
		mode="notice"
	if s.stage=="camp" and s.finale.keys and not s.finale.heard:mode="hear"
	if s.stage=="camp" and returning and s.finale.won:
		returning=false
		v.district=3
		mode="congrats"
	if s.stage=="report":
		mode="ending" if not ending_done and s.finale.won and s.report.begins_with("第九扇门") else ""
	if mode=="":return false
	if mode=="story":introduction()
	elif mode=="notice":unlocked()
	elif mode=="congrats":congratulate()
	elif mode=="climb":climb()
	elif mode=="hear":hearing()
	elif mode=="ending":end_screen()
	elif mode=="preview":preview()
	else:hall()
	return true
func read_memory(i):
	if i<0 or i>=8:return
	if not v.finale_dev.active() and F.MAPS[i] not in v.s.finale.keys:return
	at=i
	mode="memory"
	v.render()

func close_memory():
	var pending=mode=="farewell"
	if v.finale_dev.active():
		v.finale_dev.begin()
	elif pending:
		mode=""
		v.act("read_key_story")
	else:
		mode="hall"
		v.render()

func memory():
	var trial=v.finale_dev.active()
	scene(SKY if at==7 else load(Threshold.DIR+Threshold.PLATES[at]+".png"),"060b1caa")
	var portrait=Motion.sprite(v.book,Actor.portrait(at),Vector2(341,399),Vector2(602,546))
	portrait.material=Actor.cutout(at)
	portrait.modulate.a=.83
	Motion.appear(portrait,0.,10)
	v.panel(673,89,688,632,"0b1626f8","b7985d",17).name="KeyMemory"
	v.tx(v.g.world.maps[F.MAPS[at]].title+"    /    "+F.WILD[at],717,120,596,38,18,v.TEAL)
	v.tx(F.KEYS[at],716,158,606,59,33,v.GOLD)
	v.ornament(1017,227,574)
	if at==7:
		v.tx("泉水退去。他用最后一只属于人类的手，把斗篷叠好，放在岸边。",717,242,592,96,21,v.IVORY,0,true)
		v.tx("最幸运的人",718,348,572,34,18,v.GOLD)
		v.tx("「能不能替我问问他们……」\n「第一次见到我的时候，我长什么样？」",715,392,606,97,23,"fff0d3",0,true).name="FarewellWords"
		v.tx(KEY_NOTES[7],717,506,597,91,19,v.TEAL,0,true)
	elif at==3:
		v.tx("星核熄灭，残存的航迹在尖塔前中断了。"+KEY_NOTES[3],717,242,592,96,21,v.IVORY,0,true)
		v.tx("救援单位",718,348,572,34,18,v.GOLD)
		v.tx("「望乡号，这里是救援单位。请报告生还者人数。」\n\n　……\n\n「未收到答复。将按满员准备接引。」",715,385,607,186,21,"fff0d3",0,true).name="FarewellWords"
	else:
		v.tx(HISTORY[at],717,256,585,168,21,v.IVORY,0,true)
		v.tx(KEY_NOTES[at],717,444,595,124,22,v.TEAL,0,true)
	if trial or mode=="memory":
		var owned=range(8).filter(func(j):return trial or F.MAPS[j] in v.s.finale.keys)
		if owned.size()>1:
			var pos=owned.find(at)
			v.button("上一件",712,621,131,51,read_memory.bind(owned[pos-1]),0,17)
			v.button("下一件",1188,621,131,51,read_memory.bind(owned[(pos+1)%owned.size()]),0,17)
	v.button("返回选关" if trial else "返回地图" if mode=="farewell" else "返回门钥界面",865,621,302,51,close_memory,1,19).name="CloseMemory"

func story(i):
	at=i
	mode="story"
	v.render()

func introduction():
	var id=F.MAPS[at]
	var area=v.g.world.maps[id].title
	scene(SKY if at==7 else load(Threshold.DIR+Threshold.PLATES[at]+".png"),"060b1ca8")
	var portrait=Motion.sprite(v.book,Actor.portrait(at),Vector2(350,415),Vector2(620,552))
	portrait.material=Actor.cutout(at)
	Motion.appear(portrait,0.,14)
	var y=612
	if at==7:
		v.panel(661,49,715,712,"0b1626f7","b7985d",17).name="HiddenStory"
		v.tx(area+"   /   隐藏首领   ·   第一份赐福记录",700,69,637,33,18,v.TEAL)
		v.tx(F.WILD[at],698,105,637,55,34,v.GOLD)
		v.ornament(1018,168,630)
		v.tx(HISTORY[at],700,182,637,100,19,v.IVORY,0,true)
		v.tx(GIFTS,700,285,637,116,18,"d2dfed",0,true)
		v.tx("后来，他再也找不到一件可以证明自己原来是谁的东西。",700,405,637,48,20,v.GOLD,0,true)
		v.tx("鲸歌泉眼里，一个背包客背对你坐着，向八尊石像轮流道谢。他站起身，斗篷下的身体却一直没有尽头。水面先后浮出八种不同的倒影，岸上却只有一道影子。",700,460,637,106,19,v.IVORY,0,true)
		y=665
	else:
		v.panel(692,102,672,606,"0b1626f7","b7985d",17).name="HiddenStory"
		v.tx(area+"   /   隐藏首领",738,133,558,38,19,v.TEAL)
		v.tx(F.WILD[at],736,177,584,62,34,v.GOLD)
		v.ornament(1024,247,560)
		v.tx(HISTORY[at],738,258,576,193,21,v.IVORY,0,true)
		v.tx("你在起点发现了通往它的入口。",738,451,573,55,19,"d2dfed")
	v.tx("首次击败可获得门钥「"+F.KEYS[at]+"」，阵亡时不会丢失。",738,y-96,574,76,18,v.TEAL,0,true)
	v.button("返回选关" if v.finale_dev.active() else "返回地图",738,y,156,53,back,0,17)
	v.button(F.ENTRIES[at]+"，开始战斗",907,y,408,53,fight_hidden,1,18)

func fight_hidden():
	if mode!="story":return
	mode=""
	v.act("hidden")

func unlocked():
	scene(v.texture(v.Camp.path(3,v.s.crew)),"08132780")
	var art=Motion.sprite(v.book,Actor.portrait(at),Vector2(382,405),Vector2(576,492))
	art.material=Actor.cutout(at)
	v.panel(694,173,656,463,"0a1625f8","b99c69",17).name="TraceUnlocked"
	v.tx("已发现隐藏首领   ·   "+F.WILD[at],729,195,578,49,23,v.GOLD)
	v.diary.quote("捏奥","你找到的线索都指向起点。那里还有一条路，走到尽头，你就能见到"+F.WILD[at]+"。",731,265,580,144)
	v.tx("下一步",737,426,133,35,17,v.TEAL)
	v.tx("回到出发点选择挑战，或先安全撤离。线索永久保留，下次远征也可以挑战。",736,461,570,67,18,v.IVORY,0,true)
	v.button("返回地图",911,557,213,49,acknowledge,1,20)

func acknowledge():
	mode=""
	v.act("read_trace")

func hearing():
	scene(v.texture(v.Camp.path(3,v.s.crew)),"08132781")
	Motion.sprite(v.book,v.Camp.new(v).ancient_art("neow"),Vector2(373,449),Vector2(709,524))
	v.panel(693,149,654,507,"0c182bf7","bea163",20)
	v.tx("终章委托   ·   第九扇门",735,169,558,55,25,v.GOLD)
	v.diary.quote("捏奥","我送你去找人的时候，你有没有想过，为什么每条回来的路，都通向我这里？」\n「那条路原本有另一头。",734,239,570,161)
	v.tx("任务目标    ·    已获得门钥「%s」"%F.KEYS[F.MAPS.find(v.s.finale.keys[0])],740,415,530,35,17,v.TEAL)
	v.tx("击败八张地图的隐藏首领，集齐八件门钥。回到先古圣所，挑战八位守门首领，就能登上塔顶。",740,450,547,89,19,v.IVORY,0,true)
	v.button("接下委托",748,561,538,54,accept,1,20)

func congratulate():
	scene(v.texture(v.Camp.path(3,v.s.crew)),"060e1d92")
	v.panel(309,196,822,419,"0b1827fc","d2ac66",19).name="FinaleCongratulations"
	v.tx("第九扇门   ·   终章完成",365,231,710,55,30,v.GOLD,1)
	v.ornament(720,306,672)
	v.tx("恭喜完成《"+v.g.MOD_TITLE+"》，接下来您可以自由重复体验终章的战斗以及每张地图的内容。",397,321,646,111,24,v.IVORY,1,true)
	v.tx("八道门全部保留。随时可以从先古圣所返回塔顶。",368,443,704,43,18,v.TEAL,1)
	v.button("返回先古圣所",560,518,320,56,resume_camp,1,21)

func resume_camp():
	mode=""
	v.district=3
	v.render()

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
		v.tx(line,x+103,y+40,174,44 if held else 65,15 if done else 16,v.TEAL if held else v.IVORY,0,true)
		if held:v.button("查看门钥故事",x+103,y+86,153,30,read_memory.bind(i),3,15)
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
	if i>=0 and i<=8:
		if v.net.guest:return
		if v.net.hosting and not v.net.start_intro(i):
			v.render()
			return
		sharing=v.net.hosting
		mode="climb"
		v.render()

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
	else:
		returning=true
		v.act("camp")
