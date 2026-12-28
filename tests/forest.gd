extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var g=Model.new()
var failures=0
var episodes=0
var trails=0
func check(ok,label):
	if not ok:
		failures+=1
		if failures<24:printerr("FAIL ",label)

func stock():
	for id in g.world.materials:g.s[g.world.materials[id].stock]=100

func home():
	g.fresh()
	g.s.quest="done"
	g.s.crew.append(C.I)
	stock()

func back(success=true):
	g.s.pos=0
	if g.s.visited.size()<2:g.s.visited.append(1)
	check(g.act("exit" if success else "abandon") and g.act("camp"),"settle")

func visit(i):
	g.s.pos=i
	g.s.pos=g.neighbors()[0]
	check(g.act("move",i),"travel "+str(i))

func outcome():
	var result={"key":g.s.battle_key,"win":true,"hp":41,"growth":0,"used":[],"hunt":0}
	if g.s.enemy.id=="byrdonis" and "fire_potion" in g.s.bag:result.used=[g.s.bag.find("fire_potion")]
	check(g.settle(result),"victory")
	if g.s.stage=="loot":check(g.act("pass"),"leave")

func chains():
	home()
	check(not g.act("seek",C.H),"no hunter shortcut")
	g.fresh()
	for who in ["铁匠·烬锤","药师·芦苇","巡林人·萨因"]:check(g.act("begin_story","寻·"+who),"early "+who)
	check(not g.act("begin_story",C.N) and not g.act("begin_story","寻·观者") and g.restore(JSON.stringify(g.s)),"gates")
	home()
	for k in [C.N]+C.LINES.filter(func(id):return id.begins_with("寻·"))+C.PEOPLE.slice(1):
		if not C.unlocked(g,k):
			check(false,"locked "+k)
			return
		for row in g.world.story.lines[k]:
			var index=g.s.tales[k]
			episodes+=1
			if row.has("trail"):trails+=1
			var rank=row.get("rank",0)
			if rank and C.level(g.s,k)<rank:
				g.s.rep[k]=C.XP[rank]-1
				check(not C.unlocked(g,k) and not g.act("begin_story",k),"locked "+row.title)
				C.gain(g,k,1)
			check(C.unlocked(g,k),"open "+row.title)
			if row.has("plan"):check(g.is_plan(row.plan),"plan "+row.title)
			check(g.act("begin_story",k) and not g.act("begin_story",k),"sign "+row.title)
			check(row.description and row.prompt and row.end and (not row.card or g.valid_card(row.card)),"card "+row.card)
			if row.relic:check(g.valid_relic(row.relic) and g.grade(row.relic)<2,"relic "+row.relic)
			if row.has("cost"):
				var mat=g.world.materials[row.cost.keys()[0]].stock
				g.s[mat]=0
				var old=g.s.duplicate(true)
				check(not g.act("story_done",k) and old==g.s,"atomic")
				stock()
			if row.has("proof"):
				check(g.act("region",row.get("map","overgrowth")),"destination")
				if row.has("gear"):g.s.relics=[row.gear+":0"]
				if row.has("potion"):g.s.potions=["fire_potion"]
				check(not g.act("story_done",k) and g.act("launch"),"must bring proof")
				for j in row.get("trail",[row]).size():
					var step=C.story(g,k)
					if row.has("trail"):
						check(step.step==j+1 and not step.has("trail") and not C.ready(g,k),"current lead "+row.title)
						var shown=C.objective_text(g,step)
						check((row.proof in shown)==(not step.more),"proof hidden "+row.title)
						check(k not in g.s.found and k not in g.s.proven,"no premature award")
						if j>0:check(step.prompt in C.lead_hint(g),"lead prompt on map")
					var goal=C.target(g,k)
					check(goal>0 and C.objective_text(g,step).length()>0,"locate "+step.title)
					if goal<0:return
					if step.has("potion") or step.has("gear") or step.has("card_req"):
						var before=g.s.duplicate(true)
						g.s.relics=[]
						g.s.bag=[]
						g.s.deck=g.s.deck.filter(func(item):return g.card(item).id!=step.get("card_req",""))
						check(not C.qualifies(g,step),"strict gear")
						g.s=before
					visit(goal)
					if g.s.stage=="event":
						check(not g.act("inspect_site",C.LINES.find(k)),"no skipping")
						check(g.act("event",0),"echo")
					if g.in_engine():
						if step.has("enemy"):check(g.s.enemy.id==step.enemy and (not step.get("ally") or step.ally in g.engine_request().companions),"encounter "+step.title)
						check(g.restore(JSON.stringify(g.s)),"in fight")
						outcome()
					if g.s.stage=="loot":check(g.act("pass"),"leave loot")
					if step.has("site"):
						var slot=C.LINES.find(k)
						check(g.act("inspect_site",slot) and not g.act("inspect_site",slot),"investigate")
					check(g.restore(JSON.stringify(g.s)),"reload lead "+row.title)
				check(k in g.s.found and g.restore(JSON.stringify(g.s)),"recover "+row.title)
				back()
				check(k in g.s.proven,"proof "+row.title)
			check(g.restore(JSON.stringify(g.s)) and g.act("story_done",k) and not g.act("story_done",k),"complete "+row.title)
			if row.has("plan"):check(g.s.plans.back()==row.plan,"plan received")
			check(g.s.tales[k]==index+1 and (not row.card or g.card(row.card).get("inactive",false) or g.s.stash.back()==row.card),"reward "+row.title)
		check(not g.act("begin_story",k),"chapter end")
	check(g.s.crew.size()==18,"everyone recruited")
	check(g.restore(JSON.stringify(g.s)),"all restored")
	for k in C.PEOPLE:
		var n=g.s.plans.size()
		for gift in g.world.story.gifts[k].slice(1):
			check(not gift.has("plan") and gift.amount>0 and gift.amount%2==0,"rank gift "+k)
		C.gain(g,k,5000)
		check(C.level(g.s,k)==28 and g.s.plans.size()==n,"cap without blueprint "+k)
		C.gain(g,k,1)
		check(g.s.plans.size()==n and g.s.plans.all(g.is_plan),"plan "+k)
		for key in g.world.story.jobs[k]:
			check(key.description and key.prompt and key.end and C.funded(g,key),"board "+k)
	stock()
	check(g.act("enchant","deck/0/EyeA") and g.Bonds.seal(g.s.deck[0])=="EyeA" and not g.Bonds.seal(g.s.deck[1]),"one marked copy")
	var base_strength=C.bonus(g.s,"力量")
	check(not g.act("pact","疑虑") and g.act("cook","炉心辣汤") and not g.act("cook","素叶卷"),"kitchen")
	check(C.bonus(g.s,"力量")==base_strength+2,"one meal bonus")
	check(C.telescope(g.s)==3 and C.salvage(g.s)==4,"sight salvage")
	for id in C.TIDES:check(g.act("bless",id),"boon "+id)
	check(g.act("enchant","relics/0/LegionRune"),"apply relic seal")
	check(g.restore(JSON.stringify(g.s)),"perks restored")
	check(g.act("launch") and g.act("move",1),"camp perks")
	if g.in_engine():
		var request=g.engine_request()
		check(not request.has("oath") and request.retained.is_empty(),"no forced curse")
		check({"id":"TanxVigor","n":8} in request.bonds and {"id":"TanxStretch","n":8} in request.bonds,"tanx perks")
		check(request.crew["力量"]>=3+g.Growth.strength(g.s.lv),"warrior and soup")
		outcome()
	back()
	check(g.s.meal=="","meal spent")
