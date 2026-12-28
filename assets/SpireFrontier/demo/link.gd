extends RefCounted

# Star topology. Slot 0 hosts the expedition. A combat owner can be any slot.
const PROTOCOL="sf371-intents"
const INVITE_MS=300000
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const MAX_PLAYERS=4
var peers={}
var roster=[]
var me=0
var frame={}
var frame_text=""
# A receipt and the final visual snapshot may arrive in the same tick.
var _terminal_key=""
var _terminal_frame=""
var revision=0
var last_retry=0
var last_order=0
var pending_order={}
var order_started=0
var order_due=0
var order_retries=0
var inbox={}
var streams={}
var transport:Callable
var hosting=false
var guest=false
var live=false
var note=""
var changed=false
var dirty=false
var ally={}
var ready=false
var account=""
var online=false
var failure=""
# Lobby-only playback. A scene can never launch a fight or modify a save.
var intro=-1
var triggered=false
var last_door=false
var ready_seq=0
var preparing=false
var prepare_time=0
var awaiting_map=false
var running=false
var peer_ready=false
var pending=0
var cache_wire=preload("res://SpireFrontier/demo/cache_wire.gd").new()
var game
var endpoint:
	get:return peers.values()[0].name if peers else ""
var remote:
	get:return peers.values()[0].player if peers else null

func _init(model):
	game=model

func take_terminal(key):
	if key!=_terminal_key:return ""
	var text=_terminal_frame
	_terminal_key=""
	_terminal_frame=""
	return text

func clear_link():
	if frame.get("terminal",false)==true:
		_terminal_key=frame.key
		_terminal_frame=frame_text
	intro=-1
	triggered=false
	last_door=false
	frame={}
	frame_text=""
	revision=0
	last_retry=0
	last_order=0
	pending_order={}
	inbox.clear()
	streams.clear()

func steam(op,arg="",data=PackedByteArray(),channel=1):
	if not transport.is_valid():return {"error":"请从 Steam 启动游戏后使用好友联机。"}
	return transport.call(op+("@"+str(channel) if channel>1 else ""),arg,data)

func now():return Time.get_ticks_msec()
func trace_step(step):
	# No Steam IDs, names, tickets, save data or packet contents in diagnostics.
	print("[SpireFrontier][Party] %dms "%now()+step)

func can_start():
	return hosting and live and not running and failure=="" and game.deck_shortfall()==0 and peer_ready and not peers.is_empty() and peers.values().all(func(c):return c.live and c.ready and c.player!=null and not c.stale)

func inform(t):
	note=t
	changed=true

func connection(i,id,name,token):
	return {"slot":i,"id":id,"name":name,"token":token,"nonce":"","player":null,"live":false,
		"connected":false,"connecting":false,"ready":false,"ack":0,"created":now(),"stale":false,"arrived":false,"last":now(),"sent":now(),"buf":PackedByteArray(),"incoming":-1}

func invited(id):
	return peers.values().any(func(c):return c.id==id)

func connect_friend(friend_id="",paste=false):
	if game.s.stage!="camp" or guest or running or peers.size()>=MAX_PLAYERS-1:return false
	var create=friend_id!=""
	if (hosting and not create) or invited(friend_id):return false
	var i=1 if create else 0
	while peers.has(i):i+=1
	trace_step(("invite" if create else "paste" if paste else "join")+" seat="+str(i))
	var result=steam("invite" if create else "paste" if paste else "join",friend_id,PackedByteArray(),maxi(i,1))
	if result.has("error"):
		steam("close","",PackedByteArray(),maxi(i,1))
		failure=result.error
		trace_step("request failed seat="+str(i)+" "+failure)
		inform(failure)
		return false
	failure=""
	peers[i]=connection(i,friend_id,result.name,result.token)
	guest=not create
	hosting=create
	peer_ready=false
	if hosting:update_roster(roster_for_host())
	inform("邀请已发出，等待好友入队" if create else "正在连接队长…")
	return true

func proof(c,role):
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256,c.token.to_utf8_buffer(),(PROTOCOL+role+c.nonce+game.fingerprint).to_utf8_buffer()).hex_encode()

func members():
	var group={0:game}
	for i in peers:
		if peers[i].live and peers[i].player:group[i]=peers[i].player
	return group

func bind_members():
	var group=members().values()
	for person in group:person.set_party(group.filter(func(other):return other!=person))

func roster_for_host():
	var people=[game.current_status().merged({"slot":0,"name":account if account!="" else "队长","prepared":true,"arrived":true})]
	for i in peers:
		var c=peers[i]
		if not c.live:continue
		var info=c.player.current_status() if c.player else {"pos":-1,"stage":"camp","hp":0,"max":0}
		if c.player and c.player.s.has("assist"):
			info.pos=c.player.s.assist.to
			info.stage="assist"
		people.append(info.merged({"slot":i,"name":c.name,"prepared":c.ready,"arrived":c.arrived,"stale":c.stale}))
	if game.s.has("assist"):
		people[0].stage="assist"
		people[0].pos=game.s.assist.to
	return people

