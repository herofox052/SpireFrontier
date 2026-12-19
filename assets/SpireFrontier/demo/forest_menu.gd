extends RefCounted
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const Seal=preload("res://SpireFrontier/demo/oath_seal.gd")
const TABS=["主线","支线","普通委托","声望奖励"]
const INVITE_LINES={
	"静默猎手":"跟着树梢上的动静走。要是听见脚步，那个人就不是我。",
	"铁匠·烬锤":"我的炉钳断在一块空地上。找着它，我就能在你营地生起炉火。",
	"药师·芦苇":"我把药囊留给了岔路口的伤员。把空囊带回来吧，药就留给他们。",
	"巡林人·萨因":"火边那道刻痕是我划的。带一块拓片来，我就知道营地的方向。",
	"储君":"印玺若落在密林的野兽手里，兴许明天就有一只蛮兽要登基了。",
	"亡灵契约师":"你听见那首歌了吗？请替我记住最后一句，亡者总在那之前沉默。",
	"愚者":"匣子里是空的。你替我举到光下看，我就知道谁拆过这封信了。",
	"观者":"营火旁有一道钟声。它停下之前，别睁眼。",
	"故障机器人":"搜索信标。等待回应。电量不足，无法返航。",
	"达弗":"石阶尽头还有一级藏在土里。找出它，我的坐骑就有地方落脚了。",
	"诺奴佩普":"请去岔路听听。两条路都有水声，只有一条通向我的歌。",
	"欧洛巴斯":"我眨眼的那一瞬，有什么从眼前逃了。帮我看看它落在哪里。",
	"佩尔":"捡到花瓣时别攥得太紧。让它自己选一条回来的路。",
	"坦克斯":"契约压在那头怪物身下。你把它挪开，剩下的交给我。",
	"特兹卡塔拉":"灰里还有一粒没烧透的火种。挡着风走。",
	"瓦库":"只要那盏灯还在摇，就有人记得我。帮我去看看。"
}
var v
var g
var s:
	get:return v.s
var section=0
var selected=""
var person=C.N
var reward_page=0
var closing={}
var closing_for=""
func _init(view):
	v=view
	g=v.g

func open(index=0,k="",key=""):
	section=index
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
	if t>1:
		v.tx("高阶藏品    ·    后续章节开放",x,y+12,w,51,18,v.DIM,1)
		return
	var need=g.Jobs.trade_need(k)
	var ok=s.rep.get(k,0)>=need
	v.icon(key,x,y,49)
	v.tx(g.item_title(key),x+63,y-4,w-68,31,18,v.C[t])
	v.tx(g.compact_text(key),x+63,y+24,w-68,30,16,v.DIM)
	if ok:v.button("购买    石材 ×%d    精华 ×%d"%[2+t,1+2*t],x,y+62,w,41,v.act.bind("trade",k),3,16)
	else:
		v.ornament(x+w*.5,y+60,w)
		v.tx("声望达到 %d 解锁购买"%need,x,y+64,w,36,16,v.DIM,1)

func reputation(k,x,y,w):
	var lv=C.level(s,k)
	var xp=s.rep.get(k,0)
	var ratio=1. if lv==12 else float(xp-C.XP[lv])/(C.XP[lv+1]-C.XP[lv])
	v.tx("声望   %d 级"%lv,x,y,w*.55,31,18,v.TEAL)
	v.tx("%d / %d"%[xp,C.XP[lv+1]] if lv<12 else "已达上限",x+w*.55,y,w*.45,31,16,v.IVORY,2)
	v.panel(x,y+37,w,6,"071720","34525b",2)
	if ratio>0:v.panel(x,y+37,maxf(3,w*ratio),6,"63cbbb","9edbcb",2)

