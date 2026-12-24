extends "relay.gd"

# Preview the exported UI without Steam, a live save or a real invitation.
var sheet
var out
func _initialize():call_deferred("scenario")

func create_camp(slot):
	var view=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	view.demo_test=true
	view.sheet=sheet
	root.add_child(view)
	view.net.transport=pipe.bind(slot)
	clients.append(view.net)
	return view

func click(point):
	var move=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.position=point
		root.push_input(e,true)

func press(view,id):
	var target=view.book.find_child(id,true,false)
	check(target!=null and target.is_visible_in_tree(),"visible control "+id)
	if target:click(target.get_global_transform_with_canvas()*(target.size*.5))

func key(code):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		root.push_input(e,true)

func open_picker(view):
	press(view,"RegionPicker")
	await process_frame
	check(view.region_menu.active(),"opens without cycling")
	if not view.region_menu.active():return
	var root_menu=view.book.find_child("RegionMenu",true,false)
	var rows=root_menu.find_children("Region_*","Button",true,false)
	var selected=root_menu.find_children("RegionSelected","Label",true,false)
	var anchor=view.book.find_child("RegionPicker",true,false)
	check(rows.size()==8 and selected.size()==1 and selected[0].get_parent().name=="Region_"+view.s.map,"one active of eight")
	for row in rows:
		var code=row.get_meta("region")
		check(row.text==view.g.world.maps[code].title,"label "+code)
		check(row.get_global_rect().end.y<=anchor.get_global_rect().position.y+1,"above anchor "+code)

func snap(name):
	if DisplayServer.get_name()=="headless":return
	await create_timer(.37).timeout
	await RenderingServer.frame_post_draw
	var path=out.path_join(name+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"save screenshot "+path)
	print("SNAP ",path)

func scenario():
	var args=OS.get_cmdline_user_args()
	var csv_first=args[0].ends_with(".csv")
	out=args[1] if csv_first else args[0]
	sheet=FileAccess.get_file_as_string(args[0] if csv_first else args[1])
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	var host=create_camp(0)
	await create_timer(.3).timeout
	var original=host.s.serial
	await open_picker(host)
	await snap("region-menu")
	# A network refresh rebuilds the camp tree even when the map is unchanged.
	host.render()
	await process_frame
	check(host.region_menu.active(),"survives camp redraw")
	press(host,"PartyLaunch")
	await process_frame
	check(host.s.serial==original and host.s.stage=="camp" and not host.region_menu.active(),"outside click never launches")
	await open_picker(host)
	click(host.book.get_global_transform_with_canvas()*Vector2(566,395))
	await process_frame
	check(not host.region_menu.active() and host.tab=="" and host.district==4,"outside click never visits a building")
	await open_picker(host)
	key(KEY_LEFT)
	key(KEY_TAB)
	key(KEY_ESCAPE)
	check(not host.region_menu.active() and host.opened and host.district==4 and not host.camp_names,"modal keys and escape")
	await process_frame
	await open_picker(host)
	press(host,"Region_overgrowth")
	check(host.s.serial==original and not host.region_menu.active(),"same region is a no-op")
	await process_frame
	# Visit all eight directly in non-adjacent order, with one action per click.
	for code in ["ruins","factory","dune","astral","underdocks","hive","wastes","overgrowth"]:
		var before=host.s.serial
		await open_picker(host)
		press(host,"Region_"+code)
		await process_frame
		check(host.s.map==code and host.s.serial==before+1 and host.s.stage=="camp" and not host.region_menu.active(),"direct "+code)
		var title=host.g.region().title
		check(host.book.find_child("RegionPicker",true,false).text==title and host.book.find_child("PartyLaunch",true,false).text=="进入"+title,"launch matches "+code)
	await open_picker(host)
	key(KEY_UP)
	key(KEY_ENTER)
	await process_frame
	check(host.s.map=="ruins" and not host.region_menu.active(),"keyboard wraps and confirms")
	await open_picker(host)
	host.g.advances.append(["",1,2])
	host.render()
	check(not host.region_menu.active() and host.book.find_child("LevelRewards",true,false)!=null,"reward popup takes priority")
	host.accept_advances()
	await process_frame
	await open_picker(host)
	host.go("deck")
	check(not host.region_menu.active() and host.tab=="deck","close when leaving camp screen")
	host.go("")
	var guest=create_camp(1)
	guest.visible=false
	check(host.net.connect_friend("test") and guest.net.connect_friend(),"mock connection")
	cycle()
	await process_frame
	await process_frame
	check(guest.net.live and guest.s.map==host.s.map,"initial guest destination")
	await open_picker(host)
	press(host,"Region_astral")
	cycle()
	await process_frame
	await process_frame
	check(host.s.map=="astral" and guest.s.map=="astral","host publishes chosen destination")
	host.visible=false
	guest.visible=true
	await process_frame
	var guest_anchor=guest.book.find_child("RegionPicker",true,false)
	check(guest_anchor.disabled and guest_anchor.text=="星界坟场","guest sees updated locked map")
	press(guest,"RegionPicker")
	await process_frame
	check(not guest.region_menu.active() and guest.s.map=="astral","guest cannot override destination")
	fixture.release()
	print("REGION_MENU_DONE failures=",fails)
	quit(int(fails>0))
