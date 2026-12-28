extends RefCounted
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const Seal=preload("res://SpireFrontier/demo/oath_seal.gd")
# The same words appear in the sanctuary and the journal. This story predates
# the numbered chapters, so it has its own save flag and no additional index.
const INTRO={
	"title":"寻找铁甲战士",
	"description":"游荡者在圣所醒来。密林里有个手持重剑的人，独自守着一堆迟迟不肯熄灭的火。",
	"prompt":"听，密林里的铠甲声又响了。铁甲军团早已覆灭，可那个战士还在替战友守夜。去强盗营地帮他击退劫掠者，带他回营吧。",
	"end":"他把剑靠在火边了。以前每次醒来，他都要先伸手去摸剑。谢谢你，游荡者。今晚终于有人能替他守一班了。",
	"xp":10,"card":"","relic":"","reward":{"essence":2}
}
const SUMMIT={
	"title":"第九扇门",
	"description":"门钥落进圣所的池水，水面映出八道拱门。捏奥抬起头，目光越过拱门，望向塔顶。",
	"prompt":"我送你去找人的时候，你有没有想过，为什么每条回来的路，都通向我这里？」\n「那条路原本有另一头。把八件门钥带回来，我指给你看。",
	"end":"水里又映出你了。以前你每次回来，我都得凑近了听，看看你还有没有心跳。今天隔着整座塔，我就听见你下楼的脚步声啦。"
}
const TABS=["主线","支线","普通委托","声望奖励"]
var v
var g
var s:
	get:return v.s
var section=0
var selected=""
var person=C.N
var reward_page=0
var seals=preload("res://SpireFrontier/demo/seal_menu.gd").new()
var archive=false
var closing={}
var closing_for=""
func _init(view):
	v=view
	g=v.g

func open(index=0,k="",key=""):
	section=index
	archive=false
	person=k if k in s.crew else C.N
	selected=key
	reward_page=0
	closing={}
	v.card_scroll.clear()
	v.go("journal")

func choose(key):
	selected=key
	closing={}
	v.render()

func switch(i):
	open(i,person if person in C.PEOPLE else C.N)

func page(i):
	v.notice=""
	reward_page=i
	v.card_scroll.clear()
	v.render()

func trade(k,x,y,w):
	var key=g.Jobs.WORK[k][3]
	var t=g.grade(key)
	var need=g.Jobs.trade_need(k)
	var ok=s.rep.get(k,0)>=need
	v.icon(key,x,y,49)
	v.tx(g.item_title(key),x+63,y-4,w-68,31,18,v.C[t])
	v.tx(g.compact_text(key),x+63,y+24,w-68,30,16,v.DIM)
	if ok:v.button("购买   "+materials(g.Jobs.trade_cost(t)),x,y+62,w,41,v.act.bind("trade",k),3,15)
	else:
		v.ornament(x+w*.5,y+60,w)
		v.tx("声望达到 %d 点后可购买"%need,x,y+64,w,36,16,v.DIM,1)

func reputation(k,x,y,w):
	var lv=C.level(s,k)
	var xp=s.rep.get(k,0)
	var ratio=1. if lv==C.MAX_RANK else float(xp-C.XP[lv])/(C.XP[lv+1]-C.XP[lv])
	v.tx("声望   %d 级"%lv,x,y,w*.55,31,18,v.TEAL)
	v.tx("%d / %d"%[xp,C.XP[lv+1]] if lv<C.MAX_RANK else "已达上限",x+w*.55,y,w*.45,31,16,v.IVORY,2)
	v.panel(x,y+37,w,6,"071720","34525b",2)
	if ratio>0:v.panel(x,y+37,maxf(3,w*ratio),6,"63cbbb","9edbcb",2)