func talk():
	var k=v.resident
	var major=k in C.PEOPLE
	var row=C.story(g,k) if major else {}
	var speech=g.world.npc[k][0]
	var intro=k==C.N and s.quest!="done"
	if intro:speech="去密林的强盗营地。他一个人撑不了太久。跟他一起杀出重围，带他回来。" if s.quest!="return" else "我听见铠甲碰撞的声音了。谢谢你把他带回来，游荡者。"
	elif k==v.Camp.SMITH:speech=v.camp_ui.detail(k).get_slice("「",1).trim_suffix("」")
	elif major and row and s.quest=="done":speech=row.prompt
	elif k==C.N:speech="你听，篝火旁又多了一个人的呼吸。要不要带走一份潮水的赐福？"
	var scrim=ColorRect.new()
	scrim.color=Color("060f19c9")
	v.put(scrim,0,59,1440,677)
	scrim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:v.camp_ui.dismiss())
	v.camp_ui.portrait(k,speech)
	var left=920
	v.panel(892,98,487,580,"0b1c27fc","a18655",16).mouse_filter=Control.MOUSE_FILTER_STOP
	v.tx(k,left+8,111,267,51,29,v.GOLD)
	var xp=s.rep.get(k,0)
	if major:
		var lv=C.level(s,k)
		v.tx("声望   %d 级"%lv,left+252,120,167,37,19,v.TEAL,2)
		var progress=1. if lv==12 else float(xp-C.XP[lv])/(C.XP[lv+1]-C.XP[lv])
		v.panel(left+9,172,410,8,"06141d","375159",4)
		if progress>0:v.panel(left+9,172,maxf(4,410*progress),8,"63cbbb","aeedda",4)
		v.tx("本级进度    %d / %d"%[xp-C.XP[lv],C.XP[lv+1]-C.XP[lv]] if lv<12 else "本章声望已满",left+9,185,222,32,15,v.DIM)
		v.tx("还差 %d 声望"%(C.XP[lv+1]-xp) if lv<12 else str(xp)+" 声望",left+208,185,211,32,15,v.IVORY,2)
	else:
		v.tx("声望   %d"%xp,left+252,120,167,37,19,v.TEAL,2)
		v.ornament(1136,173,406)
		var passive=g.world.npc[k]
		v.tx(("营地加成    ·    "+passive[1]+" +"+str(passive[2])) if passive[2] else passive[1],left+9,182,409,33,17,v.TEAL)
	if major:
		var cat=C.PEOPLE.find(k)
		var title="寻找铁甲战士" if intro else row.get("title","本章已完成")
		var ready=s.quest=="return" if intro else C.ready(g,k)
		var status="可交付" if ready else "进行中" if k in s.taking or intro else "可接取" if row else "回顾"
		objective("主线任务" if cat==0 else "支线任务",title,status,open.bind(cat,k,"opening" if intro else k))
		var signed=s.contracts.filter(func(key):return key in s.boards[k])
		var priority=signed.filter(func(key):return C.funded(g,C.task(g,key)))
		var jobs="已接   %d / %d"%[s.contracts.size(),C.MAX_JOBS]
		if priority:jobs="%d 份可交付"%priority.size()
		option("普通委托",jobs,RELIC+"massive_scroll.tres",362,"1a3746","75c6ed",open.bind(2,k,priority[0] if priority else ""))
		option("声望奖励","圣所赐福" if k==C.N else "军团附魔",RELIC+("neows_talisman" if k==C.N else "gnarled_hammer")+".tres",436,"332c3f","dab4f9",open.bind(3,k))
	else:
		var duty=g.Jobs.WORK[k]
		var active=k in s.errands
		var funded=s[g.world.materials[duty[1]].stock]>=duty[2]
		objective("个人委托",duty[0],("可交付" if funded else "进行中") if active else "可接取",open.bind(1,k,"job/"+k))
		var shop_y=355 if k in g.Jobs.MENTORS else 378
		v.panel(left+4,shop_y,422,145,"122934","3a5360",10)
		v.tx("随身藏品",left+26,shop_y+4,352,29,16,v.GOLD)
		trade(k,left+28,shop_y+33,368)
		if k==v.Camp.SMITH:
			var count=0
			for plan in g.plan_sales():count+=g.spare_plans(plan)
			v.button("出售重复蓝图    ·    %d 张"%count,left+5,535,421,46,v.go.bind("sell_plans"),1,18)
	if k in g.Jobs.MENTORS:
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
	var accent="98edc5" if ready else "f3c46b"
	v.panel(10,5,423,115,"183733" if ready else "34271f",accent,12)
	v.panel(15,10,413,105,"00000000","63917a" if ready else "7c593c",9)
	var glow=v.Motion.sprite(v.book,v.texture("res://images/packed/vfx/generic/round_glow.png"),Vector2(64,61),Vector2(153,134))
	glow.modulate=Color(Color(accent),0.42)
	v.image(RELIC+"golden_compass.tres",23,22,80,80)
	v.tx(kind,122,20,166,34,17,accent)
	v.panel(319,21,87,31,"216351" if ready else "543c24",accent,6)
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

