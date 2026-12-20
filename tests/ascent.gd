extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var g=Model.new()
var failures=0

func check(ok,label):
	if not ok:
		failures+=1
		if failures<=20:printerr("FAIL ",label)

func pools():
	var direct={}
	var plans={}
	var w=g.world
	for map_id in w.maps:
		g.s.map=map_id
		var map=g.region()
		var rolled=g.plan_pool()
		for id in map.relics+map.extra_plans:
			check("plan/relic/"+id in rolled,"plan "+id)
			plans[id]=1
			if id in map.extra_plans:
				check(id not in map.relics,"isolated "+id)
				continue
			if not id in w.active:direct[id]=1
			check(not id in g.Chronicle.TIDES,"no ancient "+id)
		for zone in map.relic_pools:
			var pool=map.relic_pools[zone]
			if zone:
				check(map.generator.biomes.any(func(b):return b.name==zone),"reachable "+zone)
				check(pool.all(func(id):return id in g.local_relic_pool(zone)),"regional "+zone)
			for id in pool:check(id in map.relics,"pool "+id)
		for id in w.journey:
			var item=w.journey[id]
			if item.map!=map_id:
				check(id not in map.relics and not "plan/relic/"+id in rolled,"other region "+id)
				continue
			if item.has("zone"):check(id in map.relic_pools[item.zone],"assigned "+id)
			else:check(id in map.extra_plans,"blueprint only "+id)
	check(direct.size()==160 and w.journey.size()==117,"native coverage "+str(direct.size()))
	check(plans.size()==328 and w.craft.relic.size()==328,"craft coverage "+str(plans.size()))
	g.fresh()
	g.s.bench.fill(4)
	for mat in g.stock_keys():g.s[mat]=20000
	for id in plans:
		g.s.relics=[]
		g.s.vault=[]
		var plan="plan/relic/"+id
		g.s.plans.append(plan)
		check(g.choices(id)==[0,1,2,3] and not g.act("forge",id+":0"),"unlearned "+id)
		check(g.act("study_plan",plan),"study "+id)
		for t in 4:
			var key=id+":"+str(t)
			var costs=g.recipe_cost(key)
			var before={}
			if t:check(costs.has(w.craft.catalysts[id]),"catalyst "+key)
			for m in costs:
				var stock=w.materials[m].stock
				before[stock]=g.s[stock]-costs[m]
			var ok=g.act("forge",key) if not t else g.act("transmute","relics/0")
			check(ok and g.s.relics==[key] and g.valid_relic(key),"crafted "+key)
			for stock in before:check(g.s[stock]==before[stock],"cost "+key+" "+stock)
	g.s.relics=["bone_drum:0:3","bone_drum:0:1"]
	check(g.act("transmute","relics/1") and g.s.relics==["bone_drum:0:3","bone_drum:1:1"],"charged copy")
	check(g.restore(JSON.stringify(g.s)) and g.s.recipes.size()==328,"persist")
	print("POOL_CHECK direct=",direct.size()," blueprints=",plans.size()," grades=",plans.size()*4)

func beasts():
	g.fresh()
	var grouped={}
	g.s.bench.fill(4)
	for mat in g.stock_keys():g.s[mat]=300
	for id in g.world.monster_cards:
		var entry=g.world.monster_cards[id]
		if not entry.has("region"):continue
		grouped[entry.region]=grouped.get(entry.region,0)+1
		check(g.can_learn(id) and g.act("learn",id) and g.s.stash.back()==id+":0","imprint "+id)
		for t in 4:
			var key=id+":"+str(t)
			check(g.card(key).frame=="游荡者" and g.valid_card(key+"+") and g.val(key)!=g.val(key+"+"),"variants "+key)
	check(grouped.size()==7 and grouped.values().all(func(n):return n==8),"region counts")
	print("BEAST_CHECK ",grouped)

