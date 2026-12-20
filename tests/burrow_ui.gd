extends SceneTree

var failed=0

func _initialize():
	call_deferred("test")

func check(ok,msg):
	if not ok:
		failed+=1
		printerr("FAIL ",msg)

func test():
	var args=OS.get_cmdline_user_args()
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	var ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	var g=ui.g
	for code in ["hive","dune"]:
		var m=g.world.maps[code]
		for cat in ["relic","potion"]:
			for key in m[cat+"s"].slice(0,12):
				check(ui.texture("res://images/atlases/"+cat+"_atlas.sprites/"+key+".tres") is Texture2D,"original "+key)
		for id in m.relics.slice(12):
			if not id in g.world.active:
				check(ui.texture("res://images/atlases/relic_atlas.sprites/"+id+".tres") is Texture2D,"native "+id)
				continue
			ui.gear_ui.icon(id+":2",12,12,64)
		for tex in [code+"_biomes",code+"_field",code+"_relics"]:
			check(ui.texture("res://SpireFrontier/demo/art/"+tex+".png") is Texture2D,tex)
	var total=0
	for id in g.world.wildlife:
		var u=g.world.wildlife[id]
		if id in ["echo_fire","echo_earth","small_stone","small_flame"]:continue
		if not u.sheet.begins_with("hive") and not u.sheet.begins_with("dune"):continue
		var actor=load("res://SpireFrontier/demo/wild_actor.tscn").instantiate()
		root.add_child(actor)
		actor.configure(id,u.size)
		check(actor.frames.size()==3,"three poses "+id)
		for pose in 3:actor.change(pose)
		actor.perform("Attack","fire+earth")
		actor.perform("Hit")
		actor.perform("Cast")
		total+=1
	await create_timer(.6).timeout
	check(total==53,"actors")
	print("BURROW_UI_DONE actors=",total," items=84 failures=",failed)
	quit(int(failed>0))