func heading(title,who,quote):
	v.tx(who,566,192,746,33,17,v.TEAL)
	v.tx(title,566,227,748,55,30,v.GOLD)
	v.ornament(949,294,748)
	v.tx("「"+quote+"」",570,302,742,100,20,v.IVORY,0,true)

func pay_block(row,y):
	var x=566
	for id in row.get("cost",{}):
		var mat=g.world.materials[id]
		var n=s[mat.stock]
		var req=row.cost[id]
		v.material_icon(id,x,y+2,37)
		var text=mat.name+"   %d / %d"%[n,req]
		v.tx(text,x+44,y,330,40,17,v.TEAL if n>=req else v.RED)
		x+=370

func reward_line(row):
	v.ornament(944,540,742)
	v.tx("报酬",566,557,76,41,18,v.GOLD)
	var text=["声望 +%d"%row.xp]
	for key in [row.card,row.relic]:
		if key:text.append(g.item_title(key))
	for id in row.reward:text.append(g.world.materials[id].name+" ×"+str(row.reward[id]))
	if row.has("meet"):text.append("静默猎手入营")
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
	heading("寻找铁甲战士","序章    ·    捏奥","我听见了铠甲碰撞的声音。让他留下吧，你们会需要彼此。" if back else "强盗营地的火还没熄。去把那个独自守在火边的战士带回来。")
	v.tx("回到先古圣所，向捏奥复命。" if back else "在强盗营地并肩击退红宝石劫掠者，战后与铁甲战士交谈。",566,420,733,88,19,v.IVORY,0,true)
	v.tx("声望 +10      精华 ×2",566,551,728,41,18,v.GOLD)
	if back and s.stage=="camp":v.button("向捏奥复命",1046,634,260,50,v.act.bind("report_job",C.N),1,18)

func chapter(k):
	var row=C.story(g,k)
	if not row:
		heading("本章已完成",k,"你找到了她。接下来的路，让她自己告诉你。" if k==C.N else "这面旗就立在营火边。来，跟我说说你下一步的打算。")
		return
	heading(row.title,"%s    ·    %s     %d / %d"%[k,C.CATEGORIES[C.PEOPLE.find(k)],s.tales[k]+1,g.world.story.lines[k].size()],row.prompt)
	var text=C.objective_text(g,row)
	if k in s.proven:text="已带回"+row.proof
	elif k in s.found:text="已找到"+row.proof+"，请安全撤离。"
	v.tx(text if text else "交付下列物资",566,404,748,69,18,v.TEAL,0,true)
	pay_block(row,480)
	reward_line(row)
	var status="完成序章后开放" if s.quest!="done" else "尚未接取" if k not in s.taking else "可提交" if C.ready(g,k) else "进行中"
	v.tx(status,565,631,408,50,18,v.TEAL)
	if s.stage!="camp" or s.quest!="done" or k not in s.crew:return
	if k not in s.taking:v.button("接取任务",1046,631,260,51,v.act.bind("begin_story",k),1,18)
	elif C.ready(g,k):v.button("提交任务",1046,631,260,51,close_out.bind("story_done",k,k,row),1,18)
	else:v.button("返回营地",1046,631,260,51,v.go.bind(""),0,18)

func contract(key):
	var row=C.task(g,key)
	var k=key.get_slice("/",0)
	var signed=key in s.contracts
	heading(row.title,k+"    ·    普通委托",row.prompt)
	v.tx("交付物资",566,404,480,40,18,v.GOLD)
	pay_block(row,446)
	var sources=[]
	for id in row.cost:
		var source=g.world.materials[id].get("source","")
		if source:sources.append(source)
	v.tx("出没于密林    ·    "+"、".join(sources) if sources else "密林搜刮点可找到常用物资",568,493,752,32,15,v.DIM)
	reward_line(row)
	if s.stage!="camp":
		v.tx("安全撤离后回营交付",568,627,600,48,18,v.TEAL)
		return
	if signed:
		v.button("放弃委托",567,633,166,47,v.act.bind("resign",key),4,16)
		v.button("交付物资",1046,631,260,51,close_out.bind("turn_in",key,k,row),1,18).disabled=not C.funded(g,row)
	else:
		var full=s.contracts.size()>=3
		var cap=C.level(s,k)==12
		v.button("声望已满" if cap else "委托已满" if full else "接取委托",1046,631,260,51,v.act.bind("sign",key),1,18).disabled=cap or full
