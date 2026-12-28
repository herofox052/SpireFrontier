extends "relay.gd"

# Also used by the per-region regressions. Run each branch from the same
# expedition snapshot, including the exact departure IDs of the deck.
static func prepare(g,choice):
	for id in choice.get("pay",{}):
		g.merge_material(g.s.bag,id,choice.pay[id],-1)
	if choice.has("repair"):
		g.s.deck[0]="PommelStrike:0!hearth~4@0+"
		g.s.departure[0]=g.plain(g.s.deck[0])

static func denied(g,idx,verify,label):
	var before=g.s.duplicate(true)
	var reason=g.event_block(g.region().events[g.s.event_id].choices[idx])
	verify.call(reason!="" and not g.act("event",idx) and g.reason==reason and g.s==before,label)

static func payout(g,event,idx,verify,label):
	var choice=event.choices[idx]
	if choice.has("duel"):
		verify.call(g.s.stage=="battle" and g.s.enemy.id==choice.duel,label+" duel")
		return
	if choice.has("relic") or choice.has("local_relic"):
		var key=g.s.floor[0].get_slice(":",0) if g.s.floor.size()==1 else ""
		verify.call(g.s.stage=="loot" and key in g.world.relics,label+" relic")
		if choice.has("relic"):verify.call(key==choice.relic,label+" fixed relic")
		if choice.has("local_relic"):
			var zone=choice.local_relic
			var pool=g.world.local_pools[zone] if choice.get("original_only",false) else g.local_relic_pool(zone)
			verify.call(key in pool,label+" regional relic")
		if event.has("biome"):verify.call(key in g.local_relic_pool(event.biome),label+" biome")
	elif choice.has("potion"):
		verify.call(choice.potion in g.region().potions and choice.potion in g.world.potions,label+" regional potion")
		verify.call(g.s.stage=="loot" and g.s.floor==[choice.potion],label+" bottle available in loot")
	elif choice.has("material"):
		var items=[]
		g.merge_material(items,choice.material,choice.count,-1)
		verify.call(g.s.stage=="loot" and g.s.floor==items,label+" material")
	elif choice.has("mentor"):
		var cards=g.s.offers[0] if g.s.offers else []
		verify.call(g.s.stage=="loot" and cards.size()==3 and cards.all(func(k):return g.card(k).who==choice.mentor),label+" mentor")
	else:
		verify.call(g.s.stage=="map",label+" direct return")
	if g.s.stage=="loot":verify.call(g.act("pass") and g.s.stage=="map",label+" leave loot")

static func exercise(g,index,verify):
	var saved=g.s
	var event=g.region().events[index]
	var label="%s/%d"%[saved.map,index]
	var duel=event.choices[0].has("duel")
	verify.call(event.choices.size()==(3 if duel else 2),label+" branch count")
	if event.has("biome") and not duel:
		verify.call(event.choices[0].has("relic") or event.choices[0].has("local_relic"),label+" local prize")
	g.s=saved.duplicate(true)
	g.s.stage="event"
	g.s.event_id=index
	g.s.bag=[]
	g.my().hp=g.maxhp()
	var snapshot=g.s
	for wrong in [-1,event.choices.size()+1,"0/1",""]:
		verify.call(not g.act("event",wrong) and g.s.stage=="event",label+" invalid index "+str(wrong))
	var safe=false
	for idx in event.choices.size():
		var choice=event.choices[idx]
		var branch=label+" #"+str(idx)
		if choice.get("mentor")=="观者" and not g.watcher:
			g.s=snapshot.duplicate(true)
			denied(g,idx,verify,branch+" optional Watcher")
			continue
		var hp=choice.get("hp",0)
		var pay=choice.get("pay",{})
		g.s=snapshot.duplicate(true)
		if not duel and hp>=0 and g.event_block(choice)=="":
			safe=true
			verify.call(g.act("event",idx) and g.s.stage in ["map","loot"] and g.my().hp==g.maxhp(),branch+" free at full hp")
			g.s=snapshot.duplicate(true)
			g.my().hp=1
			verify.call(g.act("event",idx) and g.my().hp==mini(1+hp,g.maxhp()),branch+" free at one hp")
		g.s=snapshot.duplicate(true)
		g.s.bag=["blood_potion"]
		prepare(g,choice)
		if hp<0:
			g.my().hp=-hp
			denied(g,idx,verify,branch+" lethal")
		g.my().hp=1-hp if hp<0 else 24
		var expected_hp=mini(g.maxhp(),g.my().hp+hp)
		for id in pay:
			# Even a fully stocked camp cannot pay for a field interaction.
			var stock=g.world.materials[id].stock
			g.s[stock]=pay[id]+10
			g.use_carried(id,1)
			denied(g,idx,verify,branch+" short "+id)
			g.s.bag.append(g.stack(id,1))
		if choice.has("repair"):
			# 4/80 is more worn than 4/60. The second 4/80 loses the tie.
			g.s.deck[1]="Backflip:1~4@1"
			g.s.deck[2]="PommelStrike:0~4@2"
			for i in [1,2]:g.s.departure[i]=g.plain(g.s.deck[i])
		var camp=g.s.duplicate()
		var deck=g.s.deck.duplicate()
		var departure=g.s.departure.duplicate()
		verify.call(g.event_block(choice)=="",branch+" available")
		var ok=g.act("event",idx)
		verify.call(ok and not g.s.has("event_id") and not g.act("event",idx),branch+" consume once")
		if not ok:continue
		verify.call(g.my().hp==expected_hp and g.s.bag==["blood_potion"],branch+" hp and payment")
		for id in pay:
			var stock=g.world.materials[id].stock
			verify.call(g.s[stock]==camp[stock],branch+" camp unchanged "+id)
		if choice.has("repair"):
			var left=mini(80,4+choice.repair)
			var marker="" if left==80 else "~"+str(left)
			deck[0]="PommelStrike:0!hearth"+marker+"@0+"
			departure[0]="PommelStrike:0!hearth"+marker+"+"
		verify.call(g.s.deck==deck and g.s.departure==departure,branch+" deck and departure")
		payout(g,event,idx,verify,branch)
		if choice.has("repair"):
			g.s=snapshot.duplicate(true)
			prepare(g,choice)
			g.s.deck[0]="PommelStrike:0!hearth~79@0+"
			var stale=g.s.duplicate(true)
			verify.call(not g.act("event",idx) and g.s==stale,branch+" stale departure link")
			g.s.departure[0]=g.plain(g.s.deck[0])
			var full="PommelStrike:0!hearth@0+"
			verify.call(g.act("event",idx) and g.s.deck[0]==full and g.s.departure[0]=="PommelStrike:0!hearth+",branch+" cap")
			g.s=snapshot.duplicate(true)
			prepare(g,choice)
			g.s.deck[0]=full
			g.s.departure[0]=g.plain(full)
			g.s.bag.append("PommelStrike:0~0")
			denied(g,idx,verify,branch+" full deck with broken card in bag")
	verify.call(safe or duel,label+" accessible choice without supplies")
	g.s=snapshot
	verify.call(g.act("event",event.choices.size()) and g.s.stage=="map" and not g.s.has("event_id") and g.s.bag.is_empty() and g.my().hp==g.maxhp(),label+" skip")
	g.s=saved

