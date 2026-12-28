extends RefCounted

const MOD_TITLE="余烬远征"
const Report=preload("res://SpireFrontier/demo/expedition_report.gd")

const Finale=preload("res://SpireFrontier/demo/finale.gd")
const Gifts=preload("res://SpireFrontier/demo/ancient_gifts.gd")
const Journey=preload("res://SpireFrontier/demo/journey.gd")
const Growth=preload("res://SpireFrontier/demo/advancement.gd")
# UI receipts belong to the local player, never to a save or a network snapshot.
var advances=[]
func notify_levels(first):
	if s.lv>first:advances.append(["",first,s.lv])

const Pael=preload("res://SpireFrontier/demo/pael.gd")
const Hunts=preload("res://SpireFrontier/demo/blueprint_hunts.gd")
const Vakuu=preload("res://SpireFrontier/demo/vakuu.gd")
const Bonds=preload("res://SpireFrontier/demo/bonds.gd")
const Chronicle=preload("res://SpireFrontier/demo/chronicle.gd")
const Route=preload("res://SpireFrontier/demo/routes.gd")
const BATTLES=["weak","normal","elite","boss"]
const TIERS = ["普通","稀有","传说","神话"]
const STATS = ["费用","伤害","段数","格挡","抽牌","力量","敏捷","中毒","虚弱","易伤","回能","回复","失血","小刀","特效值"]
# Native-only designs have exactly one CSV row. Keep checking all four rows
# for every other card so an accidental deletion still fails at load time.
const ORIGINAL_ONLY={
	"DemonicShield":1,"InfernalBlade":1,"Juggling":1,"CalculatedGamble":1,"InfiniteBlades":1,"Mirage":1,
	"Cascade":2,"DarkEmbrace":2,"Dominate":2,"Hellraiser":2,"PrimalForce":2,"Malaise":2,
	"Corruption":3
}
const WORLD = "res://SpireFrontier/demo/world.json"
var cards = {}
var render_card:Callable
var phobia_mode:Callable
var previews={}
var world = {}
var fingerprint = ""
var s = {}
var rng = RandomNumberGenerator.new()
var reason = ""
var native_engine=false
var fellow_refs=[]
var buddy_ref
var buddy:
	get:return buddy_ref.get_ref() if buddy_ref else null

func pair(other):
	buddy_ref=weakref(other) if other!=null else null
	fellow_refs=[buddy_ref] if buddy_ref else []

func set_party(others):
	pair(others.front() if others else null)
	fellow_refs=others.map(func(person):return weakref(person))

func party_needs_rescue():
	if objective()==s.pos:return true
	for ref in fellow_refs:
		var person=ref.get_ref()
		if person and person.objective()==s.pos:return true
	return false

func together():
	return not native_engine and buddy!=null and s.stage=="battle" and buddy.s.stage=="battle" and buddy.s.pos==s.pos and s.duo and buddy.s.duo

func fighters():
	if together():return [s.party[0],buddy.s.party[0]]
	return s.party

func depart():
	if s.get("cache_copy",false):
		leave_cache()
		if s.stage=="loot":s.stage="map"
	if s.has("door") and s.stage=="map":Finale.close_gate(self,false,true)
	s.erase("assist")
	s.erase("reinforcement")
	s.duo=false
	pair(null)
	if s.stage=="battle":depart_battle()

func depart_battle():
	if in_engine():return
	if wiped():finish(false)
	elif s.party[0].done:enemy_turn()

func current_status():
	var on_map=s.stage in ["battle","map","loot","rescue","event"]
	return {"stage":s.stage,"cache":at_cache() and not s.floor.is_empty(),"pos":s.pos if on_map else -1,"hp":s.party[0].hp if on_map else 0,
		"max":maxhp(),"level":s.lv,"items":s.bag.size(),"done":s.stage=="battle" and s.party[0].done,"ready":s.get("ready",false)}

var watcher=false
var portrait_path=Callable()
func load_lessons(book):
	for id in book:
		var row=book[id]
		for t in 4:
			if row.gates[t]<0:continue
			var text=[]
			for v in row.tiers[t]:
				var parts=[]
				if v[1]:parts.append("伤害 "+str(v[1]))
				if v[3]:parts.append("格挡 "+str(v[3]))
				if v[7]:parts.append("灾厄 "+str(v[7]))
				if v[13] and row.columns.has("Stars"):parts.append("蓝星 +"+str(v[13]))
				text.append("  ".join(parts) if parts else row.kind)
			cards[id+":"+str(t)]={"prices":[null,null],"id":id,"tier":t,"origin":row.origin,"name":row.names[t] if row.has("names") else row.name,"who":row.who,"kind":row.kind,"v":row.tiers[t],"tags":row.tags,"fx":text,"gate":row.gates[t],"star_column":row.columns.get("StarCost",-1),"inactive":row.who=="观者" and not watcher}

func setup(sheet):
	var raw = FileAccess.get_file_as_string(WORLD)
	world = integers(JSON.parse_string(raw))
	if not world is Dictionary: return "地图配置无法读取"
	var bond_data=FileAccess.get_file_as_string("res://SpireFrontier/demo/bonds.json")
	world.bonds=integers(JSON.parse_string(bond_data))
	raw+=bond_data
	if not world.bonds is Dictionary or world.bonds.size()!=108:return "信物与附魔配置无法读取"
	for region_file in ["harbor","waste","astral","hive","dune","factory","ruins"]:
		var region_data=FileAccess.get_file_as_string("res://SpireFrontier/demo/"+region_file+".json")
		var pack=integers(JSON.parse_string(region_data))
		if not pack is Dictionary:return "远征配置无法读取 "+region_file
		for key in pack:
			if key=="craft":
				for type in pack.craft:world.craft[type].merge(pack.craft[type])
			elif world.has(key):world[key].merge(pack[key])
			else:world[key]=pack[key]
		raw+=region_data
	Pael.register(self)
	Vakuu.register(self)
	var memory_data=FileAccess.get_file_as_string("res://SpireFrontier/demo/traveler_echoes.json")
	var memories=integers(JSON.parse_string(memory_data))
	if not memories is Array:return "旅人回响配置无法读取"
	raw+=memory_data
	for map in world.maps.values():
		if not map.has("generator"):continue
		var config=map.generator
		config.outer_pool=map.pools
		# Append after all region-specific IDs. An existing expedition can
		# still read its Watcher site even if the optional mod is now off.
		for event in memories:
			var index=map.events.size()
			map.events.append(event)
			if event.choices[0].mentor!="观者" or watcher:
				config.echoes.append({"name":event.name,"event":index})
		for site in config.echoes:site.mentor=map.events[site.event].choices[0].mentor
		config.echo_count=maxi(config.echo_count,config.echoes.size())
	var wildlife=FileAccess.get_file_as_string("res://SpireFrontier/demo/wildlife.json")
	world.wildlife=integers(JSON.parse_string(wildlife))
	if not world.wildlife is Dictionary:return "密林怪物数据无法读取"
	var element_data=FileAccess.get_file_as_string("res://SpireFrontier/demo/element_cards.json")
	var elements=integers(JSON.parse_string(element_data))
	if not elements is Dictionary:return "元素牌配置无法读取"
	world.monster_cards.merge(elements)
	var catalog=FileAccess.get_file_as_string("res://SpireFrontier/demo/active_relics.json")
	world.active=integers(JSON.parse_string(catalog))
	world.local_pools={}
	for id in world.active:
		var row=world.active[id]
		if not world.local_pools.has(row.biome):world.local_pools[row.biome]=[]
		world.local_pools[row.biome].append(id)
		world.relics[id]=[row.name,"被动" if row.get("passive",false) else "主动",row.power]
	var stories=FileAccess.get_file_as_string("res://SpireFrontier/demo/forest_stories.json")
	world.story=integers(JSON.parse_string(stories))
	if not world.story is Dictionary:return "密林委托数据无法读取"
	var journey=FileAccess.get_file_as_string("res://SpireFrontier/demo/journey_relics.json")
	Journey.register(self,integers(JSON.parse_string(journey)))
	raw+=journey+str(Chronicle.TIDES)
	for cost in world.craft.potion.values():
		cost.herb=maxi(1,cost.get("herb",0))
		cost.water=2
	for cost in world.craft.relic.values():cost.ore=maxi(2,cost.get("ore",0))
	Chronicle.register(self)
	var lessons=FileAccess.get_file_as_string("res://SpireFrontier/demo/lessons.json")
	raw+=wildlife+element_data+catalog+stories+lessons+str(watcher)+JSON.stringify(DANGER_RANGES)+str(DURABILITY)
	for id in world.craft.values:
		var row=world.potions[id]
		var values=world.craft.values[id]
		if native_engine:row[2]=values[0]
		for t in range(1,4):
			world.potions[id+":"+str(t)]=[TIERS[t]+" · "+row[0],row[1],values[t]]
	for id in world.wildlife:
		var u=world.wildlife[id]
		world.monsters[id]=[u.name,u.hp,u.moves.map(func(move):return move.get("damage",0))]
		world.native_encounters[id]=u.encounter
	if native_engine:
		Finale.register(world)
		# Field descriptions mirror the native v0.115.0 models. The actual
		# turn and potion effects are always handled by the game in combat.
		world.potions.block_potion[2]=12
		world.potions.poison_potion[2]=6
		world.potions.strength_potion[2]=2
		world.relics.blood_vial[1]="首回合回血"
	fingerprint = (("engine-24/" if native_engine else "preview-24/") + raw + sheet.replace("\r","").replace("\ufeff","")).sha256_text()
	cards.clear()
	previews.clear()
	var lines = sheet.replace("\r","").replace("\ufeff","").split("\n",false)
	if lines.size() < 2: return "找不到卡牌表 cards.csv"
	var headers=["卡牌ID","来源","名称","原版档位","类别","稀有度","特效说明"]+STATS
	for col in STATS:headers.append("升级"+col)
	headers.append_array(["关键词","升级后关键词","升级后特效说明","分档处理","升级前回收价格","升级后回收价格"])
	if lines[0].replace('"','')!=",".join(headers):return "请保留 cards.csv 原有的 43 列和表头，使用 UTF-8 逗号分隔格式"
	for i in range(1, lines.size()):
		var r = lines[i].replace('"','').split(",")
		if r.size()!=43 or not TIERS.has(r[5]): return "CSV 第 %d 行格式错误" % (i+1)
		var key = r[0]+":"+str(TIERS.find(r[5]))
		if cards.has(key): return "重复卡牌 "+key
		var v = []
		for j in range(7,37):
			if not r[j].is_valid_int() or int(r[j])<0 or int(r[j])>999: return "数值无效 %s / %s" % [key,STATS[(j-7)%15]]
			v.append(int(r[j]))
		if v[2]<1 or v[17]<1: return "段数至少为 1  "+key
		var prices=[]
		for j in [41,42]:
			var raw_price=r[j].strip_edges()
			if raw_price.is_empty():prices.append(null)
			elif raw_price.is_valid_int() and int(raw_price)>=0 and int(raw_price)<=2147483647:prices.append(int(raw_price))
			else:return "回收价格须为空或非负整数，第 %d 行"%(i+1)
		cards[key]={"prices":prices,"origin":r[3],"id":r[0],"who":"游荡者" if r[0] in KIT else r[1],"name":r[2],"kind":r[4],"tier":TIERS.find(r[5]),"fx":[r[6],r[39]],"tags":[r[37],r[38]],"v":[v.slice(0,15),v.slice(15)]}
	for id in ORIGINAL_ONLY:
		var tier=ORIGINAL_ONLY[id]
		var native_key=id+":"+str(tier)
		if not cards.has(native_key) or cards[native_key].origin!=["Common","Uncommon","Rare","Ancient"][tier]:
			return "缺少原版品质或原版档位不符 "+id
	for k in cards:
		var c=cards[k]
		if ORIGINAL_ONLY.has(c.id):
			if c.tier!=ORIGINAL_ONLY[c.id]:return c.name+"只保留原版品质，请更新卡牌表"
			continue
		for t in 4:
			if not cards.has(c.id+":"+str(t)):return "缺少稀有度 "+k
	# The same JSON is embedded in the native models. No edits to the player's CSV.
	load_lessons(integers(JSON.parse_string(lessons)))
	for id in world.monster_cards:
		var def=world.monster_cards[id]
		for stat in ["damage","block","amount"]:
			if not def.get(stat) is Array or def[stat].size()!=TIERS.size():return "怪物牌品质配置错误 "+id
		for t in TIERS.size():
			var stats=[def.cost,def.damage[t],def.hits,def.block[t],0,0,0,0,0,0,0,0,0,0,def.amount[t]]
			var key=id+":"+str(t)
			if cards.has(key) or stats.size()!=STATS.size():return "怪物牌配置错误 "+id
			var tag="消耗" if def.get("exhaust",false) else "无"
			var plus=stats.duplicate()
			if def.has("boost"):
				plus[1]+=def.boost[0]
				plus[3]+=def.boost[1]
				plus[14]+=def.boost[2]
			cards[key]={"prices":[null,null],"id":id,"who":"怪物","frame":"游荡者" if def.has("region") else "怪物","name":def.name,"kind":def.get("kind","攻击"),"tier":t,
				"fx":["无","无"],"tags":[tag,tag],"v":[stats,plus]}
	for k in starter():
		if not cards.has(simple(k)):return "缺少初始卡 "+k
	rng.randomize()
	fresh()
	return ""

const PREVIOUS_DURABILITY=[35,20,12,5]
const DURABILITY=[80,60,35,20]
func durability(k):return DURABILITY[clampi(grade(k),0,3)]

func cap_wear(k):
	if not k is String or "~" not in k or not is_card(k) or uses(k)<=durability(k):return k
	var suffix=k.substr(k.find("~")+1)
	var digits=suffix.get_slice("@",0).get_slice("#",0).trim_suffix("+")
	if not digits.is_valid_int():return k
	return instance_id(k)+"~"+str(durability(k))+suffix.substr(digits.length())

const LEGACY=["StrikeIronclad:0","StrikeSilent:0","StrikeIronclad:0","DefendIronclad:0","DefendSilent:0","DefendSilent:0","PommelStrike:0","Neutralize:0","PoisonedStab:0","Bash:0"]
const KIT=["WanderStrike","WanderDefend","WayfarerElixir","CrushingSweep"]
const KIT_VERSION=3
const KIT_COUNTS=[9,9,2,2]
const GIFT_TIER={"WanderStrike":0,"WanderDefend":0,"WayfarerElixir":1,"CrushingSweep":2}
func gift_key(id):return id+":"+str(GIFT_TIER[id])+"~i"

func reserve_gifts():
	var copies=[]
	for id in ["WanderStrike","WanderDefend"]:
		for i in 6:copies.append(gift_key(id))
	return copies

func starter():
	var deck=[]
	for i in KIT.size():
		for j in KIT_COUNTS[i]:deck.append(gift_key(KIT[i]))
	return deck

# The instance ID (before ~wear, @departure or #combat) can carry an
# enchantment. Old ~i gifts already have Hearthward and unlimited wear.
const HEARTH="归火"
const HEARTH_MARK="!hearth"
const HEARTH_HELP="阵亡或放弃远征时仍会带回这张牌。主动丢弃或作为材料消耗后不会返还。"
const GIFT_KEYWORDS=[HEARTH]
func instance_id(k):return k.trim_suffix("+").get_slice("#",0).get_slice("@",0).get_slice("~",0)
func simple(k):return instance_id(k).get_slice("!",0)
func plain(k):return k.trim_suffix("+").get_slice("@",0)+("+" if k.ends_with("+") else "")
func uses(k):
	var raw=plain(k).trim_suffix("+").get_slice("#",0)
	if raw.ends_with("~i"):return -1
	return int(raw.get_slice("~",1)) if "~" in raw else durability(k)
func has_keyword(k,word):
	if uses(k)==-1 and word in GIFT_KEYWORDS:return true
	return word==HEARTH and Bonds.strip(instance_id(k)).ends_with(HEARTH_MARK)
func label_wear(k):
	var n=uses(k)
	return "归火 · 无限耐久" if n<0 else ("已损坏 " if not n else "耐久 ")+"%d/%d"%[n,durability(k)]
func valid_card(k):
	if not cards.has(simple(k)):return false
	var id=instance_id(k)
	if not Bonds.valid(self,id,"card") or Bonds.strip(id) not in [simple(k),simple(k)+HEARTH_MARK]:return false
	var raw=plain(k).trim_suffix("+")
	if raw==id:return true
	if uses(k)==-1:return card(k).id in KIT and Bonds.strip(id)==simple(k) and grade(k)>=GIFT_TIER[card(k).id] and raw==id+"~i"
	return uses(k)>=0 and uses(k)<=durability(k) and raw==id+"~"+str(uses(k))

# Internal hook for future workshops/events. No free client action is exposed.
# Returns false if already present, so the caller can avoid charging twice.
func grant_keyword(zone,index,word):
	if word!=HEARTH or s.has("assist"):return false
	if s.stage=="camp":
		if zone not in ["deck","stash"]:return false
	elif s.stage in ["map","loot","event"]:
		if zone not in ["deck","bag"]:return false
	else:return false
	if index<0 or index>=s[zone].size():return false
	var k=s[zone][index]
	if not valid_card(k) or has_keyword(k,word):return false
	var key=simple(k)
	var changed=key+HEARTH_MARK+k.substr(key.length())
	if "@" in k:
		var slot=int(k.get_slice("@",1).trim_suffix("+"))
		if not s.has("departure") or slot<0 or slot>=s.departure.size() or plain(k)!=s.departure[slot]:return false
		s.departure[slot]=plain(changed)
	s[zone][index]=changed
	return true

func bind_deck():
	s.departure=s.deck.duplicate()
	for i in s.deck.size():
		var k=s.deck[i]
		s.deck[i]=k.trim_suffix("+")+"@"+str(i)+("+" if k.ends_with("+") else "")
func wear_down():
	for i in s.deck.size():
		var k=s.deck[i]
		if uses(k)<=0:continue
		var value=instance_id(k)+"~"+str(uses(k)-1)
		var plus="+" if k.ends_with("+") else ""
		if "@" in k and s.has("departure"):
			var id=int(k.get_slice("@",1).trim_suffix("+"))
			s.departure[id]=value+plus
			value+="@"+str(id)
		s.deck[i]=value+plus
func field_change(op,index,bag_index):
	var before=s.deck.duplicate()
	if op!="field_add" and (index<0 or index>=s.deck.size()):return false
	if op!="field_store" and (bag_index<0 or bag_index>=s.bag.size() or not is_card(s.bag[bag_index])):return false
	if op=="field_store":
		if not fits(s.deck[index]):return refuse("剩余容量不足，可以和背包里的牌直接交换。")
		s.deck.remove_at(index)
	elif op=="swap":s.deck[index]=s.bag[bag_index]
	else:s.deck.append(s.bag[bag_index])
	var error=restriction()
	if error!="":
		s.deck=before
		return refuse(error)
	if op=="field_store":
		s.bag.append(before[index])
	elif op=="swap":s.bag[bag_index]=before[index]
	else:remove_item(bag_index)
	s.news=""
	return true

