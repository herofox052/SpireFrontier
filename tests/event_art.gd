extends SceneTree

# Render every shipped event through the installed layout, including disabled
# exchanges with an empty bag. Keep previews of representative pages.
const EXAMPLES=["overgrowth_00","overgrowth_17","underdocks_11","wastes_07","astral_07","hive_08","dune_07","factory_07","factory_11","ruins_11",
	"underdocks_30","wastes_14","astral_12","hive_14","dune_17","factory_17","ruins_15","echo_00","echo_01","echo_02","echo_03","echo_04"]
var failures=0

func _initialize():call_deferred("run")

func verify(ok,key):
	if not ok:
		failures+=1
		printerr("FAIL ",key)

func run():
	var args=OS.get_cmdline_user_args()
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	var ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	var slots={}
	var count=0
	for area in ui.g.world.maps:
		ui.g.fresh()
		if area!="overgrowth":ui.act("region",area)
		ui.act("launch")
		ui.s.stage="event"
		ui.s.bag.clear()
		for i in ui.g.region().events.size():
			ui.s.event_id=i
			ui.render()
			await process_frame
			var event=ui.g.region().events[i]
			var portrait=ui.book.find_child("Portrait",true,false)
			verify(portrait and portrait.is_visible_in_tree() and portrait.texture is AtlasTexture,event.name)
			if not portrait or not portrait.texture is AtlasTexture:continue
			var img=portrait.texture
			var key=img.atlas.resource_path+str(img.region)
			# Each shared memory has a single identity and illustration in all eight regions.
			verify(img.atlas.resource_path.begins_with("res://SpireFrontier/demo/art/events/"),event.art)
			if slots.has(key):verify(event.art.begins_with("echo_") and slots[key]==event.art,event.art)
			slots[key]=event.art
			for j in event.choices.size():
				var b=ui.book.find_child("EventChoice"+str(j),true,false)
				verify(b and b.disabled==(ui.g.event_block(event.choices[j])!="") and event.choices[j].label in b.text,event.name+" option "+str(j))
				count+=1
			if event.art in EXAMPLES and (not event.art.begins_with("echo_") or area=="overgrowth") and DisplayServer.get_name()!="headless":
				await create_timer(.65).timeout
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(args[1].path_join("event-"+event.art+".png"))
	verify(slots.size()==167 and count==405,"event coverage")
	print("EVENT_ART_DONE images=",slots.size()," buttons=",count," failures=",failures)
	fixture.release()
	quit(int(failures>0))
