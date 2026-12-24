extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
const ANCHOR="plan/relic/anchor"
const FIRE="plan/potion/fire_potion"
var failures=0
var g=Game.new()

func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=711
	var legacy=g.s.duplicate(true)
	legacy.bench=[1,3,4,1,2]
	for field in ["plans","recipes","known_materials"]:legacy.erase(field)
	legacy.nibbit_tooth=1
	check(g.restore(JSON.stringify(legacy)) and g.s.bench==[1,3,4,1,2,1,1],"legacy levels")
	check(g.imprints()==["FeralBite"] and not g.knows_material("mawler_tooth"),"migrate known ingredients")
	g.fresh()
	check(g.imprints().is_empty(),"nothing revealed")
	check(g.act("launch") and g.act("move",2) and g.s.stage=="map" and g.at_cache(),"arrival button")
	g.s.floor=[ANCHOR,FIRE,g.stack("nibbit_tooth",1),g.stack("stone",4)]
	check(not g.act("take",0) and g.act("search_cache") and not g.act("search_cache"),"must open")
	check(g.act("take",2) and g.act("pass") and g.s.stage=="map" and g.s.floor.size()==3,"partial loot")
	var remaining=g.s.floor.duplicate()
	check(not g.act("move",777) and g.restore(JSON.stringify(g.s)) and g.act("search_cache") and g.s.floor==remaining,"saved cache")
	check(g.act("take",0) and g.act("unpack",g.s.bag.size()-1) and g.act("pass") and g.act("search_cache"),"replace")
	check(g.s.floor==[FIRE,g.stack("stone",4),ANCHOR] and g.act("take",2) and g.act("pass"),"no regeneration")
	check(g.volume(ANCHOR)==1 and not g.is_relic(ANCHOR) and not g.is_card(ANCHOR) and not g.act("study_plan",ANCHOR),"physical scroll")
	check(g.act("move",0) and g.s.floor.is_empty() and g.act("move",2) and not g.act("search_cache"),"lose leftovers permanently")
	check(g.act("move",0) and g.act("exit") and g.act("camp") and g.s.plans==[ANCHOR] and g.s.recipes.is_empty(),"no automatic study")
	check(g.restore(JSON.stringify(g.s)) and g.s.plans==[ANCHOR],"pending saved")
	g.s.plans.append(ANCHOR)
	for stock in g.stock_keys():g.s[stock]=300
	check(not g.act("forge","anchor:0") and not g.act("study_plan",FIRE),"both gates")
	check(g.act("study_plan",ANCHOR) and not g.act("study_plan",ANCHOR) and g.s.plans==[ANCHOR],"spare scroll remains")
	check(g.act("forge","anchor:0") and g.restore(JSON.stringify(g.s)) and g.s.recipes==[ANCHOR],"craft and persist")
	check(not g.act("forge","anchor:1") and not g.act("forge_at","relics/0"),"removed upgrade paths")
	check(g.act("transmute","relics/1") and g.s.relics==["anchor:0","anchor:1"],"specific copy")
	check(not g.act("transmute","relics/1") and g.act("bench",4) and g.act("transmute","relics/1"),"retort level")
	g.s.relics.append("anchor:0")
	check(g.act("smelt","anchor:0") and g.s.relics.has("anchor:1"),"forge smelt")
	check(not g.act("learn","SfGust") and g.act("bench",5) and g.act("learn","SfGust"),"imprint level")
	check(g.act("bench",6) and g.camp_repair_cost("FeralBite:2")==6 and g.repair_cost("FeralBite:2")==7,"camp discount only")
	g.s.stash=["FeralBite:2~0"]
	var stone=g.s.metal
	check(g.act("repair",100) and g.s.metal==stone-6,"repair debit")
	g.fresh()
	g.s.rep[g.Chronicle.N]=16
	g.act("launch")
	g.s.bag.append_array([FIRE,ANCHOR])
	check(g.act("secure",2) and g.restore(JSON.stringify(g.s)) and g.act("abandon"),"strongbox save")
	check(g.s.plans==[FIRE] and g.s.recipes.is_empty() and not FIRE in g.s.vault,"strongbox settlement")
	g.act("camp")
	g.s.nibbit_tooth=1
	g.s.mawler_tooth=1
	check(g.act("learn","FeralBite") and g.s.nibbit_tooth==0 and g.restore(JSON.stringify(g.s)) and g.imprints()==["FeralBite"],"spent but remembered")
	g.fresh()
	g.s.plans=[FIRE]
	g.s.recipes=[FIRE]
	g.s.known_materials=["fang"]
	var link=Link.new(g)
	link.guest=true
	link.running=true
	var peer=Game.new()
	peer.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	peer.act("launch")
	link.receive_state({"s":peer.s.duplicate(true)})
	peer.act("move",2)
	peer.s.bag.append(ANCHOR)
	peer.act("move",0)
	peer.act("exit")
	for i in 2:link.receive_state({"s":peer.s.duplicate(true)})
	check(g.s.recipes==[FIRE] and g.s.plans==[FIRE,ANCHOR] and "fang" in g.s.known_materials,"guest merge once")
	g.fresh()
	g.s.plans=[ANCHOR,ANCHOR,FIRE]
	check(not g.act("sell_plan",ANCHOR),"smith must be recruited")
	g.s.crew.append("铁匠·烬锤")
	check(g.act("sell_plan",ANCHOR) and g.s.ore==3 and g.s.energy==5,"sell relic plan")
	check(not g.act("sell_plan",ANCHOR) and not g.act("sell_plan",FIRE),"reserve last copy")
	check(g.act("study_plan",FIRE),"learn remaining")
	g.s.plans.append(FIRE)
	check(g.act("sell_plan",FIRE) and g.s.dust==4 and g.s.herb==9 and g.s.plans==[ANCHOR] and g.s.recipes==[FIRE],"sell spare potion plan")
	g.fresh()
	g.act("launch")
	for id in g.world.maps:
		check(g.world.maps[id].blueprint_percent=={"cache":10,"elite":16,"boss":30},"regional rates "+id)
	var types={}
	for kind in ["normal","cache","elite","boss"]:
		var count=0
		var potions=0
		for i in 2000:
			g.s.floor=[]
			g.roll_plan(kind)
			if not g.s.floor:continue
			count+=1
			var key=g.s.floor[0]
			if key.begins_with("plan/potion/"):potions+=1
			types[key]=true
			check(g.is_plan(key) and g.item_title(key).begins_with("蓝图") and g.describe(key).length()>4,"plan text")
		# Same 2,000 draws previously yielded 0/100/160/300 rolls on average.
		var expected={"normal":0,"cache":200,"elite":320,"boss":600}[kind]
		check(abs(count-expected)<75 and (kind!="normal" or count==0),"rate "+kind)
		if expected>0:check(potions>0 and potions<count,"both plan types "+kind)
		print("PLAN_ROLLS ",kind," relic=",count-potions," potion=",potions)
	check(types.size()==48 and types.size()==g.plan_pool().size(),"all recipes in pool")
	print("BLUEPRINTS_DONE types=",types.size()," failures=",failures)
	quit(1 if failures else 0)
