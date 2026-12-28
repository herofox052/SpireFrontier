extends SceneTree

const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Records=preload("res://SpireFrontier/demo/material_records.gd")
var g=Model.new()
var failures=0
var r

func check(ok,msg):
	if not ok:
		failures+=1
		if failures<20:printerr("FAIL ",msg)

func at(id,zone):
	var names=[]
	for entry in r.rows[id].sources:
		if entry[1].ends_with("  ·  "+zone):names.append(entry[2])
	return names

func count_for(id,category,key):
	for row in r.rows[id].entries.get(category,[]):
		if row.key==key:return row.count
	return -1

func prices():
	var model_before=JSON.stringify(g.s)
	r=Records.new(g)
	check(JSON.stringify(g.s)==model_before,"index must not modify campaign")
	for tier in g.TIERS.size():
		var prefix=g.TIERS[tier]
		for id in g.world.craft.relic:
			if tier not in g.choices(id):continue
			var key=id+":"+str(tier)
			var cost=g.recipe_cost(key)
			for mat in cost:
				check(count_for(mat,prefix+"遗物"+("升阶" if tier else "打造"),key)==cost[mat],key+" recipe "+mat)
		for id in g.world.craft.potion:
			var key=id if tier==0 else id+":"+str(tier)
			if key not in g.world.potions:continue
			var cost=g.recipe_cost(key)
			for mat in cost:
				check(count_for(mat,prefix+"药水"+("升阶" if tier else "酿造"),key)==cost[mat],key+" recipe "+mat)
	for i in g.world.benches.size():
		var cost=g.bench_cost(i)
		for mat in cost:check(count_for(mat,"设施升级",str(i))==cost[mat],"level price "+mat)
	check(count_for("stone","炼金釜萃取","essence")==6-g.s.bench[4],"cauldron level")
	check(count_for("wind","炼金釜转化","energy")==g.energy_recipe("wind").cost,"energy recipe")

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	var start=Time.get_ticks_msec()
	r=Records.new(g)
	print("records ms=",Time.get_ticks_msec()-start)
	var n=0
	for id in r.rows:
		var row=r.rows[id]
		check(row.sources and row.uses and row.entries and r.locations(id),id+" empty")
		for entry in row.sources:
			var text=entry[2]
			check(text and text.length()<25 and not text.contains("\n") and not text.contains("须") and not text.contains("×") and not text.contains("组合") and not text.contains("、") and not text.contains("同场"),"source "+id+str(entry))
		for group in row.entries:
			check(row.entries[group].size()==row.uses[group].size(),group+" search entries")
			for item in row.entries[group]:
				n+=1
				check(item.count>0 or item.kind=="misc",id+" empty cost")
				match item.kind:
					"relic":check(g.valid_relic(item.key),item.key)
					"potion":check(g.world.potions.has(item.key),item.key)
					"card":check(g.cards.has(item.key),item.key)
					"bench":check(int(item.key)<g.world.benches.size(),item.key)
					"seal":check(g.world.bonds.has(item.key),item.key)
					"meal":check(item.key in g.Chronicle.RECIPES,item.key)
					"material":check(item.key in g.world.materials,item.key)
		for map_key in row.maps:
			check(r.locations(id,map_key).keys()==[g.world.maps[map_key].title],"map key "+map_key)
	check("墨影幻灵" in at("skin","墨灵沼泽"),"boss")
	check("搜刮点" in at("stone","普通区域") and "搜刮点" in at("stone","精灵之森"),"generic cache")
	check("迷航的深潜者" in at("gills","漩涡中心的遗迹") and not "杀手章鱼" in at("gills","漩涡中心的遗迹"),"diver")
	check("电击机器人" in at("coil","构造体组装区") and not "守护机器人" in at("coil","构造体组装区"),"factory")
	check("风精灵" in at("wind","精灵圣所") and "风王倒影" in at("wind","精灵圣所") and "圣所守卫" in at("wind","精灵圣所") and not "火精灵" in at("wind","精灵圣所") and not "风元素" in at("wind","精灵圣所"),"conditional wind")
	check("风精灵" not in at("branch","精灵之森"),"mixed encounter")
	check("战斗好伙伴 V3.0" in at("calibration","零号试验区"),"event only")
	check("hive_honey" in r.matching("巢穴") and "skin" in r.matching("光滑皮层 墨灵沼泽"),"unknown map/name")
	check("wind" not in r.matching("强风吹击") and "skin" not in r.matching("墨影幻灵") and "gills" not in r.matching("深潜者"),"no leak")
	g.s.known_materials=g.world.materials.keys()
	check("wind" in r.matching("强风吹击 精灵之森") and "skin" in r.matching("墨影幻灵") and "gills" in r.matching("深潜者"),"unlocked")
	check("wind" not in r.matching("强风构造体","ruins"),"map filter")
	check(at("insect_tissue","琥珀王庭").has("幼虫"),"hatchlings")
	check(at("parasite","虫蚀书库").has("寄生惧魔"),"parasite")
	for lv in [1,4]:
		g.s.bench.fill(lv)
		prices()
	check(r.rows.energy.entries["向铁甲战士学习"].any(func(item):return item.key=="PommelStrike:0" and item.count==g.Jobs.lesson_cost(g.card(item.key)).energy),"actual card costs")
	print("RECORDS_DONE materials=",r.rows.size()," entries=",n," failures=",failures)
	quit(int(failures>0))