func others():
	return roster.filter(func(m):return m.slot!=me)

func at_place(pos):
	return others().filter(func(m):return m.pos==pos)

func has_battle(pos):
	return at_place(pos).any(func(m):return m.stage=="battle")

func update_roster(people):
	roster=people
	var friends=others()
	ally=friends.front() if friends else {}
	changed=true

func stop(msg="已离开联机"):
	if peers:trace_step("room closed")
	failure=""
	preparing=false
	awaiting_map=false
	for i in peers:steam("close","",PackedByteArray(),maxi(1,i))
	if running:
		# The host keeps the local pile when the last guest disconnects.
		if hosting:game.s.erase("cache_copy")
		game.depart()
		if game.in_engine() and game.s.has("receipt"):game.settle(game.s.receipt)
		dirty=true
	for c in peers.values():
		if c.player:c.player.pair(null)
	peers.clear()
	clear_link()
	guest=false
	hosting=false
	live=false
	running=false
	ready=false
	peer_ready=false
	me=0
	pending=0
	cache_wire.clear()
	update_roster([])
	inform(msg)

func disconnect_peer(msg,slot=0,intentional=false):
	trace_step("disconnect seat="+str(slot)+" "+msg)
	var lost=not intentional and not running
	if guest or slot==0 or peers.size()<=1:
		stop(msg)
		if lost:failure=msg
		return
	if lost:failure=msg
	var c=peers.get(slot)
	if not c:return
	if running and c.player:
		var state=c.player.s
		if state.has("reinforcement"):release(c.player)
		if state.has("assist"):
			var owner=members().get(state.assist.leader)
			if owner and owner.s.has("reinforcement"):
				owner.s.reinforcement.erase(str(slot))
				if owner.s.reinforcement.is_empty():owner.s.erase("reinforcement")
			if owner==game:
				inbox.erase(slot)
				streams.erase(slot)
		c.player.leave_cache()
		c.player.depart()
	steam("close","",PackedByteArray(),slot)
	peers.erase(slot)
	live=peers.values().any(func(p):return p.live)
	if running:bind_members()
	publish()
	inform(msg)

func send_obj(packet,dest=0):
	var c=peers.get(dest)
	if not c or not c.connected:return
	var raw=JSON.stringify(packet).to_utf8_buffer()
	if raw.size()>1048576:
		disconnect_peer("数据过大，连接已断开",dest)
		return
	# Lobby and control messages remain small. Compress full inventories and
	# combat snapshots once per recipient, with an explicit bounded output size.
	var bytes=PackedByteArray()
	var compressed=raw.size()>=1024
	bytes.resize(8 if compressed else 4)
	if compressed:
		bytes.encode_u32(4,raw.size())
		bytes.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	else:bytes.append_array(raw)
	bytes.encode_u32(0,(bytes.size()-4) | (0x80000000 if compressed else 0))
	var result=steam("send","",bytes,maxi(1,dest))
	if result.has("error"):
		disconnect_peer(result.error,dest)
		return
	c.sent=now()

func start_intro(i):
	if i<0 or i>8 or not can_start() or game.s.stage!="camp":return false
	var issue=game.Finale.gate_issue(game,i)
	if issue:
		inform(issue)
		return false
	for member in peers.values():
		issue=game.Finale.gate_issue(member.player,i)
		if issue:
			inform("%dP  ·  "%(member.slot+1)+issue)
			return false
	intro=i
	triggered=false
	last_door=i<8 and game.s.finale.gates.size()==7 and game.Finale.MAPS[i] not in game.s.finale.gates
	publish()
	return intro==i

func cue_intro():
	if not hosting or intro<0 or running:return
	triggered=true
	publish()

func cancel_intro():
	if not hosting or intro<0:return
	intro=-1
	triggered=false
	publish()

func publish():
	if not hosting:return
	# The host keeps the persistent pile when joining a guest already on site.
	if running and game.at_cache() and game.s.get("cache_copy",false):
		game.s.erase("cache_copy")
		for person in game.cache_neighbors(game.s.pos):person.s.cache_copy=true
	peer_ready=live and peers.values().all(func(c):return c.live and c.ready and c.player!=null)
	if running or not can_start():
		intro=-1
		triggered=false
	update_roster(roster_for_host())
	for i in peers.keys():
		var c=peers.get(i)
		if not c or not c.live:continue
		if running and c.player:send_obj({"t":"state","s":c.player.s,"roster":roster},i)
		else:send_obj({"t":"lobby","map":game.s.map,"roster":roster,"ready":c.ready,"ack":c.ack,"intro":intro,"triggered":triggered,"last_door":last_door},i)
	if running and members().values().all(func(m):return m.s.stage=="camp"):end_session()