# Keep greetings stable across redraws. Advance on a new visit or an explicit
# chat, never on mouse movement, lobby refresh or a journal tab change.
const GREETINGS={
	"捏奥":["你回来啦。把行囊放下吧，我想听听你在路上的见闻。","在外面睡得好吗？这里的水声能让人睡个好觉。","欢迎回来，游荡者。今天打算去哪儿？","又添了一双脚印。我认得出哪双是你的。"],
	"铁甲战士":["坐吧。锅里还有肉，我给你留了一碗。","手上磨出茧子了？握剑的时候别攥得太死。","我刚把训练用的木桩换了。想过两招吗？","你来得正好，帮我看看肩甲后面的扣子。"],
	"静默猎手":["我听见你了。下回试试避开那片落叶。","火边那块石头是干的，坐那儿吧。","你衣角上有颗草籽。给我吧，我想看看它能长成什么。"],
	"达弗":["来看看我的新货。光看当然不收钱。","你来得正好，我正愁没人帮我试试这副镜片。","驮兽又把地图啃了一角。你还记得北边那条路吗？"],
	"诺奴佩普":["把手伸到水里来，赶了这么久的路，凉快一下吧。","你也听见海浪了吗？我总会在这个时候想家。","今天收获怎样？我给你留了个装小东西的贝壳。"],
	"亡灵契约师":["别踩着那根指骨。我那位大朋友正到处找它。","火边给你空了个位置。他想听你讲讲今天的战斗。","你昨晚睡着以后还在数牌，我可都听见了。"],
	"瓦库":["坐近一点，我可不想再从你衣领里捉虫子了。","那张让你头疼的牌还在吗？让我看看。","晚上别怕做噩梦，醒来记得把梦讲给我听。"],
	"储君":["坐吧，今天免礼。我们聊聊下一次远征。","我给行囊多缝了个内袋。针脚的事就别提了。","要不要我指给你看先子星的方向？今晚天很晴。"],
	"欧洛巴斯":["看着我。嗯，你眼里还有没睡够的红血丝。","把牌摊开吧，我来替你找出磨损的那几张。","刚才是谁从我身后溜过去了？我只看见一截尾巴。"],
	"愚者":["来，抽一张！要是抽中了我的晚饭，记得分我一半。","我学了首新曲子。你先答应我，听完再走。","我替你守了会儿火，顺便烤了两个土豆。"],
	"坦克斯":["今天想练进攻，还是练站稳了挨打？","肩放松。你在营地里，不用一直举着盾。","坐下来喝口水。我看你已经跑了一整天了。"],
	"特兹卡塔拉":["汤快好了。替我尝尝，还缺什么？","锅边太热，往后退半步。你想先学哪道菜？","我把最脆的那一块留给你了。趁热吃吧。"],
	"佩尔":["好久不见。你带的那件遗物让我再看一眼好吗？","把斗篷挂起来吧，花粉沾在上面可难洗了。","你坐在这儿等我一会儿，我去拿几朵刚开的花。"],
	"故障机器人":["识别完成。欢迎回来，朋友。","充能完毕。可以听你讲故事了。","今日巡逻结束。发现一只睡在齿轮里的小鸟。"],
	"观者":["茶已经沏好了。先坐下来歇一歇吧。","听见那阵风了吗？它刚刚从你身边过去。","闭上眼，慢慢呼吸。今天走得还顺利吗？"],
	"铁匠·烬锤":["把磨损的东西放到右边。小心，炉子还热着。","带回什么好材料了？放桌上让我瞧瞧。","我刚收拾好兽印台。想试试那两种兽牙吗？"],
	"药师·芦苇":["袖子卷起来，让我看看那道伤口。","有新鲜的药草吗？我正好要煮一锅药。","走之前来我这里一趟，别把药水忘在架子上。"],
	"巡林人·萨因":["看你靴底沾的泥，路上又下雨了？","地图借我一下。我替你把刚探过的路标上。","今晚我守第一班。你去睡吧。"]}
var chats={}
func greet(k):
	var options=GREETINGS[k]
	chats[k]=(chats.get(k,-1)+1)%options.size()

func chat():
	greet(v.resident)
	v.render()

func avatar(k,x,y,size):
	var art
	var crop
	if k in v.Camp.ANCIENTS:
		art=v.Camp.new(v).ancient_art(v.Camp.ANCIENTS[k])
	elif k in v.Camp.HEROES:
		var id=v.Camp.FACES[v.Camp.HEROES.find(k)]
		art=v.texture(v.Camp.ART+"pilgrim.png" if id=="watcher" else "res://images/packed/character_select/char_select_"+id+".png")
		if id=="watcher":crop=Rect2(.30,.01,.38,.45)
	else:
		var center={v.Camp.SMITH:Vector2(635,257),v.Camp.APOTHECARY:Vector2(646,413),v.Camp.SCOUT:Vector2(1434,395)}.get(k)
		if center:
			art=v.texture(v.Camp.path(0 if k==v.Camp.SMITH else 1))
			crop=Rect2((center-Vector2(121,121))/Vector2(1672,941),Vector2(242,242)/Vector2(1672,941))
	v.panel(x,y,size,size,"08131e","b39760",11).name="DialoguePortrait"
	if not art:
		v.tx(k.left(1),x,y,size,size,22,v.GOLD,1)
		return
	if crop:
		var cut=AtlasTexture.new()
		cut.atlas=art
		cut.region=Rect2(crop.position*art.get_size(),crop.size*art.get_size())
		cut.filter_clip=true
		art=cut
	var icon=v.Motion.sprite(v.book,art,Vector2(x+size*.5,y+size*.5),Vector2(size-4,size-4))
	icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.name="SpeakerIcon"

func quote(k,speech,x,y,w,h):
	v.panel(x,y,w,h,"281f1ef2","92724f",12).name="Dialogue"
	avatar(k,x+13,y+(h-68)*.5,68)
	v.tx(k,x+96,y+6,w-112,25,16,v.GOLD)
	v.tx("「"+speech+"」",x+96,y+29,w-119,h-35,18 if speech.length()<=48 else 17,"fff3dc",0,true).name="Speech"

func guidance(text,has_cost=false):
	v.panel(559,409,765,119,"102f3ff7","426882",12).name="MissionGuide"
	v.tx("任务目标",577,415,680,28,16,v.TEAL)
	v.tx(text,577,441,726,44 if has_cost else 81,17,"d4ecff",0,true).name="ObjectiveText"

