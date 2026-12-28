extends RefCounted
# Store logical neighbours separately from the warped parchment coordinates.
const DIR=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]

# The raider camp occupies its own illustration on the Overgrowth sheet.
static func zone(layout,i):
	if i<0 or i>=layout.get("biomes",[]).size():return -1
	return 6 if i in layout.get("camp",[]) else layout.biomes[i]

static func shuffled(a,rng):
	var ret=a.duplicate()
	for i in range(ret.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var tmp=ret[i]
		ret[i]=ret[j]
		ret[j]=tmp
	return ret

static func ring(radius,start,sign):
	var ret=[]
	for i in 6:
		var a=DIR[posmod(start+i*sign,6)]
		var b=DIR[posmod(start+(i+1)*sign,6)]
		for j in radius:ret.append(a*(radius-j)+b*j)
	return ret

static func distance(p):
	return maxi(absi(p.x),maxi(absi(p.y),absi(p.x+p.y)))

static func plane(pt):
	return Vector2(pt.x+pt.y*.5,pt.y*.8660254)

# Grow lobes along broad, seed-dependent directions. Requiring two earlier
# neighbours gives the edge builder a connected graph even at narrow tips.
static func shape(rows,radius,rng):
	var cells={}
	var goal=1+3*radius*(radius+1)
	var scores={}
	var a=rng.randf()*TAU
	var b=rng.randf()*TAU
	var c=rng.randf()*TAU
	for row in rows:
		for pt in row:
			if distance(pt)<=7:
				cells[pt]=true
				continue
			var v=plane(pt)
			var theta=v.angle()
			var weight=1.+.24*cos(3*theta+a)+.14*sin(2*theta+b)+.12*cos(theta+c)
			scores[pt]=v.length()/weight+rng.randf_range(-.52,.52)
	var candidates=scores.keys()
	candidates.sort_custom(func(x,y):return scores[x]<scores[y])
	while cells.size()<goal:
		for pt in candidates:
			if cells.has(pt):continue
			var count=0
			for d in DIR:
				if cells.has(pt+d):count+=1
			if count<2:continue
			cells[pt]=true
			if cells.size()==goal:break
	return cells

# Long waves compress and stretch different areas of the same map.
static func offset(v,phase):
	return Vector2(.66*sin(.55*v.x+phase.x)+.34*sin(.71*v.y+phase.y),
		.48*sin(.59*v.y-phase.y)+.21*sin(.64*v.x-phase.x))

static func clusters(mask,reserved,config,rng):
	var seeds=[]
	var margin=ring(2,0,1)
	for p in mask:
		if distance(p)<4 or p in reserved:continue
		if margin.all(func(d):return mask.has(p+d)):seeds.append(p)
	seeds=shuffled(seeds,rng)
	var centers=[]
	var occupied={}
	for z in config.biomes.size():
		var best=-1
		var center
		for p in seeds:
			var clearance=7
			for other in centers:clearance=mini(clearance,distance(p-other))
			if clearance>best:
				best=clearance
				center=p
				if best==7:break
		centers.append(center)
		occupied[center]=z
	for z in centers.size():
		var center=centers[z]
		var frontier=[]
		var target=rng.randi_range(config.cluster_size[0],config.cluster_size[1])
		var cell=center
		for step in range(1,target):
			for d in DIR:
				var pt=cell+d
				if mask.has(pt) and pt not in reserved and not occupied.has(pt) and distance(pt)>1 and distance(pt-center)<=3 and pt not in frontier:
					frontier.append(pt)
			if frontier.is_empty():break
			var lowest=INF
			var pick=0
			for j in frontier.size():
				var score=distance(frontier[j]-center)+rng.randf()*1.4
				if score<lowest:
					pick=j
					lowest=score
			cell=frontier.pop_at(pick)
			occupied[cell]=z
	return occupied

# Count exposed hex sides, independent of which paths the player has explored.
# Count map boundaries as exposed and do not infer borders from road density.
static func fringes(cells,biomes):
	var zones={}
	for i in cells.size():
		if biomes[i]>=0:zones[Vector2i(cells[i][0],cells[i][1])]=biomes[i]
	var result=[]
	result.resize(cells.size())
	result.fill(0)
	for i in cells.size():
		if biomes[i]<0:continue
		var p=Vector2i(cells[i][0],cells[i][1])
		for d in DIR:
			if zones.get(p+d,-1)!=biomes[i]:result[i]+=1
	return result

# Use road distance, not the apparent distance on the warped map. Compute
# once at generation. The host sends the final sites with the shared layout.
static func road_steps(size,edges):
	var links=[]
	var steps=[]
	for i in size:
		links.append([])
		steps.append(-1)
	for e in edges:
		links[e[0]].append(e[1])
		links[e[1]].append(e[0])
	var queue=[0]
	steps[0]=0
	var head=0
	while head<queue.size():
		var i=queue[head]
		head+=1
		for j in links[i]:
			if steps[j]<0:
				steps[j]=steps[i]+1
				queue.append(j)
	return steps

# Story data refers to named landmarks by their original place numbers.
# Keep the starter campfire, caches and roads usable, but move the names
# and their corresponding interactions together. Never replace a biome
# encounter, another landmark, a raider site, an echo or an extraction.
static func place_landmarks(config,nodes,cells,rings,biomes,camp,steps,suffix,rng):
	var sites={}
	var free=[]
	for i in nodes.size():
		if steps[i]>=6 and rings[i]>=5 and biomes[i]<0 and i not in camp and not config.places.has(str(i)):
			free.append(i)
	free=shuffled(free,rng)
	for key in config.places:
		var home=int(key)
		var kind=nodes[home][3]
		if steps[home]>=6 or kind not in ["normal","cache","plain","rest"]:continue
		var goal=rng.randi_range(6,11)
		var best=-1
		var score=INF
		for i in free:
			if nodes[i][3] not in [kind,"plain"]:continue
			var cost=absi(steps[i]-goal)
			if nodes[i][3]!=kind:cost+=6
			var p=Vector2i(cells[i][0],cells[i][1])
			for other in sites.values():
				if distance(p-Vector2i(cells[other][0],cells[other][1]))<3:cost+=8
			if cost<score:
				score=cost
				best=i
		if best<0:continue
		free.erase(best)
		sites[key]=best
		var old=nodes[best][0] if nodes[best][3]==kind else config.woods[0]+suffix[kind]
		nodes[best][0]=nodes[home][0]
		nodes[best][3]=kind
		nodes[home][0]=old
	return sites

# A repeated entry weights the random pool. It does not need another home.
static func distinct_ids(pool):
	var ids=[]
	for id in pool:
		if id not in ids:ids.append(id)
	return ids

# Keep a normal site for the original fringe/centre rolls. The weakest
# encounters already have a home on a weak site in the same patch.
static func regular_ids(area):
	return distinct_ids(area.normal).filter(func(id):return id not in area.weak)

# Only static, public terrain goes into the shared layout. This separate
# random stream does not advance map, reward or individual combat rolls.
# Rebuild old expeditions using existing combat nodes only, never replacing
# a cache, landmark, or currently active battle with a new node type.
static func pin_encounters(layout,config):
	if not layout.has("biomes") or not layout.has("seed"):return
	var rng=RandomNumberGenerator.new()
	rng.seed=layout.seed^0x686f6d65
	var fixed={}
	var sites={}
	var landmarks=layout.get("quest_sites",{}).values()
	for i in layout.nodes.size():
		var kind=layout.nodes[i][3]
		if kind not in ["weak","normal","elite","boss"]:continue
		if i in layout.get("camp",[]):
			fixed[str(i)]="ruby_raiders"
			continue
		var z=layout.biomes[i]
		if z<0 and (config.places.has(str(i)) or i in landmarks):continue
		if not sites.has(z):sites[z]={"weak":[],"normal":[],"elite":[],"boss":[]}
		sites[z][kind].append(i)
	for z in sites:
		var area=config.biomes[z] if z>=0 else config.get("outer_pool",{})
		if area.is_empty():continue
		for kind in sites[z]:
			var ids=regular_ids(area) if kind=="normal" else distinct_ids(area.get(kind,[]))
			if ids.is_empty():continue
			var slots=shuffled(sites[z][kind],rng)
			if z>=0 and kind=="normal" and layout.has("fringe"):
				# Keep the most exposed sites eligible for weaker enemies.
				slots.sort_custom(func(a,b):return layout.fringe[a]<layout.fringe[b])
			# One of each first, then use roughly half the spare slots for
			# second or third homes. Random sites keep their complete pool.
			var count=mini(slots.size(),ids.size()*3)
			count=mini(count,ids.size()+maxi(0,int((slots.size()-ids.size())/2)))
			for k in count:
				if k%ids.size()==0:ids=shuffled(ids,rng)
				fixed[str(slots[k])]=ids[k%ids.size()]
	layout.fixed=fixed

static func generate(config,seed_value):
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var start=rng.randi_range(0,5)
	var sign=1 if rng.randi()%2==0 else -1
	var radius=config.radius
	var rows=[[Vector2i.ZERO]]
	for r in range(1,ceili(radius*1.65)+1):rows.append(ring(r,start,sign))
	var mask=shape(rows,radius,rng)
	var phase=Vector2(rng.randf(),rng.randf())*TAU
	# First steps and two opposing landmarks stay reachable in every orientation.
	var points={0:rows[0][0],1:rows[1][0],2:rows[1][1],3:rows[2][1],5:rows[2][2]}
	var axis=rng.randf()*TAU
	for item in [[8,0],[12,2],[13,1],[36,3]]:
		var direction=Vector2.from_angle(axis+item[1]*PI*.5)
		var far=0.
		for pt in mask:
			if distance(pt)<=7:continue
			var v=plane(pt)
			var score=v.dot(direction)-absf(v.cross(direction))*.55
			if score>far and pt not in points.values():
				points[item[0]]=pt
				far=score
	var inner=shuffled([4,14,15,16],rng)
	for j in 4:points[inner[j]]=rows[1][j+2]
	var reserved=points.values()
	var free=shuffled(mask.keys().filter(func(p):return p not in reserved),rng)
	var ids={}
	var nodes=[]
	var rings=[]
	var biomes=[]
	var cells=[]
	var patches=clusters(mask,reserved,config,rng)
	var kinds=[]
	for kind in config.weights:
		for count in config.weights[kind]:kinds.append(kind)
	var local_kinds=[]
	for kind in config.get("biome_weights",config.weights):
		for count in config.get("biome_weights",config.weights)[kind]:local_kinds.append(kind)
	var suffix={"weak":"小径","normal":"谷","cache":"藏窟","rest":"营火","elite":"禁地","event":"岔路","plain":"空地"}
	suffix=config.get("suffix",suffix)
	var sequence={}
	for i in 1+3*radius*(radius+1):
		var p=points[i] if points.has(i) else free.pop_back()
		ids[p]=i
		var r=distance(p)
		rings.append(r)
		cells.append([p.x,p.y])
		var v=plane(p)
		v+=offset(v,phase)-offset(Vector2.ZERO,phase)
		var x=720+roundi(176*v.x)
		var y=405+roundi(130*v.y)
		if i!=0:
			x+=rng.randi_range(-17,17)
			y+=rng.randi_range(-8,8)
		var zone=patches.get(p,-1)
		biomes.append(zone)
		var info=[]
		if config.places.has(str(i)):
			info=config.places[str(i)].duplicate()
		else:
			var weights=kinds if zone<0 else local_kinds
			var kind=weights[rng.randi_range(0,weights.size()-1)]
			if kind=="elite" and r<4:kind="normal"
			var names=config.woods if zone<0 else config.biomes[zone].names
			var key=names[rng.randi_range(0,names.size()-1)]+suffix[kind]
			sequence[key]=sequence.get(key,0)+1
			info=[key+" "+str(sequence[key]),kind]
		if not config.places.has(str(i)) and r in [4,7] and rows[r].find(p)%(2*r)==0:info=[config.get("exits",["藤桥","石阶","溪舟"])[int(rows[r].find(p)/(2*r))]+"渡口 · "+str(r),"exit"]
		var node=[info[0],x,y,info[1]]
		if info.size()>2:node.append(info[2])
		nodes.append(node)
	# Reserve a complete set of local encounters, including a boss and elite.
	var fringe=fringes(cells,biomes)
	for zone in config.biomes.size():
		var area=config.biomes[zone]
		var available=[]
		for i in nodes.size():
			if biomes[i]==zone and nodes[i][3]!="exit":available.append(i)
		# Prefer the interior for the boss. Keep the near side approachable.
		available.sort_custom(func(a,b):
			if (rings[a]>=4)!=(rings[b]>=4):return rings[a]>=4
			if fringe[a]!=fringe[b]:return fringe[a]<fringe[b]
			return rings[a]>rings[b])
		if area.has("boss"):
			var boss=available.pop_front()
			nodes[boss][0]=area.site
			nodes[boss][3]="boss"
		# Hunts target elites. Do not let filling a shortfall put the only
		# elite adjacent to the player's starting area.
		if not available.any(func(i):return nodes[i][3]=="elite"):
			var den=available.front()
			nodes[den][3]="elite"
			nodes[den][0]=area.names[0]+suffix.elite
		var required=["elite","normal","weak","event","cache"]
		for j in range(1,distinct_ids(area.weak).size()):required.append("weak")
		for id in regular_ids(area):required.append("normal")
		required=required.slice(0,available.size())
		var spare=[]
		for i in available:
			if nodes[i][3] in required:required.erase(nodes[i][3])
			else:spare.append(i)
		# Preserve facilities and the original encounter density where possible.
		# Prefer to convert excess fights, then empty sites, before other nodes.
		if required:
			var priority={"normal":0,"weak":0,"elite":0,"plain":1,"cache":2,"event":3,"rest":4}
			spare.sort_custom(func(a,b):
				var left=priority[nodes[a][3]]
				var right=priority[nodes[b][3]]
				if left!=right:return left<right
				return fringe[a]>fringe[b])
		for kind in required:
			var pick=spare.pop_front()
			nodes[pick][3]=kind
			var base=area.names[0]+suffix[kind]
			sequence[base]=sequence.get(base,0)+1
			nodes[pick][0]=base+" "+str(sequence[base])
		if area.has("elite_site"):
			var labels={"elite":area.elite_site,"cache":area.cache_site,"weak":area.landmarks[0]}
			var sites=area.landmarks.slice(1)
			for i in available:
				var kind=nodes[i][3]
				if kind=="normal" and sites:nodes[i][0]=sites.pop_front()
				if labels.has(kind):
					nodes[i][0]=labels[kind]
					labels.erase(kind)
	if config.has("exits"):
		var pump=false
		for i in nodes.size():
			if biomes[i]<0 and nodes[i][3]=="elite":
				nodes[i][0]=config.get("outer_elite","废油泵房")
				pump=true
		if not pump:
			for i in nodes.size():
				if biomes[i]<0 and rings[i]>=4 and nodes[i][3]=="normal" and not config.places.has(str(i)):
					nodes[i][0]=config.get("outer_elite","废油泵房")
					nodes[i][3]="elite"
					break
	# Keep the two nearby slots, but rotate their mentors. Use a separate
	# random stream so the roster does not reshuffle paths on the same seed.
	var memory_rng=RandomNumberGenerator.new()
	memory_rng.seed=seed_value^0x6563686f
	var echoes=shuffled(config.get("echoes",[]),memory_rng)
	var nearby=2
	var clearings=[]
	for i in nodes.size():
		if nodes[i][3]=="plain" and not config.places.has(str(i)):clearings.append(i)
	clearings=shuffled(clearings,rng)
	for j in mini(config.get("echo_count",0),clearings.size()):
		if echoes.is_empty():break
		var mentor=echoes[j%echoes.size()]
		var pick=0
		# The Hunter's memory also serves as a quest destination.
		if mentor.get("mentor")=="猎人":
			for k in clearings.size():
				if rings[clearings[k]]>=6:
					pick=k
					break
		elif nearby>0:
			nearby-=1
			for k in clearings.size():
				if rings[clearings[k]]<=4:
					pick=k
					break
		var node=nodes[clearings.pop_at(pick)]
		node[0]=mentor.name
		node[3]="echo"
		node.append(mentor.event)
	var edges=[]
	var counts=[]
	counts.resize(nodes.size())
	counts.fill(0)
	var join=func(a,b):
		var link=[mini(a,b),maxi(a,b)]
		if edges.has(link):return
		edges.append(link)
		counts[a]+=1
		counts[b]+=1
	var previous={}
	for p in mask:
		var earlier=[]
		for d in DIR:
			if previous.has(p+d):earlier.append(ids[p+d])
		previous[p]=true
		if earlier.is_empty():continue
		var pick=rng.randi_range(0,earlier.size()-1)
		for j in earlier.size():
			if j==pick or rng.randf()<.39:join.call(ids[p],earlier[j])
	for edge in [[0,1],[0,2],[0,4],[0,14],[0,15],[0,16],[1,3],[2,3],[2,5]]:join.call(edge[0],edge[1])
	for p in mask:
		var id=ids[p]
		if counts[id]>=2:continue
		for d in shuffled(DIR,rng):
			if ids.has(p+d):join.call(id,ids[p+d])
			if counts[id]>=2:break
	# Roll once at embarkation, never on hover or on an engine retry.
	var surges=[]
	for i in nodes.size():
		var boost=0
		if config.has("surge") and not config.places.has(str(i)) and rings[i]>=2 and rings[i]<=8 and nodes[i][3] in ["weak","normal","elite"]:
			if rng.randi_range(1,100)<=config.surge.chance:
				boost=rng.randi_range(config.surge.min,config.surge.max)
		surges.append(boost)
	var steps=road_steps(nodes.size(),edges)
	# Keep the first rescue closer than the outer landmarks. Do not overwrite a
	# landmark, a crossing, an echo or any of the biome guarantees.
	var camp=[]
	if config.get("raiders",false):
		var free_sites=[]
		for i in nodes.size():
			if rings[i]>=4 and steps[i]>=5 and biomes[i]<0 and not config.places.has(str(i)) and nodes[i][3] not in ["exit","echo"]:
				free_sites.append(i)
		free_sites=shuffled(free_sites,rng)
		var rescue_goal=rng.randi_range(5,7)
		free_sites.sort_custom(func(a,b):return absi(steps[a]-rescue_goal)<absi(steps[b]-rescue_goal))
		for i in free_sites:
			var group=[i]
			for edge in edges:
				if i in edge:
					var j=edge[0]+edge[1]-i
					if j in free_sites:group.append(j)
			if group.size()>camp.size():camp=group.slice(0,3)
			if camp.size()==3:break
		for n in camp.size():
			var i=camp[n]
			nodes[i][0]=["强盗营地","营地哨塔","营地栅门"][n]
			nodes[i][3]="normal"
			surges[i]=0
	var sites=place_landmarks(config,nodes,cells,rings,biomes,camp,steps,suffix,rng)
	var layout={"quest_sites":sites,"camp":camp,"seed":seed_value,"nodes":nodes,"edges":edges,"rings":rings,"biomes":biomes,"cells":cells,"fringe":fringe,"surges":surges}
	pin_encounters(layout,config)
	return layout

static func cell(map,i):
	if map.has("cells"):return Vector2i(map.cells[i][0],map.cells[i][1])
	return axial(map.nodes[i])

# Jitter never reaches half a cell, so the unjittered axial coordinates
# can be reconstructed even when loading an existing 0.5 expedition.
static func axial(pt):
	var r=roundi((pt[2]-405)/112.)
	return Vector2i(roundi((pt[1]-720)/176.-.5*r),r)

static func sight(map,pos):
	var radius=map.get("sight",2)
	var lit={pos:true}
	if map.has("rings"):
		var anchor=cell(map,pos)
		for i in map.nodes.size():
			var d=cell(map,i)-anchor
			if maxi(absi(d.x),maxi(absi(d.y),absi(d.x+d.y)))<=radius:lit[i]=true
	else:
		for step in radius:
			var prev=lit.duplicate()
			for edge in map.edges:
				if prev.has(edge[0]):lit[edge[1]]=true
				if prev.has(edge[1]):lit[edge[0]]=true
	return lit
