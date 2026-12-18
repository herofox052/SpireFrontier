extends RefCounted

# One Steam friend. The host resolves actions, each player saves their own camp.
const PROTOCOL="sf19-2"
var frame={}
var frame_text=""
var revision=0
var last_snapshot=0
var last_retry=0
var inbox=[]
var last_order=0
func clear_link():
	frame={}
	frame_text=""
	revision=0
	last_snapshot=0
	last_retry=0
	last_order=0
	inbox.clear()
var transport:Callable
var connected=false
var hosting=false
var guest=false
var live=false
var code=""
var endpoint=""
var note=""
var changed=false
var dirty=false
var remote
var ally={}
var ready=false
var running=false
var peer_ready=false
const Model=preload("res://SpireFrontier/demo/expedition.gd")
var game
var buf=PackedByteArray()
var incoming=-1
var last=0
var sent=0
var pending=0
var nonce=""
func _init(model):
	game=model

func steam(op,arg="",data=PackedByteArray()):
	if not transport.is_valid():return {"error":"请从 Steam 启动游戏后使用好友联机。"}
	return transport.call(op,arg,data)

func now():return Time.get_ticks_msec()
func inform(t):
	note=t
	changed=true

func disconnect_peer(msg):
	clear_link()
	if hosting or guest:steam("close")
	connected=false
	hosting=false
	code=""
	endpoint=""
	nonce=""
	if live and running:
		game.depart()
		if game.in_engine() and game.s.has("receipt"):game.settle(game.s.receipt)
		dirty=true
	if remote:remote.pair(null)
	remote=null
	ally={}
	guest=false
	peer_ready=false
	ready=false
	running=false
	live=false
	buf=PackedByteArray()
	pending=0
	incoming=-1
	inform(msg)

func stop(msg="已离开联机"):
	disconnect_peer(msg)

func connect_friend(friend_id=""):
	if game.s.stage!="camp" or hosting or guest or live:return false
	var create=friend_id!=""
	var result=steam("invite" if create else "join",friend_id)
	if result.has("error"):
		steam("close")
		inform(result.error)
		return false
	code=result.token
	endpoint=result.name
	hosting=create
	guest=not create
	last=now()
	inform("已发送 Steam 邀请" if create else "正在连接好友…")
	return true

func proof(role):
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256,code.to_utf8_buffer(),(PROTOCOL+role+nonce+game.fingerprint).to_utf8_buffer()).hex_encode()

func send_obj(packet):
	if not connected:return
	var raw=JSON.stringify(packet).to_utf8_buffer()
	if raw.size()>1048576:
		disconnect_peer("数据过大，连接已断开")
		return
	var frame=PackedByteArray()
	frame.resize(4)
	frame.encode_u32(0,raw.size())
	frame.append_array(raw)
	var result=steam("send","",frame)
	if result.has("error"):
		disconnect_peer(result.error)
		return
	sent=now()

func publish():
	if not hosting or not live:return
	if running and remote:
		ally=remote.current_status()
		send_obj({"t":"state","s":remote.s,"ally":game.current_status()})
		if remote.s.stage=="camp" and game.s.stage=="camp":
			end_session()
	else:send_obj({"t":"lobby","ally":game.current_status(),"ready":peer_ready})

func end_session():
	pending=0
	game.pair(null)
	if remote:remote.pair(null)
	remote=null
	running=false
	ready=false
	peer_ready=false
	ally={}
	inform("双方已回营，可再次准备")
	if hosting:send_obj({"t":"lobby","ally":game.current_status(),"ready":false})

# Share the guest's equipped gear, owned relics and active objective for settlement.
# Card storage, reserve potions, reputation and workshop levels stay local.
func prepare():
	if not live or not guest or running:return
	var err=game.restriction()
	if err!="":
		inform(err)
		return
	ready=not ready
	send_obj({"t":"ready","on":ready,"deck":game.s.deck,"potions":game.s.potions,"relics":game.s.relics,
		"vault":game.s.vault,"invite":game.s.invite,"clue":game.s.clue,"quest":game.s.quest,"crew":game.s.crew,"level":game.s.lv,"fed":game.s.get("fed",0),"armor":game.s.armor})
	inform("等待房主出发" if ready else "已取消准备")