func card_art(k):
	var c=card(k)
	if c.id in world.monster_cards:return "res://SpireFrontier/demo/art/"+world.monster_cards[c.id].art
	if c.id in KIT:return "res://SpireFrontier/demo/art/cards/"+c.id+".tres"
	if c.has("gate"):
		if c.inactive:return "res://SpireFrontier/demo/art/camp/pilgrim.png"
		if portrait_path.is_valid():
			var path=portrait_path.call(c.id)
			if path and ResourceLoader.exists(path):return path
		var pool={"愚者":"fool","亡灵契约师":"necrobinder","故障机器人":"defect","储君":"regent","观者":"watcher"}[c.who]
		var art=c.id.to_snake_case()
		var atlas="res://images/atlases/card_atlas.sprites/"+pool+"/"+art+".tres"
		if ResourceLoader.exists(atlas):return atlas
		return "res://images/packed/card_portraits/"+pool+"/beta/"+art+".png"
	var id=c.id
	if id=="InkShiv":id="Shiv"
	return "res://images/atlases/card_atlas.sprites/"+("silent/" if c.who=="猎人" else "ironclad/")+id.to_snake_case()+".tres"
# Percentages at the first ring and at the map's nominal radius. Irregular
# lobes can extend past the radius, so cap both the gradient and rare surges.
const DANGER_RANGES={
	"overgrowth":[100,200], "underdocks":[100,200],
	"wastes":[115,220], "astral":[115,220],
	"hive":[130,240], "dune":[130,240],
	"factory":[145,250], "ruins":[145,250]
}
func danger_bounds():
	return [100,100] if s.has("door") else DANGER_RANGES.get(s.map,DANGER_RANGES.overgrowth)

func danger(i):
	var bounds=danger_bounds()
	return clampi(base_danger(i)+surge(i),bounds[0],bounds[1])

func surge(i):
	# Keep the rolled values in older saves and shared layouts unchanged.
	var rolls=s.get("layout",{}).get("surges",[])
	return roundi(rolls[i]*0.5) if i>=0 and i<rolls.size() else 0

func base_danger(i):
	var bounds=danger_bounds()
	var rings=s.get("layout",{}).get("rings",[])
	if i<0 or i>=rings.size():return bounds[0]
	var steps=maxi(1,world.maps[s.map].generator.radius-1)
	var step=clampi(rings[i]-1,0,steps)
	return bounds[0]+roundi((bounds[1]-bounds[0])*step/float(steps))

func equip_kit():
	# Choose existing copies, favouring promotions and upgrades. Reserve gifts
	# do not raise the deck limit or regenerate materials after a fusion.
	var all_cards=s.deck+s.stash
	var next=[]
	var spare=[]
	for j in KIT.size():
		var gifts=all_cards.filter(func(k):return uses(k)<0 and card(k).id==KIT[j])
		gifts.sort_custom(func(a,b):
			if grade(a)!=grade(b):return grade(a)>grade(b)
			return a.ends_with("+") and not b.ends_with("+"))
		next.append_array(gifts.slice(0,KIT_COUNTS[j]))
		spare.append_array(gifts.slice(KIT_COUNTS[j]))
	while next.size()<starter().size() and not spare.is_empty():next.append(spare.pop_front())
	if next.is_empty():return refuse("没有可装备的初始赠牌。")
	for k in next:all_cards.erase(k)
	s.deck=next
	s.stash=all_cards
	s.news="已装备初始牌组"
	return true

func update_kit():
	if s.get("kit_version",0)>=KIT_VERSION:return
	if s.get("kit_version",0)==2:
		# Grant the four new copies exactly once. Never recreate fused gifts.
		var basic=s.deck.size()==18 and s.deck.all(func(k):return uses(k)<0)
		for j in 2:
			for id in KIT.slice(0,2):
				var zone=s.deck if basic or s.deck.size()<minimum() else s.stash
				zone.append(gift_key(id))
		s.kit_version=KIT_VERSION
		s.news="已补发两对打击与防御。"
		return
	# Preserve custom decks and upgraded gifts. Only count actual gifted
	# copies so crafted duplicates never replace a missing starter.
	if not s.get("kit",false) and s.deck==LEGACY:
		s.stash.append_array(s.deck)
		s.deck=[]
	var gifts=starter()
	var kit_size=gifts.size()
	var basic=s.deck.size()==10 or s.deck.is_empty()
	for k in s.deck:
		if not k.trim_suffix("+") in gifts:basic=false
	for k in s.deck+s.stash:
		if uses(k)==-1 and k.get_slice(":",0) in KIT:gifts.erase(gift_key(k.get_slice(":",0)))
	for k in gifts:
		if s.deck.size()<(kit_size if basic else minimum()):s.deck.append(k)
		else:s.stash.append(k)
	s.kit_version=KIT_VERSION
	s.kit=true
	if not gifts.is_empty():s.news="已补齐游荡者的初始赠牌，原有卡牌均已保留。"

const Jobs=preload("res://SpireFrontier/demo/jobs.gd")
func tracking():
	return s.map=="overgrowth" and s.invite!="" and not s.clue and s.quest=="done"

func objective():
	if tracking() and s.get("layout",{}).has("rings"):return Jobs.site(region(),s.invite)
	var camp=s.get("layout",{}).get("camp",[])
	return camp[0] if s.quest=="search" and not camp.is_empty() else -1

# Record the actual recruitment event. Comparing a roster with a prior
# version would announce every resident on the first load of an old save.
func welcome(person):
	if person in s.crew:return
	s.crew.append(person)
	if person in Chronicle.PEOPLE and person!=Chronicle.N:
		if not s.has("arrivals"):s.arrivals=[]
		s.arrivals.append(person)

func fresh(opening=false):
	advances.clear()
	s={"schema":2,"wear_version":1,"seen":[],"kit":true,"kit_version":KIT_VERSION,"offers":[],"stage":"camp","map":"overgrowth","lv":1,"xp":0,"wins":0,"deck":starter(),"stash":reserve_gifts(),
	"relics":["anchor:0"],"potions":["blood_potion","fire_potion"],"metal":6,"herb":5,"water":6,"dust":2,"armor":0,"bench":[1,1,1,1,1,1,1],"plans":[],"recipes":[],"known_materials":[],"crew":["捏奥"],
	"invite":"","clue":false,"vault":[],"bottles":[],"energy":3,"quest":"offered" if opening else "search","rep":{},"errands":{},"bag":[],"news":"捏奥的委托 · 寻找铁甲战士","report":"","serial":0,"duo":false,"rescued":[],"ready":false,"claimed":[],"floor":[]}
	for key in stock_keys():
		if not s.has(key):s[key]=0
	Finale.init(self)
	Chronicle.init(self)
	remember_materials()

# Regrade only the old gifted copies, never crafted or found duplicates.
# Include the departure snapshot so field swaps stay valid after a reload.
func promote_gift(k):
	var id=k.get_slice(":",0)
	if not id in KIT:return k
	var old=id+":0~i"
	if plain(k).trim_suffix("+")!=old:return k
	return gift_key(id)+k.substr(old.length())

# Change only the tier digit. Keep upgrade, enchantment, wear, departure
# slot and combat instance suffixes, including keys in the preview's mod map.
func original_card_key(k):
	if not k is String:return k
	var id=k.get_slice(":",0)
	if not ORIGINAL_ONLY.has(id):return k
	var key=simple(k)
	if key.length()!=id.length()+2 or key.right(1) not in ["0","1","2","3"]:return k
	return id+":"+str(ORIGINAL_ONLY[id])+k.substr(key.length())

# Upgrade the slot and its departure copy together. Keep the number of
# battles already spent, without reviving broken cards or touching gifts.
func migrate_wear(key):
	if "~" not in key or not is_card(key) or not valid_card(key):return key
	var left=uses(key)
	if left<=0:return key
	var used=maxi(0,PREVIOUS_DURABILITY[grade(key)]-left)
	return key.replace("~"+str(left),"~"+str(durability(key)-used))

func migrate_tiers(value,old_wear=false):
	if value is Array:
		for i in value.size():value[i]=migrate_tiers(value[i],old_wear)
	elif value is Dictionary:
		for old in value.keys():
			var key=original_card_key(old)
			value[key]=migrate_tiers(value[old],old_wear)
			if key!=old:value.erase(old)
	elif value is String:
		var key=original_card_key(value)
		return migrate_wear(key) if old_wear else key
	return value

# Biome names are persisted in finale.lines, map labels and quest history.
# Migrate decoded strings (saves may contain Unicode escapes) before validation.
func migrate_sandsea(value):
	if value is String:return value.replace("倒悬沙海","逆时沙海")
	if value is Array:
		for index in value.size():value[index]=migrate_sandsea(value[index])
	elif value is Dictionary:
		for key in value:value[key]=migrate_sandsea(value[key])
	return value

func restore(text):
	var loaded=JSON.parse_string(text)
	if typeof(loaded)!=TYPE_DICTIONARY or loaded.get("schema",0)!=2: return false
	if typeof(loaded.get("lv")) not in [TYPE_INT,TYPE_FLOAT] or int(loaded.get("lv",0))<1:return false
	advances.clear()
	if "倒悬沙海" in text or "\\u" in text:loaded=migrate_sandsea(loaded)
	s=integers(loaded)
	Journey.migrate(s)
	if not s.get("seen") is Array:s.seen=[]
	if s.stage not in ["camp","report"] and not s.has("brought"):s.brought=s.relics.duplicate()
	if s.stage not in ["map","loot"]:s.erase("fire")
	var old_wear=not s.has("wear_version")
	for zone in ["deck","stash","bag","departure","safe","floor","offers","party"]:
		if s.has(zone):s[zone]=migrate_tiers(s[zone],old_wear)
	s.wear_version=1
	s.erase("steps") # Retire pre-0.19 travel budgets without regenerating the map.
	s.quest=s.get("quest","return" if "铁甲战士" in s.crew else "search")
	if s.quest not in ["offered","search","talk","return","done"]:return false
	if s.quest=="offered" and s.stage!="camp":return false
	if not s.has("invite"):
		s.invite=""
		s.clue=false
		# Previously unlocked traders keep their contracts and standing.
		for name in s.get("rep",{}).keys()+s.get("errands",{}).keys():
			if name in Jobs.WORK and name not in s.crew:s.crew.append(name)
	if (s.invite!="" and not s.invite in Jobs.INVITES) or not s.get("clue") is bool:return false
	if not s.has("vault"):s.vault=[]
	if not s.has("bottles"):s.bottles=[]
	if not s.vault is Array or not s.bottles is Array or not s.get("potions") is Array:return false
	for k in s.bottles+s.potions:
		if not k in world.potions:return false
	if s.has("layout"):
		s.layout.erase("steps")
		if not s.layout.has("fringe") and s.layout.has("cells") and s.layout.has("biomes"):
			s.layout.fringe=Route.fringes(s.layout.cells,s.layout.biomes)
		# Keep charted positions. Migrate retired public boss sites without rerolling a live battle.
		for idx in s.layout.nodes.size():
			var n=s.layout.nodes[idx]
			if n[3]=="boss":
				var z=s.layout.biomes[idx] if s.layout.has("biomes") else -1
				if z>=0:n[0]=region().generator.biomes[z].site
				elif idx in [8,12]:
					n[0]=region().generator.places[str(idx)][0]
					n[3]=region().generator.places[str(idx)][1]
			if n[3]=="rescue":
				n[3]="plain"
				n[0]="旧哨所"
		if not s.layout.has("fixed") and world.maps.has(s.map) and not s.has("door"):
			Route.pin_encounters(s.layout,world.maps[s.map].get("generator",{}))
	if not s.has("rep"):s.rep={}
	if not s.has("errands"):s.errands={}
	if not s.rep is Dictionary or not s.errands is Dictionary:return false
	if not Chronicle.restore(self) or not Pael.restore(self) or not Vakuu.restore(self):return false
	if s.has("arrivals"):
		var pending=s.arrivals if s.arrivals is Array else []
		s.arrivals=Chronicle.PEOPLE.filter(func(k):return k!=Chronicle.N and k in pending and k in s.crew)
		if s.arrivals.is_empty():s.erase("arrivals")
	for zone in ["deck","stash","bag","departure"]:
		if not s.has(zone):continue
		if not s[zone] is Array:return false
		for i in s[zone].size():
			if not s[zone][i] is String:return false
			s[zone][i]=cap_wear(promote_gift(s[zone][i]))
	if not s.has("offers"):s.offers=[]
	if not s.has("floor"):s.floor=[]
	if s.has("departure"):
		if not s.departure is Array:return false
		for k in s.deck+s.bag+s.safe:
			if not k is String:return false
			if "@" in k:
				var slot=k.get_slice("@",1).trim_suffix("+")
				if not slot.is_valid_int() or int(slot)<0 or int(slot)>=s.departure.size() or plain(k)!=s.departure[int(slot)]:return false
	if not world.maps.has(s.map):return false
	if not Finale.restore(self):return false
	if s.stage=="camp":update_kit()
	if not s.has("departure") and s.stage in ["map","battle","loot","rescue","event"]:bind_deck()
	if s.stage=="battle" and s.has("battle_key") and not native_engine:return false
	for item in s.deck+s.stash:
		if not valid_card(item):return false
	for k in s.relics+s.vault:
		if not valid_relic(k):return false
	for k in s.bag+s.get("floor",[]):
		if is_relic(k) and not valid_relic(k):return false
	if s.stage in ["camp","report"]:
		store_extra_relics()
		store_extra_potions()
	s.duo=false
	# A saved battle keeps its chosen enemy and receipt. Other old pre-rolls
	# and grid coordinates are obsolete. Only caches can be claimed once.
	for key in stock_keys():
		if not s.has(key):s[key]=0
	# Old saves stored materials in a separate, weightless counter.
	if s.has("goods"):
		if s.stage not in ["camp","report"]:
			for j in 3:merge_material(s.bag,["stone","herb","essence"][j],s.goods[j],-1)
		s.erase("goods")
	if s.stage=="event" and (not s.has("event_id") or s.event_id<0 or s.event_id>=region().events.size()):return false
	s.erase("slots")
	s.erase("encounters")
	s.erase("extra_rows")
	if s.stage in ["map","battle","rescue","loot","event"]:
		var nodes=region().nodes
		# Discovery is a derived cache, never a reason to reject an old save.
		# Reconstruct it on a legacy map or if indices belong to another layout.
		if not s.get("charted") is Array or not s.has("layout") or s.charted.any(
			func(pos):return not pos is int or pos<0 or pos>=nodes.size()):
			s.charted=[]
			for pos in s.visited:remember_sight(pos)
		remember_sight(s.pos)
		s.claimed=s.get("claimed",[]).filter(func(idx):return idx>=0 and idx<nodes.size() and nodes[idx][3]=="cache")
	if not s.has("claimed"):s.claimed=[]
	if not s.get("bench") is Array or s.bench.size()<5 or s.bench.size()>world.benches.size():return false
	while s.bench.size()<world.benches.size():s.bench.append(1)
	for lv in s.bench:
		if not lv is int or lv<1 or lv>4:return false
	for field in ["plans","recipes","known_materials"]:
		if not s.has(field):s[field]=[]
		if not s[field] is Array:return false
	for key in s.plans+s.recipes:
		if not is_plan(key):return false
	for key in s.bag+s.floor:
		if key.begins_with("plan/") and not is_plan(key):return false
	Bonds.migrate(self)
	remember_materials()
	if not at_cache():s.erase("cache_node")
	s.erase("cache_copy")
	# Retain uncollected items when upgrading an older save on the loot screen.
	if s.stage=="loot" and region().nodes[s.pos][3]=="cache" and s.pos in s.claimed:s.cache_node=s.pos
	return true

func integers(x):
	if x is float: return int(x)
	if x is Dictionary:
		for k in x:x[k]=integers(x[k])
	if x is Array:
		for i in x.size():x[i]=integers(x[i])
	return x

func region():
	var config=world.maps[s.map]
	var map=config.merged(s.layout,true) if s.has("layout") else config.duplicate()
	map.sight=config.get("sight",2)+Chronicle.telescope(s)+int(Chronicle.count(s,"golden_compass")>0)
	return map
const TOKENS={"Shiv":["小刀",0,4,2,"消耗",0],"InkShiv":["墨影小刀",0,4,2,"消耗",1],"GiantRock":["巨石",1,20,4,"无",0]}
func card(key):
	var raw=simple(key)
	if cards.has(raw):
		return cards[raw]
	var id=raw.get_slice(":",0)
	var t=TOKENS[id]
	var a=[t[1],t[2],1,0,0,0,0,0,t[5],0,0,0,0,0,0]
	var b=a.duplicate()
	b[1]+=t[3]
	return {"name":t[0],"id":id,"kind":"攻击","tier":0,"who":"猎人","tags":[t[4],t[4]],"v":[a,b],"fx":["无","无"]}
func tags(k):return card(k).tags[int(k.ends_with("+"))]
func fee_text(k):return "X" if "X费" in tags(k) else str(val(k)[0])
func star_price(k,preview):
	if preview.has("starPrice"):return preview.starPrice
	var c=card(k)
	if c.id=="Stardust":return "X"
	var column=c.get("star_column",-1)
	return str(val(k)[column]) if column>=0 else ""
func is_card(k):return cards.has(simple(k)) or TOKENS.has(k.get_slice(":",0))
func val(key):return card(key).v[int(key.ends_with("+"))]
func cname(key):return card(key).name+("+" if key.ends_with("+") else "")
func grade(key):return int(simple(key).get_slice(":",1))
# Null means the designer hasn't priced the card. Zero is an explicit price.
func buyback_price(key):
	if not cards.has(simple(key)):return null
	return card(key).prices[int(key.ends_with("+"))]
func relic(key):return world.relics[key.get_slice(":",0)]
# The hive's 棱光眼 already owns glass_eye in saved equipment and blueprints.
# Resolve the new ancient item to its original model only at the resource boundary.
func relic_model(id):return "glass_eye" if id=="orobas_glass_eye" else id
func relic_power(key):
	var id=key.get_slice(":",0)
	return int(relic(id)[2][grade(key)])
func bonus(tag):
	var n=Chronicle.bonus(s,tag)
	for k in s.relics:
		if relic(k)[1]==tag:n+=relic_power(k)
	for k in s.crew:
		if world.npc[k][1]==tag:n+=int(world.npc[k][2])
	return n
func stock_keys():
	return world.materials.values().map(func(mat):return mat.stock)

