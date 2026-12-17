extends RefCounted
# Positions are independent of inventory order: item i always keeps its native potion index.
# A slot encodes (cell * 2 + rotation), with cells numbered left to right.
const COLS=6

static func shape(g,key,turn=false):
	if g.world.potions.has(key):return Vector2i.ONE
	if g.is_card(key):return Vector2i(2,1) if turn else Vector2i(1,2)
	return Vector2i(2,2)

static func origin(slot):
	var cell=int(slot/2)
	return Vector2i(cell%COLS,int(cell/COLS))

static func rect(g,key,slot):
	return Rect2i(origin(slot),shape(g,key,slot%2==1))

static func fits(g,items,slots,key,slot,skip=-1):
	if not slot is int or slot<0 or slot>=g.capacity()*2:return false
	if slot%2!=0 and not g.is_card(key):return false
	var target=rect(g,key,slot)
	if target.end.x>COLS or target.end.y>g.rows():return false
	for j in slots.size():
		if j!=skip and slots[j]>=0 and target.intersects(rect(g,items[j],slots[j])):return false
	return true

static func first_fit(g,items,slots,key):
	for c in g.capacity():
		if fits(g,items,slots,key,c*2):return c*2
		if g.is_card(key) and fits(g,items,slots,key,c*2+1):return c*2+1
	return -1

static func valid(g,items,slots):
	if not slots is Array or items.size()!=slots.size():return false
	if slots.any(func(n):return not n is int or n<0 or n>=g.capacity()*2):return false
	for i in items.size():
		if not fits(g,items,slots,items[i],slots[i],i):return false
	return true

static func arrange(g,items):
	var order=range(items.size())
	order.sort_custom(func(a,b):return shape(g,items[a]).x*10+shape(g,items[a]).y>shape(g,items[b]).x*10+shape(g,items[b]).y)
	var slots=[]
	slots.resize(items.size())
	slots.fill(-1)
	for i in order:
		slots[i]=first_fit(g,items,slots,items[i])
		if slots[i]<0:return false
	g.s.slots=slots
	return true

static func used(g,items):
	var area=0
	for key in items:
		var sz=shape(g,key)
		area+=sz.x*sz.y
	return area

static func move(g,items,from_floor,i,slot):
	var src=g.s.floor if from_floor else items
	if i<0 or i>=src.size():return false
	var k=src[i]
	if not fits(g,items,g.s.slots,k,slot,-1 if from_floor else i):return g.refuse("格子不足或被占用，请换个位置")
	if from_floor:
		g.s.slots.append(slot)
		items.append(src.pop_at(i))
		g.s.news="已收好 "+g.item_title(k)
	else:
		g.s.slots[i]=slot
	return true
