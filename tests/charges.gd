extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
var failures=0
func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	var g=Model.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	var targeted=["ink_lotus","ink_shell","seed_heart","bark_gate","bone_drum","grove_lamp","grove_crown"]
	for id in g.world.relics:
		for t in 4:
			var k=id+":"+str(t)
			check(g.rechargeable(k)==(id in targeted),"scope "+k)
			check(g.valid_relic(k)==(t in g.choices(id)),"available grade "+k)
			if id not in targeted:
				check(not g.valid_relic(k+":3"),"no passive/non-charged suffix")
				continue
			check(g.charges(k)==2 and g.charge_units(k)==4,"fresh "+k)
			for units in 7:
				var charged=g.with_units(k,units)
				check(g.valid_relic(charged) and g.charge_units(charged)==units and g.grade(charged)==t,"round trip")
				for consumed in g.charges(charged)+1:
					g.s.relics=[charged]
					g.recharge_equipment([consumed])
					check(g.charge_units(g.s.relics[0])==mini(6,units-2*consumed+1),"half steps")
	for bad in ["bone_drum:0:-1","bone_drum:0:7","bone_drum:0:3:","bone_drum:0:x","bone_drum:4","bone_drum:0:1x","gale_boot:0:2","anchor:0:3"]:
		check(not g.valid_relic(bad),"bad "+bad)
	g.fresh()
	g.s.relics=["bone_drum:1","bone_drum:1","bag_of_preparation:0"]
	g.s.vault=["seed_heart:0:1","ink_lotus:2"]
	var camp=JSON.stringify(g.s)
	check(g.restore(camp) and g.act("launch"),"legacy save and launch")
	g.s.bag.append("grove_lamp:1")
	check(g.act("move",1) and g.in_engine(),"start")
	var req=g.engine_request().relics
	check(req[0].charges==2 and req[1].charges==2 and not req[2].has("charges"),"request")
	var counts=[2,1,0,0,0,0,0,0,0,0]
	var receipt={"key":g.s.battle_key,"win":true,"hp":43,"used":[],"hunt":0,"growth":0,"relicUses":counts}
	for i in [0,1,2,9]:
		var fake=receipt.duplicate(true)
		fake.relicUses[i]=3
		check(not g.settle(fake) and g.s.relics[0]=="bone_drum:1","tampered receipt")
	check(not g.valid_relic_uses([]) and not g.valid_relic_uses([-1,0,0,0,0,0,0,0,0,0]),"invalid usage")
	check(g.settle(receipt) and not g.settle(receipt),"settle exactly once")
	check(g.s.relics==["bone_drum:1:1","bone_drum:1:3","bag_of_preparation:0"],"copies")
	check(g.s.bag.has("grove_lamp:1") and g.s.vault==["seed_heart:0:1","ink_lotus:2"],"carried and stored idle")
	check(g.act("pass") and g.act("field_stow",0) and g.protected_item("bone_drum:1:1"),"field stow")
	check(g.restore(JSON.stringify(g.s)) and g.act("move",0) and g.act("move",1),"reloaded second fight")
	check(g.engine_request().relics[0].charges==1,"continued charge")
	receipt.key=g.s.battle_key
	receipt.relicUses.fill(0)
	check(g.settle(receipt) and g.s.relics[0]=="bone_drum:1","recharged after two")
	check(g.act("pass") and g.s.bag.has("bone_drum:1:1"),"stowed progress idle")
	check(g.act("field_wear",g.s.bag.find("bone_drum:1:1")),"reequip")
	check(g.act("move",0) and g.act("exit") and g.act("camp"),"extract")
	check(g.s.relics[2]=="bone_drum:1:1" and g.s.relics.has("grove_lamp:1"),"cross-expedition")
	check(g.act("stow",2) and g.restore(JSON.stringify(g.s)) and g.act("wear",g.s.vault.find("bone_drum:1:1")),"camp swap")
	var link=Link.new(g)
	var pkt={"on":true,"deck":g.s.deck,"potions":g.s.potions,"crew":g.s.crew,"level":g.s.lv,"armor":0,"vault":g.s.vault.duplicate(),"relics":g.s.relics.duplicate()}
	var peer={}
	check(link.receive_loadout(pkt,peer) and peer.player.s.relics==g.s.relics,"party loadout")
	pkt.vault.append("ink_lotus:2:7")
	check(not link.receive_loadout(pkt,peer),"reject invalid reserve")
	g.s.vault=["ink_lotus:0:6","ink_lotus:0:0","ink_lotus:0:3"]
	check(g.act("smelt","ink_lotus:0:3") and g.s.vault==["ink_lotus:0:6","ink_lotus:1"],"smelt empty copies first")
	var slot=g.s.relics.find("bone_drum:1:1")
	check(slot==3 and g.act("launch") and g.act("move",1),"second expedition")
	check(g.engine_request().relics[slot].charges==0,"no refill on deployment")
	receipt.key=g.s.battle_key
	check(g.settle(receipt) and g.s.relics[slot]=="bone_drum:1:2","restored progress")
	print("CHARGES_DONE failures=",failures)
	quit(failures)