func boards():
	home()
	g.s.crew=C.PEOPLE.duplicate()
	var all_text=[]
	for k in C.PEOPLE:
		check(g.s.boards[k].size()==3,"early pool")
		for lv in C.XP.size():
			g.s.rep[k]=C.XP[lv]
			C.draw(g,k,true)
			check(g.s.boards[k].size()==C.capacity(g.s,k),"windows")
		g.s.rep[k]=0
		for i in g.world.story.jobs[k].size():
			var key=k+"/"+str(i)
			var row=C.task(g,key)
			check(row.prompt not in all_text and row.end not in all_text,"original dialogue")
			all_text.append_array([row.prompt,row.end])
			g.s.boards[k]=[key]
			check(g.act("sign",key) and not g.act("sign",key),"sign "+row.title)
			stock()
			var start=g.s.rep[k]
			check(g.act("turn_in",key) and not g.act("turn_in",key) and g.s.rep[k]==start+row.xp,"pay "+row.title)
		g.s.rep[k]=C.XP[-1]
		C.gain(g,k,16)
		check(g.s.rep[k]==C.XP[-1] and C.level(g.s,k)==28,"level cap")
	home()
	var open=g.s.boards.duplicate(true)
	check(g.restore(JSON.stringify(g.s)) and g.s.boards==open,"no reroll on load")
	check(not g.act("sign",g.world.story.jobs[C.N].size()+1),"invalid key")
	for j in 3:check(g.act("sign",g.s.boards[C.N][j]),"3 slots")
	check(not g.act("sign",g.s.boards[C.I][0]),"shared limit")
	check(g.act("launch"),"failed trip")
	back(false)
	check(g.s.boards==open and g.act("launch"),"no failure refresh")
	back()
	check(g.s.boards[C.N]==open[C.N] and g.s.boards[C.I]!=open[C.I] and g.s.contracts.size()==3,"stable signed cases")
	check(g.act("resign",g.s.contracts[0]) and g.act("sign",g.s.boards[C.I][0]),"replace")
	home()
	var old=g.s.duplicate(true)
	old.erase("tales")
	old.errands[C.I]=true
	check(g.restore(JSON.stringify(old)) and C.I+"/0" in g.s.contracts and g.act("turn_in",C.I+"/0"),"legacy")

