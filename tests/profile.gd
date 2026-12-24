extends SceneTree

# Optional arguments allow testing an existing profile and exporting a
# clean template. Never write to an input file.
func _initialize():
	var args=OS.get_cmdline_user_args()
	var g=load("res://SpireFrontier/demo/expedition.gd").new()
	g.native_engine=true
	if g.setup(FileAccess.get_file_as_string(args[0]))!="":quit(1);return
	g.fresh(true)
	var fresh=JSON.stringify(g.s)
	if not g.restore(fresh) or g.restriction()!="" or g.s.lv!=1 or g.s.xp!=0 or g.s.stash!=g.reserve_gifts() or g.s.deck.size()!=22:
		quit(2);return
	if g.s.quest!="offered" or not g.act("accept_intro") or g.s.quest!="search":quit(18);return
	for id in g.KIT:
		var key=id+(":2~i" if id=="CrushingSweep" else ":1~i" if id=="WayfarerElixir" else ":0~i")
		if g.s.deck.count(key)!=(9 if id in ["WanderStrike","WanderDefend"] else 2) or g.card(key).who!="游荡者" or g.uses(key)!=-1:
			quit(3);return
	if g.count_tier(0)!=18 or g.count_tier(1)!=2 or g.count_tier(2)!=2 or g.limit(1)!=4 or g.limit(2)!=2:quit(12);return
	if g.val(g.s.deck[0])[1]!=6 or g.val(g.s.deck[0]+"+")[1]!=9 or g.val(g.s.deck[9])[3]!=5 or g.val(g.s.deck[9]+"+")[3]!=8:quit(13);return
	if g.val(g.s.deck[18])[10]!=2 or g.val(g.s.deck[20])[1]!=7:quit(14);return
	g.s.deck.append("CrushingSweep:2")
	if g.restriction()=="":quit(15);return
	g.s.deck.pop_back()
	if not g.act("upgrade",0):quit(16);return
	for level in [1,6,36]:
		g.fresh()
		g.s.lv=level
		var all_cards=g.s.stash+g.s.deck
		while not g.s.deck.is_empty():
			if not g.act("store",0):quit(4);return
		if not g.restore(JSON.stringify(g.s)) or not g.s.deck.is_empty() or g.s.stash!=all_cards or g.act("launch"):quit(19);return
		for i in g.minimum()-1:
			if not g.act("add",g.s.stash.size()-1):quit(20);return
		var camp=g.s.duplicate(true)
		if g.deck_shortfall()!=1 or g.act("launch") or g.s!=camp:quit(7);return
		if not g.act("add",g.s.stash.size()-1) or not g.act("launch"):quit(5);return
		var field=g.s.duplicate(true)
		if g.act("field_store",0) or g.act("store",0) or g.s!=field:quit(6);return
		g.s.bag.append("PommelStrike:0")
		if not g.act("swap","0/2") or g.s.deck.size()!=g.minimum():quit(21);return
		if not g.act("field_add",2) or not g.act("field_store",0) or g.act("field_store",0):quit(22);return
	if args.size()>1:
		var raw=FileAccess.get_file_as_string(args[1])
		var old=JSON.parse_string(raw)
		if not g.restore(raw) or g.s.stage!=old.stage:quit(8);return
		for key in ["relics","potions","crew","lv","xp","metal","herb","dust"]:
			if g.s[key]!=old[key]:printerr("FAIL ",key);quit(9);return
		for zone in ["deck","stash","bag","departure"]:
			if not old.has(zone):continue
			for i in old[zone].size():
				var k=old[zone][i]
				var expected=g.promote_gift(k if old.has("wear_version") else g.migrate_wear(k))
				if g.s[zone][i]!=expected:quit(17);return
		var once=JSON.stringify(g.s)
		if not g.restore(once) or JSON.stringify(g.s)!=once:quit(10);return
		print("SAVE_MIGRATED stage=",g.s.stage," deck=",g.s.deck.size())
	if args.size()>2:
		if args[2].get_file()!="fresh.json" or not g.restore(fresh):quit(11);return
		var file=FileAccess.open(args[2],FileAccess.WRITE)
		file.store_string(fresh)
		file.close()
	print("PROFILE_OK camp=0 departure_and_field=18/17/12 starter=22")
	quit()
