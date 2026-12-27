extends RefCounted

# An absent zone means blueprint only. The empty zone is the neutral drop pool.
const SWAPS={"diamond_diadem":"sturdy_clamp","radiant_pearl":"lunar_pastry","throwing_axe":"festive_popper","spiked_gauntlets":"sparkling_rouge"}

static func register(g,entries):
	var world=g.world
	world.journey=entries
	for map in world.maps.values():
		map.extra_plans=[]
		if not map.has("relic_pools"):
			map.relic_pools={"":map.relics.filter(func(id):return not world.active.has(id))}
		# Some gear is shared by multiple regions and listed only at map level.
		for id in map.relics:
			if not world.active.has(id) and not map.relic_pools.values().any(func(pool):return id in pool):
				map.relic_pools[""].append(id)
	for id in entries:
		var row=entries[id]
		var map=world.maps[row.map]
		if row.has("zone"):
			if not map.relic_pools.has(row.zone):map.relic_pools[row.zone]=[]
			map.relic_pools[row.zone].append(id)
			map.relics.append(id)
		else:map.extra_plans.append(id)
		world.relics[id]=[row.name,row.get("perk","远征"),row.power]
		world.craft.relic[id]=row.recipe
		world.craft.catalysts[id]=row.catalyst

static func migrate(s):
	# An old crafted copy keeps its identity. Redeem its old scroll/recipe
	# for the item that now occupies the same regional blueprint slot.
	for zone in ["relics","vault","safe","floor","bag","brought","plans","recipes"]:
		var list=s.get(zone,[])
		if not list is Array:continue
		for i in list.size():
			if not list[i] is String:continue
			var key=list[i]
			var id=key.get_slice(":",0)
			if id in SWAPS and key in [id+":0",id+":1",id+":2"]:list[i]=id+":3"
			if key.begins_with("plan/relic/") and key.get_slice("/",2) in SWAPS:
				list[i]="plan/relic/"+SWAPS[key.get_slice("/",2)]

static func value(g,id):
	var n=0
	for key in g.s.relics:
		if key.get_slice(":",0)==id:n+=g.relic_power(key)
	return n

static func has(g,id):return g.Chronicle.count(g.s,id)>0

static func boost(s,tag):
	match tag:
		"力量":return s.get("training",0)
		"首轮回能":return s.get("tea",0)
	return 0

static func bottles(g,n):
	if has(g,"sozu"):return
	for j in n:
		var key=g.regional_potion(g.region())
		if not g.fits(key):break
		g.s.bag.append(key)

static func depart(g):
	var s=g.s
	var loss=0
	var heal=0
	var full=false
	for k in s.brought:
		var id=k.get_slice(":",0)
		if not id in g.world.journey:continue
		var n=g.relic_power(k)
		match id:
			"big_mushroom","pear","mango","fake_mango","lees_waffle":
				s.rest_hp+=n
				if id=="lees_waffle":full=true
			"fake_lees_waffle":heal+=n
			"darkstone_periapt":
				if s.hex=="疑虑":s.rest_hp+=n
			"cauldron":bottles(g,5)
			"orrery":
				for i in 5:g.offer("normal")
				if s.offers:s.stage="loot"
			"war_paint","whetstone","fragrant_mushroom":
				if id=="fragrant_mushroom":loss+=15
				var want={"war_paint":"技能","whetstone":"攻击"}.get(id,"")
				var available=[]
				for i in s.deck.size():
					var card=s.deck[i]
					if card.ends_with("+") or g.pending_upgrade(card):continue
					if not want or g.card(card).kind==want:available.append(i)
				for j in mini(n,available.size()):
					var idx=available.pop_at(g.rng.randi_range(0,available.size()-1))
					g.Chronicle.give_upgrade(g,idx)
					s.loan_upgrades.append(idx)
	return 0 if full else maxi(0,loss-floori(heal*g.maxhp()/100.))

static func rest(g):
	var s=g.s
	g.heal(g.my(),value(g,"regal_pillow")+int(s.deck.size()/5)*value(g,"eternal_feather"))
	s.tea=value(g,"venerable_tea_set")+value(g,"fake_venerable_tea_set")
	if has(g,"girya"):s.training=mini(3,s.get("training",0)+1)
	if has(g,"miniature_tent"):s.fire=maxi(2,s.deck.size()+s.bag.size())
	if has(g,"tiny_mailbox"):bottles(g,2)
	if has(g,"shovel"):
		var id=g.random_item(g.region().relics)
		var item=id+":"+str(g.relic_tier())
		if g.fits(item):s.bag.append(item)
	if has(g,"dream_catcher"):
		g.offer("normal")
		if s.offers:s.stage="loot"

static func hp_at_entry(g,kind):
	if kind!="boss":return g.my().hp
	if not g.s.bosses and has(g,"bath_robes"):return g.maxhp()
	return mini(g.maxhp(),g.my().hp+value(g,"pantograph"))

static func combat_item(g,id,kind):
	if id not in g.world.journey:return true
	match id:
		"big_mushroom":return true
		"lizard_tail":return not g.s.get("tail_used",false)
		"tormentous_collar":return kind=="elite"
		"bone_tea","tea_of_discourtesy":return not g.s.cleared
		"ember_tea":return g.s.cleared<5
	return not g.world.journey[id].has("route")

static func won(g):
	var s=g.s
	s.erase("tea")
	g.heal(g.my(),value(g,"burning_blood")+value(g,"black_blood"))
	s.rest_hp=s.get("rest_hp",0)+value(g,"chosen_cheese")
	if has(g,"white_beast_statue"):s.floor.append(g.regional_potion(g.region()))
	if s.cleared==5 and has(g,"wongos_mystery_ticket"):
		for j in 3:s.floor.append(g.relic_or_potion())
	if s.cleared%2==0 and has(g,"lasting_candy"):s.candy=true
	if s.enemy.kind in ["weak","normal"] and has(g,"prayer_wheel"):g.offer("normal")
	if s.enemy.kind=="elite":
		if has(g,"white_star"):g.offer("boss")
		if has(g,"sword_of_stone"):
			s.sword=s.get("sword",0)+1
			if s.sword==5:
				for i in s.relics.size():
					if s.relics[i].begins_with("sword_of_stone:"):
						s.relics[i]=s.relics[i].replace("sword_of_stone:","sword_of_jade:")

static func reward(g,key):
	var s=g.s
	if has(g,"book_of_five_rings"):
		s.rings=s.get("rings",0)+1
		if s.rings%5==0:g.heal(g.my(),value(g,"book_of_five_rings"))
	if has(g,"bing_bong"):
		if g.fits(key):s.bag.append(key)
		else:s.floor.append(key)

static func finish(s):
	for k in ["training","tea","tail_used","rings","candy","sword"]:s.erase(k)
