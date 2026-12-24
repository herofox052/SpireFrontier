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
	var lines=["生命上限 +%d"%gain if gain else "升级获得的生命加成已达上限"]
	var caps=[]
	if guard(lv)>guard(lv-1):lines.append("初始格挡 +2")
	if strength(lv)>strength(lv-1):lines.append("初始力量 +1")
	if minimum(lv)<minimum(lv-1):lines.append("牌组最低 %d 张"%minimum(lv))
	var slots=g.capacity_at(lv)-g.capacity_at(lv-1)
	if slots:lines.append("背包 +%d"%slots)
	if potion_slots(lv)>potion_slots(lv-1):lines.append("随身药水 +1")
	for t in range(1,4):
		if cards(lv,t)>cards(lv-1,t):caps.append("%s牌 %d → %d"%[g.TIERS[t],cards(lv-1,t),cards(lv,t)])
		if t>=2 and potions(lv,t)>potions(lv-1,t):caps.append("%s药水 %d 瓶"%[g.TIERS[t],potions(lv,t)])
		if t>=2 and relics(lv,t)>relics(lv-1,t):caps.append("%s遗物 %d → %d"%[g.TIERS[t],relics(lv-1,t),relics(lv,t)])
	return ["    ".join(lines),"    ".join(caps)]

static func summary(g):
	var lv=g.s.lv
	return "\n".join([
		"生命上限 +%d    初始力量 +%d    初始格挡 +%d"%[health(lv),strength(lv),guard(lv)],
		"常驻背包 %d / %d 格    牌组至少 %d 张"%[g.capacity_at(lv),g.BAG_LIMIT,minimum(lv)],
		"卡牌上限    普通不限    稀有 %d    传说 %d    神话 %d"%[cards(lv,1),cards(lv,2),cards(lv,3)],
		"出发遗物 %d 件    传说 %d    神话 %d    赐福另计"%[relic_slots(lv),relics(lv,2),relics(lv,3)],
		"出发药水 %d 瓶    传说 %d    神话 %d"%[potion_slots(lv),potions(lv,2),potions(lv,3)],
		"下一级    "+differences(g,lv+1)[0],differences(g,lv+1)[1]])