func invite(k):
	var j=g.Jobs.INVITES[k]
	var active=s.invite==k
	var place="猎人的力量回响" if j[1]=="silent" else preload("res://SpireFrontier/demo/atlas.gd").LEGEND[j[1]]
	heading(j[0],"寻访    ·    "+k,INVITE_LINES[k])
	v.tx("已带回线索" if active and s.clue else "前往标记的"+place+"地点，找到线索并安全撤离。",566,409,740,54,18,v.TEAL)
	pay_block({"cost":{j[2]:j[3]}},474)
	v.tx("寻访完成后，"+k+"将加入营地",566,553,710,48,18,v.GOLD)
	if s.stage!="camp":return
	if active and s.clue:v.button("邀请入营",1046,631,260,51,v.act.bind("invite",k),1,18).disabled=s[g.world.materials[j[2]].stock]<j[3]
	elif active:v.button("放弃寻访",1046,631,260,51,v.act.bind("cancel_seek",k),4,17)
	else:
		var locked=s.quest!="done" or s.invite!=""
		v.button("完成序章后解锁" if s.quest!="done" else "已有寻访" if locked else "接取寻访",1046,631,260,51,v.act.bind("seek",k),1,18).disabled=locked

func personal(k):
	var j=g.Jobs.WORK[k]
	var active=s.errands.has(k)
	heading(j[0],"个人委托    ·    "+k,g.world.npc[k][0])
	pay_block({"cost":{j[1]:j[2]}},440)
	v.tx("声望 +10",566,553,710,48,18,v.GOLD)
	if s.stage=="camp":
		v.button("交付物资" if active else "接取委托",1046,631,260,51,v.act.bind("deliver" if active else "errand",k),1,18).disabled=active and s[g.world.materials[j[1]].stock]<j[2]

func entry_list():
	var items={}
	if section==0 and s.quest!="done":
		items.opening=["寻找铁甲战士","序章    ·    "+("可复命" if s.quest=="return" else "进行中")]
	if section<2:
		var k=C.PEOPLE[section]
		if k in s.crew and s.quest=="done":
			var row=C.story(g,k)
			items[k]=[row.get("title","本章已完成"),k+"    ·    "+("已完成" if not row else "可提交" if C.ready(g,k) else "进行中" if k in s.taking else "可接取")]
		if k in s.crew and s.quest=="done":
			var n=s.tales[k]
			for offset in range(n-1,-1,-1):
				items["past/"+str(offset)]=[g.world.story.lines[k][offset].title,"第 %d 节    ·    已完成"%(offset+1)]
		if section==1:
			var names=g.Jobs.INVITES.keys().filter(func(who):return who not in s.crew and (who!=C.H or s.invite==C.H))
			if s.invite in names:
				names.erase(s.invite)
				names.push_front(s.invite)
			for who in names:items["invite/"+who]=[g.Jobs.INVITES[who][0],who+"    ·    "+("线索已带回" if s.clue else "寻访中" if who==s.invite else "寻访") if who==s.invite else who+"    ·    寻访"]
			for who in s.crew:
				if who not in C.PEOPLE and who in g.Jobs.WORK:items["job/"+who]=[g.Jobs.WORK[who][0],who+"    ·    "+("已接取" if who in s.errands else "个人委托")]
	elif section==2:
		for key in s.contracts.filter(func(c):return c in s.boards[person])+s.boards[person]:
			if key in items:continue
			var row=C.task(g,key)
			var tag=("可交付" if C.funded(g,row) else "已接取") if key in s.contracts else "声望 +"+str(row.xp)
			items[key]=[row.title,key.get_slice("/",0)+"    ·    "+tag]
	return items

