extends RefCounted

# The suffix is part of a physical item, before a card's wear/slot markers.
# Relic counters and charge ticks are always read from the unsealed key.
const MARK="!seal_"
const MAX_WORN=3
const LEGION="LegionI"
const CARD_COST={"essence":4,"energy":5}
const RELIC_COST={"essence":6,"energy":6,"ore":5}

static func seal(key):
	if MARK not in key:return ""
	return key.get_slice(MARK,1).get_slice("~",0).get_slice("@",0).get_slice("#",0).trim_suffix("+")

static func strip(key):
	return key.replace(MARK+seal(key),"") if MARK in key else key

static func suffix(key):return MARK+seal(key) if MARK in key else ""

static func valid(g,key,kind):
	if MARK not in key:return true
	var id=seal(key)
	return key.count(MARK)==1 and id in g.world.bonds and g.world.bonds[id].kind==kind

static func worn(s):
	# Keep the original boolean readable by older UI and the opening strength hook.
	var ids=s.get("keepsakes",[]).duplicate()
	if s.get("charm",false) and LEGION not in ids:ids.push_front(LEGION)
	return ids

static func allowed(g,id,stats=null):
	if id not in g.world.bonds:return false
	var row=g.world.bonds[id]
	return row.owner in g.s.crew and g.Chronicle.level(stats if stats!=null else g.s,row.owner)>=row.rank

static func validate_loadout(g,d):
	var ids=d.get("keepsakes",[LEGION] if d.charm else [])
	if not ids is Array or ids.size()>MAX_WORN or (LEGION in ids)!=d.charm:return false
	for id in ids:
		if not id is String or ids.count(id)!=1 or not allowed(g,id,d) or g.world.bonds[id].kind!="charm":return false
	for zone in ["deck","relics","vault","stash","bag","departure","safe"]:
		var items=g.s.get(zone,[])
		if not items is Array:return false
		for key in items:
			if not key is String:return false
			if MARK not in key:continue
			var id=seal(key)
			if not allowed(g,id,d):return false
			if zone in ["deck","stash","departure"] and g.world.bonds[id].kind!="card":return false
			if zone in ["relics","vault"] and g.world.bonds[id].kind!="relic":return false
	g.s.keepsakes=ids.duplicate()
	return true

static func migrate(g):
	# Called only for locally restored saves after legacy ownership was validated.
	var s=g.s
	if not s.runes and not s.inks:return
	for id in s.runes:
		for mat in g.Chronicle.RUNES[id][3]:
			s[g.world.materials[mat].stock]+=g.Chronicle.RUNES[id][3][mat]
	for mat in g.Chronicle.INK_COST:
		s[g.world.materials[mat].stock]+=s.inks.size()*g.Chronicle.INK_COST[mat]
	s.inks.clear()
	s.runes.clear()
	s.news="旧附魔已解除，所用材料已退回仓库。可在居民的声望页重新附魔。"

static func toggle(g,id):
	if g.s.stage!="camp" or not allowed(g,id) or g.world.bonds[id].kind!="charm":return false
	var ids=worn(g.s)
	if id in ids:ids.erase(id)
	elif ids.size()>=MAX_WORN:return g.refuse("最多佩戴三件信物，请先摘下一件。")
	else:ids.append(id)
	g.s.keepsakes=ids
	g.s.charm=LEGION in ids
	g.s.news=("已佩戴" if id in ids else "已摘下")+g.world.bonds[id].name
	return true

static func amount_at(row,level):
	return row.amount+(int(level/row.step) if row.step else 0)

static func amount(g,id):
	var row=g.world.bonds[id]
	return amount_at(row,g.Chronicle.level(g.s,row.owner))

static func charm_text(row,level):
	return "每场战斗第 %d 回合开始时，%s。"%[row.turn,row.text.replace("{n}",str(amount_at(row,level)))]

static func text(g,id):
	var row=g.world.bonds[id]
	if row.kind=="charm":return charm_text(row,g.Chronicle.level(g.s,row.owner))
	var timing="每场首次打出时，" if row.kind=="card" else "第 %d 回合开始时，"%row.turn
	return timing+row.text.replace("{n}",str(amount(g,id)))+"。"

static func note(g,key):
	var id=seal(key)
	if id not in g.world.bonds:return ""
	return "【"+g.world.bonds[id].name+"】"+text(g,id)

static func apply(g,arg):
	var s=g.s
	var parts=arg.split("/")
	if s.stage!="camp" or parts.size()!=3 or not parts[1].is_valid_int():return false
	var zone=parts[0]
	var i=int(parts[1])
	var id=parts[2]
	if zone not in ["deck","stash","relics","vault"] or i<0 or i>=s[zone].size():return false
	var key=s[zone][i]
	var base=strip(key)
	var card=zone in ["deck","stash"]
	if id=="clear":
		if not seal(key):return false
		s[zone][i]=base
		s.news="已解除附魔，材料不返还。"
		return true
	if seal(key):return g.refuse("每件物品只可附魔一次，请先解除旧附魔。")
	if not allowed(g,id) or g.world.bonds[id].kind!=("card" if card else "relic"):return false
	var token=g.instance_id(base) if card else base
	var next=token+MARK+id+base.substr(token.length())
	if not (g.valid_card(next) if card else g.valid_relic(next)):return false
	if not g.pay_materials(CARD_COST if card else RELIC_COST):return false
	s[zone][i]=next
	s.news=g.item_title(base)+"已附魔「"+g.world.bonds[id].name+"」。"
	return true

const TANX_STATS={"TanxVigor":"活力","TanxStretch":"拉伸","TanxDexterity":"敏捷","TanxStrength":"力量"}

# Both the level preview and the combat request use the same cumulative values.
static func tanx_stats(rank):
	var level=clampi(rank,0,28)
	var extra=int(level>=24)
	return {"TanxVigor":int(level/4)+extra,
		"TanxStretch":maxi(0,int(level/3)-2)+extra,
		"TanxDexterity":int(level>=27),"TanxStrength":int(level>=28)}

static func combat(g):
	var effects=[]
	var stats=tanx_stats(g.Chronicle.level(g.s,"坦克斯"))
	for id in stats:
		if stats[id]>0:effects.append({"id":id,"n":stats[id]})
	for id in worn(g.s):
		if id!=LEGION:effects.append({"id":id,"n":amount(g,id)})
	for k in g.s.relics:
		var id=seal(k)
		if id:effects.append({"id":id,"n":amount(g,id)})
	return effects