func receive_loadout(d):
	peer_ready=false
	if not d.get("on"):return true
	var m=Model.new()
	m.native_engine=game.native_engine
	m.cards=game.cards
	m.world=game.world
	m.rng.randomize()
	m.fresh()
	m.s.map=game.s.map
	m.s.stash=[]
	for tag in ["deck","relics","potions","crew"]:
		if not d.get(tag) is Array or d[tag].size()>64:return false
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
					var id=k.get_slice(":",0)
					if not m.world.relics.has(id) or not m.choices(id).has(m.grade(k)) or k!=id+":"+str(m.grade(k)):return false
		m.s[tag]=d[tag]
	if not str(d.get("level")).is_valid_int() or not str(d.get("armor")).is_valid_int():return false
	m.s.invite=d.get("invite","")
	m.s.clue=d.get("clue",false)
	if not m.s.clue is bool or not m.s.invite is String:return false
	if m.s.invite!="" and (m.s.invite not in m.Jobs.INVITES or m.s.invite in m.s.crew):return false
	if m.s.relics.size()>m.RELIC_LIMIT or not d.get("vault",[]) is Array or d.get("vault",[]).size()>m.world.relics.size():return false
	var owned={}
	for key in m.s.relics+d.get("vault",[]):
		if not key is String:return false
		var id=key.get_slice(":",0)
		if id in owned or not m.world.relics.has(id) or m.grade(key) not in m.choices(id) or key!=id+":"+str(m.grade(key)):return false
		owned[id]=true
	m.s.vault=d.get("vault",[])
	m.s.quest=d.get("quest","return" if "铁甲战士" in m.s.crew else "search")
	if m.s.quest not in ["search","return","done"] or (m.s.quest=="search")==("铁甲战士" in m.s.crew):return false
	m.s.lv=clampi(int(d.level),1,1000)
	m.s.armor=clampi(int(d.armor),0,8)
	m.s.fed=clampi(int(str(d.get("fed",0))),0,10000)
	for mat in m.world.materials.values():m.s[mat.stock]=0
	m.s.xp=0
	m.s.wins=0
	if m.restriction()!="" or m.occupied()>m.capacity():return false
	remote=m
	peer_ready=true
	ally=m.current_status()
	return true

func receive_state(d):
	var incoming_state=game.integers(d.s)
	if not incoming_state.get("stage") in ["battle","map","loot","report","rescue","event","camp"]:return
	if not running:
		if incoming_state.stage!="map" or not ready:return
		running=true
		ready=false
	var old=game.s
	if old.has("receipt") and old.get("battle_key")==incoming_state.get("battle_key"):
		incoming_state.receipt=old.receipt
	if old.stage!="report" and incoming_state.stage=="report":
		for key in game.stock_keys()+["xp","wins"]:incoming_state[key]+=old[key]
		incoming_state.stash=old.stash+incoming_state.stash
		while incoming_state.xp>=60*incoming_state.lv:
			incoming_state.xp-=60*incoming_state.lv
			incoming_state.lv+=1
	else:
		for key in game.stock_keys()+["xp","wins","stash","lv"]:incoming_state[key]=old[key]
	incoming_state.bench=old.bench
	incoming_state.bottles=old.bottles
	incoming_state.rep=old.rep
	incoming_state.errands=old.errands
	if old.stage=="camp" and incoming_state.stage=="camp":return
	# A publish triggered by the host's own move may cross a guest action
	# in flight. Only a new guest revision acknowledges that action.
	if incoming_state.serial!=old.serial:pending=0
	if not incoming_state.has("assist") and not incoming_state.has("reinforcement"):clear_link()
	game.s=incoming_state
	if incoming_state.stage=="camp" and old.stage=="report":game.refill_gifts()
	dirty=true

# Only the expedition host can reserve a neighbor. Movement and wear commit
# together with a matching native receipt, never at the time of reservation.
func route(a,other,op,arg,who=0):
	if a.s.has("assist"):return a.refuse("正在增援队友")
	if other and running and a.native_engine and op=="move" and a.s.stage=="map" and other.in_engine() and int(arg)==other.s.pos:
		if not a.neighbors().has(int(arg)):return a.refuse("只能走到相连的地点")
		clear_link()
		a.s.assist={"key":other.s.battle_key,"to":other.s.pos}
		other.s.reinforcement=a.engine_request(other.s)
		a.s.serial+=1
		return true
	if op=="abandon" and a.s.has("reinforcement"):release(a,other)
	return a.act(op,arg,who)

func release(leader,other):
	leader.s.erase("reinforcement")
	if other and other.s.has("assist"):
		other.s.erase("assist")
		other.s.serial+=1
		other.s.news="增援结束，留在原地"
	clear_link()

func resolve_pair(leader,other,receipt):
	if not leader.can_settle(receipt):return false
	if other and other.s.get("assist",{}).get("key")==leader.s.battle_key:
		if receipt.has("support"):
			if not other.valid_result(receipt.support,leader.s.battle_key):return false
			if not other.move(leader.s.pos,0,leader.s):return false
			other.s.erase("assist")
			if not other.settle(receipt.support):return false
		release(leader,other)
	return leader.settle(receipt)

func cancel_join():
	if not game.s.has("reinforcement"):return
	if guest:send_obj({"t":"cancel","key":game.s.battle_key})
	else:
		release(game,remote)
		publish()