func board():
	var home=s.stage=="camp"
	v.tx("密林手记",84,83,334,60,33,v.GOLD)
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
	else:v.tx("密林上篇" if section==0 else "旅人的故事",102,195,330,43,21,v.GOLD)
	var show_chapter=section==0 and s.quest=="done"
	var top=254
	if show_chapter:
		var art=v.Camp.new(v).ancient_art("neow")
		var model=v.Motion.sprite(v.book,art,Vector2(281,317),Vector2(349,150))
		model.modulate=Color("d4efec")
		v.tx("猎人的踪迹",112,394,224,34,19,v.GOLD)
		v.tx("%d / 8"%s.tales[C.N],348,394,104,34,16,v.TEAL,2)
		for n in 8:
			v.panel(114+43*n,439,37,6,"70d4c0" if n<s.tales[C.N] else "daaa57" if n==s.tales[C.N] else "384652","817255",2)
		top=469
	var saved=v.begin_scroll("ledger",91,top,397,650-top,jobs.size()*80+5)
	var i=0
	for key in jobs:
		var y=i*80
		var hot=key==selected and not closing
		var b=v.button("",2,y,367,72,choose.bind(key),3 if hot else 5,16)
		b.mouse_filter=Control.MOUSE_FILTER_PASS
		if hot:v.panel(19,y+16,4,42,"fbd285","fbd285",2)
		v.tx(jobs[key][0],40,y+6,316,35,19,v.GOLD if hot else v.IVORY)
		v.tx(jobs[key][1],40,y+36,316,29,15,v.TEAL if hot else v.DIM)
		i+=1
	v.book=saved
	var tip="普通委托    %d / 3      ·      撤离后刷新"%s.contracts.size() if section==2 else "安全撤离，带回线索" if section==1 else "点击已完成的章节回顾对话" if show_chapter else "捏奥    ·    寻找铁甲战士"
	v.tx(tip,86,663,401,40,16,v.DIM,1)
	if closing:
		heading(closing.title,closing_for+"    ·    已完成",closing.end)
		v.tx("已领取报酬",566,429,731,61,22,v.TEAL)
		reward_line(closing)
		v.button("继续",1046,631,260,51,done,1,18)
	elif selected=="":v.tx("安全撤离后，回来看看新的委托。" if section==2 else "暂无线索",575,382,726,80,22,v.DIM,1)
	elif selected.begins_with("past/"):
		var k=C.PEOPLE[section]
		var row=g.world.story.lines[k][int(selected.get_slice("/",1))]
		heading(row.title,k+"    ·    已完成",row.prompt)
		v.tx("「"+row.end+"」",568,410,746,100,19,v.TEAL,0,true)
		reward_line(row)
	elif selected=="opening":opening()
	elif selected in C.PEOPLE:chapter(selected)
	elif selected.begins_with("job/"):personal(selected.get_slice("/",1))
	elif selected.begins_with("invite/"):invite(selected.get_slice("/",1))
	else:contract(selected)
	if not home:v.tx("远征中    ·    回到营地后可接取和提交任务",549,719,800,30,15,v.DIM,2)

func picker():
	for j in C.PEOPLE.size():
		var k=C.PEOPLE[j]
		if k in s.crew:
			var label=k+("    %d / %d"%[s.boards[k].size(),C.capacity(s,k)] if section==2 else "")
			v.button(label,94+192*j,195,185,43,select_person.bind(k),3 if person==k else 0,16)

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
	var items=[]
	if l==0:items.append("基础教学")
	if l and l%3==0:items.append("委托展示 "+str(3+int(l/3))+" 条")
	if l==3:items.append("开放"+g.relic(g.Jobs.WORK[k][3])[0]+"购买")
	if k==C.N:
		if l in [1,7]:items.append("安全箱 "+str(1 if l==1 else 2)+" 格")
		for id in C.TIDES:
			var t=C.TIDES[id]
			for i in 3:
				if t[4+i]==l:items.append(["赐福","购买","打造"][i]+" · "+t[0])
	else:
		if l in [1,4,8,12]:items.append("护身符   力量 +"+str(1+int(l/4)))
		for id in C.RUNES:
			if l==C.RUNES[id][1]:items.append(g.relic(id)[0]+"附魔")
	var names=[]
	for key in g.cards:
		var c=g.cards[key]
		if c.who==g.Jobs.MENTORS[k] and g.Jobs.need(c)==C.XP[l] and not g.requires_ally(key):
			names.append(g.cname(key)+(" · 稀有" if c.tier==1 else ""))
	if names:items.append("新课 "+str(names.size())+" 张")
	return ["    ".join(items), "、".join(names)]

