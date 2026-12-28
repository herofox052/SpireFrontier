extends SceneTree

const Game=preload("res://SpireFrontier/demo/expedition.gd")
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const B=C.Blueprints
var g=Game.new()
var failures=0
var checked=0

func check(ok,msg):
	if ok:return
	failures+=1
	if failures<18:printerr("FAIL ",msg)

func home(rank):
	g.fresh()
	g.s.quest="done"
	g.s.crew=C.PEOPLE.duplicate()
	for who in B.OWNERS:g.s.rep[who]=C.XP[rank]

func coverage():
	g.fresh()
	for who in B.OWNERS:check(B.offers(g,who).is_empty(),"hidden "+who)
	for rank in [0,1,13,14,27,28]:
		home(rank)
		var seen={}
		for who in B.OWNERS:
			var count=1+int(rank>=14)+int(rank>=28)
			check(B.capacity(g,who)==count,"threshold "+who)
			var rows=B.offers(g,who)
			check(rows.size()==count,"count "+who)
			for row in rows:
				check(row.map in B.maps(who) and row.owner==who,"source")
				check(row.enemy in g.world.maps[row.map].pools.normal and row.enemy in g.world.native_encounters and row.enemy in g.world.monsters,"enemy "+row.enemy)
				check(row.plan not in seen and row.plan.get_slice("/",1)==B.kind(who),"unique "+row.plan)
				seen[row.plan]=true
				g.s.map=row.map
				check(row.plan in g.plan_pool(),"regional plan "+row.plan)
	home(1)
	for who in B.OWNERS:
		for map_id in B.maps(who):
			g.s.map=map_id
			for id in g.plan_pool():
				if id.get_slice("/",1)!=B.kind(who):continue
				checked+=1
				check(id in B._pool(g,who,map_id),"plan missing "+id)
	for who in B.OWNERS:
		var rows=B.offers(g,who)
		var first=rows[0].plan
		check(B.take(g,first),"accept "+who)
		C.gain(g,who,C.XP[-1])
		check(B.offers(g,who).size()==3 and B.active(g.s,first),"grow without reroll "+who)

func contracts():
	home(28)
	check(C.contract(g,"sign",g.s.boards[C.I][0]),"ordinary")
	var regular=g.s.contracts.duplicate()
	for who in B.OWNERS:
		for row in B.offers(g,who):
			check(B.take(g,row.plan) and not B.take(g,row.plan),"sign once")
	check(g.s.blue_jobs.size()==12 and g.s.contracts==regular,"independent")
	var jobs=g.s.blue_jobs.duplicate(true)
	B.settle(g,true)
	check(g.s.blue_jobs==jobs,"preserve accepted")
	check(g.restore(JSON.stringify(g.s)) and g.s.blue_jobs==jobs,"save")
	var row=g.s.blue_jobs[0]
	check(B.cancel(g,row.plan) and not B.active(g.s,row.plan) and B.take(g,row.plan),"cancel and retake")
	g.s.map=row.map
	g.s.stage="map"
	check(not B.cancel(g,row.plan),"camp only")
	check(B.complete(g,row.plan) and not B.complete(g,row.plan),"once")
	check(B.offers(g,row.owner).size()==2,"no mid-run refill")
	g.s.plans.append(row.plan)
	B.settle(g,true)
	g.s.stage="camp"
	check(B.offers(g,row.owner).size()==3 and not B.active(g.s,row.plan),"refill")
	check(g.s.recipes.is_empty(),"no automatic study")
	check(g.s.contracts==regular,"ordinary unchanged")
	check(g.restore(JSON.stringify(g.s)),"save after refill")

func persistence():
	home(14)
	g.s.erase("blue_jobs")
	g.s.erase("blue_boards")
	check(g.restore(JSON.stringify(g.s)) and g.s.blue_jobs.is_empty(),"legacy")
	var owner=B.OWNERS[0]
	var row=B.offers(g,owner)[0]
	check(B.take(g,row.plan),"available")
	var saved=JSON.stringify(g.s)
	var d=C.pack(g.s).duplicate(true)
	check(C.load_party(g,d),"party")
	for field in ["plan","owner","map","enemy"]:
		var altered=d.duplicate(true)
		altered.blue_jobs[0][field]="invalid"
		check(not C.load_party(g,altered),"reject "+field)
	d.blue_jobs.append(row.duplicate())
	check(not C.load_party(g,d),"duplicate")
	var old=g.s.duplicate(true)
	g.s.blue_jobs=[]
	g.s.blue_boards={}
	g.s.stage="loot"
	B.sync(g,old)
	check(row not in g.s.blue_boards[owner],"guest updates local offers")
	check(g.restore(saved),"reload")
	g.s.blue_boards[owner].clear()
	check(not g.restore(JSON.stringify(g.s)),"reject unsigned")

func priority():
	home(1)
	for who in B.OWNERS:
		var all=[]
		for map_id in B.maps(who):all.append_array(B._pool(g,who,map_id))
		g.s.recipes=all.duplicate()
		var missing=g.s.recipes[0]
		g.s.recipes=g.s.recipes.filter(func(plan):return plan!=missing)
		g.s.blue_boards={}
		check(B.offers(g,who)[0].plan==missing,"prefer missing "+who)
		g.s.recipes=all
		B.settle(g,true)
		check(B.offers(g,who).size()==1,"all learned "+who)

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=363
	coverage()
	contracts()
	persistence()
	priority()
	print("BLUEPRINT_JOBS_DONE regional_plans=",checked," failures=",failures)
	quit(int(failures>0))
