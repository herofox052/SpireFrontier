extends RefCounted

# Permanent rewards are derived from level. Loading an old profile, changing
# maps and receiving a second settlement can never stack a milestone twice.
static func health(lv):return clampi(lv-1,0,40)
static func minimum(lv):return maxi(12,18-int(lv/6))
static func strength(lv):return mini(3,int(lv/10))
static func guard(lv):return 2*mini(3,int((lv+5)/10))
# The limits include promoted starter cards. Blessings have a separate slot.
static func cards(lv,t):
	return [-1,4+2*(lv-1),2+mini(3,int(lv/10)),1+mini(3,int(lv/13))][t]
const RELIC_LIMIT=10
static func relic_slots(_lv):return RELIC_LIMIT
static func potion_slots(lv):return 12+mini(20,int(lv/2))
static func relics(lv,t):
	return [relic_slots(lv),relic_slots(lv),2+mini(2,int((lv+10)/20)),1+mini(2,int(lv/20))][t]
static func potions(lv,t):
	return [potion_slots(lv),potion_slots(lv),3+mini(14,int(lv/3)),2+mini(8,int(lv/5))][t]

static func differences(g,lv):
	var gain=health(lv)-health(lv-1)
	var lines=["生命上限增加 %d 点。"%gain if gain else "升级提供的额外生命值已达上限（40 点）。"]
	var caps=[]
	if guard(lv)>guard(lv-1):lines.append("每场战斗开始时额外获得 2 点格挡。")
	if strength(lv)>strength(lv-1):lines.append("每场战斗开始时额外获得 1 点力量。")
	if minimum(lv)<minimum(lv-1):lines.append("出发所需的最少卡牌数从 %d 张降至 %d 张。"%[minimum(lv-1),minimum(lv)])
	if g.capacity_at(lv)>g.capacity_at(lv-1):
		lines.append("背包容量从 %d 格扩至 %d 格。"%[g.capacity_at(lv-1),g.capacity_at(lv)])
	for t in range(1,4):
		if cards(lv,t)>cards(lv-1,t):
			caps.append("卡组能携带的%s卡上限从 %d 张提高到 %d 张。"%[g.TIERS[t],cards(lv-1,t),cards(lv,t)])
	for t in [2,3]:
		if relics(lv,t)>relics(lv-1,t):
			caps.append("出发时能携带的%s遗物上限从 %d 件提高到 %d 件。"%[g.TIERS[t],relics(lv-1,t),relics(lv,t)])
	if potion_slots(lv)>potion_slots(lv-1):
		caps.append("出发时能携带的药水总数从 %d 瓶提高到 %d 瓶。"%[potion_slots(lv-1),potion_slots(lv)])
	for t in [2,3]:
		if potions(lv,t)>potions(lv-1,t):
			caps.append("出发时能携带的%s药水上限从 %d 瓶提高到 %d 瓶。"%[g.TIERS[t],potions(lv-1,t),potions(lv,t)])
	return ["\n".join(lines),"\n".join(caps)]

static func summary(g):
	var lv=g.s.lv
	var lines=[
		"游荡者 %d 级    升级使生命上限增加了 %d 点。"%[lv,health(lv)],
		"每场战斗开始时额外获得 %d 点力量和 %d 点格挡。"%[strength(lv),guard(lv)],
		"常驻背包容量为 %d 格，最多可扩至 %d 格。"%[g.capacity_at(lv),g.BAG_LIMIT],
		"出发时卡组至少需要 %d 张牌，普通卡数量不限。"%minimum(lv),
		"卡组最多可带 %d 张稀有卡、%d 张传说卡、%d 张神话卡。"%[cards(lv,1),cards(lv,2),cards(lv,3)],
		"出发时最多带 %d 件遗物，赐福另计。"%relic_slots(lv),
		"其中传说遗物最多 %d 件，神话遗物最多 %d 件。"%[relics(lv,2),relics(lv,3)],
		"出发时最多带 %d 瓶药水。"%potion_slots(lv),
		"其中传说药水最多 %d 瓶，神话药水最多 %d 瓶。"%[potions(lv,2),potions(lv,3)],
		"","升至 %d 级后"%(lv+1)]
	lines.append_array(differences(g,lv+1))
	return "\n".join(lines)
