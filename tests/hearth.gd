extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var g=Model.new()
var failures=0
func check(ok,label):
	if ok:return
	failures+=1
	printerr("HEARTH_FAIL ",label)

func _initialize():
	var sheet=FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	g.native_engine=true
	check(g.setup(sheet)=="","setup")
	check(g.s.deck.all(func(k):return g.has_keyword(k,g.HEARTH)) and g.at_risk()==0,"old gifts")
	g.s.deck[0]+="+"
	g.s.deck.append_array(["WanderStrike:0+","WanderStrike:0+"])
	g.s.stash=["FeralBite:0","Backflip:0"]
	check(g.grant_keyword("deck",23,g.HEARTH) and not g.grant_keyword("deck",23,g.HEARTH),"one of two identical acquired copies")
	check(not g.grant_keyword("deck",22,"other") and not g.valid_card("WanderStrike:0!hearth!hearth"),"validate")
	check(g.at_risk()==1 and g.act("launch") and g.act("field_store",0),"upgraded starter to bag")
	g.s.bag.append_array(["FeralBite:0","Backflip:0","Backflip:0+"])
	check(g.grant_keyword("bag",3,g.HEARTH) and not g.grant_keyword("bag",1,g.HEARTH),"bag grant")
	check(g.act("swap","0/4") and g.at_risk()==3,"ordinary loot in deck and normal duplicate in bag")
	check(g.restore(JSON.stringify(g.s)) and g.act("move",1),"save and resume before death")
	var request=g.engine_request()
	check(request.deck[22].hearth and not request.deck[21].hearth,"native flags")
	var loss={"key":request.key,"hp":0,"win":false,"used":[],"growth":0,"hunt":0}
	check(g.settle(loss) and not g.settle(loss),"one settlement")
	check(g.s.deck.size()==21 and g.s.deck[-1]=="WanderStrike:0!hearth~34+" and g.s.deck.all(func(k):return g.has_keyword(k,g.HEARTH)),"deck loss")
	check(g.s.stash==["FeralBite:0","Backflip:0","WanderStrike:0~i+","FeralBite:0!hearth","WanderStrike:0~i"] and g.s.bag.is_empty(),"stash and bag")
	check(g.s.report.contains("遗失 3 张") and g.act("camp") and g.act("equip_kit") and g.s.deck.has("WanderStrike:0~i+"),"kit retains upgrade")
	g.fresh()
	g.s.deck.append_array(["PommelStrike:0","FeralBite:0"])
	check(g.launch() and g.grant_keyword("deck",22,g.HEARTH) and g.act("field_store",23) and g.grant_keyword("bag",2,g.HEARTH),"enchant departure cards in either zone")
	check(g.restore(JSON.stringify(g.s)) and g.act("move",2) and g.act("search_cache") and g.act("pass") and g.act("move",0) and g.act("exit"),"extraction")
	check(g.s.stash==g.reserve_gifts()+["FeralBite:0!hearth"] and g.s.deck[-1]=="PommelStrike:0!hearth","successful return")
	check(g.act("camp") and g.act("upgrade",22) and g.s.deck[-1]=="PommelStrike:0!hearth+","upgrade bound card")
	g.fresh()
	g.s.stash=g.s.deck.duplicate()
	g.s.deck=[]
	for i in 18:g.s.deck.append("PommelStrike:0")
	check(g.launch(),"nonstarter deck")
	g.my().hp=1
	check(g.act("move",1) and g.s.stage=="battle" and g.my().hp==1,"arrival at one hp")
	check(g.finish(false) and g.s.stage=="report" and g.s.deck.is_empty(),"defeat")
	var saved=g.s.duplicate(true)
	check(g.act("camp") and g.s.deck.size()==18 and g.s.stash.size()==4 and g.restriction()=="","no minting")
	var peer=Link.new(g)
	peer.running=true
	g.s=saved.duplicate(true)
	var returned=saved.duplicate(true)
	returned.stage="camp"
	returned.stash=[]
	peer.receive_state({"s":returned})
	check(g.s.deck.size()==18 and g.s.stash.size()==4 and g.act("equip_kit") and g.s.stash.is_empty(),"private guest stash")
	g.s.deck.append("FeralBite:0")
	check(g.launch() and g.act("abandon") and g.s.deck==g.starter(),"abandonment")
	print("HEARTH_DONE failures=",failures)
	quit(1 if failures else 0)
