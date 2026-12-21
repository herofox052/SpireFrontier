extends SceneTree

const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var failures=0

func check(value,label):
	if not value:
		printerr("FAIL ",label)
		failures+=1

func _initialize():
	var g=Model.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","table")
	check(g.s.quest=="search" and not g.act("report_job","捏奥"),"automatic assignment")
	var start=g.s.duplicate(true)
	check(not g.act("lesson","铁甲战士/PommelStrike:0") and not g.act("errand","铁甲战士") and not g.act("print","PommelStrike:0"),"no shortcuts")
	check(g.act("launch") and g.objective()>=0,"launch")
	var target=g.objective()
	var old=g.s.duplicate(true)
	check(not g.act("move",target),"cannot teleport")
	check(g.act("move",2) and g.act("search_cache") and g.act("pass") and g.act("move",5) and g.s.stage=="map" and not g.act("recruit"),"no random warrior")
	g.s=old
	g.s.pos=target
	g.s.pos=g.neighbors()[0]
	check(g.act("move",target) and g.engine_request().escort and g.engine_request().encounter=="RubyRaidersNormal","mission battle")
	var fight=JSON.stringify(g.s)
	check(g.settle({"key":g.s.battle_key,"win":false,"hp":0,"growth":0,"hunt":0,"used":[]}) and g.act("camp") and g.s.quest=="search","defeat")
	check(g.restore(fight) and g.engine_request().escort,"replay")
	check(g.settle({"key":g.s.battle_key,"win":true,"hp":12,"growth":0,"hunt":0,"used":[]}),"victory")
	check(g.restore(JSON.stringify(g.s)) and g.act("pass") and g.s.stage=="rescue" and not g.act("skip"),"talk")
	check(g.restore(JSON.stringify(g.s)) and g.act("recruit") and g.s.quest=="return" and "铁甲战士" in g.s.crew and g.objective()==-1,"return")
	check(g.act("abandon") and g.act("camp") and "铁甲战士" in g.s.crew,"sent home independently")
	check(g.act("report_job","捏奥") and not g.act("report_job","捏奥") and g.s.rep["捏奥"]==10 and g.s.dust==4,"one turn-in")
	var done=g.s.duplicate(true)
	check(g.act("launch") and g.objective()==-1,"complete marker")
	var site=g.s.layout.camp[0]
	g.s.pos=site
	g.s.pos=g.neighbors()[0]
	check(g.act("move",site) and not g.engine_request().escort,"no infinite escort")
	g.s=done
	check(g.act("lesson","铁甲战士/PommelStrike:0") and g.s.stash.back()=="PommelStrike:0","lesson")
	check(not g.act("lesson","铁甲战士/Backflip:0") and not g.act("lesson","铁甲战士/PommelStrike:1"),"source and tier")
	check(not g.act("trade","铁甲战士") and not g.act("forge","vajra:1"),"locked relic")
	var signed="铁甲战士/0"
	g.s.boards["铁甲战士"]=[signed]
	check(g.act("sign",signed) and not g.act("sign",signed),"one contract")
	g.s.metal=2
	var before=g.s.duplicate(true)
	check(not g.act("turn_in",signed) and g.s==before,"insufficient inventory")
	g.s.metal=45
	g.s[g.world.materials.ore.stock]=45
	g.s.herb=45
	g.s.energy=45
	g.s.dust=45
	check(g.restore(JSON.stringify(g.s)) and g.act("turn_in",signed) and not g.act("turn_in",signed) and g.s.metal==42,"deliver once")
	g.s.rep["铁甲战士"]=g.Chronicle.XP[3]
	check(g.act("lesson","铁甲战士/PommelStrike:1") and g.act("trade","铁甲战士") and g.act("trade","铁甲战士") and g.s.relics.count("vajra:1")==2,"purchases")
	for i in [2,3]:check(not g.act("lesson","铁甲战士/PommelStrike:"+str(i)),"later chapter")
	var resident=g.s.duplicate(true)
	for name in g.Jobs.WORK:
		if name in g.Chronicle.PEOPLE:continue
		g.s=start.duplicate(true)
		if name in g.world.npc and name not in g.s.crew:g.s.crew.append(name)
		g.s.metal=45
		g.s[g.world.materials.ore.stock]=45
		g.s.herb=45
		g.s.dust=45
		check(g.act("errand",name) and g.act("deliver",name),"contract "+name)
		check(g.act("trade",name)==(g.grade(g.Jobs.WORK[name][3])<=1),"trade limit "+name)
		if name=="静默猎手":check(g.act("lesson",name+"/Backflip:0"),"hunter")
	var link=Link.new(g)
	g.s=resident
	var neow=g.s.boards["捏奥"][0]
	check(g.act("sign",neow),"personal errand")
	var other=Model.new()
	other.world=g.world
	other.cards=g.cards
	other.native_engine=true
	other.fresh()
	other.s.crew=g.s.crew.duplicate()
	other.s.quest="done"
	other.act("launch")
	link.ready=true
	link.receive_state({"s":other.s})
	check(g.s.quest=="done" and g.s.rep["铁甲战士"]==g.Chronicle.XP[3] and neow in g.s.contracts and g.objective()==-1,"guest privacy")
	resident.erase("quest")
	resident.erase("rep")
	resident.erase("tales")
	resident.erase("errands")
	check(g.restore(JSON.stringify(resident)) and g.s.quest=="return" and g.s.stash.size()==14,"legacy profile")
	print("QUEST_DONE contracts=",g.Jobs.WORK.size()," failures=",failures)
	quit(int(failures>0))
