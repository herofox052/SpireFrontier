extends SceneTree

const Model=preload("res://SpireFrontier/demo/expedition.gd")
var failures=0
func check(ok,msg):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func _initialize():
	var g=Model.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	var recipes=0
	for level in 4:
		g.s.bench[4]=level+1
		for id in g.world.materials:
			if id=="energy":continue
			var stock=g.world.materials[id].stock
			var cost={"stone":[6,5,4,3],"water":[8,7,6,5],"herb":[6,5,4,3],"ore":[4,4,3,2],"essence":[2,2,1,1],"wind":[1,1,1,1]}.get(id,[4,3,3,2])[level]
			var gain=[2,2,3,3][level] if id=="wind" else 1
			g.s[stock]=cost-1
			var prev=g.s.duplicate(true)
			check(not g.act("refine_energy",id) and g.s==prev,"no partial payment "+id)
			g.s[stock]=cost
			check(g.act("refine_energy",id) and g.s[stock]==0 and g.s.energy==prev.energy+gain and g.knows_material(id),"conversion "+id)
			recipes+=1
	for invalid in ["energy","metal","unknown","","ore/9","-1"]:
		var prev=g.s.duplicate(true)
		check(not g.act("refine_energy",invalid) and g.s==prev,"invalid "+invalid)
	var energy=g.s.energy
	check(g.restore(JSON.stringify(g.s)) and g.s.energy==energy,"energy persists")
	g.s.metal=2
	check(g.act("alchemy",0) and g.s.dust==1 and g.s.metal==0,"old extraction")
	g.fresh()
	g.s.rep[g.Chronicle.N]=230
	for i in 10:g.s.vault.append("anchor:0")
	for i in 9:check(g.act("wear",0),"camp wear")
	check(not g.act("wear",0) and g.s.relics.size()==10 and g.s.vault.size()==1,"ten cap")
	check(g.act("bless","booming_conch") and g.restore(JSON.stringify(g.s)) and g.s.relics.size()==10,"full kit round trip")
	check(g.act("launch") and g.act("move",1),"full launch")
	var battle=g.engine_request()
	check(battle.relics.size()==10 and battle.blessing=="booming_conch" and g.s.brought.size()==10,"native extra slot")
	check(not g.act("refine_energy","stone"),"no camp crafts on map")
	g.fresh()
	check(g.act("launch"),"field start")
	for i in 80:
		g.s.bag.append("bone_drum:0")
		check(g.act("field_wear",g.s.bag.size()-1),"no field slot cap")
	check(g.s.relics.size()==81 and g.restore(JSON.stringify(g.s)) and g.s.relics.size()==81,"field reload beyond 64")
	check(g.act("move",1) and g.engine_request().relics.size()==81,"full combat roster")
	var uses=[]
	uses.resize(81)
	uses.fill(0)
	uses[80]=2
	uses[10]=1
	check(not g.valid_relic_uses(uses.slice(0,80)) and g.valid_relic_uses(uses),"exact receipt length")
	check(g.settle({"key":g.s.battle_key,"win":true,"hp":45,"used":[],"hunt":0,"growth":0,"relicUses":uses}),"full receipt")
	check(g.s.relics[80]=="bone_drum:0:1" and g.s.relics[10]=="bone_drum:0:3","independent high slots")
	check(g.act("pass") and g.act("move",0) and g.act("exit") and g.act("camp"),"return to camp")
	check(g.s.relics.size()==10 and g.s.vault.size()==71 and g.s.vault[0]=="bone_drum:0:3" and g.s.vault[-1]=="bone_drum:0:1","all overflow banked in order")
	print("CAULDRON_DONE recipes=",recipes," failures=",failures)
	quit(failures)