func check_wire(sheet,index,idx):
	for i in 2:
		var model=Model.new()
		model.native_engine=true
		check(model.setup(sheet)=="","wire setup")
		var net=Link.new(model)
		net.transport=pipe.bind(i)
		clients.append(net)
	var host=clients[0]
	var guest=clients[1]
	check(host.connect_friend("player1") and guest.connect_friend(),"connect")
	cycle()
	guest.prepare()
	cycle()
	check(host.can_start() and host.action("launch"),"launch")
	cycle()
	var peer=host.peers[1].player
	peer.s.stage="event"
	peer.s.event_id=index
	peer.s.bag=[]
	var choice=peer.region().events[index].choices[idx]
	host.publish()
	cycle()
	var serial=peer.s.serial
	var host_bag=host.game.s.bag.duplicate()
	# A client-side edit cannot supply missing materials to the host.
	prepare(guest.game,choice)
	check(guest.action("event",idx),"send unfunded choice")
	cycle()
	check(peer.s.serial==serial and peer.s.stage=="event" and peer.s.bag.is_empty() and guest.pending==0,"reject forged payment")
	prepare(peer,choice)
	host.publish()
	cycle()
	check(guest.action("event",idx),"send funded choice")
	cycle()
	check(peer.s.serial==serial+1 and peer.s.stage in ["loot","map"] and peer.s.bag.is_empty() and host.game.s.bag==host_bag,"debit guest only")
	for key in ["stage","serial","party","floor","deck","departure","bag"]:
		check(guest.game.s[key]==peer.s[key],"guest synchronized "+key)

func _initialize():
	var sheet=FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	var g=Model.new()
	g.native_engine=true
	check(g.setup(sheet)=="","setup")
	g.rng.seed=583
	check(g.world.maps.size()==8,"eight regions")
	var count=0
	var options=0
	var trades=0
	var repairs=0
	var wire=[]
	for code in g.world.maps:
		g.fresh()
		if code!="overgrowth":check(g.act("region",code),"region "+code)
		check(g.act("launch"),"launch "+code)
		var events=g.region().events
		if code!="overgrowth":
			var old=29 if code=="underdocks" else 12
			var seen={}
			for attempt in 240:seen[g.roll_story("")]=true
			check(events.size()>=old+6,"six new ordinary events "+code)
			for i in range(old,old+6):
				check(seen.has(i),"ordinary encounter reachability "+code+str(i))
		for index in events.size():
			exercise(g,index,check)
			count+=1
			for idx in events[index].choices.size():
				var choice=events[index].choices[idx]
				options+=1
				if choice.has("repair"):repairs+=1
				if choice.has("pay"):
					trades+=1
					if code=="overgrowth" and wire.is_empty():wire=[index,idx]
	check(repairs>0 and trades>0 and not wire.is_empty(),"repair and payment coverage")
	if wire:check_wire(sheet,wire[0],wire[1])
	print("EVENT_CHOICES_DONE events=",count," choices=",options," trades=",trades," repairs=",repairs," failures=",fails)
	quit(int(fails>0))
