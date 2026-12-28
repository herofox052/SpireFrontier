extends RefCounted
# One trip owns these counters. Never mutate a camp card for a temporary change.
const NATIVE=["runic_pyramid","snecko_eye","sozu","philosophers_stone","velvet_choker","booming_conch",
	"blessed_antler","brilliant_scarf","diamond_diadem","radiant_pearl","prismatic_gem","paels_legion",
	"paels_flesh","paels_tears","paels_eye","paels_blood","crossbow","iron_club","sai","spiked_gauntlets",
	"throwing_axe","very_hot_cocoa","toasty_mittens","biiig_hug","pumpkin_candle","blood_soaked_rose",
	"whispering_earring","fiddle","choices_paradox","music_box","jeweled_mask"]
const EXTRA={
	"calling_bell":["CurseOfTheBell"],"neows_torment":["NeowsFury"],"hefty_tablet":["Injury"],
	"large_capsule":["StrikeIronclad","DefendIronclad"],"neows_bones":["Doubt"],"neows_sacrifice":["Guilty"],
	"jewelry_box":["Apotheosis"],"paels_horn":["Relax","Relax"],"tanxs_whistle":["Whistle"],
	"storybook":["BrightestFlame"],"blood_soaked_rose":["Enthralled"],"preserved_fog":["Folly"],
	"sere_talon":["Wish","Wish","Wish"],"distinguished_cape":["Doubt","Folly","Apparition","Apparition","Apparition"]
}
const SEALS={
	"beautiful_bracelet":["Swift",4,""],"electric_shrymp":["Imbued",1,"技能"],
	"paels_growth":["Clone",1,""],"tri_boomerang":["Instinct",3,"攻击"],
	"paels_claw":["Goopy",999,"防御"],"nutritious_soup":["TezcatarasEmber",999,"打击"]
}
const STRIKES=["WanderStrike","StrikeIronclad","StrikeSilent"]
const GUARDS=["WanderDefend","DefendIronclad","DefendSilent"]
const SKIP={"precise_scissors":1,"empty_cage":2,"precarious_shears":2,"preserved_fog":3,"biiig_hug":4}
const TOYS=["sai","brilliant_scarf","crossbow","iron_club","music_box","paels_tears","radiant_pearl","very_hot_cocoa"]

static func equipped(s):
	var list=s.relics.duplicate()
	if s.get("loan",""):list.append(s.loan)
	return list.map(func(k):return k.get_slice(":",0))

static func candidates(g,tier,kind="",beast=false):
	var pool=[]
	for key in g.cards:
		var c=g.cards[key]
		if c.tier!=tier or c.get("inactive",false) or g.requires_ally(key):continue
		if kind and c.kind!=kind:continue
		if beast:
			if c.id not in g.world.monster_cards:continue
		elif c.who not in g.Jobs.MENTORS.values() or c.id in STRIKES or c.id in GUARDS:continue
		pool.append(key)
	return pool

static func pick(g,items):
	return items.pop_at(g.rng.randi_range(0,items.size()-1))

static func temporary(g,n,loan=true):
	var s=g.s
	var pool=[]
	for i in s.deck.size():
		var key=s.deck[i]
		if not key.ends_with("+") and not g.pending_upgrade(key) and g.uses(key)!=0:pool.append(i)
	for j in mini(n,pool.size()):
		var i=pick(g,pool)
		g.Chronicle.give_upgrade(g,i)
		if loan:s.loan_upgrades.append(i)

static func transform(g,id):
	var s=g.s
	var slots=[]
	var kinds=[]
	for i in s.deck.size():
		var k=s.deck[i]
		if g.uses(k)==0 or str(i) in s.gift.changes:continue
		var c=g.card(k)
		if id!="astrolabe" and c.id not in STRIKES+GUARDS:continue
		if id=="archaic_tooth" and c.kind!="攻击":continue
		if id=="leafy_poultice" and c.kind in kinds:continue
		kinds.append(c.kind)
		slots.append(i)
	var limit={"pandoras_box":slots.size(),"astrolabe":3,"leafy_poultice":2}.get(id,1)
	var pools={}
	for n in mini(limit,slots.size()):
		var i=pick(g,slots)
		var kind=g.card(s.deck[i]).kind
		if kind not in pools:pools[kind]=candidates(g,3 if id=="archaic_tooth" else 1,kind)
		if pools[kind]:
			var key=g.random_item(pools[kind])
			s.gift.changes[str(i)]=g.upgrade(key) if id=="astrolabe" and not g.pending_upgrade(key) else key

