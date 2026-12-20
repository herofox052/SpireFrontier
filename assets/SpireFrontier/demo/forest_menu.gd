extends RefCounted
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const Seal=preload("res://SpireFrontier/demo/oath_seal.gd")
const TABS=["主线","支线","普通委托","声望奖励"]
var v
var g
var s:
	get:return v.s
var section=0
var selected=""
var person=C.N
var reward_page=0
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
		v.tx("声望达到 %d 解锁购买"%need,x,y+64,w,36,16,v.DIM,1)

func reputation(k,x,y,w):
	var lv=C.level(s,k)
	var xp=s.rep.get(k,0)
	var ratio=1. if lv==C.MAX_RANK else float(xp-C.XP[lv])/(C.XP[lv+1]-C.XP[lv])
	v.tx("声望   %d 级"%lv,x,y,w*.55,31,18,v.TEAL)
	v.tx("%d / %d"%[xp,C.XP[lv+1]] if lv<C.MAX_RANK else "已达上限",x+w*.55,y,w*.45,31,16,v.IVORY,2)
	v.panel(x,y+37,w,6,"071720","34525b",2)
	if ratio>0:v.panel(x,y+37,maxf(3,w*ratio),6,"63cbbb","9edbcb",2)

func talk():
	var k=v.resident
	var available=C.LINES.filter(func(id):return C.unlocked(g,id) and g.world.story.meta[id].owner==k)
	var active=available.filter(func(id):return C.ready(g,id))
	var focus=active[0] if active else available[0] if available else k
	var row=C.story(g,focus) if available else {}
	var speech=g.world.npc[k][0]
	var intro=k==C.N and s.quest!="done"
	if intro:speech="去密林的强盗营地。他一个人撑不了太久。跟他一起杀出重围，带他回来。" if s.quest!="return" else "我听见铠甲碰撞的声音了。谢谢你把他带回来，游荡者。"
	elif row:speech=row.prompt
	elif k!=C.N and C.required_rank(g,k)>C.level(s,k):
		speech="等我们再熟悉些，我还有一件事想告诉你。\n下一章在声望 %d 级开放。"%C.required_rank(g,k)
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
		title="声望 %d 级续写"%C.required_rank(g,k)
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
	heading("寻找铁甲战士","序章    ·    捏奥","我听见了铠甲碰撞的声音。让他留下吧，你们会需要彼此。" if back else "强盗营地的火还没熄。去把那个独自守在火边的战士带回来。")
	v.tx("回到先古圣所，向捏奥复命。" if back else "在强盗营地并肩击退红宝石劫掠者，战后与铁甲战士交谈。",566,420,733,88,19,v.IVORY,0,true)
	v.tx("声望 +10      精华 ×2",566,551,728,41,18,v.GOLD)
	if back and s.stage=="camp" and v.resident!=C.N:v.button("拜访捏奥",1046,634,260,50,v.visit.bind(C.N),1,18)
	elif back and s.stage=="camp":v.button("向捏奥复命",1046,634,260,50,v.act.bind("report_job",C.N),1,18)