func perks():
	home()
	check(not g.act("charm") and not g.act("bless","neows_talisman") and not g.act("rune","anchor"),"locked")
	for i in range(1,13):
		g.s.rep[C.I]=C.XP[i]
		if i==1:check(g.act("charm"),"equip mythic")
		check(C.strength(g.s)==1+int(i/4),"strength tier")
		var learned=g.cards.values().filter(func(c):return c.who=="战士" and g.Jobs.need(c)==C.XP[i] and not g.requires_ally(c.id+":"+str(c.tier)))
		check(learned.size()>0,"new skills "+str(i))
	for key in g.cards:
		var c=g.card(key)
		if c.who in ["游荡者","战士","猎人"] and (c.tier>1 or c.origin in ["Rare","Ancient"]):check(g.Jobs.need(c)>=C.XP[13] and g.Jobs.need(c)<=C.XP[-1],"ceiling "+key)
	g.s.crew=C.PEOPLE.duplicate()
	g.s.rep["佩尔"]=C.XP[-1]
	for id in C.RUNES:check(not g.act("rune",id),"retired family "+id)
	check(g.act("enchant","relics/0/PaelRune") and not g.act("enchant","relics/0/LegionRune"),"one rune per item")
	for id in C.TIDES:
		stock()
		var r=C.TIDES[id]
		check(r[1]==3 and r[7].keys().any(func(x):return x in ["ore","stone","herb","energy","essence"]) and r[8].get("ore",0)>0 and r[8].keys().any(func(x):return x not in ["ore","stone","herb","energy","essence","water"]),"tiers and fees")
		for j in 3:
			var op=["bless","tide_buy","tide_forge"][j]
			g.s.rep[C.PATRON.get(id,C.N)]=C.XP[r[4+j]]-1
			check(not g.act(op,id),"gate")
			g.s.rep[C.PATRON.get(id,C.N)]+=1
			check(g.act(op,id),"unlock "+op+" "+id)
			if j:check(C.tide_key(id) in g.s.relics+g.s.vault,"owned")
	stock()
	check(g.act("bless","prismatic_gem"),"choose patron after testing all patrons")
	g.s.relics=["booming_conch:3","anchor:0","bone_drum:0"]
	check(g.restore(JSON.stringify(g.s)) and g.act("launch"),"perks persisted")
	check(g.act("move",1),"combat")
	var q=g.engine_request()
	check(q.crew["力量"]==5 and q.relics[0].id=="booming_conch" and q.blessing=="prismatic_gem" and q.relics[2].charges==2 and q.relics[1].amount==6,"native slots")
	outcome()
	g.s.bag=["mat/ink/2","PommelStrike:1","vajra:0"]
	check(g.act("secure",0) and g.act("secure",0) and not g.act("secure",0),"full")
	check(g.restore(JSON.stringify(g.s)) and g.act("unseal",0) and g.act("secure",1),"reload")
	var prev=g.s[g.world.materials.ink.stock]
	back(false)
	check(g.s.stash.has("PommelStrike:1") and g.s[g.world.materials.ink.stock]==prev+2 and not g.s.relics and g.s.safe.is_empty(),"secure on death")
	home()
	var p=Link.new(g)
	g.act("begin_story",C.N)
	g.s.rep[C.N]=32
	g.s.rep[C.I]=32
	g.act("bless","neows_talisman")
	g.act("charm")
	var d={"on":true,"quest":"done","level":1,"armor":0,"crew":g.s.crew,"deck":g.s.deck,"relics":g.s.relics,"vault":g.s.vault,"potions":g.s.potions,"chronicle":C.pack(g.s)}
	var c={}
	check(p.receive_loadout(d,c) and c.player.s.taking==[C.N] and c.player.s.charm and c.player.s.bless=="neows_talisman","party equipment")
	d.chronicle.rep[C.N]=0
	check(not p.receive_loadout(d,c),"invalid blessing")