func talk():
	var k=v.resident
	var available=C.LINES.filter(func(id):return C.unlocked(g,id) and g.world.story.meta[id].owner==k)
	var active=available.filter(func(id):return C.ready(g,id))
	var focus=active[0] if active else available[0] if available else k
	var row=C.story(g,focus) if available else {}
	var intro=k==C.N and s.quest!="done"
	var speech=GREETINGS[k][chats.get(k,0)]
	if intro and not chats.get(k,0):
		speech=INTRO.prompt if s.quest!="return" else "我听见营火边传来卸下铠甲的声音。铁甲战士安顿好了吗？坐吧，我想听你说说强盗营地里发生的事。"
	var scrim=ColorRect.new()
	scrim.color=Color("060f19c9")
	v.put(scrim,0,59,1440,677)
	scrim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:v.camp_ui.dismiss())
	v.camp_ui.portrait(k,speech)
	v.button("再聊聊",663,538,145,36,chat,3,16).name="SmallTalk"
	var left=920
	v.panel(892,98,487,580,"0b1c27fc","a18655",16).mouse_filter=Control.MOUSE_FILTER_STOP
	v.tx(k,left+8,111,267,51,29,v.GOLD)
	var xp=s.rep.get(k,0)
	var lv=C.level(s,k)
	v.tx("声望   %d 级"%lv,left+252,120,167,37,19,v.TEAL,2)
	var progress=1. if lv==C.MAX_RANK else float(xp-C.XP[lv])/(C.XP[lv+1]-C.XP[lv])
	v.panel(left+9,172,410,8,"06141d","375159",4)
	if progress>0:v.panel(left+9,172,maxf(4,410*progress),8,"63cbbb","aeedda",4)
	v.tx("本级进度    %d / %d"%[xp-C.XP[lv],C.XP[lv+1]-C.XP[lv]] if lv<C.MAX_RANK else "本章声望已满",left+9,185,222,32,15,v.DIM)
	v.tx("还差 %d 声望"%(C.XP[lv+1]-xp) if lv<C.MAX_RANK else str(xp)+" 声望",left+208,185,211,32,15,v.IVORY,2)
	var cat=0 if k==C.N else 1
	var title="寻找铁甲战士" if intro else row.get("title","本章已完成")
	var ready=s.quest=="return" if intro else C.ready(g,focus)
	var status="可交付" if ready else "已接取" if focus in s.taking or (intro and s.quest!="offered") else "可接取" if row else "回顾"
	if k!=C.N and not row and C.required_rank(g,k)>lv:
		title="声望 %d 级解锁下个任务"%C.required_rank(g,k)
	objective("主线任务" if cat==0 else "支线任务",title,status,open.bind(cat,k,"opening" if intro else focus))
	var signed=s.contracts.filter(func(key):return key in s.boards[k])
	var priority=signed.filter(func(key):return C.funded(g,C.task(g,key)))
	var jobs="已接   %d / %d"%[s.contracts.size(),C.MAX_JOBS]
	if priority:jobs="%d 份可交付"%priority.size()
	option("普通委托",jobs,RELIC+"massive_scroll.tres",362,"1a3746","75c6ed",open.bind(2,k,priority[0] if priority else ""))
	option("声望奖励","先古赐福" if k in v.Camp.ANCIENTS else "等级与解锁",RELIC+("neows_talisman" if k==C.N else "gnarled_hammer")+".tres",436,"332c3f","dab4f9",open.bind(3,k))
	if k==v.Camp.SMITH:
		var count=0
		for plan in g.plan_sales():count+=g.spare_plans(plan)
		v.button("出售重复蓝图    ·    %d 张"%count,left+5,535,421,46,v.go.bind("sell_plans"),1,18)
	if k in g.Jobs.MENTORS and (k!="观者" or g.watcher):
		var pool=g.Jobs.MENTORS[k]
		var known=0
		for key in g.cards:
			var c=g.cards[key]
			if c.who==pool and g.Jobs.need(c)<=xp and not g.requires_ally(key):known+=1
		option("学习力量",pool+"   ·   %d 张"%known,v.Motion.UI+"top_bar/top_bar_deck.tres",510,"123932","87dfbd",v.go.bind("study"))
	v.ornament(1136,593,376)
	v.button("结束交谈",1034,607,203,46,v.camp_ui.dismiss,0,17)

const RELIC="res://images/atlases/relic_atlas.sprites/"

# One hit target includes the artwork, title and current status. Keeping
# them inside the same group makes hover and press move the whole entry.
func action_group(title,x,y,w,h,cb):
	var row=Control.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(row,x,y,w,h)
	row.pivot_offset=row.size*.5
	var hit=v.Native.new(v).hit(title,x,y,w,h,cb)
	v.Motion.bind(hit,row,1.024)
	v.book=row

func objective(kind,title,status,cb):
	var parent=v.book
	action_group("查看任务   "+title,914,222,443,125,cb)
	var ready=status=="可交付"
	var accent="98edc5" if ready else "89caff" if status=="已接取" else "f3c46b"
	v.panel(10,5,423,115,"183733" if ready else "183353" if status=="已接取" else "34271f",accent,12)
	v.panel(15,10,413,105,"00000000","63917a" if ready else "7c593c",9)
	var glow=v.Motion.sprite(v.book,v.texture("res://images/packed/vfx/generic/round_glow.png"),Vector2(64,61),Vector2(153,134))
	glow.modulate=Color(Color(accent),0.42)
	v.image(RELIC+"golden_compass.tres",23,22,80,80)
	v.tx(kind,122,20,166,34,17,accent)
	v.panel(319,21,87,31,"216351" if ready else "234e79" if status=="已接取" else "543c24",accent,6)
	v.tx(status,319,21,87,31,16,accent,1)
	v.tx(title,121,54,298,48,23,v.IVORY)
	v.book=parent

