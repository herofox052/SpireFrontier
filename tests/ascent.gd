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
		check(g.potion_limit()==mini(32,12+int(lv/2)),"total potion slots "+str(lv))
		var summary=g.Growth.summary(g)
		check("传说药水" not in summary and "神话药水" not in summary,"no potion tier limits "+str(lv))
		check(("药水总数" in g.Growth.differences(g,lv)[1])==(lv%2==0 and lv<=40),"potion slot milestones "+str(lv))
	check("生命上限增加 1 点" in g.Growth.differences(g,41)[0] and "已达上限" in g.Growth.differences(g,42)[0],"health cap receipt")
	g.s.relics=["strawberry:1"]
	check(g.maxhp()==111,"unrelated health bonus survives cap")
	g.fresh()
	check(g.act("launch"),"xp departure")
	g.s.cleared=12
	check(g.finish(true) and g.advances==[["",1,3]],"multi level")
	g.Chronicle.gain(g,"捏奥",32)
	check(g.advances.back()==["捏奥",0,2] and g.restore(JSON.stringify(g.s)) and not g.advances,"reputation receipt once")

func final_caps():
	g.fresh()
	g.s.lv=42
	g.s.relics=[]
	for lv in range(1,61):
		check(g.Growth.relic_slots(lv)==10 and g.Growth.relics(lv,1)==10,"ten total "+str(lv))
		check(g.Growth.relics(lv,2)==2+int(lv>=10)+int(lv>=30) and g.Growth.relics(lv,3)==1+int(lv>=20)+int(lv>=40),"relic milestones "+str(lv))
	g.s.potions=[]
	g.s.deck=[]
	for i in 18:g.s.deck.append("WanderStrike:0~i")
	for t in [2,3]:
		for i in g.limit(t):g.s.deck.append("WanderStrike:%d~i"%t)
		for i in g.Growth.relics(42,t):g.s.relics.append("strawberry:%d"%t)
	check(g.minimum()==12 and g.count_tier(3)==4 and g.count_tier(2)==5,"final deck including promoted starter")
	check(g.relic_limit()==10 and g.worn_count(3)==3 and g.worn_count(2)==4,"final relic tiers")
	check(g.launch_issue()=="","loadout at tier cap "+g.launch_issue())
	for t in [2,3]:
		g.s.deck.append("WanderStrike:%d~i"%t)
		check(g.launch_issue()!="","deck over "+str(t))
		g.s.deck.pop_back()
		g.s.relics.append("strawberry:%d"%t)
		check(g.launch_issue()!="","relic over "+str(t))
		g.s.relics.pop_back()
		g.s.potions.resize(31)
		g.s.potions.fill("block_potion:%d"%t)
		g.s.bottles=["block_potion:%d"%t]
		check(g.act("bottle_in",0) and g.launch_issue()=="","only total potion count matters "+str(t))
		check(g.restore(JSON.stringify(g.s)) and g.s.potions.size()==32 and g.s.bottles.is_empty(),"all 32 kept "+str(t))
	for i in 3:g.s.relics.append("strawberry:0")
	check(g.launch_issue()=="","total cap")
	g.s.relics.append("strawberry:3")
	g.s.potions.append("fire_potion")
	check(g.restore(JSON.stringify(g.s)) and g.s.relics.size()==10 and "strawberry:3" in g.s.vault and g.s.potions.size()==32 and g.s.bottles==["fire_potion"],"stow only overflow in original order")
	check(g.act("launch") and g.relic_limit()==-1,"field uncapped")
	g.fresh()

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

