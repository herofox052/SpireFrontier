extends RefCounted
# The index follows reachable encounters and the same recipes used by the
# crafting commands. It contains no save mutations and never rolls loot.
var g
var rows={}
const OUTSIDE="普通区域"
const ONE_BODY={"milli":"残杀千足虫","broken_frigate":"护卫舰","crab_duo":"帝皇蟹","stele":"被遗忘的石碑","infinity":"无尽回廊","spiny":"棘刺蟾蜍","spiny_pack":"棘刺蟾蜍"}
# For actors that only appear in mixed encounters, there is no individual
# trophy row to intersect with the encounter roll. These assignments provide
# attribution only. They never grant loot or change the battle roster.
const ATTRIBUTION={
	"leaf_slime_s":["slime"],"leaf_slime_m":["slime"],"twig_slime_s":["slime"],"twig_slime_m":["slime"],
	"kin_priest":["token"],"kin_follower":["token"],"gremlin_merc":["merc_whistle"],"living_fog":["fog_dew"],
	"seapunk":["kelp"],"calcified_cultist":["mask_shard"],
	"bowlbug_rock":["shale"],"bowlbug_silk":["silk"],"slumbering_beetle":["beetle_shell"],
	"drum_toad":["throat"],"drum_tad":["throat"],"sand_rat":["rat_tendon","fur"],
	"mask_soul":["ghost_soul","blank_face"],"toxin_bird":["venom","bone"],
	"turret_operator":["shell_case"],"living_shield":["shield_plate"],"cannon_lizard":["shell_case","lizard_skin"],
	"standard_bearer":["old_banner","weapon"],"sun_sniper":["scope"],
	"punch_construct":["piston","parts"],"cubex_construct":["axis","parts"],
	"grave_imp":["wick","ghost_soul"],"owl_magistrate":["verdict"],"court_clerk":["sentence"],
	"the_lost":["lost_eye"],"the_forgotten":["mist"],"flame_axe":["wick","weapon"],"flame_armor":["wick","parts"],
	"flail_knight":["knight_pin","flail"],"spectral_knight":["knight_pin","ghost_soul"],"magi_knight":["knight_pin","nullstone"],
	"torch_head_amalgam":["wick"]
}
# FoundryRoster.Mark records a core from the sprite or king, not the
# companion elemental. The guard uses its own randomly chosen element.
const ELEMENTS={
	"wind":["breeze_wisp","echo_wind"],"fire_core":["flame_fae","echo_fire"],"earth_core":["clay_fae","echo_earth"],
	"water_core":["wild_sea","wild_sea_king"],"ice_core":["wild_ice","wild_ice_king"],
	"volt_core":["wild_thunder","wild_spark_king"],"dark_core":["wild_dark","wild_dark_king"]
}

func _init(model):
	g=model
	for id in g.world.materials:
		var name=g.world.materials[id].name
		rows[id]={"sources":[],"uses":{},"entries":{},"maps":[],"zones":{},"terms":[name],"name":normalize(name),"local":{},"where":{}}
	for key in g.world.maps:
		index_map(key,g.world.maps[key])
		source("curse_power",key,"各区域","瓦库入营后保留干扰牌，安全撤离时转化")
	index_uses()
	for row in rows.values():
		for group in row.uses:
			row.terms.append(group)
			row.terms.append_array(row.uses[group])
		row.terms=normalize(" ".join(row.terms))
		for key in row.maps:
			row.local[key]=normalize(" ".join(row.local[key]))
			row.where[key]=normalize(g.world.maps[key].title+" "+" ".join(row.zones[key]))

func source(id,key,zone,what):
	var row=rows[id]
	if not row.zones.has(key):
		row.zones[key]=[]
		row.maps.append(key)
		row.local[key]=[]
	if zone not in row.zones[key]:row.zones[key].append(zone)
	var entry=[key,g.world.maps[key].title+"  ·  "+zone,what]
	if entry in row.sources:return
	row.sources.append(entry)
	row.local[key].append(what)

func locations(id,area=""):
	var result={}
	if not rows.has(id):return result
	for key in rows[id].zones:
		if area and area!=key:continue
		result[g.world.maps[key].title]=rows[id].zones[key].duplicate()
	return result