static func depart(g):
	var s=g.s
	s.gift={"charges":0,"slots":0,"wax":[],"changes":{},"marked":[],"crucible":0,"sealed":false,"fuel":5,"skips":0,"rerolled":false}
	var loss=0
	var ids=equipped(s)
	for id in ids:
		match id:
			"winged_boots":s.gift.charges+=3
			"phial_holster":s.gift.slots+=1
			"alchemical_coffer":s.gift.slots+=4
			"silver_crucible":
				s.gift.sealed=true
				s.gift.crucible+=3
			"golden_compass":
				var map=g.region()
				for i in map.nodes.size():
					if map.nodes[i][3]=="exit" and i not in s.charted:s.charted.append(i)
			"fur_coat":
				var pool=[]
				var map=g.region()
				for i in map.nodes.size():
					if map.nodes[i][3] in ["normal","weak"] and i not in map.get("camp",[]):pool.append(i)
				for j in mini(8,pool.size()):s.gift.marked.append(pick(g,pool))
			"new_leaf","pandoras_box","astrolabe","leafy_poultice","archaic_tooth":
				transform(g,id)
				if id=="leafy_poultice":loss+=12
			"precarious_shears":loss+=16
			"sere_talon":loss+=9
			"yummy_cookie":temporary(g,4)
			"pomander":temporary(g,1)
			"toy_box":
				var toys=TOYS.duplicate()
				for j in 5:s.gift.wax.append(pick(g,toys))
	if "sozu" not in ids:
		for id in ids:
			match id:
				"phial_holster":g.Journey.bottles(g,2)
				"alchemical_coffer":g.Journey.bottles(g,4)
				"neows_sacrifice":
					if g.fits("ambergris"):s.bag.append("ambergris")
	return loss

static func active(g):
	return g.s.get("gift",{})

static func before_fight(g):
	var ids=equipped(g.s)
	if "delicate_frond" in ids and "sozu" not in ids:
		g.Journey.bottles(g,maxi(0,3-g.s.bag.filter(func(k):return k in g.world.potions).size()))

static func random_relic(g):
	var map=g.region()
	var id=g.random_item(map.relics)
	var tier=g.relic_tier()
	if not tier in g.choices(id):tier=g.choices(id)[0]
	g.s.floor.append(id+":"+str(tier))

static func selection(g,tier,count=3,beast=false,distinct=false):
	var pool=candidates(g,tier,"",beast)
	var options=[]
	while pool and options.size()<count:
		var key=pick(g,pool)
		options.append(key)
		if distinct:pool=pool.filter(func(k):return g.card(k).who!=g.card(key).who)
	if options:g.s.offers.append(options)

static func won(g):
	var s=g.s
	var ids=equipped(s)
	var state=active(g)
	if state:
		state.marked.erase(s.pos)
		if "pumpkin_candle" in ids:state.fuel=maxi(0,state.fuel-1)
		if s.cleared>1 and (s.cleared-1)%3==0 and state.wax:state.wax.pop_front()
	for id in ids:
		if s.enemy.kind=="elite":
			if id=="black_star":random_relic(g)
			if id=="war_hammer":temporary(g,4,false)
		if id=="paels_tooth" and s.cleared<=5:temporary(g,1,false)
		if id=="dowsing_rod" and s.cleared==4:
			random_relic(g)
			g.merge_material(s.floor,"essence",3,-1)
		if s.cleared!=1:continue
		match id:
			"dusty_tome","arcane_scroll":
				var pool=candidates(g,3 if id=="dusty_tome" else 2)
				if pool:s.floor.append(g.random_item(pool))
			"calling_bell","large_capsule","small_capsule":
				for j in {"calling_bell":3,"large_capsule":2,"small_capsule":1}[id]:random_relic(g)
			"neows_bones":
				var pool=g.Chronicle.TIDES.keys().filter(func(k):return k not in ["neows_bones","nutritious_oyster","neows_talisman","looming_fruit"] and g.Chronicle.PATRON[k]==g.Chronicle.N)
				for j in 2:s.floor.append(g.Chronicle.tide_key(pick(g,pool)))
			"lost_coffer":
				g.offer("normal")
				if "sozu" not in ids:s.floor.append(g.regional_potion(g.region()))
			"kaleidoscope","scroll_boxes":
				for j in 2:selection(g,j,3,false,id=="kaleidoscope")
			"lead_paperweight":selection(g,0,2,true)
			"massive_scroll":selection(g,1,3,false,true)
			"hefty_tablet":selection(g,2)
			"orobas_glass_eye","sea_glass":
				for t in [0,0,1,1,2]:selection(g,t,3,false,id=="sea_glass")