# One bag entry per physical stack. Partial merges never reorder other
# entries, so a bottle can still be identified by its original index.
func material_id(k):return k.get_slice("/",1) if k.begins_with("mat/") else ""
func amount(k):return int(k.get_slice("/",2))
func stack(id,n):return "mat/"+id+"/"+str(n)
func merge_material(items,id,n,free):
	var limit=world.materials[id].stack
	for j in items.size():
		if n<=0:break
		if material_id(items[j])!=id:continue
		var used=amount(items[j])
		var extra=mini(n,limit-used)
		items[j]=stack(id,used+extra)
		n-=extra
	while n>0 and free!=0:
		var add=mini(n,limit)
		items.append(stack(id,add))
		n-=add
		if free>0:free-=1
	return n
func contents():return s.potions if s.stage in ["camp","report"] else s.bag
const BAG_LIMIT=120
const BAG_LEVEL_CAP=42
const BAG_INTERVAL=3
const BAG_GROWTH=6
func capacity_at(lv):
	# 24 base + 84 from level + 6 from the Regent + 6 from ranger reputation.
	var levels=mini(lv,BAG_LEVEL_CAP)
	return mini(BAG_LIMIT,24+BAG_GROWTH*int(levels/BAG_INTERVAL)+bonus("背包"))

func belt_slots():
	# Preview worn belts in camp. Only the departure snapshot affects a live trip.
	var equipped=s.relics if s.stage in ["camp","report"] else s.get("brought",[])
	var extra=s.get("gift",{}).get("slots",0)
	for key in equipped:
		if key.get_slice(":",0)=="potion_belt":extra+=relic_power(key)
	return extra

func capacity():
	return capacity_at(s.lv)+(0 if s.stage in ["camp","report"] else belt_slots())

func capacity_progress():
	var belt=belt_slots()
	if belt:
		return "常驻 %d 格    ·    %s +%d 格"%[capacity_at(s.lv),"出发" if s.stage=="camp" else "腰带",belt]
	if capacity_at(s.lv)>=BAG_LIMIT:return "常驻容量已满级"
	if s.lv>=BAG_LEVEL_CAP:return "等级扩容已完成"
	var lv=s.lv+BAG_INTERVAL-s.lv%BAG_INTERVAL
	return "%d 级扩容至 %d 格"%[lv,capacity_at(lv)]

func potion_limit():return Growth.potion_slots(s.lv)
func bottle_issue(extra=0):
	if s.potions.size()+extra>potion_limit():return "出发最多携带 %d 瓶药水"%potion_limit()
	return ""

func store_extra_potions():
	var cap=potion_limit()
	if s.potions.size()<=cap:return 0
	var extra=s.potions.slice(cap)
	s.bottles.append_array(extra)
	s.potions.resize(cap)
	return extra.size()

func volume(k):
	if is_plan(k):return 1
	if world.potions.has(k) or material_id(k)!="":return 1
	return 2 if is_card(k) else 4
func occupied():
	var n=Pael.slots(s)
	for k in contents():n+=volume(k)
	return n
func added_space(k):
	var id=material_id(k)
	if id=="":return volume(k)
	var left=amount(k)
	var limit=world.materials[id].stack
	for x in s.bag:
		if material_id(x)==id:left-=limit-amount(x)
	return ceili(float(maxi(0,left))/limit)
func fits(k):
	if occupied()+volume(k)<=capacity():return true
	var id=material_id(k)
	if id=="":return false
	return s.bag.any(func(x):return material_id(x)==id and amount(x)<world.materials[id].stack)
func remove_item(i):return contents().pop_at(i)
func take(i):
	if i<0 or i>=s.floor.size():return false
	var k=s.floor[i]
	if k in world.potions and Chronicle.count(s,"sozu"):return refuse("添水阻止了药水获取")
	if not fits(k):return refuse("背包空间不足")
	var id=material_id(k)
	if id!="":
		var left=merge_material(s.bag,id,amount(k),maxi(0,capacity()-occupied()))
		if left<amount(k) and id not in s.known_materials:s.known_materials.append(id)
		if left>0:
			s.floor[i]=stack(id,left)
			s.news="背包已满，剩余 %s ×%d"%[world.materials[id].name,left]
			return true
		s.floor.remove_at(i)
	else:s.bag.append(s.floor.pop_at(i))
	s.news=""
	return true
func take_all():
	if s.floor.is_empty():return false
	var previous=s.bag.duplicate()
	var ground=s.floor.duplicate()
	var known=s.known_materials.duplicate()
	var blocked=Chronicle.count(s,"sozu")>0
	var offset=0
	for item in ground:
		if blocked and item in world.potions:
			offset+=1
			continue
		var before=s.floor.size()
		if not take(offset) or before==s.floor.size():
			s.bag=previous
			s.floor=ground
			s.known_materials=known
			return refuse("背包空间不足")
	if offset==ground.size():return refuse("添水阻止了药水获取")
	return true
func maxhp():return 60+s.get("rest_hp",0)+s.get("fed",0)+s.armor*5+bonus("生命上限")+Growth.health(s.lv)
func minimum():return Growth.minimum(s.lv)
func deck_shortfall():return maxi(0,minimum()-s.deck.size())
func limit(t):return Growth.cards(s.lv,t)
# Paid upgrades use the current face, including promoted starter copies.
const UPGRADE_COSTS=[
	{"stone":6,"water":3,"essence":2},
	{"stone":11,"water":6,"essence":3},
	{"stone":18,"water":9,"essence":6},
	{"stone":28,"water":14,"essence":10}
]
func upgrade_cost(k):return UPGRADE_COSTS[grade(k)]
func upgrade_block(k):
	if k.ends_with("+"):return "已升级"
	if pending_upgrade(k):return "这张牌的升级数值暂与基础相同。"
	if grade(k)>=s.bench[1]:return "需要 %d 级刻印台"%(grade(k)+1)
	var cost=upgrade_cost(k)
	for id in cost:
		var mat=world.materials[id]
		if s[mat.stock]<cost[id]:return mat.name+"不足"
	return ""


func count_tier(t):
	var n=0
	for k in s.deck:
		if grade(k)==t:n+=1
	return n
func requires_ally(k):
	return native_engine and "联机" in tags(k) and not card(k).has("gate")
func pending_upgrade(k):
	var c=card(k)
	return (c.id in ["WayfarerElixir","CrushingSweep"] or c.id in world.monster_cards) and c.v[0]==c.v[1]
func restriction():
	for k in s.deck:
		if card(k).get("inactive",false):return "请启用 Watcher 模组或将观者的卡牌放回仓库"
		if requires_ally(k):return "独立战斗暂不支持同场联机牌，请将「"+cname(k)+"」放回仓库"
	if deck_shortfall()>0:return "牌组至少需要 %d 张，还缺 %d 张"%[minimum(),deck_shortfall()]
	for t in range(1,4):
		if count_tier(t)>limit(t):return "卡组最多可带 %d 张%s卡，请移出 %d 张。"%[limit(t),TIERS[t],count_tier(t)-limit(t)]
	if not s.deck.any(func(k):return uses(k)!=0 and val(k)[1]+val(k)[7]+val(k)[13]>0):return "至少携带一张未损坏的伤害牌"
	return ""
func choices(k):
	var ret=[]
	for t in 4:
		if world.relics[k][2][t]!=null:ret.append(t)
	return ret

func item_title(k):
	if is_plan(k):return "蓝图 · "+plan_name(k)
	if material_id(k)!="":return world.materials[material_id(k)].name+" ×"+str(amount(k))
	if is_card(k):return TIERS[grade(k)]+" · "+cname(k)
	if world.potions.has(k):return world.potions[k][0]
	return TIERS[grade(k)]+" · "+relic(k)[0]
# Cache by the inputs that change visible text, not by the departure slot
# or combat card id. setup() invalidates everything when the sheet reloads.
func native_text(k):
	if not render_card.is_valid() or not cards.has(simple(k)) or card(k).get("inactive",false):return {}
	var plus=k.ends_with("+")
	var hearth=has_keyword(k,HEARTH)
	var broken=uses(k)==0
	var key=simple(k)+("+" if plus else "")+("!" if hearth else "")+("x" if broken else "")
	if not previews.has(key):
		previews[key]=render_card.call(card(k),plus,hearth,broken)
	return previews[key]

func describe(k):
	var note=Bonds.note(self,k)
	return base_description(k)+("\n"+note if note else "")

func base_description(k):
	var preview=native_text(k)
	if not preview.is_empty():
		var text=preview.plain
		if has_keyword(k,HEARTH):text+=" "+HEARTH_HELP
		return text
	var text=effect_text(k)
	if is_card(k) and has_keyword(k,HEARTH):text+="\n"+HEARTH+" · "+HEARTH_HELP
	return text

func compact_text(k):
	var preview=native_text(k)
	var text=effect_text(k) if preview.is_empty() else preview.plain
	return text.replace("\n"," ")

func effect_text(k):
	if is_plan(k):
		if k in s.recipes:return "已掌握配方。回营后可留存，也可卖给铁匠。"
		return "带回营地，在"+("酿药台" if k.get_slice("/",1)=="potion" else "遗物工坊")+"手动研习，解锁"+plan_name(k)+"的配方。"
	if material_id(k)=="curse_power":return "安全撤离后，保留的干扰牌转化为诅咒力量。可向瓦库兑换特殊材料或先古遗物。"
	if material_id(k)!="":
		var mat=world.materials[material_id(k)]
		if material_id(k)=="byrd_egg":return "多尼斯异鸟掉落的藏品，可带回营地收藏。"
		if mat.has("source"):return mat.source+"掉落"
		return "材料    %d / %d"%[amount(k),mat.stack]
	if k.get_slice(":",0) in world.journey:
		var row=world.journey[k.get_slice(":",0)]
		var effect=row.text.replace("{n}",str(relic_power(k)))
		if row.has("perk") and grade(k):effect+="  "+row.perk+" +"+str(relic_power(k))
		return effect
	if k.get_slice(":",0) in world.harbor_text:
		var value=world.potions[k][2] if world.potions.has(k) else relic_power(k)
		var type=k.get_slice(":",0)
		var details=world.harbor_text[type]
		if value>0:details+=world.potion_extra.get(type,"")
		return details.replace("{n}",str(value))
	if world.potions.has(k) and k.get_slice(":",0)=="blood_potion":return "回复 %d%% 生命上限"%world.potions[k][2]
	if world.potions.has(k):return world.potions[k][1]+" +"+str(int(world.potions[k][2]))
	if k.get_slice(":",0) in Pael.RELICS:
		return {"pael_gore":"每场战斗开始时获得 %d 点活力。","pael_hide":"每场战斗开始时获得 %d 点格挡。","pael_heart":"每场战斗胜利后恢复 %d 点生命。"}[k.get_slice(":",0)]%relic_power(k)
	if k.get_slice(":",0) in Chronicle.TIDES:return Chronicle.text(k)
	if active_item(k):
		var row=world.active[k.get_slice(":",0)]
		var rule="被动" if passive_item(k) else "每次消耗 1 点充能" if rechargeable(k) else "每场一次"
		return rule+" · "+row.text.replace("{n}",str(relic_power(k)))
	if not is_card(k):
		var id=k.get_slice(":",0)
		return relic(id)[1]+" +"+str(relic_power(k))
	var a=val(k)
	var lines=[]
	if card(k).id in ["WanderStrike","StrikeIronclad","StrikeSilent"]:return "造成 %d 点伤害。"%a[1]
	if card(k).id in ["WanderDefend","DefendIronclad","DefendSilent"]:return "获得 %d 点格挡。"%a[3]
	var def=world.monster_cards.get(card(k).id,{})
	if def.has("text"):
		return def.text.replace("{Damage}",str(a[1])).replace("{Block}",str(a[3])).replace("{Power}",str(a[14]))+(" 消耗。" if def.exhaust else "")
	if card(k).id=="CrushingSweep":return "对所有敌人造成 %d 点伤害。"%a[1]
	if card(k).id=="WayfarerElixir":return "恢复 %d 点生命，获得 %d 点能量。"%[a[11],a[10]]
	if card(k).id=="Aggression":
		return "回合开始，从弃牌堆随机取回 %d 张攻击牌并升级。%s"%[a[14],"固有" if "固有" in tags(k) else ""]
	# Standalone MegaDot has no game assembly or localization tables.
	if a[1]>0:lines.append("造成 %d 点伤害"%a[1]+(" %d 次"%a[2] if a[2]>1 else "")+"。")
	var patterns=["获得 %d 点格挡。","抽 %d 张牌。","获得 %d 点力量。","获得 %d 点敏捷。","施加 %d 层中毒。","施加 %d 层虚弱。","施加 %d 层易伤。","获得 %d 点能量。","恢复 %d 点生命。","失去 %d 点生命。","添加 %d 张小刀。"]
	for i in range(3,14):
		if a[i]>0:lines.append(patterns[i-3]%a[i])
	var fx=card(k).fx[int(k.ends_with("+"))]
	if fx!="无":lines.append(fx+(" "+str(a[14]) if a[14]>0 else ""))
	if tags(k)!="无":lines.append(tags(k))
	if a[1]==0 and a[2]>1:lines.append("×"+str(a[2]))
	if card(k).kind=="能力":lines.append("能力")
	return "   ".join(lines)

func random_item(arr):return arr[rng.randi_range(0,arr.size()-1)]

func passive_item(k):return world.active.get(k.get_slice(":",0),{}).get("passive",false)
func active_item(k):return world.active.has(k.get_slice(":",0))

# Relic keys use id:tier[:half-charges]. A plain key is a newly
# obtained relic or a pre-charge save. Moving the string moves the
# individual charge and progress, even among identical copies.
const MAX_CHARGE=3
const INITIAL_CHARGE=2
func rechargeable(k):
	return world.active.get(k.get_slice(":",0),{}).get("recharge",false)

func relic_base(k):return k.get_slice(":",0)+":"+str(grade(k))
func charge_units(k):
	return int(Bonds.strip(k).get_slice(":",2)) if k.count(":")==2 else 2*INITIAL_CHARGE
func charges(k):return int(charge_units(k)/2)
func with_units(k,n):
	return relic_base(k)+(":"+str(n) if n!=2*INITIAL_CHARGE else "")+Bonds.suffix(k)

func valid_relic(k):
	if not k is String or not is_relic(k) or grade(k) not in choices(k.get_slice(":",0)):return false
	if not Bonds.valid(self,k,"relic"):return false
	k=Bonds.strip(k)
	if k==relic_base(k) or Chronicle.valid_counter(k):return true
	var units=charge_units(k)
	return rechargeable(k) and units>=0 and units<=2*MAX_CHARGE and k==with_units(k,units)

func charge_label(k,left=-1):
	var n=charges(k) if left<0 else left
	var suffix="已充满" if n==MAX_CHARGE else "再参战 %d 场恢复 1 点"%(2-charge_units(k)%2)
	return "充能 %d/%d    ·    %s"%[n,MAX_CHARGE,suffix]

func relic_tip(k,left=-1):
	return describe(k)+("\n"+charge_label(k,left) if rechargeable(k) else "")

# Only a resolved battle advances equipment. Newly awarded items still
# belong to the loot screen, and an unadmitted helper has no receipt.
func valid_relic_uses(counts):
	if not counts is Array or counts.size()!=maxi(10,s.relics.size()):return false
	for i in counts.size():
		var cap=charges(s.relics[i]) if i<s.relics.size() and rechargeable(s.relics[i]) else 0
		if not counts[i] is int or counts[i]<0 or counts[i]>cap:return false
	return true

func recharge_equipment(counts):
	for i in s.relics.size():
		var k=s.relics[i]
		if not rechargeable(k):continue
		var spent=counts[i] if counts else 0
		s.relics[i]=with_units(k,mini(2*MAX_CHARGE,charge_units(k)-2*spent+1))

const LOCAL_CHANCE={"elite":35,"boss":75}
const RELIC_RATES=[70,23,6,1]
func relic_tier():
	var p=rng.randi_range(1,100)
	for t in 4:
		p-=RELIC_RATES[t]
		if p<=0:return t
	return 0

func locale_at(index):
	var map=region()
	if index<0 or index>=map.get("biomes",[]).size() or index in map.get("camp",[]):return ""
	var z=map.biomes[index]
	return map.generator.biomes[z].name if z>=0 else ""

func local_relic_pool(zone):
	var native=region().get("relic_pools",{}).get(zone,[])
	return world.local_pools[zone]+native

func local_drop(zone):
	return random_item(local_relic_pool(zone))+":"+str(relic_tier())

func trophy_relic(zone,kind):
	if not world.local_pools.has(zone) or not LOCAL_CHANCE.has(kind):return ""
	if rng.randi_range(1,100)>LOCAL_CHANCE[kind]:return ""
	return local_drop(zone)

# Ordinary stories previously included five relic events out of eleven.
# Keep echo sites independent. A local story replaces part of the relic pool.
func roll_story(zone):
	var local=[]
	var prizes=[]
	var plain=[]
	var events=region().events
	for i in events.size():
		var e=events[i]
		if e.has("biome"):
			if e.biome==zone:local.append(i)
		elif e.choices.any(func(c):return c.has("relic")):prizes.append(i)
		elif not e.choices.any(func(c):return c.has("mentor")):plain.append(i)
	var roll=rng.randi_range(1,100)
	if local and roll<=15:return random_item(local)
	return random_item(prizes if roll<=33 else plain)

func regional_potion(map):
	var pools=map.get("potion_pools",{})
	return random_item(pools.get(locale_at(s.get("pos",-1)),pools.get("",map.potions)))

func relic_or_potion():
	var t=relic_tier()
	var map=region()
	var pools=map.get("relic_pools",{})
	var eligible=pools.get("",map.relics).filter(func(k):return choices(k).has(t))
	return random_item(eligible)+":"+str(t) if eligible.size() else regional_potion(map)

# Native A0 odds use a per-candidate rare offset. The campaign retains this
# even though each separate engine battle starts a transient run.
func card_tier(kind):
	var rates=region().drops["normal" if kind=="weak" else kind]
	var threshold=100 if kind=="boss" else rates[2]+s.get("pity",-5)
	var n=rng.randi_range(0,99)
	var tier=2 if n<threshold else 1 if n<threshold+rates[1] else 0
	s.pity=-5 if tier==2 else mini(40,s.get("pity",-5)+1)
	return 3 if rng.randi_range(0,9999)<region().mythic_per_10000 else tier
func can_offer(k):
	var c=cards[k]
	if c.get("inactive",false) or "联机" in tags(k):return false
	return c.who=="游荡者" or c.get("origin")!="Basic" or c.name not in ["打击","防御"]

func offer(kind,mentor=""):
	var options=[]
	var names=[]
	var pool=[mentor] if mentor!="" else region().pool.duplicate()
	var traveler={"wastes":"亡灵契约师","astral":"储君","hive":"愚者","factory":"故障机器人","ruins":"观者"}.get(s.map,"")
	if not mentor and traveler in s.crew and (traveler!="观者" or watcher):pool.append(traveler)
	if not mentor and Chronicle.count(s,"prismatic_gem"):pool=Jobs.MENTORS.values()
	for j in 3:
		var t=card_tier(kind)
		var eligible=cards.keys().filter(func(k):
			var c=cards[k]
			return c.tier==t and c.who in pool and c.name not in names and can_offer(k))
		if eligible.is_empty():break
		if s.get("candy",false):
			var powers=eligible.filter(func(k):return cards[k].kind=="能力")
			if powers:
				eligible=powers
				s.erase("candy")
		var k=random_item(eligible)
		var egg={"攻击":"molten_egg","技能":"toxic_egg","能力":"frozen_egg"}.get(card(k).kind,"")
		if egg and Journey.has(self,egg) and not pending_upgrade(k):k=upgrade(k)
		names.append(card(k).name)
		options.append(k)
	if options.size():s.offers.append(options)

