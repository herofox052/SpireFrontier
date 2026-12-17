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
	var rows=[[Vector2i.ZERO]]
	for r in range(1,4):rows.append(ring(r,start,sign))
	# Stable IDs keep the two introductory routes accessible from any orientation.
	var points={0:rows[0][0],1:rows[1][0],2:rows[1][1],3:rows[2][1],5:rows[2][2]}
	var first=rng.randi_range(0,17)
	for pair in [[8,0],[12,9],[13,4],[36,13]]:
		points[pair[0]]=rows[3][(first+pair[1])%18]
	var inner=shuffled([4,14,15,16],rng)
	for j in 4:points[inner[j]]=rows[1][j+2]
	var free=[]
	for r in [2,3]:
		for p in rows[r]:
			if not points.values().has(p):free.append(p)
	free=shuffled(free,rng)
	var ids={}
	var nodes=[]
	for i in config.places.size():
		if not points.has(i):points[i]=free.pop_back()
		var p=points[i]
		ids[p]=i
		var x=720+166*p.x+83*p.y
		var y=405+89*p.y
		if i!=0:
			x+=rng.randi_range(-15,15)
			y+=rng.randi_range(-7,7)
		var info=config.places[i]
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
	for r in range(1,4):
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
	for r in range(3,0,-1):
		var row=rows[r]
		for i in row.size():
			if counts[ids[row[i]]]<2:join.call(ids[row[i]],ids[row[posmod(i+(-1 if rng.randi()%2 else 1),row.size())]])
	return {"seed":seed_value,"nodes":nodes,"edges":edges,"steps":config.steps}
