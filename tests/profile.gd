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
	if not g.restore(fresh) or g.restriction()!="" or g.s.lv!=1 or g.s.xp!=0 or g.s.stash!=g.reserve_gifts() or g.s.deck.size()!=18:
		quit(2);return
	if g.s.quest!="offered" or not g.act("accept_intro") or g.s.quest!="search":quit(18);return
	for id in g.KIT:
		var key=id+(":2~i" if id=="CrushingSweep" else ":1~i" if id=="WayfarerElixir" else ":0~i")
		if g.s.deck.count(key)!=(7 if id in ["WanderStrike","WanderDefend"] else 2) or g.card(key).who!="游荡者" or g.uses(key)!=-1:
			quit(3);return
	if g.count_tier(0)!=14 or g.count_tier(1)!=2 or g.count_tier(2)!=2 or g.limit(1)!=4 or g.limit(2)!=2:quit(12);return
	if g.val(g.s.deck[0])[1]!=6 or g.val(g.s.deck[0]+"+")[1]!=9 or g.val(g.s.deck[7])[3]!=5 or g.val(g.s.deck[7]+"+")[3]!=8:quit(13);return
	if g.val(g.s.deck[14])[10]!=2 or g.val(g.s.deck[16])[1]!=7:quit(14);return
	g.s.deck.append("CrushingSweep:2")
	if g.restriction()=="":quit(15);return
	g.s.deck.pop_back()
	if not g.act("upgrade",0):quit(16);return
	g.fresh()
	for i in 3:
		if not g.act("store",0):quit(4);return
	if g.s.deck.size()!=15 or g.act("store",0) or not g.act("launch") or g.act("field_store",0):quit(5);return
	if g.s.deck.size()!=15 or g.s.bag.size()!=2:quit(6);return
	g.fresh()
	g.s.deck.resize(14)
	if g.act("launch"):quit(7);return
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
				var expected=g.promote_gift(k)
				if g.s[zone][i]!=expected:quit(17);return
		var once=JSON.stringify(g.s)
		if not g.restore(once) or JSON.stringify(g.s)!=once:quit(10);return
		print("SAVE_MIGRATED stage=",g.s.stage," deck=",g.s.deck.size())
	if args.size()>2:
		if args[2].get_file()!="fresh.json" or not g.restore(fresh):quit(11);return
		var file=FileAccess.open(args[2],FileAccess.WRITE)
		file.store_string(fresh)
		file.close()
	print("PROFILE_OK camp=15 field=15 starter=18")
	quit()
