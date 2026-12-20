extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var failures=0
var g=Model.new()

func check(ok,label):
	if not ok:
		failures+=1
		if failures<16:printerr("FAIL ",label)

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	check(g.s.crew==["捏奥"] and g.s.quest=="search" and g.s.relics.size()==1 and g.s.energy==3,"new profile")
	check(not g.act("seek","静默猎手") and not g.act("trade","瓦库"),"opening gate")
	g.s.crew.append("铁甲战士")
	g.s.quest="done"
	var home=g.s.duplicate(true)
	for name in g.Jobs.INVITES:
		check(not g.act("seek",name) and not g.act("invite",name),"no bypass "+name)
		var k=g.Chronicle.N if name==g.Chronicle.H else "寻·"+name
		var meta=g.world.story.meta[k]
		var ok=meta.requires=="" or meta.requires in g.s.crew
		check(g.act("begin_story",k)==ok,"gates "+name)
		if not ok:continue
		g.s.map=g.Chronicle.story(g,k).map
		check(g.act("launch"),"depart "+name)
		var target=g.Chronicle.target(g,k)
		check(target>0 and g.restore(JSON.stringify(g.s)) and target==g.Chronicle.target(g,k),"persistence "+name)
		g.s.pos=target
		check(g.act("inspect_site",g.Chronicle.LINES.find(k)),"search "+name)
		check(g.act("abandon") and g.act("camp") and g.s.found.is_empty() and k in g.s.taking,"failed return")
		g.s=home.duplicate(true)
	g.s=home.duplicate(true)
	g.s.crew.append("静默猎手")
	for who in g.Jobs.MENTORS:
		if who=="观者" and not g.watcher:continue
		var data=[]
		for reputation in [0,16,32,80]:
			var eligible=g.cards.values().filter(func(c):return c.who==g.Jobs.MENTORS[who] and c.tier==0 and g.Jobs.need(c)<=reputation)
			data.append(eligible.size())
		check(data[0]>0 and data[0]<=12 and data[0]<data[3],"limited lessons "+who)
	g.s.dust=40
	g.s.energy=40
	check(not g.act("lesson","铁甲战士/Whirlwind:0"),"unearned")
	check(g.act("lesson","铁甲战士/PommelStrike:0") and g.s.dust==39 and g.s.energy==39 and g.s.metal==home.metal and g.s.herb==home.herb,"fees")
	g.s.rep["铁甲战士"]=g.Chronicle.XP[-1]
	var snap=g.s.duplicate(true)
	check(not g.act("lesson","铁甲战士/Whirlwind:2") and g.s==snap,"missing wind")
	g.s.wind=1
	check(g.act("lesson","铁甲战士/Whirlwind:2") and g.s.wind==0,"legendary instruction")
	for b in 5:
		g.s=home.duplicate(true)
		check(not g.act("bench",b),"not free")
		for i in 3:
			var cost=g.bench_cost(b)
			check(cost.stone>=20 and cost.ore>=10 and cost.size()==3,"bench price")
			for id in cost:g.s[g.world.materials[id].stock]=cost[id]
			check(g.act("bench",b) and g.s.metal==0 and g.s.ore==0,"bench payment")
		check(not g.act("bench",b),"max bench")
	g.s=home.duplicate(true)
	g.s.stash=["PommelStrike:2!hearth~2+","PommelStrike:2","PommelStrike:2+","PommelStrike:0","Headbutt:2"]
	snap=g.s.duplicate(true)
	for invalid in ["stash/0,stash/1,stash/1","stash/0,stash/1,stash/3","stash/0,stash/1,stash/4","stash/0,stash/1,stash/99","stash/0,stash/1"]:
		check(not g.act("fuse",invalid) and g.s==snap,"reject "+invalid)
	check(g.act("fuse","stash/0,stash/1,stash/2") and g.s.stash[0]=="PommelStrike:3!hearth~2+" and g.restore(JSON.stringify(g.s)),"fusion preserves")
	check(g.promoted(g.s.stash[0])=="" and g.promoted("FeralBite:0")=="FeralBite:1" and g.promoted("FeralBite:3")=="","no fourth tier")
	g.s.stash.append("CrushingSweep:2+")
	check(g.act("fuse","deck/20,stash/3,deck/21") and g.s.deck[20]=="CrushingSweep:3~i" and g.valid_card(g.s.deck[20]),"cross inventory")
	check(g.act("equip_kit") and g.s.deck.size()==21 and g.s.deck.has("CrushingSweep:3~i"),"no regenerated copies")
	check(g.act("fuse","deck/0,deck/1,deck/2") and g.s.deck.size()==19,"starter fusion")
	check(not g.act("fuse","deck/1,deck/2,deck/3"),"preserve total starter supply")
	g.s.stash.append("WanderDefend:0~i")
	check(g.act("fuse","deck/1,deck/2,deck/3") and g.s.deck.size()==17 and not g.act("launch"),"camp fusion below departure minimum")
	g.s.stash.append_array(["PommelStrike:0","PommelStrike:0","PommelStrike:0"])
	check(g.act("fuse","stash/4,stash/5,stash/6") and g.s.deck.size()==17,"stash fusion with short deck")
	check(g.act("add",3) and g.act("launch"),"refill to depart")
	check(g.act("move",1) and g.engine_request().deck.any(func(c):return c.tier==3 and c.hearth),"equipment")
	g.s=home.duplicate(true)
	for k in ["vajra:1","lantern:0","oddly_smooth_stone:1"]:g.equip(k)
	check(g.s.vault.is_empty() and g.s.relics.size()==4 and g.act("stow",3),"four slots in camp")
	check(g.act("stow",1) and g.act("wear",0) and g.bonus("敏捷")==2 and g.bonus("力量")==1,"active only")
	check(g.act("bottle_out",0) and g.act("bottle_in",0) and g.act("bottle_out",0),"store potions")
	var link=Link.new(g)
	check(g.act("begin_story",g.Chronicle.N),"remote quest")
	var d={"on":true,"quest":"done","chronicle":g.Chronicle.pack(g.s),"invite":"","clue":false,"level":1,"armor":0,"crew":g.s.crew,"deck":g.s.deck,"relics":g.s.relics,"vault":g.s.vault,"potions":g.s.potions}
	link.peers[1]=link.connection(1,"mock","mock","")
	var short_loadout=d.duplicate(true)
	short_loadout.deck.resize(17)
	check(not link.receive_loadout(short_loadout,link.peers[1]) and not link.peers[1].ready,"host rejects short guest loadout")
	check(link.receive_loadout(d,link.peers[1]),"loadout")
	var other=link.remote
	check(other.act("launch") and other.Chronicle.target(other,other.Chronicle.N)>0,"remote clue")
	link.ready=true
	link.receive_state({"s":other.s.duplicate(true)})
	check(g.s.bottles.size()==1 and g.s.vault==["vajra:1"] and g.Chronicle.N in g.s.taking,"remote reserve")
	check(g.act("move",1) and g.engine_request().relics.size()==3 and g.engine_request().potions.size()==1 and not g.act("wear",0),"only equipped")
	g.loot("boss","sylph_crown")
	check(g.s.floor.any(func(k):return g.material_id(k)=="wind" and g.amount(k) in [1,2,3,4,5]),"core drop")
	print("PROGRESSION_DONE invitations=",g.Jobs.INVITES.size()," failures=",failures)
	quit(int(failures>0))