func end_session():
	trace_step("all returned to camp")
	preparing=false
	awaiting_map=false
	pending=0
	cache_wire.clear()
	game.pair(null)
	for c in peers.values():
		if c.player:c.player.pair(null)
		c.player=null
		c.ready=false
		c.arrived=false
	running=false
	ready=false
	peer_ready=false
	clear_link()
	inform("全员已回营，可再次准备")
	if hosting:publish()

# Share the guest's equipped gear, owned relics and active objective for settlement.
# Card storage, reserve potions, reputation and workshop levels stay local.
func prepare():
	if not live or not guest or running or preparing:return
	var err=game.launch_issue() if not ready else ""
	if err!="":
		inform(err)
		return
	ready_seq+=1
	prepare_time=now()
	preparing=true
	trace_step("request ready="+str(not ready)+" seq="+str(ready_seq))
	inform("等待队长确认…")
	send_obj({"t":"ready","seq":ready_seq,"on":not ready,"deck":game.s.deck,"potions":game.s.potions,"relics":game.s.relics,
		"pael":game.s.get("pael",{}),"finale":game.s.finale,"chronicle":game.Chronicle.pack(game.s),"vault":game.s.vault,"invite":game.s.invite,"clue":game.s.clue,"quest":game.s.quest,"crew":game.s.crew,"level":game.s.lv,"xp":game.s.xp,"fed":game.s.get("fed",0),"armor":game.s.armor})

func receive_loadout(d,c):
	c.ready=false
	c.player=null
	if not d.get("on"):return true
	var m=Model.new()
	m.native_engine=game.native_engine
	m.watcher=game.watcher
	m.cards=game.cards
	m.world=game.world
	m.rng.randomize()
	m.fresh()
	m.s.map=game.s.map
	m.s.stash=[]
	for tag in ["deck","relics","potions","crew"]:
		if not d.get(tag) is Array or (tag in ["crew","relics"] and d[tag].size()>64):return false
		for k in d[tag]:
			if not k is String:return false
			match tag:
				"deck":
					if not m.valid_card(k) or "@" in k:return false
				"crew":
					if not m.world.npc.has(k):return false
				"potions":
					if not m.world.potions.has(k):return false
				"relics":
					if not m.valid_relic(k):return false
		m.s[tag]=d[tag]
	if not str(d.get("level")).is_valid_int() or not str(d.get("armor")).is_valid_int():return false
	m.s.invite=d.get("invite","")
	m.s.clue=d.get("clue",false)
	if not m.s.clue is bool or not m.s.invite is String:return false
	if m.s.invite!="" and (m.s.invite not in m.Jobs.INVITES or m.s.invite in m.s.crew):return false
	if m.s.relics.size()>m.RELIC_LIMIT or not d.get("vault",[]) is Array:return false
	for key in d.get("vault",[]):
		if not m.valid_relic(key):return false
	m.s.vault=d.get("vault",[])
	m.s.quest=d.get("quest","return" if "铁甲战士" in m.s.crew else "search")
	if m.s.quest not in ["search","return","done"] or (m.s.quest=="search")==("铁甲战士" in m.s.crew):return false
	if d.has("chronicle") and not m.Chronicle.load_party(m,d.chronicle):return false
	if not m.Pael.load_party(m,d):return false
	if d.has("finale"):
		if not m.Finale.valid(m,d.finale):return false
		m.s.finale=d.finale.duplicate(true)
	m.s.lv=clampi(int(d.level),1,1000)
	m.s.armor=clampi(int(d.armor),0,8)
	m.s.fed=clampi(int(str(d.get("fed",0))),0,10000)
	for mat in m.world.materials.values():m.s[mat.stock]=0
	# The host settles the guest's new level before applying returning gear caps.
	if not str(d.get("xp",0)).is_valid_int():return false
	m.s.xp=int(d.get("xp",0))
	if m.s.xp<0 or m.s.xp>=60*m.s.lv:return false
	m.s.wins=0
	if m.launch_issue()!="":return false
	c.player=m
	c.ready=true
	return true