func launch_issue():
	if s.stage!="camp":return "请先回到营地"
	if s.quest=="offered":return "先接取捏奥的委托"
	var fail=restriction()
	if fail!="":return fail
	var issue=bottle_issue()
	if issue:return issue
	if Pael.id(s)!="" and occupied()+1>capacity():return "佩尔的幼体需要 1 格背包空间，请先腾出位置。"
	if s.relics.size()>relic_limit():return "请先将多余遗物放回藏品库"
	for t in range(1,4):
		if worn_count(t)>Growth.relics(s.lv,t):return relic_cap_message(t)
	return ""

func launch(door=-1,waiting=false):
	var fail=Finale.gate_issue(self,door) if door!=-1 else launch_issue()
	if fail!="":return refuse(fail)
	s.erase("layout")
	s.erase("hidden_won")
	s.erase("key_story")
	if door!=-1:
		s.door=door
		s.return_map=s.map
		s.map=Finale.MAPS[mini(door,7)]
		s.door_potions=s.potions.size()
	s.erase("fire")
	s.erase("settlement")
	s.brought=s.relics.duplicate()
	if door==-1:s.departure_potions=s.potions.duplicate()
	Chronicle.depart(self)
	bind_deck()
	s.offers=[]
	s.pity=-5
	if door!=-1:s.layout=Finale.arena(door)
	elif region().has("generator"):s.layout=Route.generate(region().generator,rng.randi())
	if door==-1:Hunts.place(self)
	s.duo=buddy!=null
	s.stage="map"
	s.pos=0
	s.visited=[0]
	s.charted=[]
	s.erase("roaming")
	remember_sight(0)
	s.bag=s.potions.duplicate()
	s.potions=[]
	s.rescued=[]
	s.floor=[]
	s.claimed=[]
	s.cleared=0
	s.bosses=0
	s.defeated_bosses=[]
	s.party=[]
	var loss=Gifts.depart(self)+Journey.depart(self)
	s.party.append({"hp":maxi(1,maxhp()-loss)})
	s.news=""
	if door!=-1:
		s.stage="map"
		s.offers=[]
		if waiting:Gifts.before_fight(self)
		else:fight(Finale.gate_id(door),"boss")
	else:Gifts.card_reward(self)
	return true

# Only immutable terrain indices survive the fog. Never store live occupants
# or payloads in this list. Visiting and revealing are distinct for rewards.
func remember_sight(pos):
	var map=region()
	if pos<0 or pos>=map.nodes.size():return
	for i in Route.sight(map,pos):
		if i not in s.charted:s.charted.append(i)

func known_nodes(lit):
	var known=lit.duplicate()
	for i in s.get("charted",[]):known[i]=true
	return known

# Optional moving encounters belong in s.roaming, never in layout.nodes.
# Both hover and markers consume this per-player, visibility-filtered view.
func visible_roamers(lit):
	var nearby={}
	for actor in s.get("roaming",[]):
		if not lit.has(actor.node):continue
		if not nearby.has(actor.node):nearby[actor.node]=[]
		nearby[actor.node].append(actor.name)
	return nearby

func ally_place(i):
	var map=region()
	if i<0 or i>=map.nodes.size():return "营地"
	if s.stage not in ["camp","report"] and (i in s.get("charted",[]) or Route.sight(map,s.pos).has(i)):
		return map.nodes[i][0]
	return "迷雾中"

func adjacent():
	var a=[]
	for e in region().edges:
		if e.has(s.pos):a.append(int(e[1] if e[0]==s.pos else e[0]))
	return a

func neighbors():
	var options=adjacent()
	if s.get("gift",{}).get("charges",0)>0 and Chronicle.count(s,"winged_boots"):
		for i in Route.sight(region(),s.pos):
			if i!=s.pos and i not in options:options.append(i)
	return options

# A preview and its roll consume the same candidate lists. Duplicate entries
# within a list are weights, e.g. inklets are twice as common as fogmogs.
# A normal node may draw a local weak encounter. Keep quest identity, rewards
# and node type stable. A weak node always draws from its own weak list.
func weak_bias(map,index):
	var bias=map.get("generator",{}).get("weak_bias",{})
	if bias.is_empty() or not map.has("rings"):return 0
	var r=map.rings[index]
	var center=bias.center[r] if r<bias.center.size() else 0
	var edge=bias.edge[map.fringe[index]] if map.has("fringe") else 0
	return clampi(maxi(center,edge),0,100)

func fixed_encounter(index):
	return s.get("layout",{}).get("fixed",{}).get(str(index),"")

func encounter_pool(index):
	var map=region()
	var kind=map.nodes[index][3]
	if kind not in BATTLES:return []
	if index in map.get("camp",[]):return [{"name":"强盗营地","weight":100,"ids":["ruby_raiders"]}]
	var zone=map.biomes[index] if map.has("biomes") else -1
	var local=map.generator.biomes[zone] if zone>=0 else map.pools
	var title=local.name if zone>=0 else map.title
	if kind=="boss" and zone<0:title="首领池"
	var fixed=fixed_encounter(index)
	if fixed!="" and fixed in local[kind]:return [{"name":title,"weight":100,"ids":[fixed]}]
	var bias=weak_bias(map,index) if kind=="normal" else 0
	var groups=[]
	if bias<100:groups.append({"name":title,"weight":100-bias,"ids":local[kind]})
	if bias>0:groups.append({"name":title,"weight":bias,"ids":local.weak})
	return groups

# A creature can appear in both tiers or have several entries in one list.
func encounter_rates(groups):
	var rates={}
	for group in groups:
		for id in group.ids:
			rates[id]=rates.get(id,0.)+float(group.weight)/group.ids.size()
	return rates

func roll_encounter(index):
	var pool=encounter_pool(index)
	var total=0
	for group in pool:total+=group.weight
	var roll=rng.randi_range(1,total)
	for group in pool:
		roll-=group.weight
		if roll<=0:return random_item(group.ids)
	return ""

func at_cache():
	return s.stage in ["map","loot"] and s.has("cache_node") and s.cache_node==s.pos and region().nodes[s.pos][3]=="cache"

# The host maintains one pile while any party member occupies the node.
# Send copies to observers so a failed bulk pickup cannot mutate their piles.
func cache_neighbors(pos):
	var others=[]
	for ref in fellow_refs:
		var person=ref.get_ref()
		if person and person.at_cache() and person.s.pos==pos:others.append(person)
	return others

func leave_cache():
	if not s.has("cache_node"):return
	if not s.get("cache_copy",false):
		var staying=cache_neighbors(s.cache_node)
		if staying:staying[0].s.erase("cache_copy")
	s.erase("cache_node")
	s.erase("cache_copy")
	s.floor=[]

func share_cache():
	for person in cache_neighbors(s.pos):
		person.s.floor=s.floor.duplicate()
		# Reject concurrent clicks that still refer to the previous row numbers.
		person.s.serial+=1

func enter_cache():
	if s.get("gift",{}).get("sealed",false) and Chronicle.count(s,"silver_crucible") and s.pos not in s.claimed:
		s.gift.sealed=false
		s.locked_cache=s.pos
		s.news="白银熔炉吞没了这次搜刮机会。"
		return
	if s.get("locked_cache",-1)==s.pos:return
	var there=cache_neighbors(s.pos)
	if there:
		s.floor=there[0].s.floor.duplicate()
		s.cache_node=s.pos
		s.cache_copy=true
		return
	if s.pos in s.claimed:
		s.news="这里的补给已散尽。"
		return
	s.claimed.append(s.pos)
	for ref in fellow_refs:
		var person=ref.get_ref()
		if person and s.pos not in person.s.claimed:person.s.claimed.append(s.pos)
	loot("cache")
	s.cache_node=s.pos
	s.stage="map"

func boss_cleared(index):
	return index in s.get("defeated_bosses",[])

func record_boss():
	var team=[self]
	for ref in fellow_refs:
		var member=ref.get_ref()
		if member and member.s.map==s.map and member.s.stage not in ["camp","report"]:team.append(member)
	for member in team:
		var wins=member.s.get("defeated_bosses",[])
		if s.pos not in wins:
			wins.append(s.pos)
			member.s.defeated_bosses=wins

func move(to,who,shared=null):
	if not neighbors().has(to):return refuse("只能走到相连的地点")
	if to not in adjacent():s.gift.charges-=1
	leave_cache()
	s.erase("fire")
	s.pos=to
	var point=region().nodes[to]
	var kind=point[3]
	var first=not s.visited.has(to)
	if first:
		s.visited.append(to)
		remember_sight(to)
	s.news=""
	if kind=="boss" and not shared and boss_cleared(to):
		s.news="首领已击败，可以安全通过。"
		return true
	if kind in BATTLES or (shared and to==0 and shared.enemy.id==Finale.wild_id(Finale.MAPS.find(s.map))):
		if shared:
			fight(shared.enemy.id,shared.enemy.kind)
			s.battle_key=shared.battle_key
		elif not native_engine and buddy and buddy.s.stage=="battle" and buddy.s.pos==to:
			fight(buddy.s.enemy.id,buddy.s.enemy.kind)
			s.enemy=buddy.s.enemy
			if not s.enemy.get("reinforced",false):
				var extra=roundi(s.enemy.max*0.55)
				s.enemy.max+=extra
				s.enemy.hp+=extra
				s.enemy.reinforced=true
			s.enemy.vuln+=bonus("开场易伤")
			s.news="加入同伴的战斗。敌人获得增援，全员结束回合后结算。"
			buddy.s.news="队友已参战。你们共享目标，各自获得战利品。"
		else:fight(roll_encounter(to),kind)
		return true
	if kind=="cache":
		enter_cache()
		return true
	if not first:return true
	match kind:
		"event":
			heal(my(),Journey.value(self,"planisphere"))
			s.event_id=roll_story(locale_at(to))
			s.stage="event"
		"echo":
			s.event_id=point[4]
			s.stage="event"
		"plain":pass
		"rest":
			var growth=Chronicle.rest(self)
			if s.has("gift") and Chronicle.count(s,"pumpkin_candle"):s.gift.fuel=5
			var hp=my().hp
			for h in s.party:h.hp=mini(maxhp(),h.hp+18+bonus("营火回复")+12*Chronicle.count(s,"meat_cleaver"))
			s.fire=2
			Journey.rest(self)
			Gifts.card_reward(self)
			s.news="营火休整    生命 +%d"%(my().hp-hp)+("    最大生命 +%d"%growth if growth else "")
		"exit":s.news=""
	return true

# Each entry is tied to the selected encounter, never the advertised pool.
# The first two encounters are single-species. More entries may be added.
func trophy_count(roll,boss):
	var count=0
	for chance in region().trophy_chances:
		roll-=chance
		if roll<=0:return count+int(boss)
		count+=1
	return 0

# Award once per nonzero source bundle before splitting it into stacks. Shared
# caches use the first opener's reputation, just like the other salvage bonus.
func material_reward(id,count,oro_level=-1):
	if count<=0 or id=="curse_power" or world.materials[id].has("chance"):return count
	var level=Chronicle.level(s,"欧洛巴斯") if oro_level<0 else oro_level
	return count+int(level>=1)+int(level>=14)+int(level>=28)

func drop_material(id,count):
	if count>0:merge_material(s.floor,id,material_reward(id,count),-1)

func trophies(id,boss=false,observed=null):
	var needed=region().get("conditional",{}).get(id,{})
	if id=="hopper" and observed!=null and "escaped_hopper" in observed:return
	# One independent roll per unique listed material, including repeated monsters.
	var items=region().get("trophies",{}).get(id,[])
	if id in ["tri_forge","alch_forge"]:
		var cores=items.filter(func(k):return k=="wind" or k.ends_with("_core"))
		items=[random_item(cores),"parts"]
	for material in items:
		if observed!=null and material in needed and not needed[material] in observed:continue
		var count=trophy_count(rng.randi_range(1,100),boss)*int(region().get("trophy_multiplier",{}).get(material,1))
		drop_material(material,count)

func cache_tier(roll):
	var weights=region().cache_relic_per_mille
	for tier in weights.size():
		roll-=weights[tier]
		if roll<=0:return tier
	return 0

func cache_loot(map,zone):
	var local=zone in map.cache_materials
	for id in world.materials:
		var mat=world.materials[id]
		if not mat.has("chance"):continue
		var rates=[mat.chance,mat.amount[0],mat.amount[1]]
		if not local:rates=map.basic_cache.get(id,rates)
		if rng.randi_range(1,100)<=rates[0]:
			merge_material(s.floor,id,rng.randi_range(rates[1],rates[2])+Chronicle.salvage(s),-1)
	if not local:return
	var roll=rng.randi_range(1,100)
	if roll<=map.cache_special_percent:
		# The 40% roll already decided that a drop exists. Reuse only the 1–4 weights.
		var amount_roll=rng.randi_range(map.trophy_chances[0]+1,100)
		drop_material(random_item(map.cache_materials[zone]),trophy_count(amount_roll,false))
	elif roll<=map.cache_special_percent+map.cache_relic_percent:
		s.floor.append(random_item(local_relic_pool(zone))+":"+str(cache_tier(rng.randi_range(1,1000))))
	roll_plan("cache")

func loot(kind,enemy_id="",observed=null):
	s.stage="loot"
	s.floor=[]
	s.offers=[]
	s.news=""
	var map=region()
	if kind=="cache":
		cache_loot(map,locale_at(s.get("pos",-1)))
		return
	if observed!=null and ((enemy_id=="hopper" and "escaped_hopper" in observed) or (enemy_id=="bone_whale" and "song_escaped" in observed)):return
	trophies(enemy_id,kind=="boss",observed)
	if kind in ["weak","normal"] and surge(s.pos)==0:
		# A successful species drop replaces the generic reward.
		if not s.floor.is_empty():return
		var table=map.common_battle
		if rng.randi_range(1,100)<=table.potion_percent:s.floor.append(regional_potion(map))
		else:
			# Repeated entries weight the draw. A water bundle is three units.
			var id=random_item(table.materials)
			drop_material(id,3 if id=="water" else 1)
		return
	var special=trophy_relic(locale_at(s.get("pos",-1)),kind)
	if special!="":
		s.floor.append(special)
		roll_plan(kind)
		return
	var weights=map.reward_weights
	var roll=rng.randi_range(1,weights[0]+weights[1]+weights[2])
	if roll<=weights[0]:merge_material(s.floor,"essence",2 if kind=="boss" else 1,-1)
	elif roll<=weights[0]+weights[1]:s.floor.append(regional_potion(map))
	else:s.floor.append(relic_or_potion())
	roll_plan(kind)

# Compare fractions, not raw wear, across the four different durability caps.
# Ties keep the first deck slot so every peer previews the same physical card.
func event_repair_slot():
	var best=-1
	var remaining=1
	var best_cap=1
	for i in s.deck.size():
		var key=s.deck[i]
		var left=uses(key)
		if left<0:continue
		var cap=durability(key)
		if left*best_cap>=remaining*cap:continue
		best=i
		remaining=left
		best_cap=cap
	return best

func event_block(choice):
	if choice.get("mentor")=="观者" and not watcher:return "请启用 Watcher 模组"
	if choice.has("potion") and choice.potion not in region().potions:return "这里找不到这种药水"
	if my().hp+choice.get("hp",0)<=0:return "生命不足"
	var costs=choice.get("pay",{})
	if not costs is Dictionary:return "无效的材料要求"
	for id in costs:
		if id not in world.materials or not costs[id] is int or costs[id]<=0:return "无效的材料要求"
		var missing=costs[id]-carried(id)
		if missing>0:return "还缺%s ×%d"%[world.materials[id].name,missing]
	if choice.has("repair"):
		if not choice.repair is int or choice.repair<=0:return "无效的修复量"
		if event_repair_slot()<0:return "出战牌无需修复"
	return ""

func resolve_event(i):
	var options=region().events[s.event_id].choices
	if i<0 or i>options.size():return false
	var choice=options[i] if i<options.size() else {}
	var hp=choice.get("hp",0)
	var blocked=event_block(choice)
	if blocked:return refuse(blocked)
	# The host resolves an option index against this player's own bag and deck.
	# Validate all costs and the departure link before consuming any supplies.
	var message=choice.get("label","")
	if choice.has("repair"):
		var slot=event_repair_slot()
		var key=s.deck[slot]
		if not mend_card("deck",slot,choice.repair):return refuse("无法修复这张牌")
		message="%s 的耐久已恢复至 %d/%d。"%[cname(key),uses(s.deck[slot]),durability(key)]
	for id in choice.get("pay",{}):use_carried(id,choice.pay[id])
	my().hp=mini(maxhp(),my().hp+hp)
	s.stage="map"
	s.erase("event_id")
	s.news=message
	if choice.has("duel"):
		fight(choice.duel,"normal")
		return true
	if choice.has("mentor"):
		s.floor=[]
		s.offers=[]
		offer("normal",choice.mentor)
		Gifts.card_reward(self)
		s.stage="loot"
	if choice.has("relic") or choice.has("local_relic"):
		if choice.get("original_only",false):
			s.floor=[random_item(world.local_pools[choice.local_relic])+":"+str(relic_tier())]
		else:s.floor=[local_drop(choice.local_relic) if choice.has("local_relic") else choice.relic+":"+str(relic_tier())]
		s.offers=[]
		s.stage="loot"
	if choice.has("potion"):
		s.floor=[choice.potion]
		s.offers=[]
		s.stage="loot"
	if choice.has("material"):
		s.floor=[]
		s.offers=[]
		drop_material(choice.material,choice.count)
		s.stage="loot"
	return true

func relics_at_risk():return s.relics.size()+s.bag.filter(is_relic).size()

func at_risk():
	var count=0
	for k in s.deck+s.bag:
		if is_card(k) and not has_keyword(k,HEARTH):count+=1
	return count

# Only use existing gifts. A guest's private stash becomes available locally
# after the report is merged, so this is also called by Link.receive_state.
func refill_gifts():
	if s.deck.size()>=minimum():return
	for i in range(s.stash.size()-1,-1,-1):
		if uses(s.stash[i])==-1 and has_keyword(s.stash[i],HEARTH):
			s.deck.append(s.stash.pop_at(i))
			if s.deck.size()>=minimum():break

