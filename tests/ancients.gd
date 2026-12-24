extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const C=preload("res://SpireFrontier/demo/chronicle.gd")
var g=Model.new()
var failures=0
func check(ok,msg):
	if ok:return
	failures+=1
	if failures<30:printerr("FAIL ",msg)

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=159
	check(C.TIDES.size()==95 and C.PATRON.size()==95,"all supported gifts")
	check(C.PATRON.values().count(C.N)==27 and C.PATRON["diamond_diadem"]=="诺奴佩普" and C.PATRON["radiant_pearl"]=="欧洛巴斯","owners")
	for id in ["cursed_pearl","lords_parasol","ectoplasm","golden_pearl","signet_ring","silken_tress","seal_of_gold"]:
		check(id not in C.TIDES,"skip economy "+id)
	check(g.world.relics.glass_eye[0]=="棱光眼" and g.world.relics.orobas_glass_eye[0]=="玻璃眼珠" and g.relic_model("orobas_glass_eye")=="glass_eye","hive identity")
	for id in C.TIDES:
		check(id not in g.world.active and id not in g.world.craft.relic and id not in g.world.journey,"separate sources "+id)
		g.fresh()
		var owner=C.PATRON[id]
		if owner!=C.N:g.s.crew.append(owner)
		g.s.rep[owner]=C.XP[-1]
		check(g.act("bless",id) and g.act("launch"),"equip "+id)
		check(g.restore(JSON.stringify(g.s)) and g.s.loan==id+":3","persist "+id)
		check(g.act("move",1) and g.in_engine(),"arrival "+id)
		var r=g.engine_request()
		check(r.blessing==id and r.deck.size()>=12 and r.deck.size()<=22,"request "+id)
		if id in g.Gifts.NATIVE:check(id in r.ancient.native,"native "+id)
		if id in g.Gifts.EXTRA:check(r.ancient.cards==g.Gifts.EXTRA[id],"cards "+id)
		if id in g.Gifts.SEALS:check(r.ancient.seals.size()==1,"seals "+id)
		if id=="claws":check(r.ancient.cards.count("Maul")==6,"claws")
		if id=="fur_coat":check(g.s.gift.marked.size()==8,"coat")
		if id=="winged_boots":check(g.s.gift.charges==3,"boots")
		if id=="alchemical_coffer":check(g.s.bag.size()==6 and g.capacity()==28,"coffer")
		if id=="looming_fruit":check(g.maxhp()==91,"max hp")
		if id=="neows_sacrifice":check("ambergris" in g.s.bag,"ambergris")
		check(g.settle({"key":r.key,"hp":35,"growth":0,"used":[],"hunt":0,"win":true}),"settle "+id)
		if id=="neows_bones":check(g.s.floor.filter(func(k):return k.get_slice(":",0) in C.TIDES).size()==2,"bones")
		if id in ["orobas_glass_eye","sea_glass"]:check(g.s.offers.size()==5,"five rewards")
		if id=="driftwood":
			g.offer("normal")
			check(g.act("reroll") and not g.act("reroll"),"one reroll")
		if id=="sozu":
			g.s.floor=["blood_potion"]
			check(not g.act("take",0),"sozu")
			g.s.floor.append(g.stack("water",2))
			check(g.take_all() and g.s.floor==["blood_potion"],"sozu leaves only potions")
		check(g.restore(JSON.stringify(g.s)),"loot save "+id)
		check(g.act("abandon") and g.act("camp") and g.s.deck.map(func(k):return k.trim_suffix("+"))==g.starter() and g.s.deck.filter(func(k):return k.ends_with("+")).size()==int(id=="paels_tooth") and not g.s.has("gift"),"revert "+id)
	g.fresh()
	var relics=0
	for id in g.world.craft.relic:
		relics+=1
		for tier in g.choices(id):
			var cost=g.recipe_cost(id+":"+str(tier))
			check("ore" in cost,"ore "+id)
			if tier==1:check(cost.values().all(func(n):return n==1),"one "+id)
			if tier==2:check(cost.values().min()>=2,"two "+id)
			if tier==3:check(cost.values().min()>=6 and cost.ore>=12,"mythic "+id)
	for id in g.world.craft.potion:
		var cost=g.recipe_cost(id)
		check(cost.get("herb",0)>0 and cost.get("water",0)>=2,"brew "+id)
	# Compare actual quantities, including searches that produce no water.
	for local in [false,true]:
		var totals={"water":0,"stone":0,"herb":0}
		var dry=0
		var searches=0
		for id in g.world.maps:
			g.s.map=id
			var map=g.world.maps[id]
			var zone=map.cache_materials.keys()[0] if local else ""
			for j in 500:
				g.s.floor=[]
				g.cache_loot(map,zone)
				searches+=1
				var before=totals.water
				for item in g.s.floor:
					var mat=g.material_id(item)
					if totals.has(mat):totals[mat]+=g.amount(item)
				if totals.water==before:dry+=1
		# Per search including misses, previously 3.50/2.55/5.64 and 1.50/0.90/2.87.
		var average={"stone":5.0,"herb":2.10,"water":4.40} if local else {"stone":2.5,"herb":0.72,"water":2.25}
		for mat in average:
			check(absf(float(totals[mat])/searches-average[mat])<0.12,"cache yield "+mat+" local="+str(local))
		check(totals.stone>totals.water and totals.water>totals.herb and dry>0,"stone first, water frequent but random")
		print("CACHE local=",local," searches=",searches," dry=",dry," materials=",totals)
	print("ANCIENTS_DONE patrons=8 gifts=",C.TIDES.size()," relics=",relics," potions=",g.world.craft.potion.size()," failures=",failures)
	quit(int(failures>0))