func receive_state(d):
	var incoming_state=game.integers(d.s)
	if not incoming_state.get("stage") in ["battle","map","loot","report","rescue","event","camp"]:return
	if not running:
		var opening_offer=incoming_state.stage=="loot" and incoming_state.get("pos",-1)==0 and not incoming_state.get("offers",[]).is_empty()
		if (incoming_state.stage!="map" and not opening_offer) or not ready:
			disconnect_peer("未能同步出发状态，请返回营地重新组队")
			return
		running=true
		ready=false
		preparing=false
		awaiting_map=true
	var old=game.s
	if old.has("receipt") and old.get("battle_key")==incoming_state.get("battle_key"):
		incoming_state.receipt=old.receipt
	if old.stage!="report" and incoming_state.stage=="report":
		for key in game.stock_keys()+["wins"]:incoming_state[key]+=old[key]
		incoming_state.stash=old.stash+incoming_state.stash
	else:
		for key in game.stock_keys()+["xp","wins","stash","lv"]:incoming_state[key]=old[key]
	# The guest keeps a personal bestiary. Never reveal a teammate's sightings.
	for id in old.get("seen",[]):
		if id not in incoming_state.seen:incoming_state.seen.append(id)
	# Camp knowledge is local. The host transmits only plans extracted this trip.
	incoming_state.recipes=old.recipes
	for id in old.known_materials:
		if id not in incoming_state.known_materials:incoming_state.known_materials.append(id)
	incoming_state.plans=old.plans+incoming_state.plans if old.stage!="report" and incoming_state.stage=="report" else old.plans
	incoming_state.bench=old.bench
	# The host starts each guest with an empty reserve. Merge only newly banked
	# bottles once, on the first settlement after the temporary belt expires.
	incoming_state.bottles=old.bottles+incoming_state.bottles if old.stage!="report" and incoming_state.stage=="report" else old.bottles
	incoming_state.rep=old.rep
	incoming_state.shortcut=old.shortcut
	# Returned proofs from retired missions are local to this adventurer.
	incoming_state.legacy_missions=old.legacy_missions
	incoming_state.contracts=old.contracts
	incoming_state.boards=old.boards
	if old.stage!="report" and incoming_state.stage=="report" and incoming_state.wins>old.wins:
		for k in game.Chronicle.PEOPLE:game.Chronicle.draw(game,k,true)
	incoming_state.errands=old.errands
	if old.stage=="camp" and incoming_state.stage=="camp":return
	# A publish triggered by the host's own move may cross a guest action
	# in flight. Only a new guest revision acknowledges that action.
	if incoming_state.serial!=old.serial or (d.get("cache_refresh",false) and cache_wire.request.get("retry",false)):
		pending=0
		if cache_wire.request:cache_wire.finish(self,"refreshed")
	if not incoming_state.has("assist") and not incoming_state.has("reinforcement"):clear_link()
	game.s=incoming_state
	game.Chronicle.Blueprints.sync(game,old)
	if old.stage!="report" and incoming_state.stage=="report":game.notify_levels(old.lv)
	if awaiting_map:
		awaiting_map=false
		trace_step("map applied seat="+str(me))
		send_obj({"t":"arrived"})
	if incoming_state.stage=="camp" and old.stage=="report":game.refill_gifts()
	dirty=true

# The expedition host assigns a reservation to exactly one combat owner.
func reserve(a,owner,id,slot):
	if a==game:clear_link()
	a.leave_cache()
	a.s.assist={"key":owner.s.battle_key,"to":owner.s.pos,"leader":id,"slot":slot}
	var seats=owner.s.get("reinforcement",{})
	seats[str(slot)]=a.engine_request(owner.s)
	if owner.s.enemy.id==game.Finale.LAST:a.s.assist.order=owner.s.finale.gates.duplicate()
	owner.s.reinforcement=seats
	a.s.serial+=1
	return true

func route(slot,op,arg,who=0):
	var group=members()
	var a=group[slot]
	if a.s.has("assist"):return a.refuse("正在增援队友")
	if running and a.native_engine and op in ["move","hidden"] and a.s.stage=="map":
		var to=0 if op=="hidden" else int(arg)
		for id in group:
			var owner=group[id]
			if id==slot or not owner.in_engine() or owner.s.pos!=to or owner.s.map!=a.s.map:continue
			if op=="hidden":
				if a.s.pos!=0 or owner.s.enemy.id!=game.Finale.wild_id(game.Finale.MAPS.find(a.s.map)):return false
			elif not a.neighbors().has(to):return a.refuse("只能走到相连的地点")
			return reserve(a,owner,id,slot)
	if op=="abandon" and a.s.has("reinforcement"):release(a)
	return a.act(op,arg,who)

func release(leader):
	leader.s.erase("reinforcement")
	if leader==game:clear_link()
	for other in members().values():
		if other.s.has("assist") and other.s.assist.key==leader.s.get("battle_key"):
			other.s.erase("assist")
			if other.s.has("door"):game.Finale.close_gate(other,false,true)
			else:
				if other.cache_neighbors(other.s.pos):other.enter_cache()
				other.s.news="增援结束，留在原地"
			other.s.serial+=1
			if other==game:clear_link()

func settle_team(leader,receipt):
	if not leader.can_settle(receipt):return false
	var results=receipt.get("supports",{})
	if not results is Dictionary or results.size()>=MAX_PLAYERS:return false
	var group=members()
	var accepted=[]
	for k in results:
		if not k in ["0","1","2","3"]:return false
		var other=group.get(int(k))
		if not other:continue # A disconnect can cross the final receipt.
		if other==leader or not other.s.has("assist") or other.s.assist.key!=leader.s.battle_key:return false
		if other.s.assist.to!=leader.s.pos or other.s.map!=leader.s.map:return false
		var same_exit=other.s.pos==0 and leader.s.pos==0 and game.Finale.boss_name(leader.s.enemy.id)!=""
		if not same_exit and not other.neighbors().has(leader.s.pos):return false
		if other.s.get("door")!=leader.s.get("door"):return false
		if not other.valid_result(results[k],leader.s.battle_key):return false
		accepted.append(k)
	# Validate all receipts before charging anyone durability or moving them.
	for k in accepted:
		var other=group[int(k)]
		if other.s.pos==leader.s.pos:
			other.fight(leader.s.enemy.id,"boss")
			other.s.battle_key=leader.s.battle_key
		elif not other.move(leader.s.pos,0,leader.s):return false
		other.s.erase("assist")
		if other==game:clear_link()
		if not other.settle(results[k]):return false
	release(leader)
	return leader.settle(receipt)