func finish(win):
	if s.has("door"):return Finale.close_gate(self,win)
	if s.stage=="battle":wear_down()
	s.erase("gift")
	s.erase("locked_cache")
	Chronicle.finish_loan(s)
	Journey.finish(s)
	var graft=Pael.id(s)
	var earned=Pael.gained(s)
	Pael.finish(s,win)
	s.settlement=Report.snapshot(self,win)
	if graft:
		s.settlement.notes.append("佩尔的幼体获得 %d 点进化值，累计 %d 点。"%[earned,Pael.points(s)] if win else "远征失败，寄养的幼体已丢失。")
	Vakuu.finish(self,win)
	s.erase("departure_potions")
	s.erase("departure")
	s.erase("fire")
	leave_cache()
	s.erase("brought")
	s.offers=[]
	var names=[]
	if win:
		if tracking() and objective() in s.visited:s.clue=true
		s.deck=s.deck.map(plain)
		s.wins+=1
		var gain={}
		for i in s.bag.size():
			var k=s.bag[i]
			var id=material_id(k)
			if id!="":
				var mat=world.materials[id]
				s[mat.stock]+=amount(k)
				gain[id]=gain.get(id,0)+amount(k)
				continue
			names.append(item_title(k))
			if is_plan(k):s.plans.append(k)
			elif is_card(k):s.stash.append(plain(k))
			elif world.potions.has(k):
				s.potions.append(k)
			else:equip(k)
		for person in s.rescued:welcome(person)
		if "铁甲战士" in s.crew and s.quest=="search":s.quest="return"
		var reward=10*(s.visited.size()-1)+s.cleared*15+s.bosses*40
		s.settlement.xp=reward
		var first=s.lv
		s.xp+=reward
		while s.xp>=60*s.lv:
			s.xp-=s.lv*60
			s.lv+=1
		notify_levels(first)
		var harvest=[]
		for id in gain:harvest.append(world.materials[id].name+" +"+str(gain[id]))
		s.report="撤离成功    +%d 经验\n探索 %d 处    战斗 %d 场    首领 %d 个\n%s\n\n%s\n%s"%[reward,s.visited.size()-1,s.cleared,s.bosses,"    ".join(harvest),"、".join(names),"新居民   "+"、".join(s.rescued) if s.rescued.size() else ""]
	else:
		# A departure snapshot validates slot identity, never ownership after
		# defeat. Resolve the two live inventories exactly once.
		var lost=at_risk()
		var lost_gear=relics_at_risk()
		s.relics=[]
		s.deck=s.deck.filter(func(k):return has_keyword(k,HEARTH)).map(plain)
		var returned=0
		for k in s.bag:
			if is_card(k) and has_keyword(k,HEARTH):
				s.stash.append(plain(k))
				returned+=1
		s.settlement.merge({"saved":s.deck.size()+returned,"lost":lost,"gear":lost_gear})
		s.report="远征失利\n\n归火保留 %d 张牌    遗失 %d 张牌\n牌组保留 %d 张    行囊入库 %d 张\n\n失去随身遗物 %d 件与其余行囊物品。\n营地仓库和藏品库不受影响。"%[s.deck.size()+returned,lost,s.deck.size(),returned,lost_gear]
	s.erase("hunts")
	var summary_end=s.report.length()
	Chronicle.settle(self,win)
	remember_materials()
	if win and s.clue:s.report+="\n已带回"+s.invite+"的线索   ·   回营后打开任务簿"
	store_extra_relics()
	var stored=store_extra_potions()
	if stored:s.report+="\n已存入营地药水储备    %d 瓶"%stored
	for extra in s.report.substr(summary_end).split("\n",false):
		if not extra.begins_with("安全箱"):s.settlement.notes.append(extra)
	if s.quest=="talk":s.quest="search"
	s.stage="report"
	s.erase("event_id")
	s.bag=[]
	s.rescued=[]
	s.floor=[]
	s.news=""
	return true

# Only departure equipment is capped. Blessings travel separately in s.loan.
const RELIC_LIMIT=Growth.RELIC_LIMIT
func relic_limit():return Growth.relic_slots(s.lv) if s.stage in ["camp","report"] else -1
func is_relic(k):return world.relics.has(k.get_slice(":",0)) and ":" in k
func protected_item(k):
	if not is_relic(k):return "@" in k
	# Usage does not change which kind of relic was brought from camp.
	var matches=func(item):return is_relic(item) and relic_base(item)==relic_base(k)
	return (s.bag+s.relics+s.safe).filter(matches).size()<=s.get("brought",[]).filter(matches).size()

func field_relic(op,i):
	if op=="field_wear":
		if i<0 or i>=s.bag.size() or not is_relic(s.bag[i]):return false
		s.relics.append(s.bag.pop_at(i))
	else:
		if i<0 or i>=s.relics.size():return false
		if not fits(s.relics[i]):return refuse("背包空间不足")
		s.bag.append(s.relics.pop_at(i))
	my().hp=mini(my().hp,maxhp())
	s.news=""
	return true

func next_relic(k):
	for t in choices(k.get_slice(":",0)):
		if t>grade(k):return k.get_slice(":",0)+":"+str(t)
	return ""

func carried(id):
	var n=0
	for k in s.bag:
		if material_id(k)==id:n+=amount(k)
	return n

func repair_cost(k):return 1+3*grade(k)
func camp_repair_cost(k):return maxi(1,repair_cost(k)-(s.bench[6]-1))

func repair_water(k):return grade(k)+1
func use_carried(id,cost):
	for slot in range(s.bag.size()-1,-1,-1):
		if material_id(s.bag[slot])!=id:continue
		var n=amount(s.bag[slot])
		if n>cost:
			s.bag[slot]=stack(id,n-cost)
			break
		s.bag.remove_at(slot)
		cost-=n
		if cost==0:break

func fires_left():
	return s.get("fire",0) if s.stage=="map" and region().nodes[s.pos][3]=="rest" else 0

# Both campfires and events repair a card in place, including its original
# departure slot when the player has swapped deck and backpack cards.
func mend_card(zone,i,points):
	var k=s[zone][i]
	var plus="+" if k.ends_with("+") else ""
	var fixed=instance_id(k)
	var left=uses(k)
	if left<0 or left>=durability(k) or points<=0:return false
	if points<durability(k)-left:fixed+="~"+str(left+points)
	if "@" in k:
		var ref=k.get_slice("@",1).trim_suffix("+")
		if not ref.is_valid_int() or not s.has("departure"):return false
		var slot=int(ref)
		if slot<0 or slot>=s.departure.size() or plain(k)!=s.departure[slot]:return false
		s.departure[slot]=fixed+plus
		fixed+="@"+str(slot)
	s[zone][i]=fixed+plus
	return true

func fire_repair(ref):
	var zone=ref.get_slice("/",0)
	var idx=ref.get_slice("/",1)
	if ref.count("/")!=1 or fires_left()<1 or zone not in ["bag","deck"] or not idx.is_valid_int():return false
	var i=int(idx)
	if i<0 or i>=s[zone].size():return false
	var k=s[zone][i]
	if not is_card(k) or uses(k)<0 or uses(k)>=durability(k):return false
	var cost=repair_cost(k)
	if carried("stone")<cost or carried("water")<repair_water(k):return refuse("需要随身石材 ×%d 和水 ×%d"%[cost,repair_water(k)])
	if not mend_card(zone,i,durability(k)):return false
	use_carried("stone",cost)
	use_carried("water",repair_water(k))
	s.fire-=1
	s.news=cname(k)+" 已修复"
	return true

func worn_count(t):return s.relics.filter(func(key):return grade(key)==t).size()
func relic_cap_message(t):return "出发最多装备 %d 件%s遗物"%[Growth.relics(s.lv,t),TIERS[t]]
func wear_issue(k):
	if s.relics.size()>=Growth.relic_slots(s.lv):return "遗物栏已满，请先卸下一件"
	var t=grade(k)
	if t and worn_count(t)>=Growth.relics(s.lv,t):return relic_cap_message(t)
	return ""

func store_extra_relics():
	# Keep the order and each individual charge counter. Only apply at camp.
	var items=s.relics
	s.relics=[]
	var excess=[]
	for key in items:
		if wear_issue(key):excess.append(key)
		else:s.relics.append(key)
	if excess:s.vault=excess+s.vault

func equip(k):
	if wear_issue(k):s.vault.append(k)
	else:s.relics.append(k)

func outfit(op,i):
	var groups={"stow":[s.relics,s.vault],"wear":[s.vault,s.relics],"bottle_out":[s.potions,s.bottles],"bottle_in":[s.bottles,s.potions]}
	var pair=groups[op]
	if i<0 or i>=pair[0].size():return false
	if op=="wear":
		var issue=wear_issue(pair[0][i])
		if issue:return refuse(issue)
	if op=="bottle_in":
		var issue=bottle_issue(1)
		if issue:return refuse(issue)
	pair[1].append(pair[0].pop_at(i))
	return true

func bench_cost(b):
	var n=s.bench[b]
	if n>=4:return {}
	var fees={"stone":[20,46,84][n-1],"ore":[10,24,45][n-1]}
	fees[["energy","essence","energy","herb","essence","energy","essence"][b]]=[6,15,30][n-1]*(2 if b==3 else 1)
	return fees

func pay_materials(cost):
	for id in cost:
		var mat=world.materials[id]
		if s[mat.stock]<cost[id]:return refuse(mat.name+"不足")
	for id in cost:s[world.materials[id].stock]-=cost[id]
	return true

# Zone-qualified references keep two identical physical copies distinct.
func copy_at(ref):
	var z=ref.get_slice("/",0)
	var i=ref.get_slice("/",1)
	if z not in ["deck","stash","relics","vault"] or not i.is_valid_int() or ref!=z+"/"+str(int(i)):return ""
	if int(i)<0 or int(i)>=s[z].size():return ""
	return s[z][int(i)]

func promoted(k):
	if k=="" or grade(k)>=3 or ORIGINAL_ONLY.has(simple(k).get_slice(":",0)):return ""
	var next=card(k).id+":"+str(grade(k)+1)
	return cap_wear(next+k.substr(simple(k).length())) if cards.has(next) else ""

func fuse(refs):
	if refs.size()!=3:return false
	for ref in refs:
		if ref.get_slice("/",0) not in ["deck","stash"]:return false
	var main=copy_at(refs[0])
	var result=promoted(main)
	if result=="":return refuse("此牌没有更高品质")
	var slots={"deck":[],"stash":[]}
	for ref in refs:
		var k=copy_at(ref)
		if k=="" or simple(k)!=simple(main):return refuse("需要同名、同品质的卡牌")
		var z=ref.get_slice("/",0)
		var i=int(ref.get_slice("/",1))
		if i in slots[z]:return false
		if ref!=refs[0] and Bonds.seal(k):return refuse("请先解除材料牌的附魔，或将它选为主牌。")
		slots[z].append(i)
	var next={"deck":s.deck.duplicate(),"stash":s.stash.duplicate()}
	var primary=refs[0].get_slice("/",0)
	next[primary][slots[primary].pop_front()]=result
	for z in slots:
		slots[z].sort()
		slots[z].reverse()
		for i in slots[z]:next[z].remove_at(i)
	# Protect the total supply of reusable cards, not the current camp deck.
	var before=(s.deck+s.stash).filter(func(k):return uses(k)<0).size()
	var after=(next.deck+next.stash).filter(func(k):return uses(k)<0).size()
	if after<mini(minimum(),before):return refuse("牌组和仓库合计须保留 %d 张初始赠牌，以便阵亡后重新出发"%minimum())
	s.deck=next.deck
	s.stash=next.stash
	if s.get("intro")=="rank":s.intro="hearth"
	s.news="升阶成功   ·   "+item_title(result)
	return true

func pay(m,h,d):
	if s.metal<m or s.herb<h or s.dust<d:return refuse("材料不足，先去密林搜集")
	s.metal-=m
	s.herb-=h
	s.dust-=d
	return true

func refuse(msg):
	reason=msg
	return false

# Discovery follows the player even after a material is used up.
const IMPRINT_LEVELS={
	"FeralBite":1,"SfSickle":1,"SfDust":1,"SfFangs":1,
	"SfGust":2,"SfStep":2,"SfCoat":2,"SfSac":2,
	"SfTempest":3,"SfImbue":3,"SfChime":3,"SfCloud":3,
	"SfBarrier":4,"SfMastery":4,"SfGale":4
}
func imprint_level(id):return world.monster_cards.get(id,{}).get("level",IMPRINT_LEVELS.get(id,1))
func knows_material(id):return id in s.known_materials or s[world.materials[id].stock]>0
func remember_materials():
	for id in world.materials:
		if s[world.materials[id].stock]>0 and id not in s.known_materials:s.known_materials.append(id)
	for key in s.bag+s.safe:
		var id=material_id(key)
		if id and id not in s.known_materials:s.known_materials.append(id)
func imprints():
	return world.monster_cards.keys().filter(func(id):return world.monster_cards[id].recipe.keys().any(knows_material))

# One physical scroll per copy. Learned recipes are permanent and separate.
func is_plan(key):
	if not key is String or not key.begins_with("plan/") or key.count("/")!=2:return false
	var kind=key.get_slice("/",1)
	return kind in ["potion","relic"] and world.craft[kind].has(key.get_slice("/",2))
func plan_target(key):
	return key.get_slice("/",2)+(":0" if key.get_slice("/",1)=="relic" else "")
func plan_name(key):
	var id=key.get_slice("/",2)
	return world.potions[id][0] if key.get_slice("/",1)=="potion" else world.relics[id][0]
func plan_pool():
	var result=[]
	var map=region()
	for type in ["relic","potion"]:
		var ids=map[type+"s"]+(map.extra_plans if type=="relic" else [])
		for id in ids:
			if world.craft[type].has(id):result.append("plan/"+type+"/"+id)
	return result

func roll_plan(kind):
	var chance=region().get("blueprint_percent",{}).get(kind,0)
	if chance<=0 or rng.randi_range(1,100)>chance:return
	var pool=plan_pool()
	if pool:s.floor.append(random_item(pool))
func study_plan(key):
	if s.stage!="camp" or not is_plan(key) or key not in s.plans:return false
	if key in s.recipes:return refuse("已掌握此配方")
	s.plans.erase(key)
	s.recipes.append(key)
	s.news="已掌握配方   ·   "+plan_name(key)
	return true

const PLAN_EXCHANGE={"relic":{"ore":3,"energy":2},"potion":{"herb":4,"essence":2}}
func spare_plans(key):
	return maxi(0,s.plans.count(key)-int(key not in s.recipes))
func plan_sales():
	var list=[]
	for plan in s.plans:
		if plan not in list and spare_plans(plan):list.append(plan)
	return list
func sell_plan(key):
	if s.stage!="camp" or not Jobs.present(s,"铁匠·烬锤") or not is_plan(key):return false
	if spare_plans(key)<1:return refuse("留一张用于研习")
	s.plans.erase(key)
	var fee=PLAN_EXCHANGE[key.get_slice("/",1)]
	var paid=[]
	for mat in fee:
		var info=world.materials[mat]
		s[info.stock]+=fee[mat]
		paid.append(info.name+" +"+str(fee[mat]))
	s.news=plan_name(key)+"蓝图已售出    "+"    ".join(paid)
	return true

func recipe_cost(key):
	var id=key.get_slice(":",0)
	var cat="potion" if world.potions.has(key) else "relic"
	var cost=world.craft[cat].get(id,{}).duplicate()
	if cost.is_empty():return {}
	var tier=grade(key)
	if cat=="potion":
		for mat in cost:cost[mat]*=1+tier
	elif tier==0:
		if s.bench[2]<4:cost.essence=4-s.bench[2]
	else:
		var catalyst=world.craft.catalysts[id]
		var discount=int(s.bench[4]==4)
		if not cost.has(catalyst):cost[catalyst]=1
		for mat in cost:
			match tier:
				1:cost[mat]=1
				2:cost[mat]=maxi(2,3*cost[mat]-discount)
				3:cost[mat]=maxi(6,6*cost[mat]+2-discount)
		if tier==3:cost.ore+=6
	return cost

func previous_item(key):
	var id=key.get_slice(":",0)
	if grade(key)==0:return ""
	if world.potions.has(key):return id if grade(key)==1 else id+":"+str(grade(key)-1)
	var grades=choices(id)
	return id+":"+str(grades[grades.find(grade(key))-1])

func make_block(key,potion):
	var id=key.get_slice(":",0)
	var t=grade(key)
	if potion:
		if not world.potions.has(key) or not world.craft.potion.has(id):return "配方不存在"
		if ("plan/potion/"+id) not in s.recipes:return "未研习蓝图"
		if t>=s.bench[3]:return "需要 %d 级酿药台"%(t+1)
	else:
		if not world.craft.relic.has(id) or key!=id+":"+str(t) or t not in choices(id):return "配方不存在"
		if t==0 and ("plan/relic/"+id) not in s.recipes:return "未研习蓝图"
		if t>s.bench[4]:return "需要 %d 级炼金釜"%t
	var cost=recipe_cost(key)
	if cost.is_empty():return "仅限委托购买"
	var prev=previous_item(key)
	if prev!="":
		var pool=s.potions+s.bottles if potion else s.relics+s.vault
		if not pool.any(func(k):return k==prev if potion else relic_base(k)==prev):return "需要"+TIERS[grade(prev)]+("药水" if potion else "遗物")
	for mat in cost:
		if s[world.materials[mat].stock]<cost[mat]:return "材料不足"
	return ""

func smelt_count(k):return 2+grade(k)
func smelt_options(pool,k):
	var same=pool.filter(func(copy):return relic_base(copy)==k)
	# Preserve the most charged copies in each pool.
	same.sort_custom(func(a,b):return int(Bonds.seal(a)!="")*10+charge_units(a)<int(Bonds.seal(b)!="")*10+charge_units(b))
	return same

func smelt(k):
	if s.stage!="camp" or not valid_relic(k):return false
	var result=next_relic(k)
	if result=="":return false
	k=relic_base(k)
	var count=smelt_count(k)
	var reserve=smelt_options(s.vault,k)
	var worn=smelt_options(s.relics,k)
	if reserve.size()+worn.size()<count:return refuse("同名同品阶遗物不足")
	# Preserve a single attached seal. Never silently destroy a second seal.
	var available=reserve+worn
	var clean=available.filter(func(item):return not Bonds.seal(item))
	if clean.size()<count-1:return refuse("材料中有多件已附魔遗物，请先解除多余的附魔。")
	var used=clean.slice(0,count)
	if used.size()<count:
		var marked=available.filter(func(item):return Bonds.seal(item)!="")[0]
		used.append(marked)
		result+=Bonds.suffix(marked)
	reserve=reserve.filter(func(item):return item in used).slice(0,count)
	for item in reserve:used.erase(item)
	worn=used
	for i in mini(count,reserve.size()):s.vault.erase(reserve[i])
	var needed=count-reserve.size()
	if needed>0:
		s.relics[s.relics.find(worn[0])]=result
		for i in range(1,needed):s.relics.erase(worn[i])
	else:s.vault.append(result)
	store_extra_relics()
	s.news="熔铸成功   ·   "+item_title(result)
	return true