func index_map(key,map):
	for zone in [map.pools]+map.generator.biomes:
		var where=zone.get("name",OUTSIDE)
		var used={}
		for rank in ["weak","normal","elite","boss"]:
			for encounter in zone[rank]:
				if used.has(encounter):continue
				used[encounter]=true
				encounter_rows(key,map,where,encounter)
	if map.generator.get("raiders",false):encounter_rows(key,map,"强盗营地","ruby_raiders")
	for id in rows:
		var mat=g.world.materials[id]
		if not mat.has("chance"):continue
		if map.basic_cache.get(id,[mat.chance])[0]>0:source(id,key,OUTSIDE,"搜刮点")
		if mat.chance>0:
			for zone in map.cache_materials:source(id,key,zone,"搜刮点")
	for zone in map.cache_materials:
		for id in map.cache_materials[zone]:source(id,key,zone,"搜刮点")
	for event in map.events:
		var where=event.get("biome",OUTSIDE)
		for option in event.choices:
			if option.has("duel"):encounter_rows(key,map,where,option.duel)
			if option.has("material") and key not in rows[option.material].maps:
				source(option.material,key,where,"区域事件")
			if option.has("pay"):
				cost_group(option.pay,"事件交付","misc","",map.title+" · "+event.name)

func creature_name(id):
	return g.world.scout_names.get(id,g.world.monsters.get(id,[""])[0])

func owners(map,encounter,id):
	var qualifier=map.get("conditional",{}).get(encounter,{}).get(id,"")
	if qualifier:
		if not qualifier.begins_with("essence_"):return [qualifier]
		if encounter=="fae_guard":return [encounter]
		return [ELEMENTS[id][int(encounter=="fae_trial")]]
	if encounter in ["fae_pair","fae_four","fae_trial"]:
		var species=[]
		for pair in ELEMENTS.values():species.append(pair[int(encounter=="fae_trial")])
		return species
	var actors=g.world.scouts.get(encounter,[encounter])
	if actors.size()<=1:return actors
	var matches=[]
	for actor in actors:
		if actor in matches:continue
		if id in ATTRIBUTION.get(actor,[]) or (actor!=encounter and id in map.trophies.get(actor,[])):
			matches.append(actor)
	if matches:return matches
	if encounter in actors:return [encounter]
	# The convoy awards the same scope as the resident sharpshooter.
	if encounter=="gate_squad" and id=="scope":return ["sun_sniper"]
	# Generic shared spoils (raiders, twins and alchemical remains).
	return actors

func encounter_rows(key,map,zone,encounter):
	for id in map.trophies.get(encounter,[]):
		if ONE_BODY.has(encounter):
			source(id,key,zone,ONE_BODY[encounter])
			continue
		for actor in owners(map,encounter,id):
			var title=creature_name(actor)
			if title:source(id,key,zone,title)

func usage(id,category,kind,key,title,count):
	var row=rows[id]
	if not row.entries.has(category):
		row.entries[category]=[]
		row.uses[category]=[]
	var entry={"kind":kind,"key":key,"title":title,"count":count}
	# These pools are keyed by unique item ID. Avoid scanning hundreds of prior cards per entry.
	if kind not in ["card","potion","relic"] and entry in row.entries[category]:return
	row.entries[category].append(entry)
	row.uses[category].append(title+(" ×"+str(count) if count else ""))

func cost_group(cost,category,kind,key,label):
	for id in cost:
		if cost[id]>0:usage(id,category,kind,key,label,int(cost[id]))

