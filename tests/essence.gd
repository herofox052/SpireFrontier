extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
var failures=0
func check(ok,msg):
	if not ok:
		failures+=1
		if failures<15:printerr("FAIL ",msg)
func _initialize():
	var g=Game.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","source")
	g.rng.seed=44018
	var map=g.region()
	var counts=[0,0,0,0,0]
	for roll in range(1,101):
		var n=g.trophy_count(roll,false)
		counts[n]+=1
		check(g.trophy_count(roll,true)==n+1,"boss bonus")
	check(counts==[30,30,25,10,5],"all 100 outcomes")
	var types={}
	for id in map.trophies:
		check(g.world.native_encounters.has(id),"native entry "+id)
		check(map.trophies.has(id),"drop table "+id)
		var items=[]
		for mat in map.trophies[id]:
			check(g.world.materials.has(mat) and not mat in items,"each material once")
			check(ResourceLoader.exists("res://SpireFrontier/demo/art/"+g.world.materials[mat].art),"material icon")
			types[mat]=true
			items.append(mat)
	check(types.size()==24,"24 species materials")
	var histogram=[0,0,0,0,0,0]
	for i in 10000:
		g.s.floor=[]
		g.trophies("vantom",true)
		check(g.s.floor.size()==2,"both boss drops")
		for k in g.s.floor:histogram[g.amount(k)]+=1
	for j in 5:check(abs(histogram[j+1]-counts[j]*200)<240,"histogram "+str(j))
	for key in g.stock_keys():g.s[key]=100
	g.s.bench[5]=4
	for id in g.world.monster_cards:
		g.s.stash.clear()
		for i in 3:check(g.act("learn",id),"learn "+id)
		check(g.act("fuse","stash/0,stash/1,stash/2") and g.s.stash==[id+":1"],"fuse "+id)
		for t in 4:
			var k=id+":"+str(t)
			check(g.valid_card(k) and ResourceLoader.exists(g.card_art(k)) and g.describe(k).length()>3,"key "+k)
			check(g.promoted(k)==(id+":"+str(t+1) if t<3 else ""),"next "+k)
	g.s.stash=[]
	g.s.relics=[]
	g.s.potions=[]
	g.s.bench.fill(4)
	for name in g.Jobs.WORK:
		if not name in g.s.crew:g.s.crew.append(name)
		g.s.rep[name]=g.Jobs.trade_need(name)
	for cat in ["potion","relic"]:
		for id in map[cat+"s"]:
			var potion=cat=="potion"
			var op="brew" if potion else "forge"
			var grades=[0,1,2,3] if potion else g.choices(id)
			var initial=id if potion else id+":0"
			var plan="plan/"+cat+"/"+id
			g.s.plans.append(plan)
			check(not g.act(op,initial) and g.act("study_plan",plan),"manual blueprint "+id)
			check(not g.act(op,id+":"+str(grades[1])),"cannot skip original")
			for t in grades:
				var key=id+":"+str(t) if t>0 else initial
				var cost=g.recipe_cost(key)
				for mat in g.recipe_cost(initial):check(cost.has(mat),"uses original ingredients")
				var action=op
				var arg=key
				if not potion and t>0:
					var prev=g.previous_item(key)
					var zone="relics" if prev in g.s.relics else "vault"
					arg=zone+"/"+str(g.s[zone].find(prev))
					action="transmute"
					check(cost.has(g.world.craft.catalysts[id]) and not g.act("forge",key),"cauldron only "+key)
				for mat in cost:g.s[g.world.materials[mat].stock]=cost[mat]
				var last=g.world.materials[cost.keys()[-1]].stock
				g.s[last]-=1
				var before=g.s.duplicate(true)
				check(not g.act(action,arg) and g.s==before,"atomic missing material "+key)
				g.s[last]+=1
				check(g.act(action,arg),"craft "+key+" "+g.reason)
				for mat in cost:check(g.s[g.world.materials[mat].stock]==0,"paid once")
				var held=g.s.potions+g.s.bottles if potion else g.s.relics+g.s.vault
				check(key in held and not g.previous_item(key) in held,"replace previous "+key)
				if t==0 and potion:check(g.act("bottle_out",0),"reserve")
	check(g.restore(JSON.stringify(g.s)) and g.s.bottles.size()==6,"save potions")
	g.s.lv=42 # Enough slots for all six mythic potions.
	for i in 6:check(g.act("bottle_in",0),"equip")
	g.s.crew=["捏奥"]
	check(g.act("launch"),"launch")
	g.s.pos=1
	g.fight("nibbit","weak")
	var req=g.engine_request()
	check(req.potions.size()==6,"all potions")
	for item in req.potions:check(item.amount==g.world.craft.values[item.id][3],"bottle strength")
	print("ESSENCE_DONE species=",types.size()," boss rolls=",histogram," failures=",failures)
	quit(1 if failures else 0)
