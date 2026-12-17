extends SceneTree

# Optional arguments allow testing a real pre-0.12 camp and exporting a
# clean template. Never write to an input file.
func _initialize():
	var args=OS.get_cmdline_user_args()
	var g=load("res://SpireFrontier/demo/expedition.gd").new()
	g.native_engine=true
	if g.setup(FileAccess.get_file_as_string(args[0]))!="":quit(1);return
	var fresh=JSON.stringify(g.s)
	if not g.restore(fresh) or g.restriction()!="" or g.s.lv!=1 or g.s.xp!=0 or not g.s.stash.is_empty() or g.s.deck.size()!=18:
		quit(2);return
	for id in g.KIT:
		var key=id+":0~i"
		if g.s.deck.count(key)!=(7 if id in ["WanderStrike","WanderDefend"] else 2) or g.card(key).who!="游荡者" or g.uses(key)!=-1:
			quit(3);return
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
		if not g.restore(raw) or g.s.stage!="camp" or g.s.deck.size()!=18:quit(8);return
		for key in ["stash","relics","potions","crew","lv","xp","metal","herb","dust"]:
			if g.s[key]!=old[key]:printerr("FAIL ",key);quit(9);return
		if not g.restore(JSON.stringify(g.s)) or not g.act("launch") or not g.restore(JSON.stringify(g.s)) or not g.act("move",1):quit(10);return
		print("REAL_SAVE_MIGRATED deck=",g.s.deck.size()," cards=",g.engine_request().deck.size())
	if args.size()>2:
		if args[2].get_file()!="fresh.json" or not g.restore(fresh):quit(11);return
		var file=FileAccess.open(args[2],FileAccess.WRITE)
		file.store_string(fresh)
		file.close()
	print("PROFILE_OK camp=15 field=15 starter=18")
	quit()
