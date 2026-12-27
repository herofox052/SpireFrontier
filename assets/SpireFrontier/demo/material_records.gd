extends RefCounted
# Build from the live tables, including native relics registered during setup.
# Only reachable encounters contribute rows. Individual summon/part IDs may
# also have trophy entries, but that does not make them standalone encounters.
var g
var rows={}
const RANK={"weak":"弱敌","normal":"普通","elite":"精英","boss":"首领"}

func _init(model):
	g=model
	for id in g.world.materials:
		var mat=g.world.materials[id]
		rows[id]={"sources":[],"uses":{},"maps":[],"terms":[mat.name],"local":{}}
		if mat.has("chance"):
			source(id,"","各地图  ·  搜刮","普通地区与群落的搜刮点")
			source(id,"","各地图  ·  普通战斗","未获得敌人专属材料时，有机会获得基础物资。")
			if id=="essence":source(id,"","各地图  ·  强敌","击败强敌、精英或首领后也有机会获得。")
	for key in g.world.maps:
		index_map(key,g.world.maps[key])
	index_uses()
	for id in rows:
		var row=rows[id]
		for group in row.uses:
			row.terms.append(group)
			row.terms.append_array(row.uses[group])
		row.terms=normalize(" ".join(row.terms))
		for map in row.local:row.local[map]=normalize(" ".join(row.local[map]))

func source(id,key,where,what):
	var row=rows[id]
	if key!="" and key not in row.maps:row.maps.append(key)
	if [key,where,what] in row.sources:return
	row.sources.append([key,where,what])
	if not row.local.has(key):row.local[key]=[]
	row.local[key].append_array([where,what])

func usage(id,kind,text):
	var groups=rows[id].uses
	if not groups.has(kind):groups[kind]=[]
	if text not in groups[kind]:groups[kind].append(text)

func cost_group(cost,kind,label):
	for id in cost:usage(id,kind,label+" ×"+str(cost[id]))

func index_map(key,map):
	var title=map.title
	for zone in [map.pools]+map.generator.biomes:
		var where=zone.get("name","普通区域")
		var used={}
		for rank in RANK:
			for encounter in zone[rank]:
				if used.has(encounter):continue
				used[encounter]=true
				var site=zone.get("site","") if rank=="boss" else zone.get("elite_site","") if rank=="elite" else ""
				encounter_rows(key,map,where,encounter,RANK[rank]+(" · "+site if site else ""))
	if map.generator.get("raiders",false):encounter_rows(key,map,"强盗营地","ruby_raiders","营地守卫")
	for zone in map.cache_materials:
		for id in map.cache_materials[zone]:
			source(id,key,title+"  ·  "+zone,"搜刮点有机会找到")
	for event in map.events:
		var where=event.get("biome","各地事件")
		for option in event.choices:
			if option.has("duel"):encounter_rows(key,map,where,option.duel,"事件「"+event.name+"」")
			if option.has("material"):
				source(option.material,key,title+"  ·  "+where,"「%s」选择「%s」 ×%d"%[event.name,option.label,option.count])
			for id in option.get("pay",{}):
				usage(id,"事件交付",title+"「"+event.name+"」 ×"+str(option.pay[id]))

func creature_name(id):
	return g.world.scout_names.get(id,g.world.monsters.get(id,[""])[0])

func encounter_rows(key,map,zone,encounter,kind):
	var name=g.world.monsters[encounter][0]
	var conditions=map.get("conditional",{}).get(encounter,{})
	for id in map.trophies.get(encounter,[]):
		var note=[]
		var requirement=conditions.get(id,"")
		if requirement.begins_with("essence_"):
			note.append("须有"+g.world.materials[id].name.trim_suffix("元素核")+"属性精灵参战")
		elif requirement:note.append("须有"+creature_name(requirement)+"参战")
		elif encounter in ["tri_forge","alch_forge"] and id!="parts":note.append("七种元素核中随机选一种")
		elif encounter in ["hopper","bone_whale"]:note.append("须在它逃走前击败")
		var factor=map.get("trophy_multiplier",{}).get(id,1)
		if factor>1:note.append("掉落数量 ×%d"%factor)
		var species=[]
		for actor in g.world.scouts.get(encounter,[]):
			var title=creature_name(actor)
			if title and title.replace(" ","") not in name.replace(" ","") and title not in species:species.append(title)
		if not requirement and species and species.size()<=3:
			note.append("同场有"+"、".join(species))
		var text=kind+"   "+name
		if note:text+="\n"+"，".join(note)
		source(id,key,map.title+"  ·  "+zone,text)
		if not requirement:rows[id].local[key].append_array(species)

