extends RefCounted

# A living graft reserves one slot without becoming a transferable item.
# The expedition delta is committed only on safe extraction.
const OWNER="佩尔"
const THRESHOLDS=[10,24,68,95]
const NAMES={"pael_gore":"角","pael_hide":"甲","pael_heart":"心"}
const RELICS={
	"pael_gore":["血肉之角","活力",[4,6,9,12]],
	"pael_hide":["血肉之甲","初始格挡",[6,9,13,18]],
	"pael_heart":["血肉之心","战后回血",[1,2,3,4]]
}

static func register(g):
	for key in RELICS:g.world.relics[key]=RELICS[key].duplicate(true)

static func available(s):return OWNER in s.crew
static func id(s):return s.get("pael",{}).get("id","")
static func gained(s):return s.get("pael",{}).get("gained",0)
static func points(s):return s.get("pael",{}).get("saved",0)+gained(s)
static func grade(s):
	var total=points(s)
	for tier in range(THRESHOLDS.size()-1,-1,-1):
		if total>=THRESHOLDS[tier]:return tier
	return -1

static func slots(s):return int(id(s)!="" and s.stage not in ["camp","report"] and not s.has("door"))

static func select(g,key):
	var s=g.s
	if s.stage!="camp" or not available(s) or (key!="" and key not in NAMES):return false
	if points(s)>0:return g.refuse("幼体已经开始成长，孵化后才能重新选择。")
	if key=="":
		if not id(s):return false
		s.erase("pael")
		s.news="已将幼体交还佩尔。"
		return true
	s.pael={"id":key,"saved":0,"gained":0}
	s.news="已选择「%s」幼体，出发后占用 1 格背包。"%NAMES[key]
	return true

static func win(g,kind):
	var s=g.s
	if not id(s) or s.stage in ["camp","report"] or s.has("door"):return
	var n=3 if kind=="boss" else 2 if kind=="elite" else 1
	s.pael.gained+=mini(n,THRESHOLDS[-1]-points(s))

static func can_harvest(s):
	return s.stage=="camp" and available(s) and id(s) in RELICS and gained(s)==0 and grade(s)>=0

static func harvest(g):
	var s=g.s
	if not can_harvest(s):return false
	var key=id(s)+":"+str(grade(s))
	s.erase("pael")
	s.vault.append(key)
	s.news="「%s」已孵化，存入遗物藏品库。"%g.item_title(key)
	return true

static func finish(s,win):
	if not id(s) or s.has("door"):return
	if not win:
		s.erase("pael")
		return
	s.pael.saved=points(s)
	s.pael.gained=0

static func valid(s,value,departure):
	if not value is Dictionary:return false
	if value.is_empty():return true
	if value.size()!=3 or not available(s) or value.get("id") not in NAMES:return false
	for field in ["saved","gained"]:
		if not value.get(field) is int or value[field]<0 or value[field]>THRESHOLDS[-1]:return false
	if value.saved+value.gained>THRESHOLDS[-1]:return false
	if departure or s.stage in ["camp","report"] or s.has("door"):return value.gained==0
	return value.gained<=s.get("cleared",0)*3

static func restore(g):
	return valid(g.s,g.s.get("pael",{}),false)

static func load_party(g,d):
	var value=d.get("pael",{})
	if not valid(g.s,value,true):return false
	if value.is_empty():g.s.erase("pael")
	else:g.s.pael=value.duplicate()
	return true