func levels():
	g.fresh()
	check(g.s.deck.size()==22 and g.s.deck.count("WanderStrike:0~i")==9 and g.s.deck.count("WanderDefend:0~i")==9 and g.minimum()==18,"starter")
	g.s.deck.erase("WanderDefend:0~i")
	g.s.deck.erase("WanderDefend:0~i")
	g.s.deck.erase("WanderStrike:0~i")
	g.s.deck.erase("WanderStrike:0~i")
	g.s.kit_version=2
	for i in 2:check(g.restore(JSON.stringify(g.s)) and g.s.deck.size()==22 and g.s.stash.size()==12,"migrate once")
	g.s.relics=[]
	g.s.deck.resize(17)
	check(g.restriction()!="","minimum")
	g.s.lv=5
	check(g.restriction()!="" and g.minimum()==18,"before first reduction")
	g.s.lv=6
	check(g.restriction()=="" and g.minimum()==17,"compressed")
	for i in 105:g.s.deck.append("WanderStrike:0")
	g.s.deck[100]="WanderStrike:0~1"
	check(g.act("repair","deck/100") and g.s.deck[100]=="WanderStrike:0","repair above 99")
	check(g.restriction()=="" and g.limit(0)==-1 and g.act("launch"),"no size cap")
	g.fresh()
	g.s.relics=[]
	for lv in range(1,61):
		g.s.lv=lv
		var thresholds=[6,12,18,24,30,36]
		var minimum=18-thresholds.filter(func(level):return lv>=level).size()
		check(g.maxhp()==mini(59+lv,100) and g.minimum()==minimum,"progression "+str(lv))
		check(g.bonus("力量")==mini(3,int(lv/10)) and g.bonus("初始格挡")==mini(6,2*int((lv+5)/10)),"milestones")
	check("生命上限 +1" in g.Growth.differences(g,41)[0] and "已达上限" in g.Growth.differences(g,42)[0],"health cap receipt")
	g.s.relics=["strawberry:1"]
	check(g.maxhp()==111,"unrelated health bonus survives cap")
	g.fresh()
	check(g.act("launch"),"xp departure")
	g.s.cleared=12
	check(g.finish(true) and g.advances==[["",1,3]],"multi level")
	g.Chronicle.gain(g,"捏奥",32)
	check(g.advances.back()==["捏奥",0,2] and g.restore(JSON.stringify(g.s)) and not g.advances,"reputation receipt once")

func journey():
	g.fresh()
	g.s.relics=["mango:0","cauldron:0","whetstone:0","orrery:0","potion_belt:0"]
	check(g.act("launch") and g.s.stage=="loot" and g.s.offers.size()==5 and g.s.bag.size()==7 and g.maxhp()==74,"depart grants")
	check(g.restore(JSON.stringify(g.s)) and g.s.offers.size()==5 and g.s.bag.size()==7 and g.maxhp()==74,"no replay")
	check(g.s.deck.filter(func(k):return k.ends_with("+")).size()==2 and g.act("pass"),"temporary upgrades")
	check(g.act("field_stow",4) and g.capacity()==26,"fixed belt")
	check(g.finish(true) and g.maxhp()==60 and g.s.deck==g.starter(),"departure buffs expire")
	g.fresh()
	g.s.plans=["plan/relic/throwing_axe"]
	g.s.relics=["throwing_axe:1"]
	check(g.restore(JSON.stringify(g.s)) and g.s.relics==["throwing_axe:3"] and g.s.plans==["plan/relic/festive_popper"],"old ancient")

func guest():
	g.fresh()
	g.s.xp=55
	var link=Link.new(g)
	var client={}
	var ready={"on":true,"deck":g.s.deck,"potions":[],"relics":[],"crew":g.s.crew,"armor":0,"level":1,"xp":55}
	check(link.receive_loadout(ready.duplicate(true),client),"guest loadout")
	var host=client.player
	link.running=true
	check(host.act("launch"),"guest launch")
	link.receive_state({"s":host.s.duplicate(true)})
	host.s.cleared=1
	check(host.finish(true),"guest returns")
	for i in 2:link.receive_state({"s":host.s.duplicate(true)})
	check(g.s.lv==2 and g.s.xp==10 and g.advances==[["",1,2]],"guest xp once")
	ready.xp=60
	check(not link.receive_loadout(ready,client),"invalid guest xp")

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=330
	pools()
	beasts()
	levels()
	journey()
	guest()
	print("ASCENT_DONE failures=",failures)
	quit(int(failures>0))