func index_uses():
	var world=g.world
	usage("byrd_egg","收藏","可带回营地收藏。")
	for line in g.s.taking:
		var quest=g.Chronicle.story(g,line)
		if quest:cost_group(quest.get("cost",{}),"已接任务",quest.title)
	for job in g.s.contracts:
		var quest=g.Chronicle.task(g,job)
		if quest:cost_group(quest.get("cost",{}),"已接委托",quest.title)
	for id in ["stone","ore","energy","essence","herb"]:usage(id,"常见用途","升级工作台")
	for id in ["stone","essence"]:usage(id,"常见用途","在铸甲炉锻造远征胸甲")
	for id in ["stone","water"]:usage(id,"常见用途","在修复台或远征营火修复卡牌")
	for id in ["stone","herb"]:usage(id,"常见用途","在炼金釜萃取精华")
	for id in ["stone","water","essence"]:usage(id,"常见用途","在刻印台升级卡牌")
	for id in ["essence","energy"]:usage(id,"常见用途","向营地旅人学习卡牌")
	usage("wind","学习力量","学习部分传说和神话风系卡牌")
	cost_group(g.Bonds.CARD_COST,"附魔","卡牌附魔")
	cost_group(g.Bonds.RELIC_COST,"附魔","遗物附魔")
	usage("essence","遗物工坊","工坊未满级时，打造遗物额外消耗精华")
	for card in world.monster_cards.values():cost_group(card.recipe,"兽印台 · 学习",card.name)
	for id in world.craft.potion:
		cost_group(world.craft.potion[id],"酿药与升阶 · 普通配方用量",world.potions[id][0])
	for id in world.craft.relic:
		var name=world.relics[id][0]
		cost_group(world.craft.relic[id],"遗物打造与升阶 · 普通配方用量",name)
		if world.craft.catalysts.has(id):usage(world.craft.catalysts[id],"遗物升阶催化",name)
	for r in g.Chronicle.TIDES.values():
		cost_group(r[7],"先古遗物购买",r[0])
		cost_group(r[8],"先古遗物打造",r[0])
	for dish in g.Chronicle.RECIPES:cost_group(g.Chronicle.RECIPES[dish][1],"烹饪",dish)
	for entry in g.Jobs.WORK.values():
		var key=entry[3]
		cost_group(g.Jobs.trade_cost(g.grade(key)),"营地交易",g.item_title(key))
	source("energy","","炼金釜","消耗其他材料转化为能量")
	source("essence","","炼金釜","消耗石材或药草萃取精华")
	for kind in g.PLAN_EXCHANGE:
		for id in g.PLAN_EXCHANGE[kind]:
			source(id,"","铁匠 · 收购蓝图","出售多余的"+("遗物蓝图" if kind=="relic" else "药水蓝图")+" ×"+str(g.PLAN_EXCHANGE[kind][id]))
	for id in rows:
		var conversion=g.energy_recipe(id)
		if conversion:
			usage(id,"炼金釜 · 当前等级","消耗 %d 份转化为 %d 点能量"%[conversion.cost,conversion["yield"]])

func normalize(text):
	return text.to_lower().replace("捏奥","涅奥").replace("特兹卡塔拉","特兹塔卡拉")

func matching(query,area="",known_only=false):
	var result=[]
	var words=Array(normalize(query.strip_edges()).split(" ",false))
	for id in rows:
		if known_only and not g.knows_material(id):continue
		if area and not g.world.materials[id].has("chance") and area not in rows[id].maps:continue
		var row=rows[id]
		var places=[row.local.get(area,""),row.local.get("","")] if area else row.local.values()
		if words.all(func(word):return word in row.terms or places.any(func(text):return word in text)):result.append(id)
	return result