func send_snapshot(key,payload):
	if not live or not running or payload=="":return
	revision+=1
	frame_text=payload
	last_snapshot=now()
	send_obj({"t":"coframe","key":key,"rev":revision,"body":payload,"hash":payload.sha256_text()})

func resync():
	if now()-last_retry<500:return
	last_retry=now()
	send_obj({"t":"resync","key":game.s.assist.key})

func send_order(op,id=-1,target=-1):
	if not live or not game.s.has("assist") or frame.get("key")!=game.s.assist.key:return false
	if frame.ack!=last_order or (not frame.active and op!="choose"):return false
	last_order+=1
	send_obj({"t":"coinput","key":frame.key,"op":op,"turn":frame.turn,"choice":frame.choice,"seq":last_order,"id":id,"target":target})
	return true

func engine_result(receipt):
	if not game.can_settle(receipt):return false
	if live and running and guest:
		game.s.receipt=receipt
		send_obj({"t":"resolved","result":receipt})
	else:
		if not resolve_pair(game,remote,receipt):return false
		publish()
	dirty=true
	changed=true
	return true

func action(op,arg="",actor=0):
	if live and running and game.s.stage=="camp":
		inform("同伴仍在探索，留在房间可查看进度")
		return false
	if guest and running:
		if not live or pending>now():return false
		pending=now()+2200
		send_obj({"t":"act","op":op,"a":str(arg),"seq":game.s.serial})
		return true
	if op=="launch" and guest:
		prepare()
		return false
	if guest and ready:
		inform("先取消准备再更换配装")
		return false
	if op=="launch" and hosting:
		if not live or not peer_ready or not remote:
			inform("等待好友加入并准备，单人出发请先关闭房间")
			return false
		if game.restriction()!="":
			inform(game.restriction())
			return false
		remote.s.map=game.s.map
		if remote.restriction()!="":
			inform("队友牌组不符合地图要求")
			return false
		game.pair(remote)
		remote.pair(game)
		running=true
		remote.act("launch")
	if route(game,remote,op,arg,actor):
		if op=="launch" and running:
			if game.s.has("layout"):
				remote.s.layout=game.s.layout.duplicate(true)
				remote.s.charted=[]
				remote.remember_sight(remote.s.pos)
		dirty=true
		changed=true
		note=""
		publish()
		return true
	inform(game.reason if game.reason!="" else "此时无法操作")
	return false

# The other machine may be the native battle owner. Ignore unrelated
# snapshots, and do not use foreign bottle indexes or paths for local UI.
func usable_frame(f):
	if not f is Dictionary or f.get("key")!=game.s.assist.key:return false
	if not f.get("scene") in game.world.native_encounters.values():return false
	if not f.get("impacts") is Array or f.impacts.size()>48:return false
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
	if f.team.size() not in [2,3] or f.foes.size()>32:return false
	for m in f.team+f.foes:
		if not m.get("hp") is int or not m.get("max") is int or m.max<=0 or not m.get("block") is int or not m.get("powers") is String:return false
	for a in f.team:
		if not a.get("done") is bool:return false
	for e in f.foes:
		if not e.get("id") is int or not e.get("name") is String or not e.get("title") is String or not e.get("intent") is String or not e.get("valid") is bool:return false
	for p in f.potions:
		if not p.get("id") is int or p.id<0 or p.id>=game.s.bag.size() or not game.world.potions.has(game.s.bag[p.id]) or not p.get("aim") is bool:return false
	for c in f.hand+f.pick:
		if not c.get("id") is int or not c.get("key") is String or not c.get("title") is String or not c.get("fee") is int:return false
	for c in f.hand:
		if not c.get("playable") is bool or not c.get("aim") is bool:return false
	for c in f.pick:
		if not c.get("chosen") is bool:return false
	return true

