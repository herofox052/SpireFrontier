extends SceneTree
var ui
func _initialize():call_deferred("test")
const Scout=preload("res://SpireFrontier/demo/scout_actor.gd")
var failures=0
func verify(ok,id):
	if not ok:
		printerr("FAIL scout ",id)
		failures+=1
func test():
	var args=OS.get_cmdline_user_args()
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	var w=ui.g.world
	var ids=[]
	for key in w.monsters:
		for id in w.scouts.get(key,[key]):
			if id not in ids and not w.wildlife.has(id):ids.append(id)
	verify(ids.size()>=102,"native coverage")
	var count=ids.size()
	for id in w.wildlife:ids.append(id)
	verify(ids.size()-count>=232,"custom coverage")
	var n=ui.Native.new(ui)
	var render=DisplayServer.get_name()!="headless"
	for start in range(0,ids.size(),54):
		var panel=ui.panel(0,0,1440,810,"0b1c28","0b1c28")
		var old=ui.book
		ui.book=panel
		for j in mini(54,ids.size()-start):
			var id=ids[start+j]
			var frame=ui.panel((j%9)*160+3,int(j/9)*135,152,134,"162d38","354c53",10)
			frame.clip_contents=true
			var a=Scout.show_actor(n,frame,id)
			verify(a!=null,id)
			if a:
				if id in w.wildlife:verify(a.pose==0 and a.event=="" and a.get_groups().is_empty(),id)
				else:
					verify(a.find_children("*","GPUParticles2D",true,false).is_empty(),id)
					verify(a.find_children("*","CPUParticles2D",true,false).is_empty(),id)
					verify(a.find_children("*","SpineSprite",true,false).size()==int(id=="bowlbug_egg"),id)
					var current=a.get_animation_state().get_current(0)
					verify(current and current.get_animation().get_name() in ["idle_loop","awake_loop","idle_loop1","body/idle_loop"],id)
			var title=w.scout_names.get(id,w.monsters.get(id,[""])[0])
			ui.tx(title,(j%9)*160+3,int(j/9)*135+96,151,31,clampi(floori(139./title.length()),10,15),ui.IVORY,1)
		ui.book=old
		for index in (2 if render else 0):
			await create_timer(.68).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(args[1]+"/group-"+str(start)+"-"+str(index)+".png")
		panel.queue_free()
		await process_frame
	ui.g.phobia_mode=func():return true
	for id in Scout.SKINS:
		if Scout.SKINS[id]!=["normal"]:continue
		var cell=ui.panel(10,10,152,134,"162d38","354c53",10)
		var actor=Scout.show_actor(n,cell,id)
		verify(actor and actor.get_skeleton().get_skin().get_name()=="phobia",id+" phobia mode")
		cell.queue_free()
	ui.g.phobia_mode=Callable()
	check_pool()
	print("SCOUT_GALLERY native=",count," custom=",ids.size()-count," errors=",failures)
	fixture.release()
	quit(int(failures>0))

func check_pool():
	# Exercise the actual panel with hidden entries, two slots of a single
	# boss and the largest pool. No actor is created before discovery.
	var g=ui.g
	g.fresh()
	g.rng.seed=372
	ui.act("launch")
	var atlas=preload("res://SpireFrontier/demo/atlas.gd").new()
	atlas.v=ui
	atlas.g=g
	atlas.m=g.region()
	atlas.coords=[ui.camera,ui.camera]
	atlas.m.nodes[1][3]="normal"
	atlas.m.biomes[1]=-1
	atlas.m.fixed.erase("1")
	var pools=g.world.maps[g.s.map].pools
	pools.normal=["preview_fixture"]
	pools.weak=["preview_fixture"]
	g.s.seen=[]
	g.world.scouts["preview_fixture"]=["phrog_parasite"]
	atlas.scout_pool(1)
	verify(atlas.scout.find_children("*","SpineSprite",true,false).is_empty(),"unseen rig")
	verify(atlas.scout.find_children("*","Label",true,false).any(func(t):return t.text=="未知"),"unseen caption")
	atlas.scout.free()
	for ids in [["crusher","rocket"],["aeonglass","phrog_parasite","vantom","cubex_construct","bowlbug_rock","test_subject","zapbot","mawler","queen","soul_nexus","sludge_spinner","gas_bomb","living_fog","toadpole"]]:
		g.world.scouts["preview_fixture"]=ids
		g.s.seen=ids
		atlas.scout_pool(1)
		var count=atlas.scout.find_children("*","SpineSprite",true,false).size()
		verify(count==(1 if ids.size()==2 else 14),"crab / crowded pool")
		verify(atlas.scout.size.y+152<=662,"pool above map controls")
		atlas.scout.free()
	atlas.free()