func chapter(k):
	var row=C.story(g,k)
	var meta=g.world.story.meta[k]
	heading(row.title,"%s    ·    %s     %d / %d"%[meta.owner,meta.label,s.tales[k]+1,g.world.story.lines[k].size()],row.prompt)
	var text=C.objective_text(g,row)
	if k in s.proven:text="已带回"+row.proof
	elif k in s.found:text="已找到"+row.proof+"，请安全撤离。"
	v.tx(text if text else "交付下列物资",566,404,748,69,18,v.TEAL,0,true)
	pay_block(row,480)
	reward_line(row)
	status_badge("可接取" if k not in s.taking else "可交付" if C.ready(g,k) else "已接取",566,637,125)
	if row.has("step"):
		v.tx("连续行动  ·  中途离开须重来",713,631,330,50,15,v.GOLD)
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
	heading(row.title,k+"    ·    普通委托",row.prompt)
	v.tx("交付物资",566,404,480,40,18,v.GOLD)
	status_badge("可接取" if not signed else "可交付" if C.funded(g,row) else "已接取",1182,404,125)
	pay_block(row,446)
	var sources=[]
	for id in row.cost:
		var source=g.world.materials[id].get("source","")
		if source:sources.append(source)
	v.tx("、".join(sources) if sources else "各地搜刮点可找到常用物资",568,493,752,32,15,v.DIM)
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
			if tag=="可接取":detail+="    ·    声望 +"+str(row.xp)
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
		heading(closing.title,closing_for+"    ·    已完成",closing.end)
		v.tx("已领取报酬",566,429,731,61,22,v.TEAL)
		reward_line(closing)
		v.button("继续",1046,631,260,51,done,1,18)
	elif selected=="":v.tx("安全撤离后，回来看看新的委托。" if section==2 else "暂无线索",575,382,726,80,22,v.DIM,1)
	elif selected.begins_with("past/"):
		var k=selected.get_slice("/",1)
		var row=g.world.story.lines[k][int(selected.get_slice("/",2))]
		heading(row.title,g.world.story.meta[k].owner+"    ·    已完成",row.prompt)
		v.tx("「"+row.end+"」",568,410,746,100,19,v.TEAL,0,true)
		reward_line(row)
	elif selected=="opening":opening()
	elif selected in C.LINES:chapter(selected)
	else:contract(selected)
	if not home:v.tx("远征中    ·    回到营地后可接取和提交任务",549,719,800,30,15,v.DIM,2)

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
		loot.append(g.world.materials[gift.stock].name+" ×"+str(gift.amount))
		if gift.has("plan"):loot.append(g.item_title(gift.plan))
	else:info.append("初识")
	if g.Jobs.trade_need(k)==C.XP[l]:info.append("可购买"+g.item_title(g.Jobs.WORK[k][3]))
	if l and k!=C.N and g.world.story.lines[k].any(func(r):return r.get("rank",0)==l):
		info.append("个人支线续章")
	if l in [3,6,9,12]:info.append("委托栏 +1")
	if k in g.Jobs.MENTORS and (k!="观者" or g.watcher):
		var n=0
		for key in g.cards:
			var c=g.cards[key]
			if c.who==g.Jobs.MENTORS[k] and not g.requires_ally(key) and g.Jobs.need(c)==C.XP[l]:n+=1
		if n:info.append("教学 +%d 张"%n)
	if k==C.N and l in [1,7]:info.append("安全箱 +1")
	if k==C.I and (l==1 or (l and l%4==0)):info.append("护身符力量 +1")
	for id in C.TIDES:
		if C.PATRON.get(id,C.N)!=k:continue
		for j in 3:
			if C.TIDES[id][4+j]==l:info.append(["赐福","购买","打造"][j]+" · "+C.TIDES[id][0])
	for id in C.RUNES:
		if C.smith(id)==k and C.RUNES[id][1]==l:info.append("附魔 · "+C.RUNES[id][0])
	if k==C.COOK:
		for food in C.RECIPES:
			if C.RECIPES[food][0]==l:info.append("炼金釜食谱 · "+food)
	if k==C.WITCH:
		for id in C.PACTS:
			if C.PACTS[id][0]==l:info.append("借咒 · "+id)
	if k==C.EYE and (l+2)%5==0:info.append("卡牌刻印名额 +1")
	if k=="达弗" and l in [3,12,22]:info.append("望远镜 · 视野 +1 圈")
	if k=="诺奴佩普" and l in [3,11,19,27]:info.append("搜刮每种基础材料 +1")
	if k=="坦克斯":
		if l in [4,20]:info.append("力量 +1")
		if l in [9,25]:info.append("敏捷 +1")
		if l and l%7==0:info.append("初始格挡 +3")
	if k=="铁匠·烬锤" and l and l%6==0:info.append("初始格挡 +2")
	if k=="巡林人·萨因" and l in C.RANGER_PACK_RANKS:info.append("常驻背包 +1 格")
	if k=="药师·芦苇" and l and l%9==0:info.append("战后回血 +1")
	return ["    ".join(loot) if loot else "营地相遇","    ".join(info)]

