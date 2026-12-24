extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
var failures=0
func check(ok,msg):
	if not ok:
		failures+=1
		if failures<8:printerr("FAIL ",msg)
func _initialize():
	var g=Game.new()
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.rng.seed=19
	var key="FeralBite:0"
	check(not g.act("print",key) and not g.act("learn","FeralBite"),"no shortcuts")
	g.s.nibbit_tooth=1
	check(not g.act("learn","FeralBite") and g.s.nibbit_tooth==1,"atomic recipe")
	g.s.mawler_tooth=1
	check(g.act("learn","FeralBite") and not g.act("learn","FeralBite"),"learn once")
	check(g.s.nibbit_tooth==0 and g.s.mawler_tooth==0 and g.s.stash.count(key)==1,"pay once")
	check(g.restore(JSON.stringify(g.s)) and g.act("add",g.s.stash.find(key)) and g.act("launch"),"equip")
	var home=g.s.duplicate(true)
	for t in 4:
		var bite="FeralBite:"+str(t)
		g.s=home.duplicate(true)
		g.fight("mawler","weak")
		var stats=g.val(bite)
		check(stats.slice(0,4)==[1,t+2,2,t+2],"tier stats "+bite)
		var before=g.s.enemy.hp
		var start_block=g.my().block
		g.my().hand.push_front(g.make(g.my(),bite))
		check(g.act("play",0) and g.my().block==start_block+t+2 and before-g.s.enemy.hp==2*floori(1.5*(t+2)),"species bonus "+bite)
	for id in ["nibbit","mawler","breeze_wisp"]:
		g.s=home.duplicate(true)
		g.fight(id,"weak")
		var h=g.my()
		var e=g.s.enemy
		var old=h.block
		h.hand.push_front(g.make(h,key))
		check(g.act("play",0) and h.block==old+2 and h.energy==2,"gain block once")
		check(e.max-e.hp==(4 if id=="breeze_wisp" else 6),"species bonus")
		g.award()
		if id!="breeze_wisp":
			for trial in 30:
				if not g.s.floor.is_empty() and g.material_id(g.s.floor[0])==id+"_tooth":break
				g.loot("normal",id)
			check(g.material_id(g.s.floor[0])==id+"_tooth" and g.amount(g.s.floor[0]) in [1,2,3,4] and not g.s.offers.size(),"trophy")
			check(g.act("take",0) and g.act("pass") and g.act("abandon") and g.s[id+"_tooth"]==0,"lost on defeat")
	g.s=home.duplicate(true)
	var potions=0
	var materials={"stone":0,"water":0,"herb":0}
	for i in 3000:
		g.loot(["weak","normal"][i%2])
		var k=g.s.floor[0]
		if g.world.potions.has(k):potions+=1
		elif g.material_id(k) in materials:
			var id=g.material_id(k)
			check(g.amount(k)==(3 if id=="water" else 1),"ordinary bundle "+id)
			materials[id]+=g.amount(k)
		check(g.s.floor.size()==1 and g.s.offers.is_empty() and (g.world.potions.has(k) or g.material_id(k) in ["stone","herb","water","essence","ore","energy"]),"ordinary")
	check(abs(potions-1200)<100,"ordinary weights")
	# Per 3,000 ordinary fights that did not award a species trophy.
	check(abs(materials.stone-514)<90 and abs(materials.water-771)<170 and abs(materials.herb-257)<70,"ordinary material weights")
	print("COMMON_DROPS potions=",potions," materials=",materials)
	g.s.layout.surges[0]=45
	var hits=0
	for i in 300:
		g.loot("normal")
		check(g.s.offers.is_empty(),"no wild cards")
		if g.material_id(g.s.floor[0])=="essence":hits+=1
	check(hits>145 and hits<242,"powerful foes")
	g.s=home.duplicate(true)
	var count=0
	for i in home.layout.nodes.size():
		if home.layout.nodes[i][3]!="echo":continue
		g.s=home.duplicate(true)
		count+=1
		g.s.pos=i
		var before=g.neighbors()[0]
		g.s.pos=before
		check(g.act("move",i) and g.s.stage=="event","enter echo")
		var mentor=g.region().events[g.s.event_id].choices[0].mentor
		check(g.act("event",0) and g.restore(JSON.stringify(g.s)),"save memory")
		check(g.s.offers[0].size()==3 and g.s.offers[0].all(func(k):return g.card(k).who==mentor),"memory cards")
		check(g.act("reward",1) and not g.act("reward",1) and g.act("pass"),"take a card")
		g.s.pos=before
		check(g.act("move",i) and g.s.stage=="map","no repeat")
	check(count==6,"locations")
	print("BEAST_DONE potions=",potions,"/3000 essence=",hits,"/300 echoes=",count," failures=",failures)
	quit(int(failures>0))
