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
	var pools={
		"PommelStrike:0":["red","energy_ironclad.tres"],"Backflip:1":["green","energy_silent.tres"],
		"FallingStar:2":["orange","energy_regent.tres"],"BallLightning:0":["blue","energy_defect.tres"],
		"Bodyguard:0":["pink","energy_necrobinder.tres"],"FoolishShot:0":["yellow","energy_fool.png"]
	}
	for key in pools:
		var piece=native.card_face(layer,key,ui.g.fee_text(key))
		var face=piece.get_node("CardContainer")
		var frame=face.get_node("Frame")
		var gem=face.get_node("EnergyIcon")
		check(face.get_node("PortraitCanvasGroup/Portrait").texture!=null,key+" portrait")
		check(frame.self_modulate==Color.WHITE and frame.material.resource_path.ends_with("card_frame_"+pools[key][0]+"_mat.tres"),key+" pool")
		check(gem.texture and gem.texture.resource_path.ends_with(pools[key][1]),key+" energy")
		for part in ["TitleBanner","PortraitBorder","TypePlaque"]:
			var trim=face.get_node(part)
			var rarity=["common","uncommon","rare"][ui.g.grade(key)]
			check(trim.self_modulate==Color.WHITE and trim.material.resource_path.ends_with("card_banner_"+rarity+"_mat.tres"),key+" rarity "+part)
		piece.free()
	var fixed=0
	var free=0
	var variable=0
	var absent=0
	for base in ui.g.cards:
		var row=ui.g.cards[base]
		if row.who!="储君":continue
		for suffix in ["","+"]:
			var key=base+suffix
			var piece=native.card_face(layer,key,ui.g.fee_text(key))
			var face=piece.get_node("CardContainer")
			var star=face.get_node("StarIcon")
			var price=star.get_node("StarLabel")
			var wanted=""
			if row.id=="Stardust":
				wanted="X"
				variable+=1
			elif row.star_column>=0:
				wanted=str(ui.g.val(key)[14])
				fixed+=1
				if wanted=="0":free+=1
			else:absent+=1
			check(star.visible==(wanted!=""),key+" star visibility")
			if wanted!="":
				check(star.texture and price.visible and price.text==wanted,key+" star price")
			check(face.get_node("EnergyIcon/EnergyLabel").text==ui.g.fee_text(key),key+" energy price")
			piece.free()
	check(fixed==176 and free==34 and variable==8 and absent>0,"Regent costs")
	print("REGENT fixed=",fixed," zero=",free," variable=",variable," no_stars=",absent)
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
		for item in layer.get_children():item.free()
		var samples=["PommelStrike:0","Backflip:0","FallingStar:0","Bodyguard:0","BallLightning:0","FoolishShot:0","AstralPulse:3","Stardust:1+"]
		for i in samples.size():
			var key=samples[i]
			var card=native.card_face(layer,key,ui.g.fee_text(key))
			card.position=Vector2(185+(i%4)*353,205+int(i/4)*401)
			card.scale=Vector2.ONE*.84
		for step in 4:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[3].path_join("classes.png"))
	print("CARD_STYLE count=",count," failures=",failures)
	quit(1 if failures else 0)

func _finalize():
	if fixture:fixture.release()