func index_uses():
	var world=g.world
	usage("byrd_egg","收藏","misc","","营地收藏",0)
	for line in g.s.taking:
		var quest=g.Chronicle.story(g,line)
		if quest:cost_group(quest.get("cost",{}),"已接任务","quest",line,quest.title)
	for job in g.s.contracts:
		var quest=g.Chronicle.task(g,job)
		if quest:cost_group(quest.get("cost",{}),"已接委托","quest",job,quest.title)
	for i in world.benches.size():
		var level=g.s.bench[i]
		if level<4:cost_group(g.bench_cost(i),"设施升级","bench",str(i),world.benches[i][0]+" · "+str(level+1)+" 级")
	cost_group({"stone":3,"essence":1},"营地装备","bench","0","锻造远征胸甲")
	for t in g.TIERS.size():
		var tier=g.TIERS[t]
		var key="WanderStrike:"+str(t)
		cost_group(g.upgrade_cost(key),"刻印台升级","bench","1",tier+"卡牌")
		cost_group({"stone":g.camp_repair_cost(key),"water":g.repair_water(key)},"修复台修复","bench","6",tier+"卡牌")
		cost_group({"stone":g.repair_cost(key),"water":g.repair_water(key)},"营火修复","bench","6",tier+"卡牌")
	# Price the actual cards rather than one generic label per tier. The
	# mentor shop and this list must agree even with optional pools disabled.
	var teachers={}
	for teacher in g.Jobs.MENTORS:teachers[g.Jobs.MENTORS[teacher]]=teacher
	for key in g.cards:
		var card=g.card(key)
		if card.who not in teachers or g.requires_ally(key) or g.Jobs.need(card)==g.Jobs.FUTURE:continue
		var title="向"+teachers[card.who]+"学习"
		cost_group(g.Jobs.lesson_cost(card),title,"card",key,g.item_title(key))
	for id in world.monster_cards:
		var card=world.monster_cards[id]
		cost_group(card.recipe,"兽印台学习","card",id+":0",card.name)
	for id in world.bonds:
		var bond=world.bonds[id]
		if bond.kind=="charm":continue
		var card=bond.kind=="card"
		cost_group(g.Bonds.CARD_COST if card else g.Bonds.RELIC_COST,"卡牌附魔" if card else "遗物附魔","seal",id,bond.owner+" · "+bond.name)
	for dish in g.Chronicle.RECIPES:cost_group(g.Chronicle.RECIPES[dish][1],"烹饪","meal",dish,dish)
	for id in ["stone","herb"]:usage(id,"炼金釜萃取","material","essence","精华",6-g.s.bench[4])
	for id in rows:
		var conversion=g.energy_recipe(id)
		if conversion:
			var label="能量" if conversion["yield"]==1 else "能量 ×"+str(conversion["yield"])
			usage(id,"炼金釜转化","material","energy",label,conversion.cost)
	# Price all tiers with the gameplay calculation, including catalyst-only
	# ingredients and the current forge/cauldron discounts.
	for t in g.TIERS.size():
		var tier=g.TIERS[t]
		for id in world.craft.potion:
			var key=id if t==0 else id+":"+str(t)
			if key in world.potions:
				cost_group(g.recipe_cost(key),tier+"药水"+("升阶" if t else "酿造"),"potion",key,world.potions[id][0])
		for id in world.craft.relic:
			if t not in g.choices(id):continue
			var key=id+":"+str(t)
			cost_group(g.recipe_cost(key),tier+"遗物"+("升阶" if t else "打造"),"relic",key,world.relics[id][0])
	for id in g.Vakuu.prices():
		usage("curse_power","瓦库的先古遗物","relic",g.Chronicle.tide_key(id),g.Chronicle.TIDES[id][0],g.Vakuu.prices()[id])
	usage("curse_power","特殊材料","misc","","向瓦库兑换已发现的特殊材料",1)
	for id in g.Chronicle.TIDES:
		var row=g.Chronicle.TIDES[id]
		var key=g.Chronicle.tide_key(id)
		cost_group(row[7],"购买先古遗物","relic",key,row[0])
		cost_group(row[8],"打造先古遗物","relic",key,row[0])
	for name in g.Jobs.WORK:
		var key=g.Jobs.WORK[name][3]
		cost_group(g.Jobs.trade_cost(g.grade(key)),"营地交易","relic",key,g.item_title(key))

func normalize(text):
	return text.to_lower().replace("捏奥","涅奥").replace("特兹卡塔拉","特兹塔卡拉")

func matching(query,area="",known_only=false):
	var result=[]
	var words=Array(normalize(query.strip_edges()).split(" ",false))
	for id in rows:
		var known=g.knows_material(id)
		if known_only and not known:continue
		var row=rows[id]
		if area and area not in row.maps:continue
		var terms=row.terms if known else row.name
		var maps=[area] if area else row.maps
		if words.all(func(word):
			if word in terms:return true
			for key in maps:
				if word in row.where[key] or (known and word in row.local[key]):return true
			return false
		):result.append(id)
	return result