func option(title,detail,icon,y,fill,accent,cb):
	var parent=v.book
	action_group(title,924,y,422,63,cb)
	v.panel(0,0,422,63,fill,Color(accent).darkened(.48),9)
	var art=v.Motion.sprite(v.book,v.texture(icon),Vector2(39,31),Vector2(51,51))
	art.self_modulate=Color(1.3,1.3,1.3) if icon.begins_with(RELIC) else Color("bbe5c7")
	v.tx(title,79,0,132,63,20,v.IVORY)
	v.tx(detail,209,0,163,63,16,accent,2)
	var arrow=Line2D.new()
	arrow.points=PackedVector2Array([Vector2(391,25),Vector2(398,32),Vector2(391,39)])
	arrow.default_color=Color(accent)
	arrow.width=2.5
	arrow.antialiased=true
	v.book.add_child(arrow)
	v.book=parent

func heading(row,owner,context,closing_words=false):
	# Context, the narrator's description, and the speaker are three separate
	# text areas. The lower objective panel stays fixed as these lines wrap.
	v.tx(row.title,562,191,418,46,28 if row.title.length()<15 else 23,v.GOLD)
	v.tx(context,982,197,338,36,16,v.TEAL,2)
	v.tx(row.description,562,235,759,54,17,v.IVORY,0,true).name="MissionDescription"
	quote(owner,row.end if closing_words else row.prompt,558,295,766,111)

func pay_block(row,y):
	var x=566
	for id in row.get("cost",{}):
		var mat=g.world.materials[id]
		var n=s[mat.stock]
		var req=row.cost[id]
		v.material_icon(id,x,y+2,37)
		var text="%s  需要 %d 份，仓库有 %d 份"%[mat.name,req,n]
		v.tx(text,x+44,y,323,40,16,v.TEAL if n>=req else v.RED)
		x+=370

func reward_line(row):
	v.ornament(944,540,742)
	v.tx("报酬",566,557,76,41,18,v.GOLD)
	var text=["获得 %d 点声望"%row.xp]
	for key in [row.card,row.relic]:
		if key:text.append("精华 ×5" if key==row.card and g.card(key).get("inactive",false) else g.item_title(key))
	if row.has("plan"):text.append(g.item_title(row.plan))
	for id in row.reward:text.append(g.world.materials[id].name+" ×"+str(row.reward[id]))
	if row.has("join"):text.append(row.join+"入营")
	v.tx("    ".join(text),638,548,689,66,17,v.IVORY,0,true)

func close_out(op,key,k,row):
	var before=s.serial
	v.act(op,key)
	if s.serial!=before:
		closing=row
		closing_for=k
		selected=""
		v.render()

func done():
	closing={}
	v.render()

func opening():
	var back=s.quest=="return"
	heading(INTRO,C.N,"主线任务    ·    序章")
	guidance("铁甲战士已到营地。回到先古圣所，向涅奥复命。" if back else "前往密林的强盗营地，与铁甲战士击退红宝石劫掠者。战后与他交谈，再安全撤离。")
	reward_line(INTRO)
	status_badge("可交付" if back else "可接取" if s.quest=="offered" else "已接取",566,637,125)
	if back and s.stage=="camp" and v.resident!=C.N:v.button("拜访捏奥",1046,634,260,50,v.visit.bind(C.N),1,18)
	elif back and s.stage=="camp":v.button("向捏奥复命",1046,634,260,50,close_out.bind("report_job",C.N,C.N,INTRO),1,18)

func summit():
	heading(SUMMIT,C.N,"主线任务    ·    终章" if not archive else "往事    ·    终章")
	if archive:
		quote(C.N,SUMMIT.end,558,415,766,111)
		v.tx("已击败建筑师。可在先古圣所重新挑战守门首领和建筑师。",572,555,732,57,18,v.TEAL,0,true)
		return
	var keys=s.finale.keys.size()
	var gates=s.finale.gates.size()
	var text="击败一张地图上各群落的首领，回到出发点挑战隐藏首领。每张地图可取得一件门钥。"
	if keys==8:text="回到先古圣所，逐一击败八位守门首领，点亮八道门。可以自行选择挑战顺序。"
	if gates==8:text="八道门都已点亮。回到先古圣所，选择塔顶，击败建筑师。"
	guidance(text)
	v.ornament(944,540,742)
	v.tx("门钥    %d / 8          已点亮的门    %d / 8"%[keys,gates],566,557,742,46,19,v.TEAL).name="SummitProgress"
	status_badge("已接取",566,637,125)

