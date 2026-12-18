extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var failures=0
func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	var g=Model.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	check(g.s.stash.count("WanderStrike:0~i")==6 and g.s.stash.count("WanderDefend:0~i")==6,"six pairs")
	check(g.act("equip_kit") and g.s.deck==g.starter() and g.s.stash==g.reserve_gifts(),"keep gifts")
	g.s.bench[2]=3
	g.s.crew.append("铁匠·烬锤")
	g.s.rep["铁匠·烬锤"]=10
	for stock in g.stock_keys():g.s[stock]=100
	g.s.vault=["anchor:0","anchor:0","anchor:0"]
	check(g.act("wear",0) and g.act("wear",0) and not g.act("wear",0) and g.s.relics.count("anchor:0")==3,"three worn")
	check(g.act("forge_at","vault/0") and g.s.vault==["anchor:1"] and g.s.relics.count("anchor:0")==3,"promote only selected reserve")
	for mat in g.recipe_cost("anchor:1"):
		check(g.s[g.world.materials[mat].stock]==100-g.recipe_cost("anchor:1")[mat],"single charge")
	check(g.act("forge_at","relics/2") and g.s.relics==["anchor:0","anchor:0","anchor:1"] and g.bonus("初始格挡")==21,"promote only selected slot")
	var link=Link.new(g)
	var c={}
	var pkt={"on":true,"deck":g.s.deck,"crew":g.s.crew,"potions":g.s.potions,"relics":g.s.relics.duplicate(),"vault":[],"level":1,"armor":0}
	for i in 20:pkt.vault.append("anchor:0")
	check(link.receive_loadout(pkt,c) and c.player.bonus("初始格挡")==21 and c.player.s.vault.size()==20,"duplicate net")
	pkt.relics.append("anchor:1")
	check(not link.receive_loadout(pkt,c),"fourth camp slot denied")
	check(g.act("launch"),"launch")
	for i in 8:g.s.bag.append("anchor:0")
	for i in 7:check(g.act("field_wear",2),"wear in field "+str(i))
	check(not g.act("field_wear",2) and g.s.relics.size()==10 and g.bonus("初始格挡")==63,"field cap")
	var field=JSON.stringify(g.s)
	check(g.act("abandon") and g.s.relics==["anchor:0","anchor:0","anchor:1"] and g.s.vault==["anchor:1"],"death")
	check(g.restore(field) and g.act("move",4) and g.act("move",0) and g.act("exit"),"return")
	check(g.s.relics==["anchor:0","anchor:0","anchor:1"] and g.s.vault.count("anchor:0")==8 and g.s.vault.count("anchor:1")==1 and g.s.dust==100,"keep all copies")
	print("DUPLICATES_DONE failures=",failures)
	quit(failures)
