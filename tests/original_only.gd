extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
var g=Model.new()
var failures=0

func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	g.native_engine=true
	var csv=FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	check(g.setup(csv)=="","setup")
	check(g.ORIGINAL_ONLY.size()==13,"fixed card count")
	g.s.crew.append_array(["铁甲战士","静默猎手"])
	g.s.quest="done"
	g.s.rep.merge({"铁甲战士":g.Chronicle.XP[-1],"静默猎手":g.Chronicle.XP[-1]},true)
	g.s.dust=500
	g.s.energy=500
	g.s.wind=30
	var legacy=[]
	var expected=[]
	for id in g.ORIGINAL_ONLY:
		var key=id+":"+str(g.ORIGINAL_ONLY[id])
		var name="铁甲战士" if g.card(key).who=="战士" else "静默猎手"
		check(g.promoted(key)=="" and g.promoted(key+"~4+")=="","no promotion "+key)
		for grade in 4:
			var old=id+":"+str(grade)
			check(g.valid_card(old)==(old==key),"valid "+old)
			check(g.act("lesson",name+"/"+old)==(old==key and not g.requires_ally(key)),"lesson "+old)
			legacy.append(old+"!hearth~2+")
			expected.append(key+"!hearth~2+")
	g.fresh()
	g.s.stash=legacy.duplicate()
	check(g.restore(JSON.stringify(g.s)) and g.s.stash==expected,"all 52 copies")
	check(not g.fuse(["stash/0","stash/1","stash/2"]) and g.s.stash==expected,"no consumption")
	g.fresh()
	check(g.act("launch"),"launch")
	g.s.stage="loot"
	g.s.deck.append("Malaise:0!hearth~2@22+")
	g.s.departure.append("Malaise:0!hearth~2+")
	g.s.floor=["Corruption:1"]
	g.s.offers=[["Cascade:3","Mirage:2","PommelStrike:0"]]
	g.s.bag.append("Dominate:3~4+")
	for pass_num in 2:
		check(g.restore(JSON.stringify(g.s)),"field restore "+str(pass_num))
		check(g.s.deck.back()=="Malaise:2!hearth~2@22+" and g.s.departure.back()=="Malaise:2!hearth~2+","deck indices")
		check(g.s.floor==["Corruption:3"] and g.s.bag.back()=="Dominate:2~4+","loot")
		check(g.s.offers==[["Cascade:2","Mirage:1","PommelStrike:0"]],"rewards")
	var player=g.migrate_tiers({"mods":{"Malaise:0#17":3},"hand":["Malaise:0#17+"]})
	check(player=={"mods":{"Malaise:2#17":3},"hand":["Malaise:2#17+"]},"party")
	g.s.offers=[]
	g.rng.seed=119
	for i in 180:g.offer(["normal","elite","boss"][i%3])
	check(g.s.offers.size()==180,"offers")
	for offer in g.s.offers:
		check(offer.size()==3,"choice count")
		for k in offer:check(g.valid_card(k) and g.original_card_key(k)==k,"reward "+k)
	print("ORIGINAL_ONLY ",g.ORIGINAL_ONLY.size()," cards, ",legacy.size()," saves, ",g.s.offers.size()," offers, failures=",failures)
	quit(failures)
