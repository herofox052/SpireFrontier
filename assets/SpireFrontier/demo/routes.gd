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
	var angle=rng.randf_range(0,TAU)
	var names=[["砚池","墨痕","纸灯","残卷","沉墨"],["花冠","垂枝","幽藤","苔石","蕈伞"],["齿岩","蹄印","兽骨","狼啸","角峰"]]
	var kinds=["normal","normal","normal","normal","normal","weak","cache","cache","rest","rescue","elite"]
	var suffix={"weak":"小径","normal":"谷","cache":"藏窟","rest":"营火","rescue":"哨所","elite":"禁地","exit":"渡口"}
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
		var theta=Vector2(p.x+p.y*.5,p.y*.866).angle()
		var zone=floori(fposmod(theta+angle+.18*sin(r*.7),TAU)*3./TAU)
		biomes.append(zone)
		var info=[]
		if i<config.places.size():
			info=config.places[i].duplicate()
			if info[1]=="elite" and r<4:info[1]="normal"
		else:
			var kind=kinds[rng.randi_range(0,kinds.size()-1)]
			if kind=="elite" and r<4:kind="normal"
			var key=names[zone][rng.randi_range(0,4)]+suffix[kind]
			sequence[key]=sequence.get(key,0)+1
			info=[key+" "+str(sequence[key]),kind]
		if r in [5,8] and rows[r].find(p)%(2*r)==0:info=[["藤桥","石阶","溪舟"][int(rows[r].find(p)/(2*r))]+"渡口 · "+str(r),"exit"]
		var node=[info[0],x,y,info[1]]
		if info.size()>2:node.append(info[2])
		nodes.append(node)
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
