extends RefCounted

# Combat units use the painted outline, not the enclosing atlas rectangle.
# The insets exclude the outer 0.2% of alpha coverage (sparks, stray pixels)
# on each edge. Read the numbers once, never read a GPU texture at runtime.
const ROOT="res://SpireFrontier/demo/"
static var insets={}
static var formations={}

static func frame(id,index,size):
	if insets.is_empty():
		insets=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"wild_trim.json"))
	if id not in insets:return Rect2(Vector2.ZERO,size)
	var trim=insets[id][index]
	var start=Vector2(trim[0],trim[1])
	var end=Vector2(trim[2],trim[3])
	return Rect2(start,size-start-end)

# Named seats never depend on the number of survivors or the order in which
# reinforcements join. The native auto-layout reserves 70px between monsters
# and starts staggering rows when a mixed pack's gap would drop below 30px.
static func cell(scene,seat):
	match scene:
		"auto/1":return Vector3(585,444,1440)
		"auto/2":return Vector3(344,390,1656)
		"auto/3":return Vector3(242,321,1724)
		"auto/4":return Vector3(177,260,1756)
	if not formations.has(scene):
		var slots={}
		var markers=load(scene).instantiate()
		for marker in markers.get_children():
			if not marker is Marker2D:continue
			var cap=marker.get_meta("actor_limit",Vector2(200,220))
			slots[str(marker.name)]=Vector3(cap.x,cap.y,marker.position.x)
		markers.free()
		formations[scene]=slots
	return formations[scene].get(seat,Vector3(177,180,1760))

static func plan(id,data,span,size,scene,seat):
	var slot=cell(scene,seat)
	var limit=Vector2(slot.x,slot.y)
	var visible=frame(id,0,size).size
	var longest=maxf(visible.x,visible.y)
	var desired=220.+(span-150.)*.72
	match data.kind:
		"weak":desired=184.+(span-92.)*.65
		"elite":desired=290.+(span-190.)*.60
		"boss":desired=360.+(span-230.)*.55
	# A summoned mirror, icicle or coil shares the encounter rank, not the
	# boss's silhouette. A broad hull needs more width than a biped.
	if span<=135 and data.kind in ["boss","elite"]:desired=span+69.
	if id=="homesick":desired=648.
	elif data.sheet=="frigate":desired=span+58.
	elif visible.x>visible.y:desired*=minf(1.18,sqrt(visible.x/visible.y))
	if seat.begins_with("Sapling"):desired=194.
	var lift=clampf(desired*.061,10.,19.) if data.style=="float" else 0.
	if scene.ends_with("fae_trial.tscn"):lift*=.52
	var ratio=minf(desired/longest,minf((limit.x-10.)/visible.x,(limit.y-lift-6.)/visible.y))
	var body=visible*ratio
	var hitbox=Vector2(clampf(body.x+10.,minf(131.,limit.x),limit.x),body.y+lift+6.)
	# In auto-layout the native centering rule may place the right edge
	# within 15px of the viewport. Limit the recoil, not the resting size.
	var right=1900.-slot.z
	if scene=="auto/3":right=minf(right,hitbox.x*.5+10.)
	return {"body":body,"bounds":hitbox,"limit":limit,"lift":lift,"ratio":ratio,"right":right}
