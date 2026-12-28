extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
const BASIC=["stone","water","ore","herb","essence","energy"]
const OROBAS="欧洛巴斯"
var failures=0

func check(ok,label):
	if not ok:
		failures+=1
		if failures<12:printerr("FAIL ",label)

func model():
	var game=Game.new()
	game.native_engine=true
	check(game.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	game.s.crew.append(OROBAS)
	game.rng.seed=812
	return game

func floor_count(g,id):
	var n=0
	for item in g.s.floor:
		if g.material_id(item)==id:
			check(g.amount(item)<=g.world.materials[id].stack,"stack "+id)
			n+=g.amount(item)
	return n

func _initialize():
	var g=model()
	var other=model()
	for pair in [[0,0],[1,1],[13,1],[14,2],[27,2],[28,3]]:
		g.s.rep[OROBAS]=g.Chronicle.XP[pair[0]]
		for id in g.world.materials:
			check(g.material_reward(id,2)==2+(0 if id in BASIC or id=="curse_power" else pair[1]),"reward "+id+" "+str(pair[0]))
		check(g.material_reward("curse_power",1)==1,"Vakuu's currency")
		g.s.floor=[]
		g.drop_material("wind",0)
		check(g.s.floor.is_empty(),"no bonus for a failed roll")
		g.drop_material("wind",4)
		check(floor_count(g,"wind")==4+pair[1],"one bonus per bundle")
	var map=g.region()
	var zone=map.cache_materials.keys()[0]
	# The same cache and kill rolls must be produced regardless of rank.
	for seed_value in 36:
		for cache in [true,false]:
			for player in [g,other]:
				player.s.floor=[]
				player.rng.seed=seed_value
				if cache:player.cache_loot(map,zone)
				else:player.trophies("grove_warden",seed_value%2==0)
			for id in BASIC+map.cache_materials[zone]+["wind","branch"]:
				var base=floor_count(other,id)
				check(floor_count(g,id)==base+(3 if base and id not in BASIC else 0),"same roll "+id)
	# An event, partial pickup, drop, re-pick and extraction apply the bonus once.
	g.s.floor=[]
	check(g.act("launch"),"launch")
	g.s.stage="event"
	var event=map.events.find_custom(func(e):return e.choices.any(func(c):return c.get("material","")=="wind" and not c.has("pay")))
	check(event>=0,"event exists")
	g.s.event_id=event
	var choices=map.events[event].choices
	var which=choices.find_custom(func(c):return c.get("material","")=="wind" and not c.has("pay"))
	var count=choices[which].count+3
	check(g.act("event",which) and floor_count(g,"wind")==count,"event")
	g.s.bag=["mat/wind/2"]
	while g.occupied()<g.capacity():g.s.bag.append("mat/stone/10")
	check(not g.act("take_all") and floor_count(g,"wind")==count,"full bag transaction")
	check(g.act("take",0) and g.carried("wind")==3 and floor_count(g,"wind")==count-1,"partial")
	g.s.bag.resize(1)
	check(g.act("unpack",0) and g.act("take_all") and g.carried("wind")==count+2,"no repeat on transfer")
	var old=g.s.wind
	check(g.act("pass") and g.finish(true) and g.s.wind==old+count+2,"no repeat on extraction")
	g.fresh()
	g.s.crew.append(OROBAS)
	g.Chronicle.gain(g,OROBAS,g.Chronicle.XP[28])
	var iron=0
	for lv in range(1,29):
		var gift=g.world.story.gifts[OROBAS][lv]
		if gift.stock=="star_iron":iron+=gift.amount+int(lv>=1)+int(lv>=14)+int(lv>=28)
	check(iron>0 and g.s[g.world.materials.star_iron.stock]==iron,"reputation gifts use the earned rank")
	other.s.floor=[]
	g.pair(other)
	other.pair(g)
	check(g.act("launch") and other.act("launch") and g.act("move",2),"shared launch")
	g.s.floor=[]
	g.drop_material("wind",2)
	check(other.act("move",2) and other.s.floor==g.s.floor and floor_count(other,"wind")==5,"shared source")
	check(other.act("search_cache") and g.act("search_cache"),"open once")
	check(other.act("take_all") and other.carried("wind")==5 and not g.s.floor,"one pile")
	check(other.act("unpack",other.s.bag.size()-1) and g.act("take_all") and g.carried("wind")+other.carried("wind")==5,"no bonus on shared transfer")
	print("OROBAS_MATERIALS_DONE failures=",failures)
	quit(int(failures>0))
