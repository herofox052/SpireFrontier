extends RefCounted

# Positions belong to the shared layout, whereas participation and loot belong
# to each player. A teammate completing a hunt alone cannot consume my target.
static func key(row):
	return row.plan+"@"+row.enemy

static func target(g,row):
	if row.map!=g.s.map or g.s.has("door"):return -1
	return g.s.get("layout",{}).get("blue_sites",{}).get(key(row),-1)

static func place(g):
	var jobs={}
	for member in [g]+g.fellow_refs.map(func(ref):return ref.get_ref()):
		if not member:continue
		for row in member.s.get("blue_jobs",[]):
			if row.map==g.s.map:jobs[key(row)]=row.enemy
	if not jobs:return
	var m=g.region()
	var slots=[]
	var landmarks=m.quest_sites.values()
	for i in m.nodes.size():
		if m.biomes[i]>=0 or i in m.camp or i in landmarks or m.generator.places.has(str(i)):continue
		if m.nodes[i][3] not in ["normal","plain","weak"]:continue
		if m.rings[i]<6:continue
		slots.append(i)
	# Prefer the distant third of the map, keeping natural spawn points and
	# all fixed ordinary encounters intact. Use empty wilderness for overflow.
	slots.sort_custom(func(a,b):return m.rings[a]>m.rings[b])
	var sites={}
	var names=jobs.keys()
	names.sort()
	for id in names:
		var best=-1
		var score=-1
		for i in slots:
			var fixed=m.fixed.get(str(i),"")
			if fixed!="" and fixed!=jobs[id]:continue
			var priority=mini(m.rings[i],10)*10+int(fixed!="")*7+int(m.nodes[i][3]=="normal")*3
			if priority>score:
				score=priority
				best=i
		if best<0:
			push_error("No distant blueprint target on "+m.title)
			continue
		slots.erase(best)
		sites[id]=best
		g.s.layout.nodes[best][3]="normal"
		g.s.layout.fixed[str(best)]=jobs[id]
	g.s.layout.blue_sites=sites

static func reward(g,observed):
	var s=g.s
	if observed!=null and ((s.enemy.id=="hopper" and "escaped_hopper" in observed) or (s.enemy.id=="bone_whale" and "song_escaped" in observed)):return
	for row in s.get("blue_jobs",[]):
		if s.enemy.id!=row.enemy or target(g,row)!=s.pos:continue
		if g.Chronicle.Blueprints.complete(g,row.plan):
			s.floor.push_front(row.plan)
			s.news="委托完成，请拾取「%s」蓝图并带回营地。"%g.plan_name(row.plan)
		return