func chapter(k):
	var row=C.story(g,k)
	var meta=g.world.story.meta[k]
	heading(row,meta.owner,"%s    ·    %d / %d"%[meta.label,s.tales[k]+1,g.world.story.lines[k].size()])
	var text=C.objective_text(g,row)
	if k in s.proven:text="你已带回「%s」。向%s提交任务。"%[row.proof,meta.owner]
	elif k in s.found:text="已找到「%s」。安全撤离后，回营交给%s。"%[row.proof,meta.owner]
	guidance(text if text else "收集下列物资，回营后交给%s。"%meta.owner,row.has("cost"))
	pay_block(row,485)
	reward_line(row)
	status_badge("可接取" if k not in s.taking else "可交付" if C.ready(g,k) else "已接取",566,637,125)
	if row.has("step"):
		v.tx("所有步骤须在同一次远征中完成。",713,631,330,50,15,v.GOLD)
	if s.stage!="camp":return
	if v.resident!=meta.owner:
		v.button("拜访"+meta.owner,1046,631,260,51,v.visit.bind(meta.owner),1,17)
		return
	if k not in s.taking:v.button("接取任务",1046,631,260,51,v.act.bind("begin_story",k),1,18)
	elif C.ready(g,k):v.button("提交任务",1046,631,260,51,close_out.bind("story_done",k,meta.owner,row),1,18)
	else:v.button("返回营地",1046,631,260,51,v.go.bind(""),0,18)

func contract(key):
	var row=C.task(g,key)
	var k=key.get_slice("/",0)
	var signed=key in s.contracts
	heading(row,k,"普通委托    ·    交付物资")
	v.panel(559,408,765,122,"102f3ff7","426882",12).name="MissionGuide"
	v.tx("将下列物资交给%s。"%k,577,410,470,33,16,v.TEAL)
	status_badge("可接取" if not signed else "可交付" if C.funded(g,row) else "已接取",1182,414,125)
	pay_block(row,446)
	var hints=[]
	for id in row.cost:
		var mat=g.world.materials[id]
		var source=mat.get("source","")
		if not source:continue
		var first=source.get_slice("、",0)+("等敌人" if "、" in source else "")
		hints.append("击败%s有机会获得%s。"%[first,mat.name])
	v.tx("".join(hints) if hints else "在各地的搜刮点寻找物资，也可在材料图鉴中查看来源。",577,486,730,40,15,v.DIM,0,true)
	reward_line(row)
	if s.stage!="camp":
		v.tx("安全撤离后回营交付",568,627,600,48,18,v.TEAL)
		return
	if signed:
		v.button("放弃委托",567,633,166,47,v.act.bind("resign",key),2,16)
		v.button("交付物资",1046,631,260,51,close_out.bind("turn_in",key,k,row),1,18).disabled=not C.funded(g,row)
	else:
		var full=s.contracts.size()>=3
		var cap=C.level(s,k)==C.MAX_RANK
		v.button("声望已满" if cap else "委托已满" if full else "接取委托",1046,631,260,51,v.act.bind("sign",key),1,18).disabled=cap or full
func status_badge(state,x,y,w):
	var ink={"已完成":"9eacb4","可交付":"87f1ba","已接取":"93d6ff","可接取":"ffda7b"}[state]
	var fill={"已完成":"222f3d","可交付":"124c38","已接取":"173f68","可接取":"563b18"}[state]
	v.panel(x,y,w,33,fill,ink,7)
	v.tx(state,x,y,w,33,16,ink,1)

func entry_list():
	var items={}
	if section<2:
		if section==0 and s.quest!="done":items["opening"]=["寻找铁甲战士","捏奥",("可交付" if s.quest=="return" else "可接取" if s.quest=="offered" else "已接取")]
		var history={}
		if archive and section==0 and s.quest=="done":
			history["past/opening"]=[INTRO.title,C.N,"已完成"]
		if section==0 and s.finale.heard:
			if s.finale.won:history["past/summit"]=[SUMMIT.title,C.N,"已完成"]
			else:items["summit"]=[SUMMIT.title,"终章","已接取"]
		for k in C.LINES:
			var meta=g.world.story.meta[k]
			if (meta.owner==C.N)!=(section==0) or meta.owner not in s.crew:continue
			if C.unlocked(g,k):
				var row=C.story(g,k)
				var status="可交付" if C.ready(g,k) else "已接取" if k in s.taking else "可接取"
				items[k]=[row.title,meta.label if section==0 else meta.owner,status]
			if not archive:continue
			for j in range(s.tales[k]-1,-1,-1):
				if k in s.shortcut and j>=(7 if k==C.N else 2) and j<g.world.story.lines[k].size()-1:continue
				var row=g.world.story.lines[k][j]
				history["past/"+k+"/"+str(j)]=[row.title,meta.owner,"已完成"]
		if archive:return history
	elif section==2:
		for key in s.contracts.filter(func(c):return c in s.boards[person])+s.boards[person]:
			if key in items:continue
			var row=C.task(g,key)
			var tag=("可交付" if C.funded(g,row) else "已接取") if key in s.contracts else "可接取"
			var detail=key.get_slice("/",0)
			if tag=="可接取":detail+="    ·    可获 %d 点声望"%row.xp
			items[key]=[row.title,detail,tag]
	return items

func toggle_archive():
	archive=not archive
	v.card_scroll.clear()
	selected=""
	closing={}
	v.render()

