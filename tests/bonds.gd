extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const C=preload("res://SpireFrontier/demo/chronicle.gd")
const B=preload("res://SpireFrontier/demo/bonds.gd")
var g=Model.new()
var failures=0

func check(ok,label):
	if ok:return
	failures+=1
	printerr("BONDS_FAIL ",label)

func home():
	g.fresh()
	g.s.crew=C.PEOPLE.duplicate()
	g.s.quest="done"
	for who in C.PEOPLE:g.s.rep[who]=C.XP[-1]
	for k in g.stock_keys():g.s[k]=10000
	g.s.relics=["anchor:0","anchor:0"]

func refund():
	home()
	g.s.erase("keepsakes")
	g.s.erase("known_materials")
	g.s.charm=true
	g.s.runes=["anchor","blood_vial"]
	g.s.inks=["WanderStrike"]
	var expected={}
	for mat in g.stock_keys():expected[mat]=g.s[mat]
	for cost in [C.RUNES.anchor[3],C.RUNES.blood_vial[3],C.INK_COST]:
		for id in cost:expected[g.world.materials[id].stock]+=cost[id]
	for i in 2:
		check(g.restore(JSON.stringify(g.s)),"load "+str(i))
		check(B.worn(g.s)==["LegionI"] and g.s.inks.is_empty() and g.s.runes.is_empty(),"migration")
		for key in expected:check(g.s[key]==expected[key],"refund once "+key)

func catalog():
	home()
	var totals={}
	for who in C.PEOPLE:totals[who]={"relic":0,"card":0,"charm":0}
	for id in g.world.bonds:
		var row=g.world.bonds[id]
		totals[row.owner][row.kind]+=1
		g.s.rep[row.owner]=C.XP[row.rank-1]
		check(not B.allowed(g,id),"locked "+id)
		g.s.rep[row.owner]=C.XP[row.rank]
		var n=B.amount(g,id)
		check(B.allowed(g,id),"unlocked "+id)
		g.s.rep[row.owner]=C.XP[-1]
		if row.kind=="charm":
			check(B.amount(g,id)>n and g.act("keepsake",id) and g.act("keepsake",id),"scale "+id)
			continue
		var zone="deck" if row.kind=="card" else "relics"
		var ref=zone+"/0/"
		var old=g.s[zone].duplicate()
		check(g.act("enchant",ref+id),"apply "+id)
		var current=g.s[zone][0]
		check(B.seal(current)==id and B.strip(current)==old[0] and B.note(g,current).contains(row.name),"marker "+id)
		check(not g.act("enchant",ref+id) and g.s[zone][1]==old[1],"no stacking "+id)
		check(g.act("enchant",ref+"clear") and g.s[zone]==old,"clear "+id)
	for who in totals:check(totals[who]=={"relic":1,"card":3,"charm":2},who)
	check(not g.valid_card("WanderStrike:0!seal_LegionRune") and not g.valid_relic("anchor:0!seal_LegionA"),"type validation")
	check(not g.valid_card("WanderStrike:0!seal_NeowA!seal_NeowB"),"reject double")
	for id in ["LegionI","NeowI","HuntI"]:check(g.act("keepsake",id),"wear "+id)
	check(not g.act("keepsake","LegionII"),"limit")
	var party=C.pack(g.s)
	party.keepsakes=["LegionI","NeowI","NeowI"]
	check(not C.load_party(g,party),"duplicate")
	party.keepsakes=123
	check(not C.load_party(g,party),"bad inventory")

func workshops():
	home()
	check(g.act("enchant","deck/0/NeowA") and g.act("enchant","stash/0/LegionA"),"two seals")
	check(not g.act("fuse","deck/0,stash/0,stash/1"),"no accidental loss")
	check(g.act("fuse","deck/0,stash/1,stash/2") and B.seal(g.s.deck[0])=="NeowA","keep main seal")
	check(g.act("enchant","relics/0/LegionRune") and g.act("enchant","relics/1/NeowRune"),"two runes")
	check(not g.act("smelt","anchor:0"),"no accidental smelting")
	check(g.act("enchant","relics/1/clear") and g.act("smelt","anchor:0"),"smelt marked")
	check(g.s.relics==["anchor:1!seal_LegionRune"],"one retained rune")
	g.s.vault=["anchor:0!seal_NeowRune"]
	check(g.promote_relic("vault/0") and g.s.vault==["anchor:1!seal_NeowRune"],"alchemy retained rune")
	home()
	g.s.relics=["sword_of_stone:0!seal_NeowRune"]
	check(g.act("launch"),"launch sword")
	g.s.enemy={"kind":"elite"}
	g.s.sword=4
	g.Journey.won(g)
	check(g.s.relics==["sword_of_jade:0!seal_NeowRune"],"sword transformation")

func survival():
	home()
	g.s.vault=["ink_lotus:0:1"]
	g.s.stash=["FeralBite:0~17+"]
	check(g.act("enchant","vault/0/LegionRune"),"charged")
	var k=g.s.vault[0]
	check(g.charge_units(k)==1 and B.seal(g.with_units(k,3))=="LegionRune" and g.valid_relic(g.with_units(k,3)),"preserve charges")
	check(g.act("enchant","stash/0/NeowA"),"stash")
	k=g.s.stash[0]
	check(g.uses(k)==17 and g.valid_card(k) and g.valid_card(g.promoted(k)) and B.seal(g.promoted(k))=="NeowA","promotion")
	g.s.deck.append("PommelStrike:0")
	check(g.act("enchant","deck/0/LegionA") and g.act("enchant","deck/"+str(g.s.deck.size()-1)+"/LegionB"),"two cards")
	check(g.act("enchant","relics/0/NeowRune") and g.act("keepsake","NeowI"),"gear")
	check(g.act("launch") and g.restore(JSON.stringify(g.s)),"leave and reload "+g.s.news)
	if g.s.stage!="map":return
	g.s.pos=1
	g.fight("vortex_engine","boss")
	var req=g.engine_request()
	check(req.deck[0].hearth and req.deck[0].seal=="LegionA" and req.deck[-1].seal=="LegionB" and req.bonds.size()==6 and req.bonds.has({"id":"TanxVigor","n":8}) and req.bonds.has({"id":"TanxStretch","n":8}) and req.bonds.has({"id":"TanxStrength","n":1}) and req.bonds.has({"id":"TanxDexterity","n":1}),"native payload")
	check(g.act("abandon"),"abandon")
	check(g.s.relics.is_empty() and B.seal(g.s.vault[0])=="LegionRune","equipped lost, vault retained")
	check(g.s.deck.any(func(key):return B.seal(key)=="LegionA") and not g.s.deck.any(func(key):return B.seal(key)=="LegionB"),"hearth exception")
	check(B.worn(g.s)==["NeowI"] and g.restore(JSON.stringify(g.s)),"permanent keepsake")

func _initialize():
	var args=OS.get_cmdline_user_args()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(args[0]))=="","setup")
	if args.size()>4:
		var snapshot=FileAccess.get_file_as_string(args[4])
		check(g.restore(snapshot) and g.restore(JSON.stringify(g.s)),"old snapshot round trip")
		print("COMPAT lv=",g.s.lv," stage=",g.s.stage)
	refund()
	catalog()
	workshops()
	survival()
	print("BONDS_DONE items=",g.world.bonds.size()," failures=",failures)
	quit(1 if failures else 0)