func decode(d):
	if not d is Dictionary or not d.get("t") is String:
		disconnect_peer("数据格式错误")
		return
	if not live:
		if guest and d.t=="hello":
			if d.get("v")!=PROTOCOL or d.get("content")!=game.fingerprint:
				stop("版本、地图或卡牌表不同，请使用同一份 Mod")
				return
			nonce=str(d.get("nonce",""))
			send_obj({"t":"key","key":proof("join")})
		elif hosting and d.t=="key":
			if d.get("key")!=proof("join"):
				disconnect_peer("邀请已过期，请重新邀请。")
				return
			if game.s.stage!="camp":
				disconnect_peer("请先返回营地")
				return
			send_obj({"t":"ok","key":proof("host")})
			if not connected:return
			live=true
			inform("队友已加入")
			publish()
		elif guest and d.t=="ok" and d.get("key")==proof("host"):
			live=true
			inform("已加入，独立配装并准备")
		else:disconnect_peer("连接失败，请重新发送 Steam 邀请")
		return
	if d.t=="ping":return
	if running and d.t=="resync" and game.s.has("reinforcement") and d.get("key")==game.s.battle_key:
		if now()-last_snapshot>=500:send_snapshot(game.s.battle_key,frame_text)
		return
	if running and d.t=="coframe" and game.s.has("assist") and d.get("key")==game.s.assist.key:
		var stamp=d.get("rev")
		if not (stamp is int or stamp is float) or int(stamp)<=revision:return
		var raw=d.get("body")
		if not raw is String or raw.sha256_text()!=d.get("hash"):
			resync()
			return
		var snapshot=game.integers(JSON.parse_string(raw))
		if usable_frame(snapshot) and snapshot.ack<=last_order and snapshot.ack>=frame.get("ack",0):
			revision=int(stamp)
			last_snapshot=now()
			if frame_text!=raw:
				frame_text=raw
				frame=snapshot
				changed=true
		else:resync()
		return
	if running and d.t=="coinput" and game.s.has("reinforcement") and d.get("key")==game.s.battle_key:
		if inbox.size()<4 and d.get("op") in ["play","potion","end","choose"] and JSON.stringify(d).length()<384:
			for field in ["seq","id","turn","target","choice"]:
				if not (d.get(field) is float or d.get(field) is int) or abs(d[field])>2147483647:return
			inbox.append(JSON.stringify(game.integers(d)))
		return
	if hosting and running and d.t=="cancel" and remote.s.has("reinforcement") and d.get("key")==remote.s.battle_key:
		release(remote,game)
		changed=true
		publish()
		return
	if guest:
		if d.t in ["state","lobby"] and d.get("ally") is Dictionary:
			ally=game.integers(d.ally)
			if d.t=="state" and d.get("s") is Dictionary and d.s.get("schema")==2:
				receive_state(d)
			elif d.t=="lobby":
				if running:end_session()
				ready=d.get("ready",false)
			inform("")
		elif d.t=="error":
			pending=0
			inform(str(d.get("msg","")).left(60))
		return
	if d.t=="ready" and not running:
		if not receive_loadout(game.integers(d)):
			publish()
			send_obj({"t":"error","msg":"请检查配装和背包容量"})
			inform("同伴配装或背包容量无效")
			return
		inform("同伴已准备" if peer_ready else "同伴正在整备")
		publish()
		return
	if not running or not remote or remote.s.stage=="camp":return
	if d.t=="resolved":
		if resolve_pair(remote,game,game.integers(d.get("result"))):
			dirty=true
			changed=true
		elif remote.in_engine():
			disconnect_peer("战斗结算校验失败，已转为单人")
			return
		publish()
		return
	if d.t!="act" or not d.get("op") in ["play","choose","field_add","field_store","swap","reward","event","end","move","take","take_all","unpack","use","pass","drop","recruit","skip","exit","abandon","camp"]:return
	if typeof(d.get("a"))!=TYPE_STRING or d.a.length()>6 or (d.a!="" and not d.a.is_valid_int()):return
	if d.get("seq")!=remote.s.serial:
		publish()
		send_obj({"t":"error","msg":"队伍状态刚更新，请重新选择"})
		return
	if route(remote,game,d.op,d.a):
		dirty=true
		changed=true
		note=""
		publish()
	else:send_obj({"t":"error","msg":remote.reason})

func tick():
	if not hosting and not guest:return
	var status=steam("poll")
	if status.has("error"):
		disconnect_peer(status.error)
		return
	if status.state=="waiting" and hosting and not connected:
		last=now()
		return
	if now()-last>(90000 if live else 35000):
		disconnect_peer("连接超时。请回营重新邀请。")
		return
	if status.state!="connected":return
	if not connected:
		connected=true
		last=now()
		if hosting:
			nonce=Crypto.new().generate_random_bytes(16).hex_encode()
			send_obj({"t":"hello","nonce":nonce,"v":PROTOCOL,"content":game.fingerprint})
	if live and running and game.s.has("reinforcement") and frame_text!="" and now()-last_snapshot>3200:
		send_snapshot(game.s.battle_key,frame_text)
	if live and now()-sent>2600:send_obj({"t":"ping"})
	if not connected:return
	for chunk in status.chunks:
		if buf.size()+chunk.size()>2097152:
			disconnect_peer("联机数据过大")
			return
		buf.append_array(chunk)
	for j in 12:
		if incoming==-1:
			if buf.size()<4:break
			incoming=buf.decode_u32(0)
			buf=buf.slice(4)
			var cap=(65536 if running else 8192) if hosting else 1048576
			if incoming<=0 or incoming>cap:
				disconnect_peer("无效的数据长度")
				return
		if buf.size()<incoming:break
		var data=JSON.parse_string(buf.slice(0,incoming).get_string_from_utf8())
		buf=buf.slice(incoming)
		incoming=-1
		decode(data)
		if not connected:return
		if live:last=now()