func board():
	var home=s.stage=="camp"
	v.tx("远征手册",84,83,334,60,33,v.GOLD)
	for i in TABS.size():
		v.button(TABS[i],465+i*217,90,200,45,switch.bind(i),1 if i==section else 0,18)
	v.ornament(719,157,1282)
	if person not in C.PEOPLE or person not in s.crew:person=C.N
	if section==3:
		rewards()
		return
	var jobs=entry_list()
	if selected not in jobs:selected=jobs.keys()[0] if jobs else ""
	v.panel(74,180,422,541,"0d1e29ef","71624d",15)
	v.panel(519,180,843,541,"102330f4","a8895c",15)
	if section==2:
		picker()
	else:
		v.tx("往事" if archive else "回营之路" if section==0 else "旅人的故事",102,195,212,43,21,v.GOLD)
		v.button("返回当前" if archive else "回顾",342,195,126,39,toggle_archive,3,16)
	var top=254
	var saved=v.begin_scroll("ledger",91,top,397,650-top,jobs.size()*80+5)
	var i=0
	for key in jobs:
		var y=i*80
		var hot=key==selected and not closing
		var b=v.button("",2,y,367,72,choose.bind(key),3 if hot else 5,16)
		b.mouse_filter=Control.MOUSE_FILTER_PASS
		if hot:v.panel(19,y+16,4,42,"fbd285","fbd285",2)
		var details=jobs[key][1]
		var state=jobs[key][2]
		status_badge(state,270,y+19,84)
		var label=v.tx(jobs[key][0],33,y+6,232,35,18 if jobs[key][0].length()<13 else 15,v.GOLD if hot else v.IVORY)
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.tooltip_text=jobs[key][0]+"    "+state
		v.tx(details,33,y+36,234,29,15,v.IVORY if hot else v.DIM)
		i+=1
	v.book=saved
	var tip="普通委托    %d / 3      ·      撤离后刷新"%s.contracts.size() if section==2 else "安全撤离，带回线索" if section==1 else "捏奥    ·    多条线索可同时追寻"
	v.tx("已完成   ·   %d 项"%jobs.size() if archive else tip,86,663,401,40,16,v.DIM,1)
	if closing:
		heading(closing,closing_for,"已完成    ·    复命",true)
		v.tx("已领取报酬",566,429,731,61,22,v.TEAL)
		reward_line(closing)
		v.button("继续",1046,631,260,51,done,1,18)
	elif selected=="":v.tx("安全撤离后，回来看看新的委托。" if section==2 else "暂无线索",575,382,726,80,22,v.DIM,1)
	elif selected in ["summit","past/summit"]:summit()
	elif selected.begins_with("past/"):
		var k=selected.get_slice("/",1)
		var row=INTRO if k=="opening" else g.world.story.lines[k][int(selected.get_slice("/",2))]
		var owner=C.N if k=="opening" else g.world.story.meta[k].owner
		heading(row,owner,"往事    ·    接取与复命")
		quote(owner,row.end,558,415,766,111)
		reward_line(row)
	elif selected=="opening":opening()
	elif selected in C.LINES:chapter(selected)
	else:contract(selected)
	if not home and section!=2:v.tx("回到营地后可接取和提交任务",952,630,355,50,16,v.DIM,2)

func picker():
	var crew=C.PEOPLE.filter(func(k):return k in s.crew)
	var i=crew.find(person)
	var label=person+("    %d / %d"%[s.boards[person].size(),C.capacity(s,person)] if section==2 else "")
	v.button("‹",95,195,50,43,select_person.bind(crew[i-1]),3,22)
	v.tx(label,146,195,272,43,18,v.GOLD,1)
	v.button("›",420,195,50,43,select_person.bind(crew[(i+1)%crew.size()]),3,22)

func materials(cost):
	var pieces=[]
	for id in cost:pieces.append(g.world.materials[id].name+" ×"+str(cost[id]))
	return "   ".join(pieces)

func cost_tip(cost):
	var lines=[]
	for id in cost:
		var m=g.world.materials[id]
		lines.append(m.name+"   %d / %d"%[s[m.stock],cost[id]]+"    "+m.get("source",""))
	return "\n".join(lines)