func cancel_join():
	if not game.s.has("reinforcement"):return
	if guest:send_obj({"t":"cancel","key":game.s.battle_key})
	else:
		release(game)
		publish()

func to_slot(packet,slot):
	if guest:send_obj(packet)
	else:send_obj(packet,slot)

func send_snapshot(key,slot,payload):
	if not live or not running or payload=="":return
	var stream=streams.get(slot,{"revision":0})
	stream.revision+=1
	stream.body=payload
	stream.last=now()
	streams[slot]=stream
	to_slot({"t":"coframe","key":key,"dest":slot,"rev":stream.revision,"body":payload,"hash":payload.sha256_text()},slot)

func resync():
	if now()-last_retry<500:return
	last_retry=now()
	to_slot({"t":"resync","key":game.s.assist.key,"seat":me},game.s.assist.leader)

func send_order(op,id=-1,target=-1):
	if not live or not game.s.has("assist") or frame.get("key")!=game.s.assist.key:return false
	if frame.ack!=last_order or (not frame.active and op!="choose"):return false
	last_order+=1
	pending_order={"t":"coinput","key":frame.key,"seat":me,"op":op,"turn":frame.turn,"choice":frame.choice,"seq":last_order,"id":id,"target":target}
	order_started=now()
	order_due=order_started+800
	order_retries=0
	to_slot(pending_order,game.s.assist.leader)
	return true

# A frame can be consumed while the native room is still starting. Retry the
# same sequence, never a fresh play. The combat owner accepts each seq once.
func retry_order():
	if not live or not running or game.s.get("assist",{}).get("key")!=pending_order.key or frame.get("terminal",false):
		pending_order={}
		return
	order_retries+=1
	order_due=now()+mini(4800,800<<mini(3,order_retries))
	to_slot(pending_order,game.s.assist.leader)
	resync()
	trace_step("combat retry seq=%d attempt=%d"%[last_order,order_retries])

func engine_result(receipt):
	if not game.can_settle(receipt):return false
	if live and running and guest:
		game.s.receipt=receipt
		send_obj({"t":"resolved","result":receipt})
	else:
		if not settle_team(game,receipt):return false
		publish()
	dirty=true
	changed=true
	return true

func action(op,arg="",actor=0):
	if live and running and game.s.stage=="camp":
		inform("同伴仍在探索，留在房间可查看进度")
		return false
	if guest and running:
		if not live:return false
		if cache_wire.request:return cache_wire.enqueue(self,op,arg)
		if pending>now():return false
		if cache_wire.handles(game,op):cache_wire.start(self,op,arg)
		pending=now()+2200
		send_obj({"t":"act","op":op,"a":str(arg),"seq":game.s.serial})
		return true
	if op in ["gate","launch"] and failure!="":
		inform(failure)
		return false
	if op in ["gate","launch"] and guest:
		prepare()
		return false
	if guest and (ready or preparing):
		inform("先取消准备再更换配装")
		return false
	if op in ["gate","launch"] and hosting:
		if op=="gate" and str(arg) not in ["0","1","2","3","4","5","6","7","8"]:return false
		var blocked=game.Finale.gate_issue(game,int(arg)) if op=="gate" else game.launch_issue()
		if blocked!="":
			inform(blocked)
			return false
		if not can_start():
			inform("等待所有队友入队并准备，或取消未接受的邀请")
			return false
		for c in peers.values():
			c.player.s.map=game.s.map
			blocked=game.Finale.gate_issue(c.player,int(arg)) if op=="gate" else c.player.launch_issue()
			if blocked!="":
				inform("%dP  ·  "%(c.slot+1)+blocked)
				return false
		bind_members()
		# All members are validated before anyone leaves camp.
		for c in peers.values():
			var launched=c.player.launch(int(arg),true) if op=="gate" else c.player.act("launch")
			if not launched:
				disconnect_peer("队伍出发失败，请重新组队")
				return false
			c.arrived=false
		running=true
		trace_step("leader launch players="+str(peers.size()+1))
	if route(0,op,arg,actor):
		if op=="gate" and running:
			for slot in peers:reserve(peers[slot].player,game,0,slot)
		if op=="launch" and running and game.s.has("layout"):
			for c in peers.values():
				c.player.s.layout=game.s.layout.duplicate(true)
				c.player.s.charted=[]
				c.player.remember_sight(0)
		dirty=true
		changed=true
		note=""
		if not (hosting and running and cache_wire.publish(self,0,op)):publish()
		return true
	inform(game.reason if game.reason!="" else "此时无法操作")
	return false