func promote_relic(ref):
	if ref.count("/")!=1:return false
	var z=ref.get_slice("/",0)
	var index=ref.get_slice("/",1)
	if z not in ["relics","vault"] or not index.is_valid_int():return false
	var i=int(index)
	if i<0 or i>=s[z].size():return false
	var next=next_relic(s[z][i])
	if not next:return refuse("已达最高品质")
	if not world.craft.relic.has(next.get_slice(":",0)):return refuse("请在铁匠铺熔铸")
	return make_item(next,false,z,i)

func make_item(key,potion,zone="",slot=-1):
	if s.stage!="camp" or (not potion and grade(key)>0 and zone==""):return false
	var blocked=make_block(key,potion)
	if blocked:return refuse(blocked)
	var prev=previous_item(key)
	if zone!="" and (potion or prev=="" or relic_base(s[zone][slot])!=prev):return false
	if not pay_materials(recipe_cost(key)):return false
	if zone!="":
		s[zone][slot]=(with_units(key,charge_units(s[zone][slot])) if rechargeable(key) else key)+Bonds.suffix(s[zone][slot])
		store_extra_relics()
	elif prev!="":
		for group in [s.potions,s.bottles]:
			if prev in group:
				group[group.find(prev)]=key
				break
	elif potion:s.potions.append(key)
	else:equip(key)
	var banked=store_extra_potions() if potion else 0
	s.news=("升阶成功  " if prev!="" else "制作完成  ")+item_title(key)+("    已存入药水储备" if banked else "")
	return true

func can_learn(id):
	if not world.monster_cards.has(id) or s.bench[5]<imprint_level(id):return false
	var costs=world.monster_cards[id].recipe
	for mat in costs:
		if s[world.materials[mat].stock]<costs[mat]:return false
	return not costs.is_empty()

# Cost and yield per cauldron level. Energy is a permanent camp resource,
# independent of the current turn's combat energy.
const ENERGY_RATES={
	"stone":[6,5,4,3],"water":[8,7,6,5],"herb":[6,5,4,3],"ore":[4,4,3,2],
	"essence":[2,2,1,1],"wind":[1,1,1,1]
}
func energy_recipe(id):
	if id=="energy" or not world.materials.has(id):return {}
	var lvl=s.bench[4]-1
	var cost=ENERGY_RATES.get(id,[4,3,3,2])[lvl]
	return {"cost":cost,"yield":[2,2,3,3][lvl] if id=="wind" else 1}

func refine_energy(id):
	var recipe=energy_recipe(id)
	if not recipe:return refuse("不能使用这种材料")
	var mat=world.materials[id]
	if s[mat.stock]<recipe.cost:return refuse(mat.name+"不足")
	remember_materials()
	s[mat.stock]-=recipe.cost
	s.energy+=recipe["yield"]
	s.news=mat.name+" −%d    能量 +%d"%[recipe.cost,recipe["yield"]]
	return true

func craft(kind,arg):
	var i=int(arg)
	match kind:
		"learn":
			if not world.monster_cards.has(arg):return false
			if s.bench[5]<imprint_level(arg):return refuse("兽印台等级不足")
			if not can_learn(arg):return refuse("材料不足")
			var recipe=world.monster_cards[arg].recipe
			remember_materials()
			for mat in recipe:s[world.materials[mat].stock]-=recipe[mat]
			s.stash.append(arg+":0")
			s.news="已学会「"+world.monster_cards[arg].name+"」，卡牌已存入仓库。"
			return true
		"repair":
			var list=s.deck if i<100 else s.stash
			if "/" in arg:
				var zone=arg.get_slice("/",0)
				var slot=arg.get_slice("/",1)
				if zone not in ["deck","stash"] or not slot.is_valid_int():return false
				list=s[zone]
				i=int(slot)
			elif i>=100:i-=100
			if i<0 or i>=list.size() or uses(list[i])<=-1 or uses(list[i])>=durability(list[i]):return false
			var k=list[i]
			if not pay_materials({"stone":camp_repair_cost(k),"water":repair_water(k)}):return false
			list[i]=instance_id(k)+("+" if k.ends_with("+") else "")
			s.news=cname(k)+" 已修复，耐久已恢复至 "+str(durability(k))+"。"
			return true
		"bench":
			if not arg.is_valid_int() or i<0 or i>=s.bench.size():return false
			var n=s.bench[i]
			if n>=4:return refuse("已达上限")
			if not pay_materials(bench_cost(i)):return false
			s.bench[i]+=1
			s.news=world.benches[i][0]+"已升至 %d 级"%s.bench[i]
			return true
		"armor":
			if s.armor>=2*s.bench[0]:return refuse("请先升级铸甲炉")
			if not pay(3,0,1):return false
			s.armor+=1
		"upgrade":
			if not arg.is_valid_int() or i<0 or i>=s.deck.size():return false
			var key=s.deck[i]
			var block=upgrade_block(key)
			if block:return refuse(block)
			if not pay_materials(upgrade_cost(key)):return false
			s.deck[i]=upgrade(key)
			s.news="升级成功   ·   "+item_title(s.deck[i])
			return true
		"smelt":return smelt(arg)
		"study_plan":return study_plan(arg)
		"sell_plan":return sell_plan(arg)
		"transmute":return promote_relic(arg)
		"forge","brew":return make_item(arg,kind=="brew")
		"refine_energy":return refine_energy(arg)
		"alchemy":
			var price=6-s.bench[4]
			if not pay(price if i==0 else 0,price if i!=0 else 0,0):return false
			s.dust+=1
		_:return false
	s.news="制作完成"
	return true

func act(op,arg="",who=0):
	reason=""
	var ok=dispatch(op,str(arg),who)
	if ok:
		s.serial+=1
		if op in ["take","take_all","unpack"] and at_cache():share_cache()
		if s.stage=="camp":remember_materials()
	return ok

func dispatch(op,arg,who):
	if in_engine():
		if op=="abandon":
			s.erase("battle_key")
			return finish(false)
		return refuse("此处由原版战斗接管")
	var i=int(arg)
	if who!=0:return false
	if op=="camp" and s.stage=="report":
		s.erase("settlement")
		s.stage="camp"
		s.duo=false
		s.news=""
		update_kit()
		refill_gifts()
		return true
	if s.stage=="camp":
		match op:
			"begin_story","story_done":return Chronicle.chapter(self,op,arg)
			"sign","turn_in","resign":return Chronicle.contract(self,op,arg)
			"blue_take":return Chronicle.Blueprints.take(self,arg)
			"blue_cancel":return Chronicle.Blueprints.cancel(self,arg)
			"curse_trade","curse_relic":return Vakuu.exchange(self,op,arg)
			"enchant":return Bonds.apply(self,arg)
			"keepsake":return Bonds.toggle(self,arg)
			"cook":return Chronicle.craft(self,op,arg)
			"pael_choose":return Pael.select(self,arg)
			"pael_harvest":return Pael.harvest(self)
			"charm","bless","tide_buy","tide_forge":return Chronicle.perk(self,op,arg)
			"wear","stow","bottle_in","bottle_out":return arg.is_valid_int() and outfit(op,i)
			"accept_intro":
				if s.quest!="offered":return false
				s.quest="search"
				s.intro="rank"
				s.news="已接取捏奥的委托 · 寻找铁甲战士"
				return true
			"fuse":return fuse(arg.split(","))
			"seek","cancel_seek","invite","errand","deliver","report_job","lesson","trade":return Jobs.interact(self,op,arg)
			"launch":return launch()
			"hear_finale":return Finale.hear(self)
			"gate":return arg in ["0","1","2","3","4","5","6","7","8"] and launch(i)
			"equip_kit":return equip_kit()
			"camp_swap":
				var right=arg.get_slice("/",1)
				if not arg.get_slice("/",0).is_valid_int() or not right.is_valid_int() or arg.count("/")!=1:return false
				i=int(arg.get_slice("/",0))
				var j=int(right)
				if i<0 or i>=s.deck.size() or j<0 or j>=s.stash.size():return false
				if requires_ally(s.stash[j]):return refuse("这张牌需要同场队友")
				var old=s.deck[i]
				s.deck[i]=s.stash[j]
				s.stash[j]=old
			"store","add":
				var a=s.deck if op=="store" else s.stash
				var b=s.stash if op=="store" else s.deck
				if i<0 or i>=a.size():return false
				if op=="add" and requires_ally(a[i]):return refuse("这张牌需要同场队友")
				b.append(a.pop_at(i))
			"salvage":
				if i<0 or i>=s.stash.size():return false
				if uses(s.stash[i])==-1:return refuse("初始赠牌不能分解")
				s.metal+=grade(s.stash.pop_at(i))+1
			"unbrew":
				if i<0 or i>=s.potions.size():return false
				remove_item(i)
				s.herb+=1
			"sort":s.stash.sort()
			"region":
				if not world.maps.has(arg):return false
				if s.map!=arg:s.erase("layout")
				s.map=arg
			_:return craft(op,arg)
		return true
	if op=="abandon" and s.stage in ["map","battle","loot","rescue","event"]:
		var team=together()
		finish(false)
		if team:buddy.depart_battle()
		return true
	if s.stage=="map" and op=="read_key_story":
		if s.get("key_story","")!=s.map or s.map not in s.finale.keys:return false
		s.erase("key_story")
		return true
	if s.stage=="map" and op=="read_trace":
		if s.finale.get("notice","")!=s.map:return false
		s.finale.erase("notice")
		return true
	if s.stage=="map" and op=="hidden":return Finale.hidden(self)
	if op in ["secure","unseal"]:return Chronicle.secure(self,op,arg)
	if s.stage=="map" and op=="inspect_site":return Chronicle.inspect_site(self,arg)
	if s.stage=="map" and op=="fire_repair":return fire_repair(arg)
	if s.stage in ["map","loot"] and op in ["field_wear","field_stow"]:
		return arg.is_valid_int() and field_relic(op,i)
	if s.stage in ["map","loot"] and op in ["field_add","field_store","swap"]:
		if op=="swap":
			# A bag can now have more than 100 entries. Keep both indices explicit.
			var slots=arg.split("/")
			if slots.size()!=2 or not slots[0].is_valid_int() or not slots[1].is_valid_int():return false
			return field_change(op,int(slots[0]),int(slots[1]))
		if not arg.is_valid_int() or i<0:return false
		return field_change(op,i,i)
	if s.stage=="map" and op=="search_cache":
		if not at_cache():return false
		s.stage="loot"
		s.news=""
		return true
	if s.stage=="map" and op=="move":return move(i,who)
	if s.stage=="event" and op=="event":return arg.is_valid_int() and resolve_event(i)
	if s.stage=="loot" and s.get("curse_offers",[]):
		if op=="keep_curse" or op=="skip_curse":return Vakuu.choose(self,op,arg)
		if op in ["take","take_all","pass","reward","reroll","unpack"]:return false
	if s.stage=="loot" and op=="reroll":return Gifts.reroll(self)
	if s.stage=="loot" and op=="reward" and s.offers.size():
		if not arg.is_valid_int() or (i!=3 and (i<0 or i>=s.offers[0].size())):return false
		var choices_now=s.offers.pop_front()
		if i!=3:
			var chosen=choices_now[i]
			if fits(chosen):
				s.bag.append(chosen)
				s.news=""
			else:
				s.floor.append(chosen)
				s.news="背包已满"
			Journey.reward(self,chosen)
		elif Chronicle.count(s,"paels_wing") and s.has("gift"):
			s.gift.skips+=1
			if s.gift.skips%2==0:Gifts.random_relic(self)
			s.news="献祭给佩尔   ·   %d / 2"%(1 if s.gift.skips%2 else 2)
		else:s.news="放弃本次选牌。"
		Gifts.card_reward(self)
		return true
	if s.stage=="map" and op=="exit" and region().nodes[s.pos][3]=="exit":
		if s.visited.size()<2 and not s.get("hidden_won",false):return refuse("至少先探索一个地点")
		return finish(true)
	if s.stage=="rescue" and op in ["recruit","skip"]:
		if s.quest=="talk":
			if op!="recruit" or s.stranger!="铁甲战士":return false
			welcome(s.stranger)
			s.quest="return"
			s.news="铁甲战士已回到营地。回到先古圣所向捏奥复命。"
			s.stage="map"
			return true
		if op=="recruit":s.rescued.append(s.stranger)
		s.stage="map"
		s.news=""
		return true
	if s.stage=="loot" and op=="take":return arg.is_valid_int() and take(i)
	if s.stage=="loot" and op=="take_all":return take_all()
	if s.stage=="loot" and op=="unpack" and i>=0 and i<s.bag.size():
		if protected_item(s.bag[i]):return refuse("不能丢弃出发时携带的物品")
		s.floor.append(remove_item(i))
		return true
	if s.stage=="loot" and op=="pass" and who==0:
		if not at_cache():s.floor=[]
		s.offers=[]
		if s.quest=="talk":
			s.stranger="铁甲战士"
			s.stage="rescue"
			return true
		s.stage="map"
		s.news=""
		return true
	if op=="drop" and s.stage in ["map","loot","battle"] and i>=0 and i<s.bag.size():
		if protected_item(s.bag[i]):return refuse("不能丢弃出发时携带的物品")
		remove_item(i)
		return true
	if op=="use" and s.stage in ["battle","map","loot"]:return potion(i,who)
	if s.stage=="battle" and who<s.party.size() and not s.party[who].done and s.party[who].hp>0:
		if op=="choose":return choose(i)
		if not s.party[who].choices.is_empty():return refuse("先完成选牌")
		if op=="play":return play(i,who)
		if op=="end":
			s.party[who].done=true
			if fighters().all(func(h):return h.done or h.hp<=0):enemy_turn()
			return true
	return false


func wiped():return fighters().all(func(h):return h.hp<=0)

func potion(i,who):
	if i<0 or i>=s.bag.size() or not world.potions.has(s.bag[i]):return false
	var p=world.potions[s.bag[i]]
	var h=s.party[who]
	if h.hp<=0:return false
	if s.stage!="battle" and p[1]!="回复":return refuse("这种药水需要在战斗中使用")
	if s.stage=="battle" and h.done:return false
	var n=int(p[2])
	match p[1]:
		"回复":
			if h.hp>=maxhp():return refuse("生命已满")
			if native_engine or grade(s.bag[i])>0:n=int(maxhp()*n/100.)
			heal(h,n)
		"格挡":guard(h,n)
		"力量":h.str+=n
		"中毒":s.enemy.poison+=n
		"伤害":s.enemy.hp-=n
		"回能":h.energy+=n
		_:return false
	remove_item(i)
	s.news="使用 %s"%p[0]
	if s.stage=="battle" and s.enemy.hp<=0:victory()
	return true

func victory():
	if together():buddy.award()
	award()

func award(relic_uses=[],observed=null):
	Chronicle.won(self)
	recharge_equipment(relic_uses)
	wear_down()
	s.cleared+=1
	Pael.win(self,s.enemy.kind)
	var trace=""
	if s.enemy.kind=="boss":
		s.bosses+=1
		if Finale.boss_name(s.enemy.id)!="":
			Finale.won(self)
			return
		trace=Finale.trace_boss(self,s.pos)
		record_boss()
	for h in s.party:
		h.hp=maxi(1,h.hp)
		heal(h,bonus("战后回血"))
	if s.quest=="search" and s.pos==objective() and s.enemy.id=="ruby_raiders":s.quest="talk"
	loot(s.enemy.kind,s.enemy.id,observed)
	Hunts.reward(self,observed)
	Chronicle.after_battle(self)
	Journey.won(self)
	Gifts.won(self)
	for n in s.party[0].get("hunt",0):
		offer(s.enemy.kind)
	Gifts.card_reward(self)
	s.news="击败"+s.enemy.name+"！ "+trace+" "+s.news


# The suffix identifies a physical card in this fight. Persistent deck IDs stay untouched.
var depth=0
func my():return s.party[0]
func sides():return [self,buddy] if together() else [self]
func make(h,k):
	h.uid+=1
	var key=simple(k)+(HEARTH_MARK if has_keyword(k,HEARTH) else "")+"#"+str(h.uid)
	h.mods[key]={}
	return key+("+" if k.ends_with("+") else "")
func props(h,k):
	var root=k.trim_suffix("+")
	if not h.mods.has(root):h.mods[root]={}
	return h.mods[root]
func copy_card(h,k):
	var key=make(h,k)
	h.mods[key.trim_suffix("+")]=props(h,k).duplicate()
	return key
func upgrade(k):return k.trim_suffix("+")+"+"
func knife(k):return card(k).id in ["Shiv","InkShiv"]
func power(h,tag):return h.powers.get(tag,0)
func buff(h,tag,n):
	if n:h.powers[tag]=power(h,tag)+n
func heal(h,n):h.hp=mini(maxhp(),h.hp+n)

func scout_ids(i):
	var ids=[]
	for group in encounter_pool(i):
		for key in group.ids:
			for id in world.scouts.get(key,[key]):
				if id not in ids:ids.append(id)
	ids.sort()
	return ids

func record_species(ids):
	if not ids is Array or ids.size()>64:return
	for id in ids:
		if id is String and (world.scout_names.has(id) or world.monsters.has(id)) and not id in s.seen:
			s.seen.append(id)

func fight(id,kind):
	Gifts.before_fight(self)
	Chronicle.entered(self,id)
	if native_engine:
		var name=world.monsters[id][0] if world.monsters.has(id) else Finale.boss_name(id)
		s.stage="battle"
		s.battle_key=Crypto.new().generate_random_bytes(12).hex_encode()
		s.enemy={"id":id,"name":name,"kind":kind,"companions":Chronicle.allies(self)}
		if id=="ruby_raiders" and party_needs_rescue():s.enemy.escort=true
		s.party=[{"hp":my().hp,"done":false}]
		s.news="进入独立战斗"
		return
	var definition=world.monsters[id]
	record_species(world.scouts.get(id,[id]))
	my().hp=Journey.hp_at_entry(self,kind)
	var hp=1 if s.pos in s.get("gift",{}).get("marked",[]) else roundi(definition[1]*danger(s.pos)/100.)
	s.enemy={"id":id,"name":definition[0],"hp":hp,"max":hp,"kind":kind,"poison":0,"weak":0,"vuln":bonus("开场易伤"),"turn":1,"str":0,"temp":0,"burn":0,"strangle":0}
	s.stage="battle"
	var h=my()
	h.merge({"draw":[],"trash":[],"spent":[],"hand":[],"block":bonus("初始格挡"),"energy":3+bonus("首轮回能")+bonus("前2回合每回合能量"),"second_due":true,
	"str":bonus("力量"),"dex":bonus("敏捷"),"attacks":0,"skills":0,"temp":0,"tempdex":0,"wind":0,"poison":0,"done":h.hp<=0,"powers":{},"uid":0,"mods":{},"choices":[],"burn":0,"lost":0,"injured":false,"drawn":0,"daggers":0,"guarded":false,"night":[],"hunt":0},true)
	var first=[]
	for k in s.deck:
		if uses(k)==0:continue
		if "固有" in tags(k):first.append(make(h,k))
		else:h.draw.append(make(h,k))
	shuffle(h.draw)
	h.draw.append_array(first)
	var conch=Chronicle.count(s,"booming_conch") if kind=="elite" else 0
	h.energy+=conch
	draw_cards(h,maxi(first.size(),5+bonus("首轮抽牌")+2*conch),false)
	s.news="选择手牌出招。可以通过背包用药，结束回合后敌人才会行动。"