func unlocks(k,l):
	var info=[]
	var loot=[]
	if l:
		var gift=g.world.story.gifts[k][l]
		loot.append("获得 %d 份%s。"%[gift.amount,g.world.materials[gift.stock].name])
		if gift.has("plan"):loot.append("获得%s。"%g.item_title(gift.plan))
	else:
		var perk=g.world.npc[k]
		if perk[2]>0 and k!=C.N:
			var result={"力量":"每场战斗开始时获得 %d 点力量。","敏捷":"每场战斗开始时获得 %d 点敏捷。",
				"背包":"背包容量永久增加 %d 格。","战后回血":"每场战斗胜利后恢复 %d 点生命。",
				"第2回合抽牌":"每场战斗的第 2 回合额外抽 %d 张牌。","初始格挡":"每场战斗开始时获得 %d 点格挡。",
				"前2回合每回合能量":"每场战斗的前 2 回合，每回合额外获得 %d 点能量。",
				"生命上限":"生命上限增加 %d 点。","营火回复":"每次在营火休息时额外恢复 %d 点生命。"}
			info.append(result[perk[1]]%perk[2])
	if g.Jobs.trade_need(k)==C.XP[l]:info.append("可以购买%s。"%g.item_title(g.Jobs.WORK[k][3]))
	if l and k!=C.N and g.world.story.lines[k].any(func(r):return r.get("rank",0)==l):
		info.append("可以继续推进%s的支线任务。"%k)
	if l in [3,6,9,12]:info.append("每次刷新可看到的委托从 %d 个增加到 %d 个。"%[2+int(l/3),3+int(l/3)])
	if k in g.Jobs.MENTORS and (k!="观者" or g.watcher):
		var n=0
		for key in g.cards:
			var c=g.cards[key]
			if c.who==g.Jobs.MENTORS[k] and not g.requires_ally(key) and g.Jobs.need(c)==C.XP[l]:n+=1
		if n:info.append("可以向%s学习 %d 张新卡牌。"%[k,n])
	if k==C.N and l in [1,7]:info.append("解锁安全箱，可保护 1 格物品。" if l==1 else "安全箱容量从 1 格扩至 2 格。")
	if k==C.I and l==1:info.append("解锁铁甲战士的护身符。佩戴后每场战斗开始时获得 1 点力量。")
	if k==C.I and l>1 and l%4==0:info.append("铁甲战士的护身符在战斗开始时提供的力量从 %d 点提高到 %d 点。"%[int(l/4),1+int(l/4)])
	for j in 3:
		var names=[]
		for id in C.TIDES:
			if C.PATRON.get(id,C.N)==k and C.TIDES[id][4+j]==l:names.append("「"+C.TIDES[id][0]+"」")
		if names:info.append(["出发时可以选择%s作为赐福。","可以购买%s。","可以打造%s。"][j]%"、".join(names))
	for id in g.world.bonds:
		var item=g.world.bonds[id]
		if item.owner!=k or id=="LegionI":continue
		if item.rank==l:info.append("解锁%s「%s」。"%[{"card":"卡牌附魔","relic":"遗物附魔","charm":"信物"}[item.kind],item.name])
		elif item.step and l>item.rank and l%item.step==0:
			var amount=item.amount+int(l/item.step)
			info.append("信物「%s」增强。第 %d 回合开始时，%s。"%[item.name,item.turn,item.text.replace("{n}",str(amount))])
	if k==C.COOK:
		for food in C.RECIPES:
			if C.RECIPES[food][0]==l:info.append("可以在炼金釜烹饪「%s」。"%food)
	if k==C.WITCH:
		for id in C.PACTS:
			if C.PACTS[id][0]==l:info.append("可以借用「%s」的诅咒。"%id)
	if k=="达弗" and l in [3,12,22]:info.append("望远镜使地图视野向外扩大 1 圈。")
	if k=="诺奴佩普" and l in [3,11,19,27]:info.append("搜刮时，每种找到的基础材料多获得 1 份。")
	if k=="坦克斯":
		if l in [4,20]:info.append("每场战斗开始时额外获得 1 点力量。")
		if l in [9,25]:info.append("每场战斗开始时额外获得 1 点敏捷。")
		if l and l%7==0:info.append("每场战斗开始时额外获得 3 点格挡。")
	if k=="铁匠·烬锤" and l and l%6==0:info.append("每场战斗开始时额外获得 2 点格挡。")
	if k=="巡林人·萨因" and l in C.RANGER_PACK_RANKS:info.append("背包容量永久增加 1 格。")
	if k=="药师·芦苇" and l and l%9==0:info.append("每场战斗胜利后额外恢复 1 点生命。")
	return ["".join(loot) if loot else "与%s在营地相识。"%k,"\n".join(info)]

func specialty(lv,camp):
	if person==C.WITCH:
		v.tx("借咒    ·    每场战斗在牌库中混入一张所选的牌",553,205,749,52,21,v.GOLD)
		var j=0
		for id in C.PACTS:
			var r=C.PACTS[id]
			var y=295+98*j
			v.tx(id+"    ·    "+r[2]+" +"+str(r[3]),572,y,471,61,21,v.TEAL)
			v.button("解除" if s.hex==id else "缔约" if lv>=r[0] else "%d 级解锁"%r[0],1105,y,195,51,v.act.bind("pact",id),3,17).disabled=not camp or lv<r[0]
			j+=1
		return

