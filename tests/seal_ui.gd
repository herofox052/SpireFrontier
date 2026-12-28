extends SceneTree

# Pass cards.csv, screenshot directory, game PCK and Spine extension, as for field_ui.gd.
var ui
var fixture
var out
var failures=0
var checks=0

func _initialize():call_deferred("run")

func check(ok,msg):
	checks+=1
	if not ok:
		failures+=1
		printerr("SEAL_UI_FAIL ",msg)

func snap(label):
	await create_timer(.36).timeout
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(out.path_join(label+".png"))==OK,"save "+label)

func node(id):return ui.book.find_child(id,true,false)

func point(pos,click=false):
	var e=InputEventMouseMotion.new()
	e.position=pos
	root.push_input(e,true)
	if click:
		for down in [true,false]:
			var b=InputEventMouseButton.new()
			b.button_index=MOUSE_BUTTON_LEFT
			b.position=pos
			b.pressed=down
			root.push_input(b,true)

func press(id):
	var control=node(id)
	check(control!=null and control.is_visible_in_tree(),id+" visible")
	if not control:return
	point(control.get_global_transform_with_canvas()*(control.size*.5),true)
	await process_frame
	await process_frame

func inspect_face(id,key):
	var piece=node(id)
	var c=piece.get_node_or_null("CardContainer") if piece else null
	check(c!=null and c.is_visible_in_tree(),id+" uses visible card model")
	if not c:return
	check(c.get_node("Frame").texture and c.get_node("PortraitCanvasGroup/Portrait").texture,id+" frame and art")
	check(c.get_node("TitleLabel").text==ui.g.cname(key),id+" title")
	check(c.get_node("EnergyIcon/EnergyLabel").text==ui.g.fee_text(key),id+" energy")
	check(not c.get_node("DescriptionLabel").text.is_empty(),id+" effect text")

func finish():
	print("SEAL_UI_DONE failures=",failures," checks=",checks)
	fixture.release()
	quit(int(failures>0))