func pack_growth():
	g.fresh()
	for lv in range(1,61):
		g.s.lv=lv
		check(g.capacity()==mini(108,24+int(lv/3)*6),"bag growth "+str(lv))
		var unlock=g.Growth.differences(g,lv)[0]
		check((("背包容量从 %d 格扩至 %d 格"%[g.capacity_at(lv-1),g.capacity_at(lv)]) in unlock)==(lv%3==0 and lv<=42),"bag receipt "+str(lv))
	g.s.lv=9
	g.s.crew.append_array(["储君","巡林人·萨因"])
	check(g.capacity()==48,"recruit above old cap")
	for rank in range(29):
		g.s.rep["巡林人·萨因"]=g.Chronicle.XP[rank]
		check(g.capacity()==48+int(rank/5)+int(rank==28),"ranger "+str(rank))
	g.s.lv=42
	g.s.rep["巡林人·萨因"]=g.Chronicle.XP[27]
	check(g.capacity()==119 and g.capacity_at(100)==119,"last ranger milestone required")
	g.Chronicle.gain(g,"巡林人·萨因",100)
	check(g.capacity()==120 and g.capacity_at(41)==114 and g.capacity_at(100)==120,"permanent cap")
	g.s.crew.erase("储君")
	check(g.capacity()==114,"regent required")
	g.s.crew.append("储君")
	g.s.relics=["potion_belt:3"]
	check(g.capacity()==120 and g.belt_slots()==6 and "背包" not in g.Growth.differences(g,45)[0],"camp limit")
	g.s.potions.resize(33)
	g.s.potions.fill("block_potion")
	check(not g.act("launch"),"refuse overflow")
	check(g.act("bottle_out",32) and not g.act("bottle_in",0) and g.act("launch"),"depart 32")
	for i in 88:g.s.bag.append("block_potion")
	check(g.capacity()==126 and g.occupied()==120,"belt on departure")
	g.s.floor.resize(6)
	g.s.floor.fill("fire_potion")
	check(g.take_all() and g.occupied()==126 and not g.fits("fire_potion") and not g.act("field_store",1),"full field pack")
	check(g.restore(JSON.stringify(g.s)) and g.occupied()==126 and g.capacity()==126,"save full pack")
	check(g.act("move",1) and g.engine_request().potions.back().index==125,"native last bottle")
	var result={"key":g.s.battle_key,"win":true,"used":[125,124],"hp":42,"growth":0,"hunt":0}
	check(g.settle(result) and g.occupied()==124,"last two bottles used")
	g.s.floor=["Backflip:0","fire_potion"]
	check(g.act("take",0) and not g.act("take",0) and g.occupied()==126 and g.act("pass"),"use last two spaces")
	var old=g.s.deck[12]
	for bad in ["12/-1","-1/124","12/125","12/124/2","x/124","/124"]:
		check(not g.act("swap",bad) and g.s.deck[12]==old,"bad swap "+bad)
	check(g.act("swap","12/124") and g.s.deck[12]=="Backflip:0" and g.s.bag[124]==old,"late swap")
	check(g.occupied()==126 and g.restore(JSON.stringify(g.s)) and g.s.bag[124]==old,"save late swap")
	check(g.finish(true) and g.capacity()==120 and g.s.potions.size()==32 and g.s.bottles.count("fire_potion")==4,"belt expires and overflow banked")
	check(g.restore(JSON.stringify(g.s)) and g.s.bottles.size()==93,"overflow once")

func guest():
	g.fresh()
	g.s.xp=55
	var link=Link.new(g)
	var client={}
	g.s.bottles=["block_potion"]
	var ready={"on":true,"deck":g.s.deck,"potions":[],"relics":["potion_belt:3"],"crew":g.s.crew,"armor":0,"level":1,"xp":55}
	check(link.receive_loadout(ready.duplicate(true),client),"guest loadout")
	var host=client.player
	link.running=true
	check(host.act("launch"),"guest launch")
	link.receive_state({"s":host.s.duplicate(true)})
	host.s.cleared=1
	host.s.bag.resize(30)
	host.s.bag.fill("fire_potion")
	check(host.finish(true),"guest returns")
	for i in 2:link.receive_state({"s":host.s.duplicate(true)})
	check(g.s.lv==2 and g.s.xp==10 and g.advances==[["",1,2]],"guest xp once")
	check(g.capacity()==24 and g.occupied()==13 and g.s.bottles.size()==18 and g.s.bottles.count("fire_potion")==17,"guest overflow merged once")
	ready.xp=60
	check(not link.receive_loadout(ready,client),"invalid guest xp")

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=330
	pools()
	beasts()
	levels()
	final_caps()
	pack_growth()
	journey()
	guest()
	print("ASCENT_DONE failures=",failures)
	quit(int(failures>0))