func rewards():
	var k=person
	var lv=C.level(s,k)
	var camp=s.stage=="camp"
	v.panel(74,180,422,541,"0d1e29ef","71624d",15)
	picker()
	reputation(k,111,266,345)
	v.ornament(281,337,347)
	var tabs=["等级与解锁"]
	if k in v.Camp.ANCIENTS:tabs.append("先古赐福")
	if k==C.WITCH:tabs.append("借咒")
	tabs.append("卡牌与遗物附魔")
	if reward_page>=tabs.size():reward_page=0
	for j in tabs.size():
		v.button(tabs[j],112,346+j*46,345,40,page.bind(j),1 if reward_page==j else 0,17)
	var first=g.world.bonds.keys().filter(func(id):return g.world.bonds[id].owner==k and g.world.bonds[id].kind=="charm")[0]
	var token_y=346+tabs.size()*46
	v.button("查看信物    ·    已佩戴 %d / 3"%g.Bonds.worn(s).size(),112,token_y,345,46,v.keepsakes.open.bind(first),3,17).name="ResidentKeepsakes"
	if camp:trade(k,114,593,338)
	v.panel(519,180,843,541,"102330f4","a8895c",15)
	if reward_page==0:
		v.tx(k+"    ·    声望历程",562,197,482,42,23,v.GOLD)
		v.tx("声望上限    28 级",1041,197,276,42,17,v.DIM,2)
		var rows=[]
		var total=0
		for i in C.XP.size():
			var row=unlocks(k,i)
			var title_h=v.reward_height(row[0],632,17)
			var detail_h=v.reward_height(row[1],632,16)
			var h=maxi(87,title_h+detail_h+17)
			rows.append([row,title_h,detail_h,h])
			total+=h+7
		var saved=v.begin_scroll("levels",548,260,793,440,total)
		var y=0
		for i in rows.size():
			var open_now=i<=lv
			var entry=rows[i]
			var h=entry[3]
			v.panel(3,y,762,h,"1c393df5" if lv==i else "0d1c28dc","ce9f5c" if lv==i else "39505d")
			v.tx("%d 级"%i,8,y+8,98,40,22,v.GOLD if open_now else v.DIM,1)
			v.tx("声望 %d 点"%C.XP[i],8,y+48,98,30,14,v.TEAL if open_now else v.DIM,1)
			var start=y+int((h-entry[1]-entry[2])/2)
			v.tx(entry[0][0],117,start,632,entry[1],17,v.GOLD if open_now else v.IVORY,0,true)
			if entry[2]:v.tx(entry[0][1],117,start+entry[1],632,entry[2],16,v.TEAL if open_now else v.DIM,0,true)
			y+=h+7
		v.book=saved
	elif tabs[reward_page]=="先古赐福":tides(lv,camp)
	elif tabs[reward_page]=="借咒":specialty(lv,camp)
	else:seals.show(self)

func tides(lv,camp):
	v.tx("出发赐福   ·   "+(C.TIDES[s.bless][0] if s.bless else "未选择"),557,190,561,45,23,v.GOLD)
	v.tx("赐福不占装备位，出发时自动生效。购买和打造的遗物随身携带时有遗失风险。",559,236,772,33,16,v.DIM)
	var ids=C.TIDES.keys().filter(func(id):return C.PATRON.get(id,C.N)==person)
	var old=v.begin_scroll("tides",544,286,805,414,ids.size()*192)
	var i=0
	for id in ids:
		var t=C.TIDES[id]
		var y=i*192
		var on=s.bless==id
		v.panel(1,y,769,180,"16313ced","d5a550" if on else "42596a")
		v.icon(C.tide_key(id),22,y+12,45)
		v.tx(g.item_title(C.tide_key(id)),95,y+12,209,46,17,v.C[t[1]])
		v.tx(t[2],309,y+3,252,60,15,v.TEAL,0,true)
		for j in 3:
			var verb=["取消赐福" if on else "选择赐福","购买","打造"][j]
			var required=t[j+4]
			var button=v.button(verb if lv>=required else "%d 级 · "%required+verb,580,y+14+53*j,165,41,v.act.bind(["bless","tide_buy","tide_forge"][j],id),1 if j==0 else 3,16)
			button.disabled=lv<required or not camp
			if j:
				v.tx(materials(t[6+j]),32,y+14+53*j,533,41,16,v.IVORY)
				button.tooltip_text=cost_tip(t[6+j])
		i+=1
	v.book=old

func seal(x,y,sz):
	var a=Seal.new()
	a.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(a,x,y,sz,sz)

func locker():
	v.tx("潮汐安全箱",91,90,444,50,31,v.GOLD)
	v.tx("点击物品存入或取出。即使远征失利，箱内物品也会送回营地。",485,88,851,52,18,v.IVORY,2)
	v.ornament(718,161,1254)
	for i in 2:
		var area=s.bag if not i else s.safe
		var x=83+655*i
		v.panel(x,186,611,530,"102330f4","99774f",16)
		v.tx(("背包    ·    "+str(g.occupied())+" / "+str(g.capacity())) if not i else "安全箱    ·    %d / %d"%[s.safe.size(),C.box_size(s)],x+32,208,496,44,22,v.GOLD)
		var prev=v.begin_scroll("safe"+str(i),x+20,274,579,410,area.size()*68)
		for j in area.size():
			var item=area[j]
			var b=v.button("",3,j*68,547,60,v.act.bind("unseal" if i else "secure",j),3 if i else 5,16)
			b.mouse_filter=Control.MOUSE_FILTER_PASS
			b.tooltip_text=g.relic_tip(item)
			if g.is_relic(item):v.gear_ui.attach(b,item,0,[item])
			b.disabled=not i and s.safe.size()>=C.box_size(s)
			v.icon(item,24,j*68+9,42)
			v.tx(g.item_title(item),85,j*68+6,439,48,18,v.IVORY)
		if not area:v.tx("空",32,64,469,75,23,v.DIM,1)
		v.book=prev

func loadout():
	var blessing=C.TIDES[s.bless][0] if s.bless else "未选择"
	return "先古赐福   ·   "+blessing+"\n信物   ·   %d / 3"%g.Bonds.worn(s).size()

func departure():
	person=C.N
	section=3
	reward_page=1
	closing={}
	v.go("journal")

func select_person(k):
	v.notice=""
	person=k
	reward_page=0
	closing={}
	selected=""
	v.card_scroll.clear()
	v.render()
