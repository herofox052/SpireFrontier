extends RefCounted

# Combat scenes contain live particle emitters, attack previews and death VFX.
# Read only the rig, plus the bound slot materials for creatures made from
# smoke, ink, etc. Never run combat scripts or inherit the editor animation.
const SKINS={
	"battle_friend_v1":["v1"],"battle_friend_v2":["v2"],"battle_friend_v3":["v3"],
	"bowlbug_egg":["cocoon"],"bowlbug_nectar":["goop"],"bowlbug_rock":["rock"],"bowlbug_silk":["web"],
	"calcified_cultist":["coral"],"damp_cultist":["slug"],"kin_follower":["hair_1"],
	"phantasmal_gardener":["tall"],"scroll_of_biting":["skin1"],
	"cubex_construct":["circleeye","moss1"],"toadpole":["eye1","pattern1"],
	"two_tailed_rat":["barnacles1","head1"],
	"fossil_stalker":["normal"],"haunted_ship":["normal"],"skulking_colony":["normal"],
	"the_obscura":["normal"],"twig_slime_s":["normal"],"twig_slime_m":["normal"]
}

# Cache geometry, never live nodes or animation state. Every preview can then
# start at the same idle pose without re-sampling on each mouse enter.
static var envelopes={}

static func silhouette(body,id,skins):
	var key=id+str(skins)
	if key in envelopes:return envelopes[key]
	var bounds=body.get_skeleton().get_bounds()
	# The sandworm's sand spray and the centipede's floor shadow extend well
	# past the body. Keep the resting outline for these two.
	if id=="decimillipede_segment_front":
		bounds=Rect2(bounds.position+Vector2(bounds.size.x*.46,0),bounds.size*Vector2(.54,1))
	elif id!="the_insatiable":
		var track=body.get_animation_state().get_current(0)
		var dt=track.get_animation().get_duration()/12.
		for step in 12:
			body.update_skeleton(dt)
			bounds=bounds.merge(body.get_skeleton().get_bounds())
	# These four rigs have long, mostly transparent trails. Trim only the
	# empty margin and the floor shadow, never the floating body.
	if id in ["sludge_spinner","the_lost","the_forgotten","soul_nexus"]:
		bounds=bounds.grow_individual(-.11*bounds.size.x,-.07*bounds.size.y,-.11*bounds.size.x,-.15*bounds.size.y)
	if id=="bowlbug_egg":
		var egg=body.get_node("CocoonSlotNode/Cocoon")
		bounds=bounds.merge((egg.get_parent().transform*egg.transform)*egg.get_skeleton().get_bounds())
	if bounds.has_area() and bounds.is_finite():envelopes[key]=bounds
	return bounds

static func rig(scene):
	if not scene:return null
	var state=scene.get_state()
	for i in state.get_node_count():
		if state.get_node_name(i)!=&"Visuals" or state.get_node_type(i)!=&"SpineSprite":continue
		for j in state.get_node_property_count(i):
			if state.get_node_property_name(i,j)!=&"skeleton_data_res":continue
			var body=ClassDB.instantiate("SpineSprite")
			body.set_skeleton_data_res(state.get_node_property_value(i,j))
			return body
	return null

static func idle(body,skins,tracks):
	var data=body.get_skeleton_data_res()
	var anim=body.get_animation_state()
	var skeleton=body.get_skeleton()
	if not data or not anim or not skeleton:return false
	anim.clear_tracks()
	if skins.size()==1:
		skeleton.set_skin_by_name(skins[0])
	elif skins.size()>1:
		var skin=body.new_skin("scout")
		for key in skins:
			var layer=data.find_skin(key)
			if layer:skin.add_skin(layer)
		skeleton.set_skin(skin)
	skeleton.set_to_setup_pose()
	for i in tracks.size():
		if not data.find_animation(tracks[i]):return false
		anim.set_animation(tracks[i],true,i)
	body.update_skeleton(.05)
	return true

static func strip_effects(node):
	for child in node.get_children():
		if child is GPUParticles2D or child is CPUParticles2D:
			child.free()
		else:strip_effects(child)

static func show_actor(native,frame,id):
	var area=Rect2(6,7,frame.size.x-12,frame.size.y-49)
	if native.g.world.wildlife.has(id):
		var actor=native.v.texture("res://SpireFrontier/demo/wild_actor.tscn").instantiate()
		actor.preview(id,area)
		frame.add_child(actor)
		return actor
	if not ClassDB.class_exists("SpineSprite"):return null
	var crab=id in ["crusher","rocket"]
	var file="creature_visuals/"+("kaiser_crab_boss" if crab else id)
	var body
	# The carrier also has a second rig bound to a slot for its egg.
	if id in ["bowlbug_egg","vantom","sludge_spinner","living_fog","gas_bomb","aeonglass","soul_nexus","the_lost","the_forgotten"]:
		var scene=native.scene(file)
		if not scene:return null
		body=scene.get_node_or_null("Visuals")
		if not body:
			scene.free()
			return null
		scene.remove_child(body)
		scene.free()
		strip_effects(body)
	else:
		body=rig(native.v.texture(native.SC+file+".tscn"))
	if not body:return null
	body.transform=Transform2D.IDENTITY
	body.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	frame.add_child(body)
	var tracks=["idle_loop"]
	if crab:tracks=["body/idle_loop","left/idle_loop","right/idle_loop"]
	elif id in ["fat_gremlin","sneaky_gremlin"]:tracks=["awake_loop"]
	elif id=="test_subject":tracks=["idle_loop1"]
	elif id=="vantom":tracks.append("_tracks/charged_1")
	elif id=="aeonglass":tracks.append("_track1/rings_normal")
	elif id in ["soul_nexus","queen"]:tracks.append("tracks/writhe")
	elif id=="lagavulin_matriarch":tracks.append("_tracks/eyes_open_loop")
	var skins=SKINS.get(id,[])
	if skins==["normal"] and native.g.phobia_mode.is_valid() and native.g.phobia_mode.call():
		skins=["phobia"]
	if not idle(body,skins,tracks):
		body.free()
		return null
	if id=="bowlbug_egg":
		idle(body.get_node("CocoonSlotNode/Cocoon"),["egg1"],["egg_idle_loop"])
	var bounds=silhouette(body,id,skins)
	if not bounds.has_area() or not bounds.is_finite():
		body.free()
		return null
	body.scale=Vector2.ONE*minf(area.size.x/bounds.size.x,area.size.y/bounds.size.y)
	body.position=area.get_center()-bounds.get_center()*body.scale
	return body