func shuffle(a):
	for i in range(a.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var tmp=a[i]
		a[i]=a[j]
		a[j]=tmp
func give(h,k):
	if h.hand.size()>=10:h.trash.append(k)
	else:h.hand.append(k)
func top(h):
	if h.draw.is_empty() and h.trash.size():
		h.draw=h.trash.duplicate()
		h.trash=[]
		shuffle(h.draw)
	return h.draw.pop_back() if h.draw.size() else ""
func draw_cards(h,n,mid=true):
	var last=""
	for j in n:
		if h.hand.size()>=10 or power(h,"禁抽"):break
		var k=top(h)
		if k=="":break
		last=k
		h.drawn+=1
		if mid:s.enemy.hp-=power(h,"速行")
		s.enemy.poison+=power(h,"抽毒")
		if power(h,"狂徒") and "打击" in cname(k):auto(h,k)
		else:give(h,k)
	return last
func make_knives(h,n,up=false,ink=false):
	for j in n:give(h,make(h,("InkShiv:0" if ink else "Shiv:0")+("+" if up else "")))
func random_card(h,attack,up):
	var keys=cards.keys().filter(func(k):return (grade(k)==0 or ORIGINAL_ONLY.has(cards[k].id)) and not cards[k].get("inactive",false) and cards[k].id not in world.monster_cards and "联机" not in tags(k) and (not attack or card(k).kind=="攻击"))
	return make(h,random_item(keys)+("+" if up else ""))
func lose(h,n,own=true):
	if n<=0:return
	h.hp=maxi(0,h.hp-n)
	h.lost+=1
	if own:
		h.injured=true
		h.str+=power(h,"撕裂")
		s.enemy.hp-=power(h,"狱火")
func guard(h,n,from_card=true):
	if from_card:n+=h.dex+h.tempdex
	if n<=0:return
	if from_card and not h.guarded and power(h,"坚定"):n*=2
	if from_card:h.guarded=true
	if power(h,"融影"):n*=2
	if h.get("wet",0):
		n=floori(n*maxi(0,100-15*h.wet)/100.)
		h.erase("wet")
	h.block+=n
	s.enemy.hp-=power(h,"势不可当")
func expose(h,n):
	if n<=0:return
	s.enemy.vuln+=n
	draw_cards(h,power(h,"凶恶"))
func poison_tick():
	var times=1
	for side in sides():times+=power(side.my(),"触媒")
	for j in times:
		if s.enemy.poison<=0:break
		s.enemy.hp-=floori(s.enemy.poison*(1+power(my(),"剧毒掌控")*.01))
		preview_bonus(my(),true)
		s.enemy.poison-=1

const IMBUE_ELEMENTS={
	"风附魔":"wind","毒附魔":"poison","水附魔":"water","暗附魔":"dark",
	"灾厄附魔":"doom","光附魔":"light","星尘附魔":"dust","土附魔":"earth",
	"火附魔":"fire","冰附魔":"ice","雷附魔":"volt"
}
func elemental_factor(h,element):
	var ratio=1.
	if "earth" in element:ratio*=1+power(h,"凝岩")*.1
	if "dark" in element:ratio*=1+power(h,"暗能量涌动")*.1
	if "fire" in element:ratio*=1+power(h,"燃烧增幅")*.1
	if "poison" in element:ratio*=1+power(h,"剧毒掌控")*.01
	if "wind" in element:ratio*=1+s.enemy.get("sway",0)*.15
	return ratio

# Each penetrating hit applies each of its elements once. An imbued hit never
# enters the bonus loop again, even when several different powers are active.
func element_hit(h,element,damage):
	var e=s.enemy
	if "wind" in element:
		e.wind=e.get("wind",0)+1
		guard(h,power(h,"风鸣"),false)
	if "water" in element:e.wet=e.get("wet",0)+1
	if "dark" in element:e.blind=e.get("blind",0)+1
	if "dust" in element:e.dust=e.get("dust",0)+1
	if "fire" in element:e.scorch=e.get("scorch",0)+1
	if "poison" in element:e.poison+=1
	if "doom" in element:e.doom=e.get("doom",0)+damage
	if "light" in element:e.overflow=e.get("overflow",0)+1
	if "earth" in element:e.burden=e.get("burden",0)+1
	if "ice" in element:
		if e.get("rime",0)>=5:buff(h,"冰霜充能球",1)
		else:e.rime=e.get("rime",0)+1
	if "volt" in element:
		if e.get("shock",0)>=4:buff(h,"闪电充能球",1)
		else:e.shock=e.get("shock",0)+1
	elif e.get("shock",0)>0 and e.get("shock_turn",-1)!=e.turn:
		e.shock_turn=e.turn
		e.hp-=e.shock*2

func preview_bonus(h,tick=false):
	var e=s.enemy
	for tag in h.powers.keys():
		if tag not in IMBUE_ELEMENTS or (tick and tag=="毒附魔"):continue
		if e.hp<=0:break
		var element=IMBUE_ELEMENTS[tag]
		var n=floori(power(h,tag)*elemental_factor(h,element))
		if n<=0:continue
		var absorbed=mini(e.get("block",0),n)
		e.block=e.get("block",0)-absorbed
		if absorbed==n:continue
		e.hp-=n-absorbed
		element_hit(h,element,n-absorbed)

func strike(h,d,hits,factor=1.,element=""):
	var e=s.enemy
	var ratio=1.0
	if e.vuln>0:
		ratio=1.5
		for side in sides():ratio+=power(side.my(),"残酷")/100.0
	if e.weak and power(h,"跟踪"):ratio*=1.5
	if power(h,"夹击"):ratio*=2
	if power(h,"暗影"):ratio*=2
	if element=="" and power(h,"剧毒掌控"):element="poison"
	ratio*=elemental_factor(h,element)
	var amount=maxi(0,floori((d+h.str+h.temp)*ratio*factor)-h.get("blind",0))
	if hits>0:h.erase("blind")
	for j in hits:
		if e.hp<=0:break
		var absorbed=mini(e.get("block",0),amount)
		e.block=e.get("block",0)-absorbed
		e.hp-=amount-absorbed
		if amount>absorbed:
			e.poison+=power(h,"涂毒")+power(h,"调制")
			element_hit(h,element,amount-absorbed)
			preview_bonus(h)
	if together() and hits>0:guard(buddy.my(),power(buddy.my(),"鬼祟"),false)
func exhaust(h,k):
	h.spent.append(k)
	h.burn+=1
	s.enemy.burn+=1
	if card(k).id=="DrumOfBattle":h.energy+=val(k)[10]
	draw_cards(h,power(h,"黑拥"))
	guard(h,power(h,"无惧"),false)
func discard(h,k):
	if "奇巧" in tags(k) or props(h,k).get("sly") or props(h,k).get("quick"):auto(h,k)
	else:h.trash.append(k)
func request(h,kind,n=1,after=0,up=false):
	var q={"kind":kind,"n":n,"after":after,"up":up}
	h.choices.append(q)
	trim_queue(h)
func options(h):
	if h.choices.is_empty():return []
	var mode=h.choices[0].kind
	if mode=="置顶":return h.trash.duplicate()
	if mode=="升级":return h.hand.filter(func(k):return not k.ends_with("+"))
	if mode=="奇巧":return h.hand.filter(func(k):return card(k).kind=="技能")
	return h.hand.duplicate()
func post_choice(h,q):
	match q.kind:
		"暗器":make_knives(h,q.after,q.up)
		"契约":draw_cards(h,q.after)
		"烙印":h.str+=q.after
func trim_queue(h):
	while h.choices.size() and options(h).is_empty():post_choice(h,h.choices.pop_front())
func choose(i):
	var h=my()
	var list=options(h)
	if i<0 or i>=list.size():return false
	var k=list[i]
	var q=h.choices[0]
	q.n-=1
	if q.n<=0:h.choices.pop_front()
	match q.kind:
		"升级":h.hand[h.hand.find(k)]=upgrade(k)
		"置顶":
			h.trash.erase(k)
			h.draw.append(k)
		"奇巧":props(h,k).quick=true
		"复制":
			for j in q.after:h.night.append(copy_card(h,k))
		_:
			h.hand.erase(k)
			if q.kind in ["消耗","契约","烙印"]:exhaust(h,k)
			else:discard(h,k)
	if q.n<=0:post_choice(h,q)
	trim_queue(h)
	check_end()
	return true

func current_move():
	var e=s.enemy
	if not world.wildlife.has(e.id):return {}
	var animal=world.wildlife[e.id]
	var rotation=animal.phase if e.has("phase_start") else animal.moves
	var idx=e.turn-e.get("phase_start",1)
	if rotation[0].has("summon") and idx>0:return rotation[1+(idx-1)%(rotation.size()-1)]
	return rotation[idx%rotation.size()]

func enemy_damage(amount):
	var e=s.enemy
	var scale=maxf(0.,1.-.1*e.get("burden",0))
	return maxi(0,floori(amount*scale*(.75 if e.weak>0 else 1.))-e.get("blind",0))

func intent():
	var e=s.enemy
	var move=current_move()
	if move:
		if not move.get("damage",0):return 0
		# The native hook scales the base move before Strength and truncates
		# each hit only after applying its modifiers.
		var hit=move.damage*danger(s.pos)/100.0+e.str+e.temp
		if move.get("element")=="poison":hit*=1+e.get("venom",0)*.1
		return enemy_damage(hit)
	var pattern=world.reserved_encounters[e.id].model[2] if world.reserved_encounters.has(e.id) else world.monsters[e.id][2]
	var step=e.turn-1
	var amount=int(pattern[step%pattern.size()])+int(step/pattern.size())*2
	if e.id=="ceremonial_beast" and e.hp<=e.max/2:amount+=3
	if e.id=="kin_priest" and e.hp<=e.max/2:amount-=3
	amount=amount*danger(s.pos)/100.0+e.str+e.temp
	return enemy_damage(amount)
func incoming():
	var h=my()
	var amount=float(intent())
	if current_move().has("element") and power(h,"屏障"):return 0
	if power(h,"巨像") and s.enemy.vuln:amount*=1.-power(h,"巨像")/100.
	if power(h,"肉盾"):amount*=1.5
	if together() and power(buddy.my(),"肉盾"):amount*=0.5
	if power(h,"无实体"):amount=minf(1,amount)
	return floori(amount)
func cost(h,k):
	if "X费" in tags(k):return h.energy
	var n=val(k)[0]
	var mark=props(h,k)
	if mark.get("free") or power(h,"免费"+card(k).kind) or (card(k).kind=="技能" and power(h,"腐化")):return 0
	match card(k).id:
		"Midnight":n-=s.enemy.burn
		"Stomp":n-=h.attacks
		"Pinpoint":n-=h.skills
	return maxi(0,n-mark.get("less",0)-mark.get("once",0))
func check_end():
	if s.stage!="battle":return
	if wiped():
		if together():buddy.finish(false)
		finish(false)
	elif s.enemy.hp<=0:victory()
	elif my().hp<=0:
		my().done=true
		if fighters().all(func(h):return h.done or h.hp<=0):enemy_turn()
func play(i,who):
	var h=s.party[who]
	if i<0 or i>=h.hand.size():return false
	var k=h.hand[i]
	var fee=cost(h,k)
	if card(k).id=="GrandFinale" and h.draw.size():return refuse("抽牌堆清空后才能打出")
	if card(k).id in ["Blaze","DemonicShield","Fade","Concoct","Flanking"] and not together():return refuse("需要同伴在同一场战斗")
	if h.energy<fee:return refuse("能量不足")
	h.energy-=fee
	h.hand.remove_at(i)
	var before=s.enemy.hp
	execute(h,k,fee)
	trim_queue(h)
	s.news="打出 %s    伤害 %d    格挡 %d    剩余能量 %d"%[cname(k),before-s.enemy.hp,h.block,h.energy]
	check_end()
	return true
func auto(h,k,burn=false):
	if depth>24 or h.hp<=0 or s.enemy.hp<=0 or (card(k).id=="GrandFinale" and h.draw.size()):
		h.trash.append(k)
		return
	execute(h,k,h.energy if "X费" in tags(k) else 0,burn)
func execute(h,k,fee,forced=false):
	depth+=1
	var c=card(k)
	var echo="重复"+c.kind
	var copies=1
	if power(h,echo)>0:
		copies=2
		buff(h,echo,-1)
	h.powers.erase("免费"+c.kind)
	props(h,k).erase("once")
	for t in copies:
		if h.hp<=0 or s.enemy.hp<=0:break
		var thorn=s.enemy.strangle
		var snake=power(h,"群蛇")
		var shield=power(h,"余像")
		resolve(h,c,k,val(k),fee)
		if c.kind=="攻击":
			h.attacks+=1
			guard(h,power(h,"狂怒"),false)
			if h.attacks==3 and power(h,"杂耍"):give(h,copy_card(h,k))
		if c.kind=="技能":
			h.skills+=1
			if power(h,"谋划"):props(h,k).sly=true
		s.enemy.hp-=thorn+snake
		guard(h,shield,false)
	if c.kind!="能力":
		if forced or "消耗" in tags(k) or (c.kind=="技能" and power(h,"腐化")):exhaust(h,k)
		else:h.trash.append(k)
	depth-=1


func resolve(h,c,k,a,fee):
	var id=c.id
	var up=k.ends_with("+")
	var n=a[14]
	var e=s.enemy
	var mark=props(h,k)
	var d=a[1]+mark.get("extra",0)
	var hits=a[2]
	var blocks=a[3]
	var draw=a[4]
	var str_gain=a[5]
	var dex=a[6]
	var poison=a[7]
	var weak=a[8]
	var vuln=a[9]
	var energy=a[10]
	var knives=a[13]
	var ally=buddy.my() if together() else null
	if id not in ["CrimsonMantle","Inferno"]:lose(h,a[12])
	match world.monster_cards.get(id,{}).get("effect",""):
		"frost":buff(h,"冰霜充能球",n)
		"exchange":
			draw=n
			energy=1
		"wet":energy=n if e.get("wet",0)>0 else 0
		"dust":draw=n if e.get("dust",0)>0 else 0
		"scorch":blocks=n if e.get("scorch",0)>0 else 0
		"plague":blocks=n if e.poison>0 else 0
		"draw":draw=n
		"energy":energy=n
		"weak":weak=n
		"expose":vuln=n
		"venom":poison=n
		"thorns":buff(h,"荆棘",n)
		"plate":buff(h,"覆甲",n)
		"artifact":buff(h,"人工制品",n)
		"surge":buff(h,"暗能量涌动",n)
		"heat":buff(h,"燃烧增幅",n)
		"stone":buff(h,"凝岩",n)
		"dex":dex=n
		"str":str_gain=n
	if id in world.monster_cards and c.name in IMBUE_ELEMENTS:buff(h,c.name,n)
	match id:
		"SfGust","SfDust":
			e.sway=e.get("sway",0)+n
			if id=="SfDust":draw=1
		"SfMastery","SfGale","SfChime","SfSac":buff(h,c.name,n)
		"SfBarrier":buff(h,"屏障",1)
		"SfStep":draw=1
		"SfCloud","SfCoat":poison=n
		"Aggression":buff(h,"斗狠",n)
		"AshenStrike":d+=h.spent.size()*n
		"Barricade":buff(h,"壁垒",1)
		"Blaze":
			if ally:ally.str+=str_gain
			str_gain=0
		"BodySlam":d+=h.block
		"Brand":
			request(h,"烙印",1,str_gain)
			str_gain=0
		"Bully":d+=e.vuln*n
		"BurningPact":
			request(h,"契约",1,draw)
			draw=0
		"Cascade":
			for j in (fee+int(up)):
				var next=top(h)
				if next=="":break
				auto(h,next)
		"Colossus":h.powers["巨像"]=maxi(power(h,"巨像"),n if n else 50)
		"Corruption":buff(h,"腐化",1)
		"CrimsonMantle":
			buff(h,"披风",blocks)
			buff(h,"披风失血",a[12])
			blocks=0
		"Cruelty":buff(h,"残酷",n)
		"DarkEmbrace":buff(h,"黑拥",n)
		"DemonForm":
			buff(h,"恶魔",str_gain)
			str_gain=0
		"DemonicShield":
			if ally:guard(ally,h.block,false)
		"Dismantle":
			if not e.vuln:hits=1
		"DrumOfBattle":energy=0
		"EvilEye":
			if h.burn:guard(h,blocks)
		"ExpectAFight":
			for other in h.hand:
				if card(other).kind=="攻击":props(h,other).once=props(h,other).get("once",0)+n
		"FeelNoPain":buff(h,"无惧",n)
		"FiendFire","Stoke","SecondWind":
			var remove=h.hand.duplicate()
			if id=="SecondWind":remove=remove.filter(func(o):return card(o).kind!="攻击")
			for o in remove:
				h.hand.erase(o)
				exhaust(h,o)
				if id=="SecondWind":guard(h,blocks)
			if id=="Stoke":
				for j in remove.size():give(h,random_card(h,false,up))
			if id=="FiendFire":hits=remove.size()
			blocks=0
		"FlameBarrier":buff(h,"反伤",n)
		"ForgottenRitual":
			if h.burn==0:energy=0
		"Havoc":
			for j in maxi(1,n):
				var next=top(h)
				if next=="":break
				auto(h,next,true)
		"Hellraiser":buff(h,"狂徒",1)
		"InfernalBlade":
			var o=random_card(h,true,false)
			props(h,o).free=true
			give(h,o)
		"Inferno":
			buff(h,"狱火",n)
			buff(h,"狱火失血",a[12])
		"IronWave","Dash":
			guard(h,blocks)
			blocks=0
		"Juggernaut":buff(h,"势不可当",n)
		"Juggling":buff(h,"杂耍",1)
		"OneTwoPunch":buff(h,"重复攻击",n)
		"PactsEnd":
			if h.spent.size()<n:hits=0
		"PerfectedStrike":
			for o in h.hand+h.trash+h.draw+[k]:
				if "打击" in cname(o):d+=n
		"PrimalForce":
			for j in h.hand.size():
				if card(h.hand[j]).kind=="攻击":h.hand[j]=make(h,"GiantRock:0"+("+" if up else ""))
		"Pyre":
			buff(h,"薪火",energy)
			energy=0
		"Rage":buff(h,"狂怒",n)
		"Rampage":mark.extra=mark.get("extra",0)+n
		"Rupture":
			buff(h,"撕裂",str_gain)
			str_gain=0
		"SetupStrike":str_gain=0
		"Spite":
			if not h.injured:hits=1
		"Stampede":buff(h,"惊逃",n)
		"StoneArmor":buff(h,"覆甲",n)
		"Tank":buff(h,"肉盾",1)
		"TearAsunder":hits+=h.lost
		"Unmovable":buff(h,"坚定",1)
		"Vicious":buff(h,"凶恶",n)
		"Whirlwind","Skewer":hits=fee
		"Abrasive":buff(h,"荆棘",n)
		"Accelerant":buff(h,"触媒",n)
		"Accuracy":buff(h,"精准",n)
		"Afterimage":buff(h,"余像",n)
		"Anticipate":
			h.tempdex+=dex
			dex=0
		"BladeSymphony":
			if ally:buddy.make_knives(ally,knives)
		"Blur":buff(h,"残影",1)
		"BouncingFlask":poison*=hits
		"BubbleBubble":
			if e.poison==0:poison=0
		"BulletTime":
			buff(h,"禁抽",1)
			for o in h.hand:props(h,o).free=true
		"Burst":buff(h,"重复技能",n)
		"CalculatedGamble","StormOfSteel","ShadowStep":
			var old=h.hand
			h.hand=[]
			for o in old:discard(h,o)
			if id=="CalculatedGamble":draw=old.size()
			elif id=="ShadowStep":buff(h,"下回暗影",1)
			else:make_knives(h,old.size(),up)
		"CorrosiveWave":buff(h,"抽毒",n)
		"Concoct":
			if ally:buff(ally,"调制",n)
		"DodgeAndRoll":buff(h,"闪躲",blocks)
		"Envenom":buff(h,"涂毒",n)
		"EscapePlan":
			var last=draw_cards(h,draw)
			if last=="" or card(last).kind!="技能":blocks=0
			draw=0
		"Expertise":buff(h,"保留",1)
		"Expose":
			e.block=0
			e.artifact=0
		"Fade":
			if ally:ally.tempdex+=dex
			dex=0
		"FanOfKnives":buff(h,"刀扇",1)
		"Finisher":hits=h.attacks
		"Flanking":
			if ally:buff(ally,"夹击",1)
		"Flechettes":hits=h.hand.filter(func(o):return card(o).kind=="技能").size()
		"Sidestep":
			buff(h,"侧步",energy)
			energy=0
		"HiddenDaggers":
			request(h,"暗器",n,knives,up)
			knives=0
		"InfiniteBlades":
			buff(h,"无尽",knives)
			knives=0
		"KnifeTrap":
			for o in h.spent.filter(knife):
				h.spent.erase(o)
				auto(h,upgrade(o) if up else o)
		"Malaise":
			weak=fee+int(up)
			e.str-=weak
		"MasterPlanner":buff(h,"谋划",1)
		"Mirage":blocks=e.poison
		"Murder":d+=n*h.drawn
		"Nightmare":request(h,"复制",1,n)
		"NoxiousFumes":
			buff(h,"毒雾",poison)
			poison=0
		"PhantomBlades":buff(h,"幻影",n)
		"PiercingWail":e.temp-=n
		"PreciseCut":d-=n*h.hand.size()
		"Predator":
			buff(h,"猎杀",draw)
			draw=0
		"SerpentForm":buff(h,"群蛇",n)
		"Shadowmeld":buff(h,"融影",1)
		"Sneaky":buff(h,"鬼祟",n)
		"Speedster":buff(h,"速行",n)
		"ToolsOfTheTrade":
			buff(h,"工具",draw)
			draw=0
		"Tracking":buff(h,"跟踪",1)
		"UpMySleeve":mark.less=mark.get("less",0)+1
		"WellLaidPlans":buff(h,"计划",1)
		"WraithForm":
			buff(h,"无实体",n)
			buff(h,"幽魂",1)
		"Shiv","InkShiv":
			d+=power(h,"精准")+(power(h,"幻影") if h.daggers==0 else 0)
			h.daggers+=1
	var live=e.hp>0
	if c.kind=="攻击":
		var bonus_hit=id=="FeralBite" and e.id in ["nibbit","mawler"]
		strike(h,d,hits,1.5 if bonus_hit else 1.,world.monster_cards.get(id,{}).get("element",""))
	if blocks:guard(h,blocks)
	h.str+=str_gain
	h.dex+=dex
	e.poison+=poison
	e.weak+=weak
	expose(h,vuln)
	h.energy+=energy
	if a[11]:heal(h,a[11])
	if knives:make_knives(h,knives,false,id=="BladeOfInk")
	if draw:draw_cards(h,draw)
	match id:
		"Anger","Outrage":
			h.trash.append(copy_card(h,k))
			if id=="Outrage" and ally:ally.trash.append(buddy.make(ally,simple(k)+("+" if up else "")))
		"Armaments":
			if up:
				for j in h.hand.size():h.hand[j]=upgrade(h.hand[j])
			else:request(h,"升级")
		"BattleTrance":buff(h,"禁抽",1)
		"Cinder","TrueGrit":
			if id=="TrueGrit" and up:request(h,"消耗")
			elif h.hand.size():exhaust(h,h.hand.pop_at(rng.randi_range(0,h.hand.size()-1)))
		"Dominate":h.str+=e.vuln*n
		"Feed":
			if live and e.hp<=0:
				s.fed=s.get("fed",0)+n
				heal(h,n)
		"FightMe":e.str+=n
		"Headbutt":request(h,"置顶")
		"Mangle":e.temp-=n
		"MoltenFist":expose(h,e.vuln)
		"Pillage":
			for j in 10:
				var o=draw_cards(h,1)
				if o=="" or card(o).kind!="攻击":break
		"SetupStrike":h.temp+=a[5]
		"Thrash":
			var picks=h.hand.filter(func(o):return card(o).kind=="攻击")
			if picks.size():
				var o=random_item(picks)
				h.hand.erase(o)
				mark.extra=mark.get("extra",0)+val(o)[1]+props(h,o).get("extra",0)
				exhaust(h,o)
		"Unrelenting":buff(h,"免费攻击",1)
		"Acrobatics","DaggerThrow","Survivor","Prepared":request(h,"丢弃",draw if id=="Prepared" else 1)
		"HandTrick":request(h,"奇巧")
		"Outbreak":poison_tick()
		"Pounce":buff(h,"免费技能",1)
		"Strangle":e.strangle+=n
		"TheHunt":
			if live and e.hp<=0:h.hunt+=1


func end_side():
	var h=my()
	if h.hp<=0:return
	var picks=h.hand.filter(func(o):return card(o).kind=="攻击")
	shuffle(picks)
	for k in picks.slice(0,power(h,"惊逃")):
		if h.hand.has(k):
			h.hand.erase(k)
			auto(h,k)
	for k in h.spent.duplicate():
		if card(k).id=="HowlFromBeyond":
			h.spent.erase(k)
			auto(h,k)
	h.choices=[]
	if not power(h,"保留") and not power(h,"计划"):
		for k in h.hand.duplicate():
			if "保留" in tags(k) or (knife(k) and power(h,"幻影")):continue
			h.hand.erase(k)
			h.trash.append(k)
	guard(h,power(h,"覆甲")+2*power(h,"冰霜充能球"),false)
	if power(h,"闪电充能球"):enemy_tick(power(h,"闪电充能球")*3)

func defend():
	var h=my()
	if h.hp<=0:return
	var hit=incoming()
	var move=current_move()
	for j in move.get("hits",1):
		if h.hp<=0 or s.enemy.hp<=0 or hit<=0:break
		var damage=maxi(0,hit-h.block)
		h.block=maxi(0,h.block-hit)
		lose(h,damage,false)
		if damage>0:
			for element in move.get("element","").split("+",false):
				if element not in ["water","dark","wind","poison"]:continue
				if power(h,"人工制品")>0:buff(h,"人工制品",-1)
				elif element=="water":h.wet=h.get("wet",0)+1
				elif element=="dark":h.blind=h.get("blind",0)+1
				elif element=="wind":h.wind=h.get("wind",0)+1
				elif element=="poison":h.poison=h.get("poison",0)+1
			if power(h,"覆甲"):buff(h,"覆甲",-1)
		s.enemy.hp-=power(h,"荆棘")+power(h,"反伤")
	if power(h,"无实体"):buff(h,"无实体",-1)

func new_turn():
	var h=my()
	if h.hp<=0:return
	if not power(h,"壁垒") and not power(h,"残影"):h.block=0
	if power(h,"残影"):buff(h,"残影",-1)
	for tag in ["巨像","反伤","狂怒","禁抽","抽毒","保留","调制","重复攻击","重复技能","夹击","暗影","融影"]:h.powers.erase(tag)
	for mark in h.mods.values():
		mark.erase("free")
		mark.erase("quick")
	h.powers.erase("屏障")
	s.enemy.sway=s.enemy.get("sway",0)+power(h,"逆风场")
	s.enemy.poison+=power(h,"孢子囊")
	h.done=false
	h.injured=false
	h.guarded=false
	h.burn=0
	h.temp=0
	h.tempdex=-h.get("wind",0)
	h.wind=0
	if h.get("poison",0)>0:
		lose(h,floori(h.poison*(1+s.enemy.get("venom",0)*.1)),false)
		h.poison-=1
		if h.hp<=0:return
	h.attacks=0
	h.skills=0
	h.daggers=0
	var second=h.get("second_due",false)
	h.erase("second_due")
	h.energy=3+power(h,"薪火")+power(h,"侧步")+(bonus("前2回合每回合能量") if second else 0)
	h.str+=power(h,"恶魔")
	h.dex-=power(h,"幽魂")
	s.enemy.poison+=power(h,"毒雾")
	buff(h,"暗影",power(h,"下回暗影"))
	# Aggression resolves before the normal draw. It moves the original instance.
	if power(h,"斗狠")>0:
		var picks=h.trash.filter(func(o):return card(o).kind=="攻击")
		shuffle(picks)
		for o in picks.slice(0,power(h,"斗狠")):
			if h.hand.size()>=10:break
			h.trash.erase(o)
			give(h,upgrade(o))
	for o in h.night:give(h,o)
	h.night=[]
	lose(h,power(h,"狱火失血"))
	lose(h,power(h,"披风失血"))
	guard(h,power(h,"披风"),false)
	guard(h,power(h,"闪躲"),false)
	draw_cards(h,5+power(h,"猎杀")+(bonus("第2回合抽牌") if second else 0),false)
	make_knives(h,power(h,"无尽"))
	if power(h,"工具"):
		draw_cards(h,power(h,"工具"))
		request(h,"丢弃",power(h,"工具"))
	for tag in ["猎杀","闪躲","侧步","下回暗影"]:h.powers.erase(tag)

# Unpowered effects may be blocked but do not count as new attacks.
func enemy_tick(damage):
	var e=s.enemy
	var blocked=mini(damage,e.get("block",0))
	e.block=e.get("block",0)-blocked
	e.hp-=damage-blocked

func enemy_turn():
	var e=s.enemy
	for side in sides():side.end_side()
	if e.hp>0:poison_tick()
	if e.hp>0 and e.get("overflow",0)>0:
		enemy_tick(e.overflow*2)
		e.str+=1
		e.erase("overflow")
	if e.hp>0 and e.get("dust",0)>0:
		enemy_tick(e.dust)
		e.dust-=1
	var move=current_move()
	var hit=intent()*move.get("hits",1)
	e.block=0
	if e.hp>0:
		for side in sides():side.defend()
		if move.get("damage",0)>0 or not move:e.erase("blind")
	if wiped() or e.hp<=0:
		check_end()
		return
	e.turn+=1
	if move:
		e.dex=e.get("dex",0)+move.get("dexterity",0)
		if move.has("block"):
			e.block=maxi(0,floori(move.block*danger(s.pos)/100.)+e.dex-e.get("wind",0))*move.get("blockHits",1)
			e.block=floori(e.block*(1.+.1*e.get("burden",0)))
			if e.get("wet",0):
				e.block=floori(e.block*maxi(0,100-15*e.wet)/100.)
				e.erase("wet")
		if move.get("strength",0)>0 and world.wildlife[e.id].moves.any(func(a):return a.get("element")=="poison"):
			e.venom=e.get("venom",0)+1
		e.str+=move.get("strength",0)
		var spec=world.wildlife[e.id]
		if spec.has("phase") and not e.has("phase_start") and e.hp*100<=spec.threshold*e.max:
			# Align the new cycle to the same beat as the native move graph.
			# A one-time summon precedes, and is not part of, both cycles.
			var opening=int(spec.moves[0].has("summon"))
			e.phase_start=1+opening if spec.get("syncPhase",false) else e.turn
	e.sway=maxi(0,e.get("sway",0)-1)
	e.wind=0
	e.erase("burden")
	if e.get("shock",0)>0:e.shock-=1
	if e.get("scorch",0)>0:
		enemy_tick(2*e.scorch)
		e.scorch=maxi(0,e.scorch-2)
	if e.get("rime",0)>0:enemy_tick(2*e.rime)
	if e.hp<=e.get("doom",0):
		e.hp=0
		check_end()
		return
	e.weak=maxi(0,e.weak-1)
	e.vuln=maxi(0,e.vuln-1)
	e.temp=0
	e.strangle=0
	for side in sides():
		side.new_turn()
		side.s.news=("%s使用了%s。"%[e.name,move.name] if move else "敌人发动攻击 %d。"%hit)+"回合 %d 开始。"%e.turn
		if side.my().hp<=0:side.my().done=true
	check_end()

# In an engine encounter, each client owns its complete local combat. Only
# the campaign state and a one-use receipt travel through the LAN channel.
func in_engine():
	return native_engine and s.get("stage")=="battle" and s.has("battle_key")

func tide_request(key):
	# A replay uses the starting deck and no camp bonuses, even from a late save.
	return {"key":key,"encounter":"SfFirstTideFight","percent":100,"hp":60,"max":60,
		"deck":engine_cards(starter()),"relics":[],"potions":[],"crew":{}}

func engine_cards(deck):
	var loadout=[]
	for k in deck:
		var c=card(k)
		loadout.append({"id":c.id,"seal":Bonds.seal(k),"hearth":has_keyword(k,HEARTH),"broken":uses(k)==0,"tier":grade(k),"plus":k.ends_with("+"),"base":c.v[0],"up":c.v[1]})
	return loadout

func engine_request(target=null):
	var battle=target if target else s
	var final_boss=Finale.boss_name(battle.enemy.id)!=""
	# Replica requests only carry the encounter ID, position and battle key.
	if not battle.enemy.has("kind"):
		battle=battle.duplicate()
		battle.enemy=battle.enemy.merged({"kind":"boss" if final_boss else region().nodes[battle.pos][3]})
	var loadout=engine_cards(s.deck)
	var bottles=[]
	for i in s.bag.size():
		var k=s.bag[i]
		if world.potions.has(k):bottles.append({"index":i,"id":k.get_slice(":",0),"amount":world.potions[k][2]})
	var relics=[]
	for k in s.relics:
		if k.get_slice(":",0) in Chronicle.TIDES:
			relics.append({"id":k.get_slice(":",0),"tier":3,"amount":0,"dormant":true})
			continue
		var id=k.get_slice(":",0)
		var entry={"id":id,"tier":grade(k),"amount":relic_power(k)}
		# Never remove entries. Active relic charge receipts refer to slot indices.
		if id in world.journey:entry.dormant=not Journey.combat_item(self,id,battle.enemy.kind)
		if rechargeable(k):entry.charges=charges(k)
		relics.append(entry)
	var effects=Chronicle.grants(s)
	for key in s.relics:
		var row=world.journey.get(key.get_slice(":",0),{})
		var perk=row.get("perk","")
		if perk in ["力量","敏捷","初始格挡"] and grade(key):effects[perk]=effects.get(perk,0)+relic_power(key)
	for name in s.crew:
		var entry=world.npc[name]
		effects[entry[1]]=effects.get(entry[1],0)+entry[2]
	var name=world.native_encounters.get(battle.enemy.id,"")
	# Only an unfinished battle from an older release can use a retired encounter.
	if name=="" and world.reserved_encounters.has(battle.enemy.id):
		name=world.reserved_encounters[battle.enemy.id].encounter
	var companions=battle.enemy.get("companions",[]).duplicate()
	if target:
		for npc in Chronicle.allies(self,battle.enemy.id):
			if npc not in companions:companions.append(npc)
	var gifts=Gifts.battle(self,battle,loadout,relics)
	var request={"bonds":Bonds.combat(self),"ancient":gifts,"map":s.map,"companions":companions,"retained":s.get("retained",[]).map(func(row):return row.id),"escort":battle.enemy.get("escort",false),"key":battle.battle_key,"percent":100 if final_boss else danger(battle.pos),"encounter":name,"hp":Journey.hp_at_entry(self,battle.enemy.kind),"max":maxhp(),
		"deck":loadout,"potions":bottles,"relics":relics,"crew":effects,"blessing":s.get("loan","").get_slice(":",0)}
	# A reinforcement may still be standing one node outside the battle.
	if not final_boss and not s.has("door"):
		var zone=Route.zone(s.get("layout",{}),battle.pos)
		if zone>=0:request.biome=zone
	if name==Finale.LAST:
		var gates=s.get("assist",{}).get("order",battle.get("finale",s.finale).gates)
		request.gate_order=gates.map(func(id):return Finale.MAPS.find(id))
	return request

func can_settle(receipt):
	if not in_engine():return false
	return valid_result(receipt,s.battle_key)

func valid_result(receipt,key):
	if not receipt is Dictionary or receipt.get("key")!=key:return false
	if not receipt.get("win") is bool or not receipt.get("used") is Array:return false
	for field in ["hp","growth","hunt"]:
		if not receipt.get(field) is int or receipt[field]<0:return false
	if receipt.has("tail") and (not receipt.tail is bool or (receipt.tail and not Journey.has(self,"lizard_tail"))):return false
	if receipt.has("relicUses") and not valid_relic_uses(receipt.relicUses):return false
	if receipt.growth>200 or receipt.hunt>20 or receipt.hp>maxhp()+receipt.growth:return false
	if receipt.win!=(receipt.hp>0):return false
	var seen={}
	for i in receipt.used:
		if not i is int or i<0 or i>=s.bag.size() or seen.has(i) or not world.potions.has(s.bag[i]):return false
		seen[i]=true
	return true

func settle(receipt):
	if not can_settle(receipt):return false
	s.erase("battle_key")
	s.erase("receipt")
	s.serial+=1
	record_species(receipt.get("observed",[]))
	my().hp=receipt.hp
	if receipt.get("tail",false):s.tail_used=true
	var used=receipt.used.duplicate()
	used.sort()
	used.reverse()
	for i in used:
		if s.has("door") and i<s.door_potions:s.door_potions-=1
		remove_item(i)
	if not receipt.win:return finish(false)
	s.fed=s.get("fed",0)+receipt.growth
	my().hunt=receipt.hunt
	award(receipt.get("relicUses",[]),receipt.get("participants",receipt.get("observed",[])))
	Vakuu.offer(self,receipt.get("statuses",[]))
	return true