func ancients():
	home()
	g.s.rep[C.N]=230
	for key in C.TIDES:
		check(g.choices(key)==[3] and g.valid_relic(key+":3") and not g.valid_relic(key+":2"),"ancient-only "+key)
	check(g.act("bless","neows_talisman") and g.act("launch"),"take blessing")
	check(g.s.deck.filter(func(c):return c.ends_with("+")).size()==2,"upgrade a pair")
	visit(1)
	outcome()
	back()
	check(g.s.deck.all(func(c):return not c.ends_with("+")),"loan expiration")
	check(g.act("tide_forge","neows_talisman") and g.s.deck.filter(func(c):return c.ends_with("+")).size()==2,"pickup")
	var prev=g.maxhp()
	var prev_growth=mini(40,g.s.lv-1)
	check(g.act("tide_buy","nutritious_oyster") and g.maxhp()==prev+11,"oyster")
	check(g.act("bless","nutritious_oyster") and g.act("launch") and g.maxhp()==prev+22,"extra blessing")
	g.s.relics=["stone_humidifier:3","fishing_rod:3","lava_rock:3"]
	visit(4)
	check(g.maxhp()==prev+25 and g.my().hp==g.maxhp(),"campfire gives three HP")
	visit(4)
	check(g.maxhp()==prev+25,"only on first rest at this campfire")
	for i in 3:
		visit(1)
		outcome()
		check(g.restore(JSON.stringify(g.s)),"persistent counter")
		check(g.s.relics[1]==["fishing_rod:3:1","fishing_rod:3:2","fishing_rod:3"][i],"rod rotation")
	check(g.s.deck.filter(func(c):return c.ends_with("+")).size()==3,"permanent random upgrade")
	g.s.enemy={"id":"kin_priest","kind":"elite"}
	C.after_battle(g)
	check(g.s.relics[1]=="fishing_rod:3" and g.s.floor.size()==0,"not a normal battle")
	g.s.enemy.kind="boss"
	C.after_battle(g)
	check(g.s.floor.size()==2 and g.s.floor.all(g.is_relic) and g.s.relics[2]=="lava_rock:3:1","lava drops")
	C.after_battle(g)
	check(g.s.floor.size()==2,"single lava trigger")
	back()
	check(g.maxhp()==prev+11+mini(40,g.s.lv-1)-prev_growth and not g.s.has("rest_hp"),"end trip max hp")
	home()
	g.s.rep[C.N]=230
	g.s.rep[C.I]=C.XP[-1]
	check(g.act("begin_story",C.N) and g.act("sign",g.s.boards[C.I][0])==false,"cap")
	check(g.act("launch") and g.act("move",1),"field case")
	outcome()
	g.s.bag.append_array(["fishing_rod:3:2","mat/stone/4"])
	check(g.act("secure",g.s.bag.find("fishing_rod:3:2")) and g.act("secure",g.s.bag.find("mat/stone/4")),"secure rare")
	var snapshot=JSON.stringify(g.s)
	check(g.restore(snapshot),"safe reload")
	back(false)
	check("fishing_rod:3:2" in g.s.vault and g.s.metal==104,"personal keepsakes")

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","startup")
	chains()
	boards()
	perks()
	ancients()
	check(episodes==258 and trails==22,"checked all stories")
	print("FOREST_DONE episodes=",episodes," trails=",trails," jobs=216 failures=",failures)
	quit(int(failures>0))
