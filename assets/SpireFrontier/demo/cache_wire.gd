extends RefCounted

# Only the expedition host mutates shared loot. Entering/leaving the node,
# transferring custody and disconnecting still use the full expedition state.
const PILE_OPS=["take","take_all","unpack"]
var request={}
var queued=[]

func handles(person,op):
	return (op in PILE_OPS or op=="search_cache" or op=="pass") and person.at_cache()

func clear():
	request={}
	queued.clear()

func start(net,op,arg):
	var s=net.game.s
	request={"op":op,"at":net.now(),"serial":s.serial,"item":""}
	if op=="take" and int(arg)>=0 and int(arg)<s.floor.size():request.item=s.floor[int(arg)]

# Coalesce repeated clicks. Never reinterpret an old row number after the
# preceding pickup: only unique, unchanged stack identities may be queued.
func enqueue(net,op,arg):
	if request.get("op")!="take" or request.get("retry",false) or queued.size()>=12 or "pass" in queued:return false
	if op=="pass":
		queued.append("pass")
		return true
	if op!="take" or not str(arg).is_valid_int():return false
	var pile=net.game.s.floor
	var i=int(arg)
	if i<0 or i>=pile.size():return false
	var key=pile[i]
	if key==request.item or key in queued or pile.count(key)!=1:return false
	queued.append(key)
	return true

func finish(net,result):
	if request:
		net.trace_step("cache "+request.op+" "+result+" elapsed="+str(net.now()-request.at)+"ms")
	request={}
	net.pending=0
	if result!="ok":
		queued.clear()
		return
	var pile=net.game.s.floor
	while queued:
		var key=queued.pop_front()
		if key=="pass":net.action("pass")
		elif pile.count(key)==1:net.action("take",pile.find(key))
		else:continue
		break

func retry(net):
	# Ask what the host committed. Never repeat a possibly successful pickup.
	queued.clear()
	request.retry=true
	net.pending=net.now()+5000
	net.send_obj({"t":"cache_refresh"})

func refresh(net,slot):
	var c=net.peers.get(slot)
	if c and c.live and c.player:
		net.send_obj({"t":"state","s":c.player.s,"roster":net.roster_for_host(),"cache_refresh":true},slot)

# Only these three public fields can change during a pickup. Do not attach
# combat, character or map data to every update for unrelated teammates.
static func roster_update(net,changes):
	for member in net.roster:
		for patch in changes:
			if member.slot!=patch.slot:continue
			if member.stage!=patch.stage or member.get("cache")!=patch.cache:
				if net.game.s.stage=="map" and not net.game.s.has("assist"):net.changed=true
			member.merge(patch,true)

func publish(net,who,op):
	if op not in PILE_OPS and op!="search_cache" and op!="pass":return false
	var group=net.members()
	var source=group.get(who)
	if not source or not handles(source,op):return false
	var pile_changed=op in PILE_OPS
	var changes=[]
	for member in net.roster:
		var person=group.get(member.slot)
		if not person or not person.at_cache() or person.s.pos!=source.s.pos:continue
		var s=person.s
		var available=not s.floor.is_empty()
		if member.stage!=s.stage or member.get("cache")!=available or member.get("items")!=s.bag.size():
			changes.append({"slot":member.slot,"stage":s.stage,"cache":available,"items":s.bag.size()})
	roster_update(net,changes)
	for slot in group:
		var person=group[slot]
		var own=slot==who
		var affected=own or (pile_changed and person.at_cache() and person.s.pos==source.s.pos)
		if slot==0:
			if affected:
				net.dirty=true
				net.changed=true
			continue
		if not affected and not changes:continue
		var packet={"t":"cache","roster":changes}
		if affected:
			var s=person.s
			packet.pos=s.pos
			packet.map=s.map
			packet.seq=s.serial
			packet.floor=s.floor
			if own:
				packet.stage=s.stage
				packet.news=s.news
				if pile_changed:
					packet.bag=s.bag
					packet.known=s.known_materials
		net.send_obj(packet,slot)
	return true

func receive(net,d):
	if not net.running or not d.get("roster") is Array:return
	if not d.has("seq"):
		roster_update(net,d.roster)
		return
	var s=net.game.s
	if not d.seq is int or d.seq<=s.serial:return
	var own=d.has("stage")
	var same=net.game.at_cache() and s.map==d.get("map") and s.pos==d.get("pos")
	var valid=not own or (d.stage in ["map","loot"] and d.get("news") is String and request.get("serial")==s.serial)
	if d.has("bag"):valid=valid and own and d.bag is Array and d.get("known") is Array
	if not same or not valid or d.seq!=s.serial+1 or not d.get("floor") is Array:
		net.send_obj({"t":"cache_refresh"})
		return
	roster_update(net,d.roster)
	s.floor=d.floor
	s.serial=d.seq
	if own:
		s.stage=d.stage
		s.news=d.news
		if d.has("bag"):
			s.bag=d.bag
			for id in d.known:
				if id not in s.known_materials:s.known_materials.append(id)
		net.note=""
		finish(net,"ok")
	# Observer updates are never acknowledgements of a concurrent guest input.
	if own or not s.get("cache_copy",false):net.dirty=true
	net.changed=true
