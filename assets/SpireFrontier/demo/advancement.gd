extends RefCounted

# Permanent rewards are derived from level. Loading an old profile, changing
# maps and receiving a second settlement can never stack a milestone twice.
static func health(lv):return clampi(lv-1,0,40)
static func minimum(lv):return maxi(12,18-int(lv/6))
static func strength(lv):return mini(3,int(lv/10))
static func guard(lv):return 2*mini(3,int((lv+5)/10))
static func cards(lv,t):
	return [-1,1+mini(lv,3)+int(maxi(0,lv-3)/2),int(lv/2),int((lv+1)/4)][t]
static func relics(lv,t):
	return mini(10,[-1,3+int(lv/3),2+int(lv/4),1+int(lv/6)][t])

static func differences(g,lv):
	var gain=health(lv)-health(lv-1)
	var lines=["生命上限 +%d"%gain if gain else "升级获得的生命加成已达上限"]
	var caps=[]
	if guard(lv)>guard(lv-1):lines.append("初始格挡 +2")
	if strength(lv)>strength(lv-1):lines.append("初始力量 +1")
	if minimum(lv)<minimum(lv-1):lines.append("牌组最低 %d 张"%minimum(lv))
	var slots=g.capacity_at(lv)-g.capacity_at(lv-1)
	if slots:lines.append("背包 +%d"%slots)
	for t in range(1,4):
		if cards(lv,t)>cards(lv-1,t):caps.append("%s牌 %d → %d"%[g.TIERS[t],cards(lv-1,t),cards(lv,t)])
		if relics(lv,t)>relics(lv-1,t):caps.append("%s遗物 %d → %d"%[g.TIERS[t],relics(lv-1,t),relics(lv,t)])
	return ["    ".join(lines),"    ".join(caps)]

static func summary(g):
	var lv=g.s.lv
	return "生命上限 +%d    初始力量 +%d    初始格挡 +%d\n常驻背包    %d / %d 格\n牌组最低 %d 张，普通牌不限，初始赠牌另计\n卡牌名额    稀有 %d    传说 %d    神话 %d\n出发遗物    稀有 %d    传说 %d    神话 %d\n\n下一级    %s\n%s"%[health(lv),strength(lv),guard(lv),g.capacity_at(lv),g.BAG_LIMIT,minimum(lv),cards(lv,1),cards(lv,2),cards(lv,3),relics(lv,1),relics(lv,2),relics(lv,3),differences(g,lv+1)[0],differences(g,lv+1)[1]]
