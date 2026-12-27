extends SceneTree

var failures=0
var checked=0
var ui
var out

func _initialize():call_deferred("run")
func check(ok,label):
	if not ok:
		failures+=1
		if failures<16:printerr("FAIL ",label)

func capture(layer,native,label,id):
	if DisplayServer.get_name()=="headless":return
	ui.field.add_child(layer)
	native.creature(layer,"wanderer",360,435,225)
	native.creature(layer,id,1040,435,242)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("backdrop-"+label+".png"))
	ui.field.remove_child(layer)

func run():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	ui.set_process(false)
	ui.book.hide()
	var native=load("res://SpireFrontier/demo/native.gd")
	var g=ui.g
	g.native_engine=true
	for key in g.world.maps:
		g.fresh()
		g.s.map=key
		g.rng.seed=82
		check(g.act("launch"),"launch "+key)
		var m=g.region()
		var seen={}
		for idx in m.fixed:
			var pos=int(idx)
			var zone=6 if pos in m.camp else m.biomes[pos]
			if zone in seen:continue
			seen[zone]=true
			var id=m.fixed[idx]
			var battle={"enemy":{"id":id},"pos":pos,"battle_key":"6789ab2634abcd"}
			g.s.pos=0
			var guest=g.engine_request(battle)
			g.s.pos=pos
			g.s.enemy={"id":id,"kind":m.nodes[pos][3]}
			g.s.battle_key=battle.battle_key
			var host=g.engine_request()
			check(host.get("biome",-1)==zone and guest.get("biome",-1)==zone,"owner/assist "+key+idx)
			if zone<0:
				check(not host.has("biome"),"open terrain "+key)
				continue
			var label=key+"-"+str(zone)
			var art=ui.biome_backdrop(host.map,host.biome)
			check(art and art.texture and art.name=="RegionSky",label)
			if not art:continue
			var cols=4 if key=="overgrowth" else 3
			var tile=Vector2(zone%cols,int(zone/cols))
			check(art.material.get_shader_parameter("tile")==tile and art.material.get_shader_parameter("grid")==Vector2(cols,2),"tile "+label)
			g.s.pos=0
			g.s.assist={"to":pos,"key":battle.battle_key}
			var layer=Control.new()
			var renderer=native.new(ui)
			renderer.backdrop(layer)
			var preview=layer.get_node_or_null("RegionSky")
			check(preview and preview.texture==art.texture and preview.material.get_shader_parameter("tile")==tile,"waiting for reinforcement "+label)
			if label in ["overgrowth-4","overgrowth-6","underdocks-2","astral-1","ruins-3"]:
				var enemy=g.world.scouts.get(id,[id])[0]
				await capture(layer,renderer,label,enemy)
			layer.free()
			art.free()
			g.s.erase("assist")
			battle.enemy.id=g.Finale.wild_id(g.Finale.MAPS.find(key))
			check(not g.engine_request(battle).has("biome"),"hidden boss "+label)
			checked+=1
		check(seen.size()==1+m.generator.biomes.size()+int(key=="overgrowth"),"coverage "+key)
	check(not g.tide_request("1234567890abcd").has("biome"),"prologue")
	print("biome backdrops: ",checked," regions, ",failures," failures")
	ui.queue_free()
	await process_frame
	quit(1 if failures else 0)