func usable_frame(f):
	if not f is Dictionary or f.get("key")!=game.s.assist.key:return false
	if f.has("terminal") and (not f.terminal is bool or not f.get("victory") is bool or f.get("active")!=false):return false
	if not f.get("scene") in game.world.native_encounters.values():return false
	if not f.get("impacts") is Array or f.impacts.size()>48:return false
	if not f.get("fx") is Array or f.fx.size()>80:return false
	var fx_seq=0
	for cue in f.fx:
		if not cue is Dictionary or not cue.get("seq") is int or cue.seq<=fx_seq:return false
		if not cue.get("kind") is String or not cue.get("args") is Array or cue.args.size()>6 or cue.get("layer") not in [0,1,2]:return false
		fx_seq=cue.seq
	var impact_seq=0
	for hit in f.impacts:
		if not hit is Dictionary or not hit.get("blocked") is bool:return false
		for k in ["seq","damage","target"]:
			if not hit.get(k) is int or hit[k]<0 or hit[k]>2147483647:return false
		if hit.seq<=impact_seq or (hit.blocked and hit.damage!=0):return false
		impact_seq=hit.seq
	if not f.get("piles") is Array or f.piles.size()!=5 or not f.get("rng") is Dictionary:return false
	var slots={}
	for pile in f.piles:
		if not pile is Dictionary or not pile.get("name") is String or slots.has(pile.name):return false
		if not pile.get("cards") is Array or pile.cards.size()>1024:return false
		slots[pile.name]=pile.cards.size()
	if slots.get("Draw")!=f.get("draw") or slots.get("Discard")!=f.get("discard"):return false
	for k in ["active","done","enemy"]:
		if not f.get(k) is bool:return false
	for k in ["choice","ack","turn","round","energy","draw","discard","min","max","count"]:
		if not f.get(k) is int:return false
	for k in ["team","foes","hand","potions","pick"]:
		if not f.get(k) is Array or f[k].size()>256:return false
		for item in f[k]:
			if not item is Dictionary:return false
	if f.team.size()<2 or f.team.size()>7 or f.foes.size()>32:return false
	for m in f.team+f.foes:
		if not m.get("hp") is int or not m.get("max") is int or m.max<=0 or not m.get("block") is int or not m.get("powers") is String:return false
	for a in f.team:
		if not a.get("done") is bool:return false
	for e in f.foes:
		if not e.get("id") is int or not e.get("name") is String or not e.get("title") is String or not e.get("intent") is String or not e.get("valid") is bool:return false
	if not game.valid_relic_uses(f.get("relicUses")):return false
	var spent=f.get("spentRelics")
	if not spent is Array or spent.size()>game.s.relics.size():return false
	var last=-1
	for slot in spent:
		if not slot is int or slot<=last or slot>=game.s.relics.size() or not game.active_item(game.s.relics[slot]):return false
		last=slot
	for p in f.potions:
		if not p.get("id") is int or p.id<0 or p.id>=game.s.bag.size() or not game.world.potions.has(game.s.bag[p.id]) or not p.get("aim") is bool:return false
	for c in f.hand+f.pick:
		if not c.get("id") is int or not c.get("key") is String or not c.get("title") is String or not c.get("fee") is int:return false
	for c in f.hand:
		if not c.get("playable") is bool or not c.get("aim") is bool:return false
	for c in f.pick:
		if not c.get("chosen") is bool:return false
	return true

func combat_packet(d,src):
	if not running:return
	if d.t=="coframe":
		if not guest:
			var group=members()
			var owner=group.get(src)
			if not owner or not owner.in_engine() or owner.s.battle_key!=d.get("key"):return
			var target=group.get(int(d.get("dest",-1)))
			if not target or target.s.get("assist",{}).get("key")!=owner.s.battle_key:return
			if target!=game:
				send_obj(d,int(d.dest))
				return
		if not game.s.has("assist") or d.get("key")!=game.s.assist.key or int(d.get("dest",-1))!=me:return
		var stamp=d.get("rev")
		if not (stamp is int or stamp is float) or int(stamp)<=revision:return
		var raw=d.get("body")
		if not raw is String or raw.sha256_text()!=d.get("hash"):
			resync()
			return
		var snapshot=game.integers(JSON.parse_string(raw))
		if usable_frame(snapshot) and snapshot.ack<=last_order and snapshot.ack>=frame.get("ack",0):
			revision=int(stamp)
			if pending_order and snapshot.ack==last_order:
				trace_step("combat "+str(pending_order.op)+" seq=%d ack=%dms retries=%d"%[last_order,now()-order_started,order_retries])
				pending_order={}
			if frame_text!=raw:
				frame_text=raw
				frame=snapshot
				changed=true
		else:resync()
		return
	if not guest:
		var sender=members().get(src)
		if not sender or not sender.s.has("assist") or sender.s.assist.key!=d.get("key"):return
		d.seat=src
		if sender.s.assist.leader!=me:
			send_obj(d,sender.s.assist.leader)
			return
	var seat=int(d.get("seat",-1))
	if not game.s.get("reinforcement",{}).has(str(seat)) or d.get("key")!=game.s.battle_key:return
	if d.t=="resync":
		if streams.has(seat) and now()-streams[seat].last>500:send_snapshot(game.s.battle_key,seat,streams[seat].body)
		return
	if not inbox.has(seat):inbox[seat]=[]
	if inbox[seat].size()<4 and d.get("op") in ["play","potion","end","choose","relic"] and JSON.stringify(d).length()<384:
		for field in ["seq","id","turn","target","choice"]:
			if not (d.get(field) is float or d.get(field) is int) or abs(d[field])>2147483647:return
		for order in inbox[seat]:
			if int(JSON.parse_string(order).seq)==int(d.seq):return
		inbox[seat].append(JSON.stringify(game.integers(d)))