func rewards():
	var k=person
	var lv=C.level(s,k)
	var camp=s.stage=="camp"
	v.panel(74,180,422,541,"0d1e29ef","71624d",15)
	picker()
	reputation(k,111,266,345)
	v.ornament(281,337,347)
	for j in 2:
		var name="等级与解锁" if j==0 else "涅奥的宝库" if k==C.N else "军团附魔"
		v.button(name,112,361+j*61,345,47,page.bind(j),1 if reward_page==j else 0,18)
	if camp:trade(k,114,530,338)
	v.panel(519,180,843,541,"102330f4","a8895c",15)
	if reward_page==0:
		v.tx(k+"    ·    声望历程",562,197,482,42,23,v.GOLD)
		v.tx("本章上限    12 级",1041,197,276,42,17,v.DIM,2)
		var saved=v.begin_scroll("levels",548,260,793,440,13*102)
		for i in 13:
			var y=i*102
			var open_now=i<=lv
			var row=unlocks(k,i)
			v.panel(3,y,762,96,"1c393df5" if lv==i else "0d1c28dc","ce9f5c" if lv==i else "39505d")
			v.tx("%02d"%i,10,y+8,88,45,25,v.GOLD if open_now else v.DIM,1)
			v.tx(str(C.XP[i]),10,y+50,88,33,16,v.TEAL if open_now else v.DIM,1)
			v.tx(row[0],111,y+7,640,37,16,v.GOLD if open_now else v.IVORY)
			v.tx(row[1] if row[1] else ("已开放" if open_now else "尚未开放"),111,y+40,637,50,15,v.TEAL if open_now else v.DIM,0,true)
		v.book=saved
	elif k==C.N:tides(lv,camp)
	else:runes(lv,camp)

func tides(lv,camp):
	v.tx("出发赐福   ·   "+(C.TIDES[s.bless][0] if s.bless else "未选择"),557,190,561,45,23,v.GOLD)
	v.tx("赐福不占装备位，出发时自动生效。购买和打造的遗物随身携带时有遗失风险。",559,236,772,33,16,v.DIM)
	var old=v.begin_scroll("tides",544,286,805,414,C.TIDES.size()*192)
	var i=0
	for id in C.TIDES:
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

func runes(lv,camp):
	v.tx("铁甲战士的护身符    ·    神话",647,201,487,49,22,v.C[3])
	v.tx("力量 +%d     每 4 级再提升 1 点"%C.strength(s),647,251,453,38,17,v.TEAL)
	seal(555,198,80)
	v.button("摘下" if s.charm else "佩戴" if lv else "1 级解锁",1149,221,167,47,v.act.bind("charm",""),1,18).disabled=not camp or not lv
	v.ornament(938,302,763)
	v.tx("军团附魔    ·    学会后永久增强所有同名遗物",559,315,735,35,17,v.DIM)
	var i=0
	for id in C.RUNES:
		var t=C.RUNES[id]
		var y=357+i*86
		v.icon(id+":0",562,y+8,53)
		v.tx(g.relic(id)[0]+"    ·    "+t[0]+"    "+g.relic(id)[1]+" +"+str(t[2]),640,y,480,35,18,v.GOLD)
		v.tx(materials(t[3]),640,y+36,486,31,16,v.IVORY)
		var b=v.button("已学会" if id in s.runes else "附魔" if lv>=t[1] else "%d 级解锁"%t[1],1158,y+10,154,44,v.act.bind("rune",id),3,16)
		b.disabled=not camp or lv<t[1] or id in s.runes
		b.tooltip_text=cost_tip(t[3])
		i+=1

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
			b.disabled=not i and s.safe.size()>=C.box_size(s)
			v.icon(item,24,j*68+9,42)
			v.tx(g.item_title(item),85,j*68+6,439,48,18,v.IVORY)
		if not area:v.tx("空",32,64,469,75,23,v.DIM,1)
		v.book=prev

func loadout():
	var blessing=C.TIDES[s.bless][0] if s.bless else "未选择"
	return "捏奥   ·   "+blessing+"\n铁甲战士的护身符   ·   "+("力量 +"+str(C.strength(s)) if s.charm else "未佩戴")

func departure():
	person=C.N if C.level(s,C.N)>=2 else C.I
	section=3
	reward_page=1
	closing={}
	v.go("journal")

func select_person(k):
	v.notice=""
	person=k
	closing={}
	selected=""
	v.card_scroll.clear()
	v.render()