static func card_reward(g):
	var s=g.s
	if s.offers.is_empty() or not active(g):return
	s.gift.rerolled=false
	if s.gift.crucible>0:
		s.gift.crucible-=1
		s.offers[0]=s.offers[0].map(func(k):return k if g.pending_upgrade(k) else g.upgrade(k))

static func reroll(g):
	var s=g.s
	if s.offers.is_empty() or not active(g) or s.gift.rerolled or not g.Chronicle.count(s,"driftwood"):return false
	var next=[]
	var site=g.region().nodes[s.pos]
	var mentor=g.region().events[site[4]].choices[0].mentor if site[3]=="echo" else ""
	var seen=s.offers[0].map(func(k):return g.card(k).name)
	for key in s.offers[0]:
		var pool=candidates(g,g.grade(key),"",g.card(key).id in g.world.monster_cards)
		if mentor:
			pool=pool.filter(func(k):return g.card(k).who==mentor and g.can_offer(k) and g.card(k).name not in seen)
		else:pool=pool.filter(func(k):return k not in next and k not in s.offers[0])
		if not pool:return false
		var roll=pick(g,pool)
		seen.append(g.card(roll).name)
		next.append(g.upgrade(roll) if key.ends_with("+") and not g.pending_upgrade(roll) else roll)
	s.offers[0]=next
	s.gift.rerolled=true
	return true

static func battle(g,battle,loadout,relics):
	var s=g.s
	var state=active(g)
	var ids=equipped(s)
	var effects={"cards":[],"native":[],"seals":[],"fragile":battle.pos in state.get("marked",[]) and battle.enemy.kind in ["weak","normal"]}
	var skip=0
	var claws=0
	for id in ids:
		if id in NATIVE and (id!="pumpkin_candle" or state.get("fuel",5)>0):effects.native.append(id)
		effects.cards.append_array(EXTRA.get(id,[]))
		skip+=SKIP.get(id,0)
		if id=="claws":claws+=6
		if id in SEALS:effects.seals.append(SEALS[id])
		if id=="touch_of_orobas":
			for j in s.relics.size():
				var item=s.relics[j]
				if g.active_item(item) or item.get_slice(":",0) in g.Chronicle.TIDES:continue
				var upgrade=g.next_relic(item)
				if upgrade and relics[j].tier==g.grade(item):
					relics[j].amount=g.relic_power(upgrade)
					relics[j].tier=g.grade(upgrade)
					break
	if "toy_box" in ids and s.cleared>0:effects.native.append_array(state.get("wax",[]))
	var replacements=state.get("changes",{})
	var strikes=loadout.filter(func(c):return c.id in STRIKES and not c.broken).size()
	for i in range(loadout.size()-1,-1,-1):
		var c=loadout[i]
		var k=s.deck[i]
		if c.broken:continue
		var slot=k.get_slice("@",1).trim_suffix("+") if "@" in k else ""
		if slot in replacements:
			loadout[i]=g.engine_cards([replacements[slot]])[0]
			continue
		if skip and loadout.size()>g.minimum() and (c.id in GUARDS or (c.id in STRIKES and strikes>1)):
			if c.id in STRIKES:strikes-=1
			skip-=1
			loadout.remove_at(i)
		elif claws and c.id in STRIKES:
			loadout.remove_at(i)
			effects.cards.append("Maul")
			claws-=1
		elif "glitter" in ids and not slot and g.card(k).who!="游荡者":c.glam=true
	return effects