func decode(d,src=0):
	if not d is Dictionary or not d.get("t") is String:
		disconnect_peer("数据格式错误",src)
		return
	var c=peers.get(src)
	if not c or not c.live:
		if not c:return
		if guest and d.t=="hello":
			if d.get("v")!=PROTOCOL or d.get("content")!=game.fingerprint or int(d.get("slot",0)) not in [1,2,3]:
				trace_step("hello mismatch protocol="+str(d.get("v")==PROTOCOL)+" content="+str(d.get("content")==game.fingerprint))
				steam("mismatch")
				disconnect_peer("版本或数据不同，请双方安装完整的 v0.37.1 并重启游戏")
				return
			me=int(d.slot)
			trace_step("hello matched seat="+str(me))
			c.nonce=str(d.get("nonce",""))
			send_obj({"t":"key","key":proof(c,"join")})
		elif hosting and d.t=="key":
			if d.get("key")!=proof(c,"join") or game.s.stage!="camp" or running:
				disconnect_peer("邀请已过期，请重新邀请。",src)
				return
			send_obj({"t":"ok","key":proof(c,"host")},src)
			if not peers.has(src):return
			c.live=true
			live=true
			trace_step("authenticated guest seat="+str(src))
			inform("队友已入队，等待准备")
			publish()
		elif guest and d.t=="ok" and d.get("key")==proof(c,"host"):
			c.live=true
			live=true
			trace_step("joined seat="+str(me))
			inform("已入队，请完成整备后准备")
		else:disconnect_peer("连接失败，请重新发送 Steam 邀请",src)
		return
	if d.t=="ping":return
	if d.t in ["coinput","coframe","resync"]:
		combat_packet(d,src)
		return
	if guest:
		if d.t=="cache":
			cache_wire.receive(self,game.integers(d))
		elif d.t in ["state","lobby"] and d.get("roster") is Array:
			update_roster(game.integers(d.roster))
			if d.t=="state" and d.get("s") is Dictionary and d.s.get("schema")==2:
				intro=-1
				triggered=false
				receive_state(d)
			elif d.t=="lobby":
				if running:end_session()
				if game.s.stage=="camp" and d.get("map") in game.world.maps and game.s.map!=d.map:
					game.s.erase("layout")
					game.s.map=d.map
					changed=true
				var ack=int(d.get("ack",0))
				if not preparing or ack==ready_seq:
					ready=d.get("ready",false)
					if preparing:trace_step("confirmed ready="+str(ready)+" seq="+str(ack))
					preparing=false
				var number=d.get("intro",-1)
				intro=int(number) if ready and (number is float or number is int) and number>=0 and number<=8 and number==int(number) else -1
				triggered=intro>=0 and d.get("triggered",false)==true
				last_door=intro>=0 and d.get("last_door",false)==true
			if live:inform("")
		elif d.t=="error":
			if cache_wire.request:cache_wire.finish(self,"rejected")
			pending=0
			inform(str(d.get("msg","")).left(60))
		return
	if d.t=="arrived" and running and not c.arrived:
		c.arrived=true
		trace_step("map confirmed seat="+str(src))
		publish()
		return
	if d.t=="ready" and not running:
		var seq=d.get("seq")
		if not (seq is float or seq is int) or int(seq)<=c.ack or not d.get("on") is bool:return
		c.ack=int(seq)
		if not receive_loadout(game.integers(d),c):
			publish()
			send_obj({"t":"error","msg":"请检查配装和背包容量"},src)
			trace_step("loadout invalid seat="+str(src))
			inform("同伴配装或背包容量无效")
			return
		trace_step("ready="+str(c.ready)+" seat="+str(src))
		inform("同伴已准备" if c.ready else "同伴正在整备")
		publish()
		return
	var person=c.player
	if not running or not person or person.s.stage=="camp":return
	if d.t=="cache_refresh":
		cache_wire.refresh(self,src)
		return
	if d.t=="cancel" and person.s.has("reinforcement") and d.get("key")==person.s.battle_key:
		release(person)
		publish()
		return
	if d.t=="resolved":
		if settle_team(person,game.integers(d.get("result"))):
			dirty=true
			changed=true
		elif person.in_engine() and d.get("result") is Dictionary and d.result.get("key")==person.s.battle_key:
			disconnect_peer("战斗结算校验失败，该玩家已转为单人",src)
			return
		publish()
		return
	if d.t!="act" or not d.get("op") in ["keep_curse","skip_curse","read_trace","read_key_story","hidden","search_cache","inspect_site","secure","unseal","play","choose","field_add","field_store","field_wear","field_stow","fire_repair","swap","reward","reroll","event","end","move","take","take_all","unpack","use","pass","drop","recruit","skip","exit","abandon","camp"]:return
	if typeof(d.get("a"))!=TYPE_STRING or d.a.length()>8:return
	if d.op=="fire_repair":
		if d.a.count("/")!=1 or d.a.get_slice("/",0) not in ["deck","bag"] or not d.a.get_slice("/",1).is_valid_int():return
	elif d.op!="swap" and d.a!="" and not d.a.is_valid_int():return
	if d.get("seq")!=person.s.serial:
		if cache_wire.handles(person,d.op):cache_wire.refresh(self,src)
		else:publish()
		send_obj({"t":"error","msg":"队伍状态刚更新，请重新选择"},src)
		return
	if route(src,d.op,d.a):
		if cache_wire.publish(self,src,d.op):return
		dirty=true
		changed=true
		note=""
		publish()
	else:send_obj({"t":"error","msg":person.reason},src)

