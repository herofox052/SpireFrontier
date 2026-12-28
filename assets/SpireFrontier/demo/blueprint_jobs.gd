extends RefCounted

# Plans are physical scrolls. Keep the offer, accepted hunt and learned recipe
# separate: a victory earns a drop even if the player later leaves it behind.
const OWNERS=["诺奴佩普","欧洛巴斯","佩尔","特兹卡塔拉"]
const FIRST=["overgrowth","underdocks","wastes","hive"]
const SECOND=["astral","dune","factory","ruins"]
const UPGRADES=[14,28]

static func maps(owner):
	if owner not in OWNERS:return []
	return FIRST if owner in [OWNERS[0],OWNERS[2]] else SECOND

static func kind(owner):
	if owner not in OWNERS:return ""
	return "relic" if owner in [OWNERS[0],OWNERS[1]] else "potion"

static func capacity(g,owner,state=null):
	if owner not in OWNERS:return 0
	var rank=g.Chronicle.level(g.s if state==null else state,owner)
	return 1+int(rank>=UPGRADES[0])+int(rank>=UPGRADES[1])

static func active(s,plan):
	return s.get("blue_jobs",[]).any(func(row):return row.plan==plan)

static func _pool(g,owner,map_id):
	var region=g.world.maps[map_id]
	var type=kind(owner)
	var ids=region[type+"s"]+(region.extra_plans if type=="relic" else [])
	var pool=[]
	for id in ids:
		var key="plan/"+type+"/"+id
		if g.is_plan(key) and key not in pool:pool.append(key)
	return pool

static func _draw(g,owner,refresh=false):
	var s=g.s
	if owner not in OWNERS or owner not in s.crew:return []
	var board=s.blue_boards.get(owner,[])
	var slots=capacity(g,owner)
	if not refresh and board.size()>=slots:return board
	var previous=board.map(func(row):return row.plan)
	if refresh:
		board=s.blue_jobs.filter(func(row):return row.owner==owner)
	s.blue_boards[owner]=board
	# Shared potion pools can overlap across the two patrons. A plan key must
	# identify exactly one offer, including during refresh with accepted jobs.
	var used={}
	for rows in s.blue_boards.values():
		for row in rows:used[row.plan]=true
	var candidates=[]
	for map_id in maps(owner):
		for plan in _pool(g,owner,map_id):
			if not used.has(plan):candidates.append({"map":map_id,"plan":plan})
	while board.size()<slots and candidates:
		var best=[]
		var score=-1
		for pick in candidates:
			var priority=0 if pick.plan in s.recipes else (4 if pick.plan in s.plans else 8)
			if pick.plan not in previous:priority+=2
			if not board.any(func(row):return row.map==pick.map):priority+=1
			if priority>score:
				best.clear()
				score=priority
			if priority==score:best.append(pick)
		var chosen=g.random_item(best)
		var enemies=g.world.maps[chosen.map].pools.normal
		var unused=enemies.filter(func(id):return not board.any(func(row):return row.enemy==id))
		var enemy=g.random_item(unused if unused else enemies)
		board.append({"owner":owner,"map":chosen.map,"plan":chosen.plan,"enemy":enemy})
		candidates=candidates.filter(func(pick):return pick.plan!=chosen.plan)
	return board

static func offers(g,owner):
	if owner not in OWNERS or owner not in g.s.crew:return []
	if g.s.stage=="camp":return _draw(g,owner)
	return g.s.blue_boards.get(owner,[])

static func take(g,plan):
	var s=g.s
	if s.stage!="camp" or active(s,plan):return false
	for owner in OWNERS:
		if owner not in s.crew:continue
		for row in s.blue_boards.get(owner,[]):
			if row.plan!=plan:continue
			if s.blue_jobs.filter(func(job):return job.owner==owner).size()>=capacity(g,owner):return false
			s.blue_jobs.append(row.duplicate())
			s.news="已接取寻找「%s」蓝图的委托。"%g.plan_name(plan)
			return true
	return false

static func cancel(g,plan):
	if g.s.stage!="camp":return false
	for row in g.s.blue_jobs:
		if row.plan==plan:
			g.s.blue_jobs.erase(row)
			g.s.news="已放弃寻找「%s」蓝图的委托。"%g.plan_name(plan)
			return true
	return false

static func complete(g,plan):
	for row in g.s.blue_jobs:
		if row.plan==plan and g.s.map==row.map:
			g.s.blue_jobs.erase(row)
			g.s.blue_boards.get(row.owner,[]).erase(row)
			return true
	return false

static func settle(g,win):
	for owner in OWNERS:_draw(g,owner,win)

# A guest's offers and knowledge stay local. The host returns only active hunts.
static func sync(g,old):
	var s=g.s
	s.blue_boards=old.get("blue_boards",{})
	for row in old.get("blue_jobs",[]):
		if not active(s,row.plan):s.blue_boards.get(row.owner,[]).erase(row)
	if old.stage!="report" and s.stage=="report":settle(g,s.wins>old.wins)

static func _valid(g,row):
	if not row is Dictionary or row.size()!=4:return false
	for field in ["owner","map","plan","enemy"]:
		if not row.get(field) is String:return false
	if row.owner not in g.s.crew or row.map not in maps(row.owner):return false
	if row.enemy not in g.world.maps[row.map].pools.normal:return false
	return row.plan in _pool(g,row.owner,row.map)

static func valid_party(g,d):
	var jobs=d.get("blue_jobs",[])
	if not jobs is Array or jobs.size()>3*OWNERS.size():return false
	var seen=[]
	var counts={}
	for row in jobs:
		if not _valid(g,row) or row.plan in seen:return false
		seen.append(row.plan)
		counts[row.owner]=counts.get(row.owner,0)+1
		if counts[row.owner]>capacity(g,row.owner,d):return false
	return true

static func restore(g):
	var s=g.s
	if not s.has("blue_boards"):s.blue_boards={}
	if not s.blue_boards is Dictionary:return false
	var seen=[]
	for owner in s.blue_boards:
		var rows=s.blue_boards[owner]
		if owner not in OWNERS or not rows is Array or rows.size()>capacity(g,owner):return false
		for row in rows:
			if not _valid(g,row) or row.owner!=owner or row.plan in seen:return false
			seen.append(row.plan)
	for row in s.blue_jobs:
		if row not in s.blue_boards.get(row.owner,[]):return false
	return true
