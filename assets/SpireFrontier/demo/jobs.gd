extends RefCounted

# A contract belongs to its giver. The camp can sell a different grade of
# the same relic, but it cannot bypass a reserved grade at the workshop.
const MENTORS={"铁甲战士":"战士","静默猎手":"猎人","捏奥":"游荡者"}
const NEED=[0,10,20,30]
# title, material, quantity, unlocked relic
const WORK={
	"捏奥":["余烬中的新生","essence",2,"blood_vial:1"],
	"达弗":["重砌门阶","stone",4,"anchor:2"],
	"诺奴佩普":["沉入水底的光","essence",2,"oddly_smooth_stone:2"],
	"欧洛巴斯":["石中回音","stone",4,"bag_of_marbles:2"],
	"佩尔":["褪色的花环","herb",4,"blood_vial:2"],
	"坦克斯":["不沉的铁锚","stone",5,"anchor:3"],
	"特兹卡塔拉":["燃尽后的结晶","essence",3,"vajra:3"],
	"瓦库":["幽暗中的灯火","essence",2,"lantern:2"],
	"铁甲战士":["重磨剑锋","stone",3,"vajra:1"],
	"静默猎手":["淬毒的叶片","herb",3,"oddly_smooth_stone:1"],
	"储君":["冠冕的碎片","essence",2,"bag_of_marbles:3"],
	"观者":["静心之香","herb",3,"bag_of_preparation:1"],
	"亡灵契约师":["逝者的药引","herb",4,"blood_vial:3"],
	"愚者":["口袋里的石子","stone",3,"bag_of_marbles:1"],
	"故障机器人":["核心的余光","essence",2,"vajra:2"],
	"药师·芦苇":["野外药圃","herb",3,"strawberry:0"],
	"巡林人·萨因":["照亮归途","herb",3,"lantern:0"],
	"铁匠·烬锤":["修补铸炉","stone",4,"anchor:1"]
}

static func owner(key):
	for name in WORK:
		if WORK[name][3]==key:return name
	return ""

static func present(s,name):
	return name in WORK and (name in s.crew or name=="铁匠·烬锤" or name in ["捏奥","达弗","诺奴佩普","欧洛巴斯","佩尔","坦克斯","特兹卡塔拉","瓦库"])

static func interact(g,op,arg):
	var s=g.s
	var name=arg.get_slice("/",0)
	if not present(s,name):return g.refuse("这位旅人还没有回营")
	var rep=s.rep.get(name,0)
	var job=WORK[name]
	match op:
		"report_job":
			if name!="捏奥" or s.quest!="return" or "铁甲战士" not in s.crew:return false
			s.quest="done"
			s.rep[name]=rep+10
			s.dust+=2
			s.news="寻找铁甲战士已完成   ·   捏奥声望 +10    精华 +2"
		"errand":
			if s.errands.has(name):return false
			s.errands[name]=true
			s.news="已接取   ·   "+job[0]
		"deliver":
			if not s.errands.has(name):return false
			var mat=g.world.materials[job[1]]
			if s[mat.stock]<job[2]:return g.refuse(mat.name+"不足")
			s[mat.stock]-=job[2]
			s.errands.erase(name)
			s.rep[name]=rep+10
			s.news=job[0]+"已完成   ·   "+name+"声望 +10"
		"lesson":
			var key=arg.get_slice("/",1)
			if not name in MENTORS or not g.cards.has(key) or g.card(key).who!=MENTORS[name] or g.requires_ally(key):return false
			var t=g.grade(key)
			if rep<NEED[t]:return g.refuse("声望不足")
			if not g.pay(2+t,1,t*2):return false
			s.stash.append(key)
			s.news="学会了「"+g.cname(key)+"」   ·   已存入仓库"
		"trade":
			var key=job[3]
			var t=g.grade(key)
			if rep<10:return g.refuse("声望不足")
			if s.relics.any(func(k):return k.get_slice(":",0)==key.get_slice(":",0) and g.grade(k)>=t):return g.refuse("已有同等或更高品质的遗物")
			if not g.pay(2+t,0,1+2*t):return false
			g.equip(key)
			s.news="已装备 "+g.item_title(key)
		_:return false
	return true
