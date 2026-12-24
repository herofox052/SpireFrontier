extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
var g=Game.new()
var failures=0
func check(ok,msg):
	if not ok:
		failures+=1
		if failures<12:printerr("FAIL ",msg)
func settle(win):
	return g.settle({"key":g.s.battle_key,"hp":38 if win else 0,"win":win,"growth":0,"used":[],"hunt":0})
func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","csv")
	check(g.s.deck.count("WanderStrike:0~i")==9 and g.s.deck.count("WanderDefend:0~i")==9 and g.s.deck.size()==22 and g.s.stash==g.reserve_gifts(),"kit")
	for t in 4:
		var a=g.val("WayfarerElixir:"+str(t))
		var b=g.val("CrushingSweep:"+str(t))
		check(a[0]==0 and a[11]==[1,1,2,2][t] and a[10]==[1,2,2,3][t] and b[0]==1 and b[1]==5+t,"new stats")
		var ap=g.val("WayfarerElixir:"+str(t)+"+")
		check(ap[11]==a[11]+1 and ap[10]==a[10] and g.val("CrushingSweep:"+str(t)+"+")[1]==b[1]+2+t,"upgrade "+str(t))
		for suffix in ["","+"]:
			var bonus=2*t+(3 if suffix=="+" else 0)
			for id in ["WanderStrike","StrikeIronclad","StrikeSilent"]:
				var key=id+":"+str(t)+suffix
				var expected=6+bonus if id=="WanderStrike" else 6+t+(3 if suffix=="+" else 0)
				check(g.val(key)[1]==expected,"damage "+key)
			for id in ["WanderDefend","DefendIronclad","DefendSilent"]:
				var key=id+":"+str(t)+suffix
				var expected=5+bonus
				if id=="DefendSilent":expected=5+t+(3 if suffix=="+" else 0)
				if id=="DefendIronclad":expected=([8,10,12,15] if suffix=="+" else [5,7,9,11])[t]
				check(g.val(key)[3]==expected,"block "+key)
	g.s.stash=[]
	g.s.erase("kit_version")
	g.s.erase("kit")
	g.s.deck=Game.LEGACY.duplicate()
	check(g.restore(JSON.stringify(g.s)) and g.s.deck==g.starter() and g.s.stash.size()==10,"legacy")
	g.s.erase("kit_version")
	g.s.erase("kit")
	g.s.deck[2]="Backflip:0+"
	check(g.restore(JSON.stringify(g.s)) and g.s.deck[2]=="Backflip:0+" and g.s.stash.size()==11,"custom")
	check(g.restore(JSON.stringify(g.s)) and g.s.stash.size()==11,"idempotent")
	check(g.act("equip_kit") and g.s.deck==g.starter() and "Backflip:0+" in g.s.stash and g.s.stash.size()==11,"one click starter")
	check(g.act("equip_kit") and g.s.stash.size()==11,"no duplication")
	g.fresh()
	g.s.stash=[]
	g.s.deck[2]="PommelStrike:0~1+"
	g.s.deck[3]="PommelStrike:0+"
	check(g.grant_keyword("deck",2,g.HEARTH) and g.grant_keyword("deck",3,g.HEARTH),"protect two upgraded copies")
	check(g.act("launch") and g.act("move",1) and not g.act("field_store",0),"locked")
	check(settle(true) and g.uses(g.s.deck[2])==0 and g.uses(g.s.deck[3])==34 and g.uses(g.s.deck[0])==-1,"per-copy wear")
	check(g.act("pass") and g.act("field_store",2) and not g.act("drop",2),"protect departure cards")
	check(g.act("field_add",2) and g.act("move",3),"add on route")
	check(g.engine_request().deck[21].broken and g.engine_request().percent==110,"disabled and scale")
	check(g.restore(JSON.stringify(g.s)) and settle(false),"loss save")
	check(g.s.deck[21]=="PommelStrike:0!hearth~0+" and g.s.deck[2]=="PommelStrike:0!hearth~33+","recovery")
	check(g.act("camp") and not g.act("repair",0) and g.act("repair",21) and g.s.metal==5 and g.s.deck[21]=="PommelStrike:0!hearth+","repair")
	check(g.act("store",2) and g.act("repair",100) and not g.act("repair",100),"stash")
	g.fresh()
	# Level one allows one mythic. Fill that slot before testing rollback.
	g.s.deck[5]="WanderStrike:3~i"
	check(g.act("launch"),"launch with one mythic")
	g.act("move",2)
	g.act("search_cache")
	g.s.floor=["Backflip:0","Backflip:3"]
	check(g.act("take",0) and g.act("take",0) and g.act("pass"),"field loot")
	var snapshot=g.s.duplicate(true)
	check(not g.act("swap","1/3") and g.s==snapshot,"rarity rollback")
	check(g.act("swap","1/2") and g.s.deck[1]=="Backflip:0" and g.uses(g.s.bag[2])==-1,"swap")
	check(g.act("move",0) and g.act("exit") and "Backflip:0" in g.s.deck and "WanderStrike:0~i" in g.s.stash,"keep swap")
	g.fresh()
	g.rng.seed=2751
	g.act("launch")
	var counts=[0,0,0]
	for i in 500:
		g.s.bag=[]
		g.loot(["weak","normal","elite","boss"][i%4])
		var plans=g.s.floor.filter(g.is_plan)
		check(plans.size()<=int(i%4>=2),"only strong foes drop a plan")
		check(g.s.offers.size()+g.s.floor.size()-plans.size()==1 and not g.s.has("goods"),"single regular reward")
		if g.s.offers.size():
			counts[0]+=1
			var choices=g.s.offers[0]
			check(choices.size()==3 and g.cname(choices[0])!=g.cname(choices[1]) and g.cname(choices[1])!=g.cname(choices[2]) and g.cname(choices[0])!=g.cname(choices[2]),"three distinct")
			check(not g.act("reward",9) and g.act("reward",1) and not g.act("reward",0) and g.s.floor.is_empty() and g.s.bag==[choices[1]],"one choice")
		elif g.world.potions.has(g.s.floor[0]):counts[1]+=1
		else:counts[2]+=1
	check(counts[0]==0 and counts[1]>30 and counts[2]>30,"distribution")
	g.s.floor=[]
	g.offer("normal")
	check(g.s.offers[0].size()==3 and g.act("reward",0),"bonus from a card effect")
	var tiers=[0,0,0,0]
	for i in 100000:tiers[g.card_tier("normal")]+=1
	check(tiers[3]>50 and tiers[3]<150,"mythic")
	print("WAYFARER_DONE rewards=",counts," tiers=",tiers," failures=",failures)
	quit(1 if failures else 0)