func tick():
	if preparing and now()-prepare_time>20000:
		disconnect_peer("队长未确认准备状态，请重新组队")
		return
	for i in peers.keys():
		if peers.has(i):poll_peer(i,peers[i])
	if pending_order and now()>=order_due:retry_order()
	if guest and cache_wire.request and now()>=pending:
		cache_wire.retry(self)
	if live and running and game.s.has("reinforcement"):
		for i in streams.keys():
			if game.s.get("reinforcement",{}).has(str(i)) and now()-streams[i].last>3200:send_snapshot(game.s.battle_key,i,streams[i].body)

func poll_peer(i,c):
	var status=steam("poll","",PackedByteArray(),maxi(1,i))
	if status.has("error"):
		disconnect_peer(status.error,i)
		return
	if status.state=="waiting" and hosting and not c.connected:
		if now()-c.created>=INVITE_MS:
			disconnect_peer("邀请已过期，请重新邀请",i)
			return
		c.last=now()
		return
	if now()-c.last>(90000 if c.live else 35000):
		disconnect_peer("好友连接超时",i)
		return
	if status.state=="connecting" and not c.connecting:
		c.connecting=true
		changed=true
	if status.state!="connected":return
	if not c.connected:
		c.connected=true
		trace_step("connected, checking version seat="+str(i))
		changed=true
		c.last=now()
		if hosting:
			c.nonce=Crypto.new().generate_random_bytes(16).hex_encode()
			send_obj({"t":"hello","nonce":c.nonce,"v":PROTOCOL,"content":game.fingerprint,"slot":i},i)
	if c.live and now()-c.sent>2600:send_obj({"t":"ping"},i)
	if not peers.has(i):return
	for chunk in status.chunks:
		if c.buf.size()+chunk.size()>2097152:
			disconnect_peer("联机数据过大",i)
			return
		c.buf.append_array(chunk)
	for j in 32:
		if c.incoming==-1:
			if c.buf.size()<4:break
			var header=c.buf.decode_u32(0)
			c.incoming=header & 0x7fffffff
			c.compressed=(header & 0x80000000)!=0
			c.buf=c.buf.slice(4)
			if c.incoming<=0 or c.incoming>(1048576 if running else 65536):
				disconnect_peer("无效的数据长度",i)
				return
		if c.buf.size()<c.incoming:break
		var raw=c.buf.slice(0,c.incoming)
		if c.compressed:
			var expected=raw.decode_u32(0) if raw.size()>4 else 0
			if expected<1 or expected>(1048576 if running else 65536):
				disconnect_peer("无效的压缩长度",i)
				return
			raw=raw.slice(4).decompress(expected,FileAccess.COMPRESSION_ZSTD)
			if raw.size()!=expected:
				disconnect_peer("联机数据解压失败",i)
				return
		var data=JSON.parse_string(raw.get_string_from_utf8())
		c.buf=c.buf.slice(c.incoming)
		c.incoming=-1
		decode(data,i)
		if not peers.has(i):return
		if c.live:c.last=now()
	if c.live and c.stale!=(now()-c.last>12000):
		c.stale=not c.stale
		trace_step("stale="+str(c.stale)+" seat="+str(i))
		changed=true
		if hosting:publish()
