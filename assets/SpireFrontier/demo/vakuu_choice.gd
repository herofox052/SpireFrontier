extends RefCounted

# Use the same front illustrations as the campaign's status cards.
const PORTRAITS={
	"溺水":"disruption/drowning","噬光":"disruption/eclipse","孢囊":"disruption/pod","迷途":"disruption/lost",
	"浮尘":"astral/drift","残照":"astral/glare","过热":"astral/searing","失联":"astral/farewell",
	"缠丝":"burrow/silken","蛀页":"burrow/gnaw","沙幕":"burrow/grit","碎光":"burrow/splinter",
	"冻锁":"foundry/frozen","过载":"foundry/overload","传票":"foundry/writ","泼洒":"foundry/spill",
	"流沙倒灌":"dune/reflux","流沙倒灌（无虚无）":"dune/reflux","废稿":"finale/rejected"}

static func draw(v):
	var offers=v.s.curse_offers
	var carried=v.s.get("retained",[])
	var totals={}
	var value=0
	for item in carried:
		totals[item.name]=totals.get(item.name,0)+1
		value+=item.value
	v.panel(144,94,1152,623,"081521fb","b69766",18).name="VakuuChoice"
	v.panel(153,103,1134,605,"102331","4f515d",13)
	v.tx("保留干扰牌",194,119,358,50,30,v.GOLD)
	v.tx("每场战斗可保留多种干扰牌，每种限 1 张。",604,126,632,40,18,v.IVORY,2)
	v.ornament(720,183,1056)
	v.diary.quote("瓦库","你留下的牌，从下一场战斗起，场场都会混进你的牌库。活着回来，我就把它们换成诅咒力量。",187,198,1065,88)
	v.panel(188,303,347,316,"101c29","454757",11)
	v.tx("本次远征已保留",209,311,201,40,19,v.TEAL)
	v.tx("%d 张"%carried.size(),407,311,104,40,19,v.IVORY,2)
	var old=v.begin_scroll("RetainedCurses",206,356,317,171,totals.size()*36)
	var y=0
	for title in totals:
		v.tx(title,3,y,212,35,17,v.IVORY)
		v.tx("×%d"%totals[title],216,y,69,35,17,v.GOLD,2)
		y+=36
	if not totals:v.tx("还没有保留干扰牌。",2,54,288,45,16,v.DIM,1)
	v.book=old
	v.ornament(362,539,293)
	v.material_icon("curse_power",208,557,39)
	v.tx("撤离可得诅咒力量",258,555,182,43,16,"ddbbef")
	v.tx("×%d"%value,439,555,71,43,19,v.GOLD,2).name="RetainedValue"
	var saved=v.begin_scroll("CurseOffers",556,303,711,316,offers.size()*107)
	for i in offers.size():
		var item=offers[i]
		var top=i*107+2
		v.panel(3,top,683,98,"1c2c3b","635773",11)
		var art=PORTRAITS.get(item.name,"")
		if not art or not v.image("res://SpireFrontier/demo/art/"+art+".tres",15,top+9,120,80):
			v.material_icon("curse_power",40,top+14,70)
		v.tx(item.name,156,top+8,337,40,21,v.GOLD)
		v.tx("安全撤离可获得 %d 份诅咒力量。"%item.value,156,top+47,340,39,16,v.IVORY)
		var keep=v.button("保留这张牌",516,top+25,151,48,v.act.bind("keep_curse",item.id),3,17)
		keep.name="KeepCurse_"+str(i)
		keep.mouse_filter=Control.MOUSE_FILTER_PASS
	v.book=saved
	v.tx("保留后无法撤销。远征失败时，保留的牌会消失，无法兑换诅咒力量。",191,645,745,42,16,v.RED)
	v.button("放弃剩余选项，查看战利品",949,637,302,53,v.act.bind("skip_curse"),1,18).name="SkipCurses"
