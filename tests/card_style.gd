extends SceneTree
# Run with the same three arguments as preview.gd (CSV, game PCK, Spine extension).
var fixture
var failures=0

func _initialize():call_deferred("verify")

func check(ok,message):
	if not ok:
		failures+=1
		printerr("CARD_STYLE_FAIL ",message)

func verify():
	var args=OS.get_cmdline_user_args()
	fixture=load(get_script().resource_path.get_base_dir().path_join("installed.gd")).new()
	if args.size()<3 or not fixture.mount(args[1],args[2]):
		printerr("Expected cards.csv, game pack and local Spine extension.")
		quit(1)
		return
	var ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	var native=ui.Native.new(ui)
	var layer=Control.new()
	ui.add_child(layer)
	check(ui.fatal=="",ui.fatal)
	check(ui.Native.MYTHIC.shader!=null,"red material")
	var count=0
	for id in ["WanderStrike","WanderDefend","PommelStrike","Backflip","Inflame","FeralBite"]:
		for tier in 4:
			for upgrade in ["","+"]:
				var key=id+":"+str(tier)+upgrade
				if not ui.g.is_card(key):
					check(false,key+" missing")
					continue
				var piece=native.card_face(layer,key,ui.g.fee_text(key))
				var face=piece.get_node("CardContainer")
				for part in ["Frame","TitleBanner","PortraitBorder","PortraitCanvasGroup/Portrait"]:
					check(face.get_node(part).visible,key+" "+part)
				for part in ["AncientBanner","AncientBorder","AncientTextBg","PortraitCanvasGroup/AncientPortrait"]:
					check(face.get_node(part).visible==false,key+" "+part)
				for part in ["TitleBanner","PortraitBorder","TypePlaque"]:
					check((face.get_node(part).material==ui.Native.MYTHIC)==(tier==3),key+" pigment "+part)
				check(face.get_node("Frame").material!=ui.Native.MYTHIC,key+" class frame")
				check(ui.item_tone(key)==("ff7478" if tier==3 else ui.C[tier]),key+" label")
				piece.free()
				count+=1
	check(ui.item_tone("anchor:2")=="ffc558","legendary relic")
	check(ui.item_tone("anchor:3")==ui.C[3],"mythic relic")
	check(ui.item_tone("WanderStrike:2")=="ffc558","legendary gold")
	check(load("res://SpireFrontier/demo/art/finale/rejected.tres") is AtlasTexture,"status art")
	if args.size()>3:
		RenderingServer.set_default_clear_color(Color("101824"))
		ui.launcher.hide()
		ui.book.hide()
		for tier in 4:
			var k="PommelStrike:"+str(tier)
			var card=native.card_face(layer,k,ui.g.fee_text(k))
			card.position=Vector2(182+tier*358,407)
			card.scale=Vector2.ONE*1.06
			var nameplate=Label.new()
			nameplate.text=["普通","稀有","传说","神话"][tier]
			nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			if ui.font:nameplate.add_theme_font_override("font",ui.font)
			nameplate.add_theme_font_size_override("font_size",26)
			nameplate.add_theme_color_override("font_color",Color(ui.item_tone(k)))
			nameplate.position=Vector2(35+tier*358,656)
			nameplate.size=Vector2(294,48)
			layer.add_child(nameplate)
		for step in 4:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[3].path_join("tiers.png"))
	print("CARD_STYLE count=",count," failures=",failures)
	quit(1 if failures else 0)

func _finalize():
	if fixture:fixture.release()
