extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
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
	var totals={}
	var neutral=0
	var sizes=[]
	var eligible=0
	var surging=0
	var extent=[]
	var spacing=[]

	for seed_value in range(512):
		g.fresh()
		g.rng.seed=seed_value
		check(g.act("launch"),"start")
		var m=g.region()
		check(m.nodes.size()==397 and m.nodes[0].slice(1,3)==[720,405],"central start")
		check(m.nodes.filter(func(n):return n[3]=="exit").size()==9 and m.nodes.filter(func(n):return n[3]=="boss").size()==6,"special nodes")
		check(m.nodes.filter(func(n):return n[3]=="echo").size()==6,"six echoes")
		check(m.camp.size()==3 and g.objective()==m.camp[0] and not g.objective() in g.s.charted,"hidden mission marker "+str(seed_value))
		for site in m.camp:
			check(m.nodes[site][3]=="normal" and g.encounter_pool(site)[0].ids==["ruby_raiders"] and g.surge(site)==0,"camp pool")
			if site!=m.camp[0]:check(m.edges.has([mini(site,m.camp[0]),maxi(site,m.camp[0])]),"connected camp")
		var clusters={}
		var sites=[]
		var roles={}
		extent.append(m.rings.max())
		for i in m.nodes.size():
			var kind=m.nodes[i][3]
			var r=m.rings[i]
			if kind=="boss" and m.biomes[i]>=0:
				var z=m.biomes[i]
				var area=m.generator.biomes[z]
				check(m.nodes[i][0]==area.site and g.encounter_pool(i)[0].ids==area.boss and area.boss==[["vantom","ceremonial_beast","kin_priest","grove_warden","sylph_crown","scorpion_regent"][z]],"biome boss")
				sites.append(z)
			check(g.base_danger(i)==clampi(100+10*(r-1),100,200) and g.danger(i)<=200,"bounded gradient")
			if kind in g.BATTLES:
				var groups=g.encounter_pool(i)
				var zone=m.biomes[i]
				var local=m.generator.biomes[zone] if zone>=0 else m.pools
				var allowed=local[kind].duplicate()
				if kind=="normal":allowed.append_array(local.weak)
				if i in m.camp:allowed=["ruby_raiders"]
				var rates=g.encounter_rates(groups)
				var chance=0.
				for id in rates:
					chance+=rates[id]
					check(id in allowed and not g.world.reserved_encounters.has(id),"out-of-region enemy "+id)
				check(is_equal_approx(chance,100.),"odds sum")
				if kind=="normal" and not g.fixed_encounter(i):
					var expected=maxi(clampi((7-r)*14,0,84),[0,20,40,60,75,80,80][m.fringe[i]])
					check(groups[0].weight==100-expected,"distance and exposure weights")
			var possible=r>=2 and r<=8 and kind in ["weak","normal","elite"] and not m.generator.places.has(str(i))
			if possible:eligible+=1
			if g.surge(i)>0:
				surging+=1
				check(possible and g.surge(i)>=20 and g.surge(i)<=38 and g.danger(i)<=200,"surge bounds")
		sites.sort()
		check(sites==[0,1,2,3,4,5],"one boss per biome")

		neutral+=m.biomes.count(-1)
		check(m.biomes[0]==-1 and m.biomes.count(-1)>=247,"ordinary forest majority")
		for i in m.nodes.size():
			var kind=m.nodes[i][3]
			totals[kind]=totals.get(kind,0)+1
			var zone=m.biomes[i]
			if zone<0:continue
			if zone not in clusters:
				clusters[zone]={}
				roles[zone]=[]
			roles[zone].append(kind)
			clusters[zone][g.Route.cell(m,i)]=true
		check(clusters.size()==6,"six patches")
		for kinds in roles.values():
			check("weak" in kinds and "normal" in kinds and "elite" in kinds and kinds.count("boss")==1 and "event" in kinds and "cache" in kinds,"each patch has all four tiers, caches and events")
		for cluster in clusters.values():
			sizes.append(cluster.size())
			check(cluster.size()>=20 and cluster.size()<=25,"bounded patch")
			var todo=[cluster.keys()[0]]
			while todo.size():
				var cell=todo.pop_back()
				cluster.erase(cell)
				for d in g.Route.DIR:
					if cluster.has(cell+d):
						todo.append(cell+d)
						cluster.erase(cell+d)
			check(cluster.is_empty(),"contiguous patch")
		var lit=g.Route.sight(m,0)
		check(lit.size()==19 and not lit.has(8) and not lit.has(12) and g.neighbors().all(func(j):return lit.has(j)),"sight radius")
		check(not g.s.has("encounters") and not g.s.has("slots"),"no pre-roll or grid")
		var adj=[]
		for j in m.nodes.size():adj.append([])
		for edge in m.edges:
			var a=edge[0]
			var b=edge[1]
			var dx=m.nodes[b][1]-m.nodes[a][1]
			var dy=m.nodes[b][2]-m.nodes[a][2]
			check(Vector2(dx,dy).length()>54,"distinct adjacent nodes")
			check(g.Route.distance(g.Route.cell(m,b)-g.Route.cell(m,a))==1,"short edges")
			spacing.append(roundi(Vector2(dx,dy).length()))
			adj[a].append(b)
			adj[b].append(a)
			check(abs(g.base_danger(a)-g.base_danger(b))<=10,"smooth neighbour")
		var seen={0:true}
		var queue=[0]
		while queue.size():
			var pt=queue.pop_back()
			check(adj[pt].size()>=2,"no dead ends")
			for other in adj[pt]:
				if not seen.has(other):
					queue.append(other)
					seen[other]=true
		check(g.danger(0)==100 and g.danger(1)==100 and m.rings.max()>=11 and g.danger(m.rings.find(m.rings.max()))==200,"gradient endpoints")
		check(seen.size()==397 and m.edges.size()>40,"connected")
		hashes[hash(m.edges)]=true
	print("SHAPE span=",extent.min(),"-",extent.max()," length=",spacing.min(),"-",spacing.max()," boosts=",surging,"/",eligible)
	check(absf(float(surging)/eligible-.05)<.01 and extent.max()>extent.min(),"irregular maps and rare surges")
	var count=397.*hashes.size()
	var battles=totals.weak+totals.normal+totals.elite+totals.boss
	check(battles/count<.34 and totals.plain/count>.24 and totals.event/count>.078 and totals.event/count<.11 and totals.cache/count>.19,"node mix")
	print("MIX neutral=",neutral/count," patches=",sizes.min(),"-",sizes.max()," battles=",battles/count," events=",totals.event/count," plain=",totals.plain/count," cache=",totals.cache/count)
	check(hashes.size()==512,"different topology")
	var before=g.s.layout.duplicate(true)
	check(g.restore(JSON.stringify(g.s)) and g.s.layout==before,"persistent map")
	g.act("move",2)
	g.act("search_cache")
	g.s.floor=["PommelStrike:2+","anchor:1","block_potion"]
	check(not g.act("stow",0) and not g.act("tidy") and not g.act("pack",46),"old operations removed")
	check(g.act("take_all") and g.occupied()==9,"bulk pickup")
	var snapshot=g.s.duplicate(true)
	snapshot.slots=[0,2,5,8,46]
	snapshot.claimed=[1,2,3]
	snapshot.encounters={"3":"mawler"}
	check(g.restore(JSON.stringify(snapshot)) and g.s.bag==snapshot.bag and g.s.claimed==[2] and not g.s.has("slots"),"old save migration")
	check(g.act("pass") and g.act("move",3),"next battle")
	var req=g.engine_request()
	check(g.restore(JSON.stringify(g.s)) and g.engine_request()==req,"no reroll on retry")
	var report={"key":g.s.battle_key,"win":true,"hp":30,"growth":0,"used":[1,4],"hunt":0}
	check(g.settle(report) and g.s.bag==["blood_potion","PommelStrike:2+","anchor:1"],"spent correct bottles")
	check(g.act("unpack",1) and g.occupied()==5,"put down")
	check(g.act("drop",1) and g.occupied()==1,"drop")
	g.s.floor=[]
	for i in 21:g.s.floor.append("block_potion")
	check(g.act("take_all") and g.occupied()==22,"22 used")
	g.s.floor=["PommelStrike:0","anchor:2"]
	check(not g.act("take_all") and not g.act("take",1) and g.s.floor.size()==2,"atomic reject")
	check(g.act("take",0) and g.occupied()==24,"any two free capacity")
	g.s.offers=[["Backflip:0","Backflip:1","Backflip:2"]]
	check(g.act("reward",0) and g.s.floor.back()=="Backflip:0" and g.occupied()==24,"full bag preserves reward")
	g.s.bag=["anchor:1","vajra:2","anchor:0","anchor:3","vajra:2","anchor:3","vajra:1"]
	g.s.erase("layout")
	check(g.restore(JSON.stringify(g.s)) and g.occupied()==28 and g.region().nodes.size()==14 and not g.act("take",0),"legacy overflow")
	check(g.act("abandon") and g.act("camp") and g.capacity()==24,"no capacity leak")
	g.fresh()
	g.s.lv=3
	check(g.capacity()==30,"level bonus")
	g.s.crew.append("储君")
	check(g.capacity()==36,"recruit bonus")
	print("FIELD_DONE seeds=",hashes.size()," failures=",failures)
	quit(1 if failures else 0)
