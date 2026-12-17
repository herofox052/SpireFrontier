extends SceneTree
var fixture
func _initialize():
	call_deferred("boot")
func boot():
	var args=OS.get_cmdline_user_args()
	if args.size()<3:
		printerr("Expected cards.csv, game pack, local Spine extension.")
		quit(1)
		return
	fixture=load(get_script().resource_path.get_base_dir().path_join("installed.gd")).new()
	if not fixture.mount(args[1],args[2]):
		printerr("Check the installed game path.")
		quit(1)
		return
	var view=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	root.title="Spire Frontier | 雾境远征 · 本地试玩"
	root.add_child(view)
	if args.size()>3 and args[3]=="check":
		if view.fatal!="" or view.g.cards.size()<740:
			printerr(view.fatal)
			quit(1)
			return
		print("PREVIEW_OK ",view.g.cards.size())
		quit()
func _finalize():
	if fixture:fixture.release()
