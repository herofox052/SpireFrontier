extends RefCounted
# A jittered axial grid. All edges join actual neighbours, so paths never cross.
const DIR=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,-1)]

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

# Start each patch at a different interior cell. Growing from its frontier
# keeps it contiguous and lets the ordinary forest wind between patches.
static func clusters(rows,config,rng):
	var seeds=[]
	for r in range(3,rows.size()-3):seeds.append_array(rows[r])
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
		if best<4:break
		centers.append(center)
		occupied[center]=z
		var frontier=[]
		var target=rng.randi_range(config.cluster_size[0],config.cluster_size[1])
		var cell=center
		for step in range(1,target):
			for d in DIR:
				var pt=cell+d
				if not occupied.has(pt) and distance(pt)>1 and distance(pt-center)<=3 and pt not in frontier:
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

static func generate(config,seed_value):
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var start=rng.randi_range(0,5)
	var sign=1 if rng.randi()%2==0 else -1
	var radius=config.radius
	var rows=[[Vector2i.ZERO]]
	for r in range(1,radius+1):rows.append(ring(r,start,sign))
	# First steps and two opposing landmarks stay reachable in every orientation.
	var points={0:rows[0][0],1:rows[1][0],2:rows[1][1],3:rows[2][1],5:rows[2][2]}
	var first=rng.randi_range(0,6*radius-1)
	for pair in [[8,0],[12,3],[13,1],[36,4]]:
		points[pair[0]]=rows[radius][(first+radius*pair[1])%(6*radius)]
	var inner=shuffled([4,14,15,16],rng)
	for j in 4:points[inner[j]]=rows[1][j+2]
	var free=[]
	for r in range(2,radius+1):
		for p in rows[r]:
			if not points.values().has(p):free.append(p)
	free=shuffled(free,rng)
	var ids={}
	var nodes=[]
	var rings=[]
	var biomes=[]
	var patches=clusters(rows,config,rng)
	var kinds=[]
	for kind in config.weights:
		for count in config.weights[kind]:kinds.append(kind)
	var suffix={"weak":"小径","normal":"谷","cache":"藏窟","rest":"营火","rescue":"哨所","elite":"禁地","event":"岔路","plain":"空地"}
	var sequence={}
	for i in 1+3*radius*(radius+1):
		var p=points[i] if points.has(i) else free.pop_back()
		ids[p]=i
		var r=maxi(abs(p.x),maxi(abs(p.y),abs(p.x+p.y)))
		rings.append(r)
		var x=720+176*p.x+88*p.y
		var y=405+112*p.y
		if i!=0:
			x+=rng.randi_range(-13,13)
			y+=rng.randi_range(-7,7)
		var zone=patches.get(p,-1)
		biomes.append(zone)
		var info=[]
		if config.places.has(str(i)):
			info=config.places[str(i)].duplicate()
		else:
			var kind=kinds[rng.randi_range(0,kinds.size()-1)]
			if kind=="elite" and r<4:kind="normal"
			var names=config.woods if zone<0 else config.biomes[zone].names
			var key=names[rng.randi_range(0,names.size()-1)]+suffix[kind]
			sequence[key]=sequence.get(key,0)+1
			info=[key+" "+str(sequence[key]),kind]
		if not config.places.has(str(i)) and r in [5,8] and rows[r].find(p)%(2*r)==0:info=[["藤桥","石阶","溪舟"][int(rows[r].find(p)/(2*r))]+"渡口 · "+str(r),"exit"]
		var node=[info[0],x,y,info[1]]
		if info.size()>2:node.append(info[2])
		nodes.append(node)
	# Even the smallest patch has an encounter representative of its pool.
	for zone in config.biomes.size():
		for kind in ["normal","elite","weak"]:
			var pick=-1
			for i in nodes.size():
				if biomes[i]!=zone:continue
				if nodes[i][3]==kind:
					pick=-1
					break
				if config.places.has(str(i)) or nodes[i][3]=="exit" or (kind=="elite" and rings[i]<4):continue
				if nodes[i][3] in ["event","rest","cache","rescue","plain"]:pick=i
			if pick>=0:
				nodes[pick][3]=kind
				nodes[pick][0]=config.biomes[zone].names[0]+suffix[kind]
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
	# One inward path per point ensures connectivity. Add loops and repair dead ends.
	for r in range(1,radius+1):
		var row=rows[r]
		for i in row.size():
			var a=row[i]
			var inward=[]
			for d in DIR:
				if rows[r-1].has(a+d):inward.append(ids[a+d])
			var b=ids[a]
			var pick=rng.randi_range(0,inward.size()-1)
			join.call(b,inward[pick])
			if inward.size()>1 and rng.randf()<.37:join.call(b,inward[1-pick])
			if rng.randf()<.42:join.call(b,ids[row[(i+1)%row.size()]])
	for edge in [[1,3],[2,3],[2,5]]:join.call(edge[0],edge[1])
	for r in range(radius,0,-1):
		var row=rows[r]
		for i in row.size():
			if counts[ids[row[i]]]<2:join.call(ids[row[i]],ids[row[posmod(i+(-1 if rng.randi()%2 else 1),row.size())]])
	return {"seed":seed_value,"nodes":nodes,"edges":edges,"rings":rings,"biomes":biomes,"steps":config.steps}

# Jitter never reaches half a cell, so the unjittered axial coordinates
# can be reconstructed even when loading an existing 0.5 expedition.
static func axial(pt):
	var r=roundi((pt[2]-405)/112.)
	return Vector2i(roundi((pt[1]-720)/176.-.5*r),r)

static func sight(map,pos):
	var radius=map.get("sight",2)
	var lit={pos:true}
	if map.has("rings"):
		var anchor=axial(map.nodes[pos])
		for i in map.nodes.size():
			var d=axial(map.nodes[i])-anchor
			if maxi(absi(d.x),maxi(absi(d.y),absi(d.x+d.y)))<=radius:lit[i]=true
	else:
		for step in radius:
			var prev=lit.duplicate()
			for edge in map.edges:
				if prev.has(edge[0]):lit[edge[1]]=true
				if prev.has(edge[1]):lit[edge[0]]=true
	return lit