func run():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	fixture=load(get_script().resource_path.get_base_dir().path_join("installed.gd")).new()
	if not fixture.mount(args[2],args[3]):
		printerr("SEAL_UI_FAIL fixture")
		quit(1)
		return
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	var g=ui.g
	var s=g.s
	var c=g.Chronicle
	s.quest="done"
	s.crew=c.PEOPLE.duplicate()
	for who in c.PEOPLE:s.rep[who]=c.XP[-1]
	for k in g.stock_keys():s[k]=100
	s.relics=["anchor:0","anchor:0"]
	s.vault=["anchor:0","vajra:1"]
	var starter=s.deck.duplicate()
	s.deck[2]="Backflip:1"
	s.deck[3]="FallingStar:2"
	s.deck[4]="BallLightning:0"
	s.deck[5]="PommelStrike:3+"
	s.stash=[s.deck[0],"Bodyguard:0","FoolishShot:0","PommelStrike:3+","FallingStar:2","Backflip:1"]
	ui.diary.open(3,c.N,"",2)
	await snap("seal-deck")
	if not node("SealZone_deck"):
		check(false,"no card browser")
		finish()
		return

	check(ui.diary.seals.target=="deck/0","first physical copy selected")
	inspect_face("SealPreview",s.deck[0])
	for i in 6:inspect_face("Face_deck_"+str(i),s.deck[i])
	var hit=node("Copy_deck_3")
	point(hit.get_global_transform_with_canvas()*(hit.size*.5))
	await snap("seal-hover")
	inspect_face("Magnified",s.deck[3])
	if node("Magnified"):
		check(node("Magnified").scale.x>node("SealPreview").scale.x,"enlarged on hover")
		check(node("Magnified").position.x+155<node("Scroll_seal_deck").position.x,"hover leaves the grid visible")
	point(Vector2.ZERO)
	await process_frame
	await process_frame
	check(not node("Magnified"),"hover released")

	var first=s.deck[0]
	check(first==s.deck[1] and s.stash[0]==first,"matching inventory copies")
	await press("Copy_deck_1")
	check(ui.diary.seals.target=="deck/1" and node("Selected_deck_1"),"click second copy")
	s.rep[c.N]=c.XP[6]
	await press("Inscription_NeowB")
	check(node("ApplySeal").disabled and "7" in node("ApplySeal").text,"rank lock")
	s.rep[c.N]=c.XP[7]
	var energy=g.world.materials.energy.stock
	s[energy]=4
	ui.render()
	check(node("ApplySeal").disabled and "材料不足" in node("ApplySeal").text,"stock lock")
	s[energy]=100
	ui.render()
	var essence=g.world.materials.essence.stock
	check(not node("ApplySeal").disabled,"rank sufficient")
	await press("ApplySeal")
	var marked=s.deck[1]
	check(g.Bonds.seal(marked)=="NeowB" and s.deck[0]==first and s.stash[0]==first,"only chosen physical card receives seal")
	check(s[energy]==95 and s[essence]==96,"charged once")
	check(node("RemoveSeal") and not node("ApplySeal"),"sealed copy cannot stack")
	inspect_face("SealPreview",marked)
	await snap("seal-applied")
	await press("RemoveSeal")
	check(s.deck[1]==marked and node("RemoveSeal").text=="确认解除","first click requests confirmation")
	await press("Copy_deck_0")
	await press("Copy_deck_1")
	check(node("RemoveSeal").text=="解除附魔","switch cancels erase confirmation")
	await press("RemoveSeal")
	await press("RemoveSeal")
	check(s.deck[1]==first and s[energy]==95 and s[essence]==96,"remove keeps keyword and cost")
	var grid=node("Scroll_seal_deck")
	grid.scroll_vertical=10000
	await process_frame
	var bottom=grid.scroll_vertical
	check(bottom>0,"deck scrolls")
	await press("Copy_deck_"+str(s.deck.size()-1))
	check(ui.diary.seals.target=="deck/"+str(s.deck.size()-1),"last copy reachable")
	check(node("Scroll_seal_deck").scroll_vertical==bottom,"selection keeps scroll")
	await press("SealZone_stash")
	check(node("Scroll_seal_stash").scroll_vertical==0 and ui.diary.seals.target=="stash/0","stash distinct scroll and copy")
	await press("Copy_stash_3")
	inspect_face("SealPreview",s.stash[3])
	await snap("seal-stash")
	var old=s.stash[3]
	await press("ApplySeal")
	check(g.Bonds.seal(s.stash[3])=="NeowB" and g.Bonds.strip(s.stash[3])==old and s.deck[5]==old,"only upgraded stash copy sealed")
	await press("SealZone_deck")
	check(node("Scroll_seal_deck").scroll_vertical==bottom,"deck scroll restored")
	check(ui.diary.seals.target=="deck/"+str(s.deck.size()-1),"return to the same visible deck card")
	await press("Inscription_NeowRune")
	check(not node("SealPreview") and not node("ApplySeal"),"card cannot be targeted by relic seal")
	await press("Copy_vault_0")
	await snap("seal-relic")
	await press("ApplySeal")
	check(g.Bonds.seal(s.vault[0])=="NeowRune" and s.relics[0]=="anchor:0","vault relic sealed separately")
	await press("Inscription_NeowA")
	check(node("SealPreview")!=null,"return to cards")
	await press("SealZone_stash")
	check(ui.diary.seals.target=="stash/3" and node("RemoveSeal"),"return to sealed stash copy")
	await press("Copy_stash_0")
	s.stash[0]=s.stash[1]
	var before=s[energy]
	ui.diary.seals.apply(ui,false)
	check(s.stash[0]==s.stash[1] and s[energy]==before,"changed slot rejected")
	ui.render()
	check(not node("ApplySeal") and not node("SealPreview"),"changed slot cannot be silently retargeted")
	s.stash.clear()
	ui.render()
	check(not node("ApplySeal") and not node("RemoveSeal") and not node("SealPreview"),"empty stash")
	await snap("seal-empty")
	await press("SealZone_deck")
	for who in s.crew:
		ui.diary.open(3,who,"",3 if who==c.WITCH else 2 if who in ui.Camp.ANCIENTS else 1)
		await process_frame
		if who!=c.N:
			check(ui.diary.seals.target=="deck/0" and node("Scroll_seal_deck").scroll_vertical==0,who+" starts on first visible card")
		var options=g.world.bonds.keys().filter(func(id):return g.world.bonds[id].owner==who and g.world.bonds[id].kind!="charm")
		check(options.size()==4 and options.all(func(id):return node("Inscription_"+id)!=null),who+" all four options visible")
		check(node("SealPreview")!=null and node("Copy_deck_0")!=null,who+" card browser")
		for id in options:
			await press("Inscription_"+id)
			check(ui.diary.seals.chosen==id,who+" selects "+id)
			if g.world.bonds[id].kind=="card":
				check(node("SealPreview") and node("ApplySeal") and not node("Copy_relics_0"),id+" card panel")
			else:
				check(node("Copy_relics_0") and not node("SealPreview"),id+" relic panel")
	s.deck=starter
	s.relics=[]
	ui.go("")
	ui.act("launch")
	await process_frame
	check(s.stage=="map","launch fixture")
	ui.diary.open(3,c.N,"",2)
	check(not node("SealZone_stash") and node("ApplySeal") and node("ApplySeal").disabled,"field is read-only")
	finish()
