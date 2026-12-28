extends RefCounted

const OWNER="瓦库"
const MATERIAL="curse_power"
# Native and Frontier status model keys. Values and names are rebuilt locally,
# including after a save load. Never accept a client-supplied currency amount.
const STATUS={
	"Beckon":"呼唤","Burn":"灼伤","Dazed":"晕眩","Debris":"碎屑","FranticEscape":"狂乱逃离",
	"Infection":"感染","Wither":"凋萎","Sadness":"悲伤","Slimed":"黏液","Soot":"煤灰",
	"Toxic":"毒素","Void":"虚空","Wound":"伤口","SfDrowning":"溺水","SfEclipse":"噬光",
	"SfSporePod":"孢囊","SfLostTrail":"迷途","SfFrozen":"冻锁","SfOverload":"过载",
	"SfRejectedDraft":"废稿","SfWrit":"传票","SfSpill":"泼洒","SfSilken":"缠丝","SfGrit":"沙幕",
	"SfReflux":"流沙倒灌","SfLastingReflux":"流沙倒灌（无虚无）","SfGnaw":"蛀页","SfSplinter":"碎光",
	"SfDrift":"浮尘","SfGlare":"残照","SfSearing":"过热","SfFarewell":"失联"
}
const SEVERE=["SfLastingReflux","SfFrozen","Void","Infection"]
const PRICES={"music_box":7,"blood_soaked_rose":7,"sere_talon":8,"preserved_fog":8,
	"jeweled_mask":9,"choices_paradox":9,"distinguished_cape":9,"whispering_earring":10,"fiddle":10}
static var ranks={}
static var yields={}

static func register(g):
	for id in PRICES:ranks[id]=g.Chronicle.TIDES[id][5]
	# Shared materials take the price of their easiest renewable source.
	for map in g.world.maps.values():
		for pool in [map.pools]+map.generator.biomes:
			for kind in ["boss","elite","normal","weak"]:
				var amount=1 if kind=="boss" else 2 if kind=="elite" else 3
				for enemy in pool.get(kind,[]):
					for id in map.get("trophies",{}).get(enemy,[]):
						yields[id]=maxi(amount,yields.get(id,0))

static func prices():return PRICES
static func rank_for(id):return ranks.get(id,999)
static func yield_for(_g,id):return yields.get(id,3)
static func materials(g):
	return g.world.materials.keys().filter(func(id):return id!=MATERIAL and not g.world.materials[id].has("chance") and g.knows_material(id))

static func exchange(g,op,id):
	var s=g.s
	if s.stage!="camp" or OWNER not in s.crew:return false
	if op=="curse_trade":
		if id not in materials(g) or s.curse_power<1:return false
		var mat=g.world.materials[id]
		var n=yield_for(g,id)
		s.curse_power-=1
		s[mat.stock]+=n
		s.news="消耗 1 份诅咒力量，获得 %d 份%s。"%[n,mat.name]
		return true
	if op!="curse_relic" or id not in PRICES or g.Chronicle.level(s,OWNER)<rank_for(id) or s.curse_power<PRICES[id]:return false
	s.curse_power-=PRICES[id]
	g.Chronicle.pickup(g,id)
	s.vault.append(g.Chronicle.tide_key(id))
	s.news="消耗 %d 份诅咒力量，「%s」已存入藏品库。"%[PRICES[id],g.Chronicle.TIDES[id][0]]
	return true

static func entry(id):
	return {"id":id,"name":STATUS[id],"value":2 if id in SEVERE else 1}

static func restore(g):
	var s=g.s
	for key in ["retained","curse_offers"]:
		var rows=s.get(key,[])
		if not rows is Array:return false
		if rows and (OWNER not in s.crew or s.has("door") or s.stage in ["camp","report"] or (key=="curse_offers" and s.stage!="loot")):return false
		var clean=[]
		for row in rows:
			if not row is Dictionary or not row.get("id") in STATUS:return false
			var canonical=entry(row.id)
			if key=="curse_offers" and canonical in clean:return false
			clean.append(canonical)
		if s.has(key):s[key]=clean
	return true

static func offer(g,rows):
	var s=g.s
	if OWNER not in s.crew or s.has("door") or s.stage!="loot" or not rows is Array or not rows:return
	s.curse_offers=[]
	if not s.has("retained"):s.retained=[]
	for row in rows:
		if not row is Dictionary or not row.get("id") in STATUS:continue
		var card=entry(row.id)
		if card not in s.curse_offers:s.curse_offers.append(card)

static func choose(g,op,id):
	var s=g.s
	if OWNER not in s.crew or s.stage!="loot" or not s.get("curse_offers",[]):return false
	if op=="skip_curse":
		s.curse_offers.clear()
		return true
	for card in s.curse_offers:
		if card.id!=id:continue
		s.curse_offers.erase(card)
		if s.retained.is_empty():s.rest_hp=s.get("rest_hp",0)+g.Journey.value(g,"darkstone_periapt")
		s.retained.append(card)
		s.news="已保留「%s」，接下来的每场战斗都会带上这张牌。"%card.name
		return true
	return false

static func finish(g,win):
	var s=g.s
	var n=0
	for row in s.get("retained",[]):n+=entry(row.id).value
	if n and win:
		s.curse_power+=n
		s.settlement.loot[g.stack(MATERIAL,1)]=n
		s.settlement.notes.append("瓦库将 %d 张干扰牌转化为 %d 份诅咒力量。"%[s.retained.size(),n])
	s.erase("retained")
	s.erase("curse_offers")