func specialty(lv,camp):
	if person=="佩尔":
		runes(lv,camp)
		return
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
	var ids=s.inks.duplicate()
	for key in s.deck:
		var id=g.card(key).id
		if id not in ids and C.can_ink(g,id):ids.append(id)
	v.tx("星刻   %d / %d    ·    同名牌基础伤害和格挡 +2"%[s.inks.size(),C.ink_slots(s)],552,195,772,50,22,v.GOLD)
	v.tx(materials(C.INK_COST)+"   ·   抹去不返还材料",551,247,771,38,16,v.DIM)
	var saved=v.begin_scroll("inks",550,301,776,387,ids.size()*69)
	for i in ids.size():
		var id=ids[i]
		var key=g.cards.keys().filter(func(c):return g.cards[c].id==id)[0]
		var marked=id in s.inks
		v.tx(g.cname(key)+"    ·    "+g.card(key).who,19,i*69,465,56,19,v.TEAL if marked else v.IVORY)
		v.button("抹去" if marked else "刻印",536,i*69+3,184,49,v.act.bind("inscribe",id),3,17).disabled=not camp or (not marked and s.inks.size()>=C.ink_slots(s))
	v.book=saved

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
	if k==C.I:tabs.append("军团附魔")
	if k in [C.EYE,C.WITCH,"佩尔"]:tabs.append({C.EYE:"卡牌刻印",C.WITCH:"借咒","佩尔":"遗物附魔"}[k])
	if reward_page>=tabs.size():reward_page=0
	for j in tabs.size():
		v.button(tabs[j],112,348+j*56,345,45,page.bind(j),1 if reward_page==j else 0,18)
	if camp:trade(k,114,530,338)
	v.panel(519,180,843,541,"102330f4","a8895c",15)
	if reward_page==0:
		v.tx(k+"    ·    声望历程",562,197,482,42,23,v.GOLD)
		v.tx("声望上限    28 级",1041,197,276,42,17,v.DIM,2)
		var saved=v.begin_scroll("levels",548,260,793,440,C.XP.size()*102)
		for i in C.XP.size():
			var y=i*102
			var open_now=i<=lv
			var row=unlocks(k,i)
			v.panel(3,y,762,96,"1c393df5" if lv==i else "0d1c28dc","ce9f5c" if lv==i else "39505d")
			v.tx("%02d"%i,10,y+8,88,45,25,v.GOLD if open_now else v.DIM,1)
			v.tx(str(C.XP[i]),10,y+50,88,33,16,v.TEAL if open_now else v.DIM,1)
			v.tx(row[0],111,y+7,640,37,16,v.GOLD if open_now else v.IVORY)
			v.tx(row[1] if row[1] else ("已开放" if open_now else "尚未开放"),111,y+40,637,50,15,v.TEAL if open_now else v.DIM,0,true)
		v.book=saved
	elif reward_page==2:specialty(lv,camp)
	elif k!=C.I:tides(lv,camp)
	else:runes(lv,camp)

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

func runes(lv,camp):
	if person==C.I:
		v.tx("铁甲战士的护身符    ·    神话",647,201,487,49,22,v.C[3])
		v.tx("力量 +%d     每 4 级再提升 1 点"%C.strength(s),647,251,453,38,17,v.TEAL)
		seal(555,198,80)
		v.button("摘下" if s.charm else "佩戴" if lv else "1 级解锁",1149,221,167,47,v.act.bind("charm",""),1,18).disabled=not camp or not lv
	else:v.tx("佩尔的浸染    ·    遗物附魔",564,220,713,56,24,v.GOLD)
	v.ornament(938,302,763)
	v.tx("学会后永久增强所有同名遗物",559,315,735,35,17,v.DIM)
	var i=0
	for id in C.RUNES:
		if C.smith(id)!=person:continue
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
	return "先古赐福   ·   "+blessing+"\n铁甲战士的护身符   ·   "+("力量 +"+str(C.strength(s)) if s.charm else "未佩戴")

func departure():
	person=C.N if C.level(s,C.N)>=2 else C.I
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
