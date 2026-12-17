extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
const Grid=preload("res://SpireFrontier/demo/pack.gd")
var failures=0
func check(ok,msg):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)

func _initialize():
	var g=Game.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	var hashes={}
	for seed_value in range(512):
		g.fresh()
		g.rng.seed=seed_value
		check(g.act("launch"),"start")
		var m=g.region()
		check(m.nodes.size()==397 and m.nodes[0].slice(1,3)==[720,405],"central start")
		check(m.nodes.filter(func(n):return n[3]=="exit").size()==9 and m.nodes.filter(func(n):return n[3]=="boss").size()==2,"special nodes")
		var adj=[]
		for j in m.nodes.size():adj.append([])
		for edge in m.edges:
			var a=edge[0]
			var b=edge[1]
			adj[a].append(b)
			adj[b].append(a)
			check(abs(g.danger(a)-g.danger(b))<=20,"smooth neighbour")
		var seen={0:true}
		var queue=[0]
		while queue.size():
			var pt=queue.pop_back()
			check(adj[pt].size()>=2,"no dead ends")
			for other in adj[pt]:
				if not seen.has(other):
					queue.append(other)
					seen[other]=true
		check(g.danger(0)==100 and g.danger(1)==100 and g.danger(8)==300,"gradient endpoints")
		check(seen.size()==397 and m.edges.size()>40,"connected")
		hashes[hash(m.edges)]=true
	check(hashes.size()==512,"different topology")
	var before=g.s.layout.duplicate(true)
	check(g.restore(JSON.stringify(g.s)) and g.s.layout==before,"persistent map")
	g.act("move",2)
	g.s.floor=["PommelStrike:2+","anchor:1","block_potion"]
	check(not g.act("stow",0),"occupied")
	check(not g.act("stow",11),"right edge")
	check(not g.act("stow",46),"bottom edge")
	check(not g.act("stow",1005),"non-rotatable")
	check(g.act("stow",5) and g.act("stow",8) and g.act("stow",46),"precise positions")
	check(g.s.slots==[0,2,5,8,46] and g.occupied()==9,"area")
	check(not g.act("pack",2002) and not g.act("pack",3010),"collide and wrap")
	check(g.act("pack",2024) and g.act("pack",1018),"relocate")
	var snapshot=g.s.duplicate(true)
	check(g.restore(JSON.stringify(snapshot)) and g.s.slots==snapshot.slots,"restore")
	check(g.act("pass") and g.act("move",3),"next battle")
	var report={"key":g.s.battle_key,"win":true,"hp":30,"growth":0,"used":[1,4],"hunt":0}
	check(g.settle(report) and g.s.slots==[0,24,8] and g.s.bag==["blood_potion","PommelStrike:2+","anchor:1"],"spent correct bottles")
	check(g.act("tidy") and Grid.valid(g,g.s.bag,g.s.slots),"repack")
	check(g.act("unpack",1) and g.occupied()==5,"unpack")
	check(g.act("drop",1) and g.s.slots.size()==1,"drop")
	g.s.floor=[]
	for i in range(28):g.s.floor.append("block_potion")
	for i in range(23):check(g.act("take",0),"fill")
	check(g.occupied()==24 and not g.act("take",0),"capacity")
	g.s.bag=["anchor:1","vajra:2","anchor:0","anchor:3","vajra:2","vajra:1","vajra:3"]
	g.s.erase("slots")
	g.s.erase("layout")
	check(g.restore(JSON.stringify(g.s)) and Grid.valid(g,g.s.bag,g.s.slots) and g.region().nodes.size()==14,"legacy migration")
	check(g.act("abandon") and g.act("camp") and g.rows()==4,"no capacity leak")
	g.fresh()
	check(g.act("pack",46) and g.act("launch") and g.s.slots[0]==46,"camp placement")
	print("FIELD_DONE seeds=",hashes.size()," failures=",failures)
	quit(1 if failures else 0)
