extends SceneTree

# Standalone expedition simulator. Engine probes cover the native combat path.
const Expedition=preload("res://SpireFrontier/demo/expedition.gd")
const IMBUES={
	"SfImbue":"wind","SfPoisonImbue":"poison","SfWaterImbue":"water","SfDarkImbue":"dark",
	"SfDoomImbue":"doom","SfLightImbue":"light","SfStardustImbue":"dust","SfEarthImbue":"earth",
	"SfFireImbue":"fire","SfIceImbue":"ice","SfVoltImbue":"volt"
}
var g=Expedition.new()
var failures=0
var checks=0
var field

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		if failures<20:printerr("IMBUE_FAIL ",label)

func begin_battle():
	g.s=field.duplicate(true)
	g.fight("oak_walker","normal")
	g.s.enemy.hp=500
	g.s.enemy.max=500
	return g.s.enemy

func play(key):
	var h=g.my()
	var instance=g.make(h,key)
	h.hand=[instance]
	h.energy=3
	check(g.play(0,0),"play "+key)
	return instance

func wind_hits():
	# A tree's opening block shows exactly when the enemy's temporary Dexterity expires.
	var e=begin_battle()
	var base=g.current_move().block
	play("SfSickle:0")
	check(e.get("wind",0)==1,"one wind hit")
	g.enemy_turn()
	check(e.block==base-1 and e.get("wind",0)==0,"temporary penalty on next guard")
	e.turn=1
	g.enemy_turn()
	check(e.block==base,"penalty expires after one turn")
	for key in ["SfGust:0","SfShearWake:0"]:
		var damage=g.val(key)[1]
		var hits=g.val(key)[2]
		for block in range(damage*hits+1):
			e=begin_battle()
			e.block=block
			play(key)
			var expected=hits-floori(block/float(damage))
			check(e.get("wind",0)==expected,"%s wind after %d block"%[key,block])
			if key=="SfShearWake:0":
				check(e.get("wet",0)==expected,"dual wind and water after "+str(block))
			check(500-e.hp==damage*hits-block,key+" net damage")

func learn(id,spec):
	g.fresh()
	g.s.stash=[]
	g.s.known_materials=[]
	var recipe=spec.recipe
	check(not recipe.is_empty() and g.imprint_level(id)==3,id+" level 3 imprint")
	if recipe.is_empty():return
	for mat in recipe:
		check(mat in g.world.materials and recipe[mat]>0,id+" valid material "+mat)
		if mat not in g.world.materials:return
		g.s[g.world.materials[mat].stock]=0
	check(id not in g.imprints(),id+" undiscovered")
	var first=g.world.materials[recipe.keys()[0]].stock
	g.s[first]=1
	check(id in g.imprints(),id+" visible after first ingredient")
	for mat in recipe:g.s[g.world.materials[mat].stock]=3*recipe[mat]
	g.s.bench[5]=2
	check(not g.can_learn(id) and not g.act("learn",id),id+" locked at level 2")
	g.s.bench[5]=3
	for i in 3:check(g.can_learn(id) and g.act("learn",id),id+" learn")
	for mat in recipe:check(g.s[g.world.materials[mat].stock]==0,id+" ingredient paid "+mat)
	check(id in g.imprints() and not g.act("learn",id),id+" known but out of materials")
	check(g.s.stash==[id+":0",id+":0",id+":0"],id+" stored as common")
	check(g.act("fuse","stash/0,stash/1,stash/2") and g.s.stash==[id+":1"],id+" fusion")

func variations(id,spec):
	check(spec.element==IMBUES[id] and spec.kind=="技能" and spec.name.ends_with("附魔"),id+" identity")
	for tier in 4:
		var key=id+":"+str(tier)
		var n=tier+1
		check(g.valid_card(key),key+" valid")
		if not g.valid_card(key):continue
		check(g.promoted(key)==(id+":"+str(n) if tier<3 else ""),key+" promotion")
		check(g.fee_text(key)=="2" and "消耗" in g.tags(key) and g.val(key)[14]==n,key+" stats")
		check(ResourceLoader.exists(g.card_art(key)),key+" art")
		var description=g.describe(key)
		check("\\n" not in description and "{" not in description and str(n) in description and "消耗" in description and spec.name in description,key+" preview "+description)
		var e=begin_battle()
		var h=g.my()
		var used=play(key)
		check(h.energy==1 and used in h.spent and used not in h.trash and used not in h.hand,key+" pays and exhausts")
		check(g.power(h,spec.name)==n and e.hp==500,key+" applies stacks")
		if id=="SfImbue":g.buff(h,"风鸣",2)
		e.block=12
		g.strike(h,4,3)
		check(e.hp==500 and e.block==0 and e.get("wind",0)==0 and h.block==0,key+" blocked hits have no bonus")
		g.strike(h,4,3)
		# A second non-lightning strike discharges the first shock stack once.
		var pulse=2 if id=="SfVoltImbue" else 0
		check(e.hp==500-3*(4+n)-pulse,key+" three separate bonus hits")
		if id=="SfImbue":check(e.get("wind",0)==3 and h.block==6,key+" each wind bonus triggers wind chime and lowers Dexterity")

func together():
	var e=begin_battle()
	for id in IMBUES:play(id+":0")
	play("SfImbue:1")
	check(g.power(g.my(),"风附魔")==3,"same element stacks")
	e.block=5
	g.strike(g.my(),4,3)
	# One blocked, one partially blocked, one full hit. Bonus damage cannot itself proc imbues.
	check(500-e.hp==7+2*(IMBUES.size()+2)+2,"all elements stack without recursion")
	check(e.get("wind",0)==2,"wind stack determines damage, not trigger count")
	for tag in ["poison","wet","blind","doom","overflow","dust","burden","scorch","rime","shock"]:
		check(e.get(tag,0)==2,"two penetrating elemental hits: "+tag)

func _initialize():
	if g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))!="":
		printerr("IMBUE_FAIL setup")
		quit(1)
		return
	g.rng.seed=372
	g.s.relics=[]
	check(g.act("launch"),"launch")
	field=g.s.duplicate(true)
	wind_hits()
	var ready=true
	for id in IMBUES:
		if id not in g.world.monster_cards:
			check(false,"missing "+id)
			ready=false
			continue
		var spec=g.world.monster_cards[id]
		learn(id,spec)
		variations(id,spec)
	if ready:together()
	print("IMBUES_DONE checks=",checks," failures=",failures)
	quit(1 if failures else 0)
