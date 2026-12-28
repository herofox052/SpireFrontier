extends SceneTree

# Offline. Check the same script call used by native NIntent and the preview.
func _initialize():
	call_deferred("check")

func check():
	var painter=load("res://SpireFrontier/demo/intent_ink.gd")
	var icon=Sprite2D.new()
	root.add_child(icon)
	var cases=["wind+doom","doom+wind","wind+doom+dark","light+dust","volt+ice","water+dark","earth+dust","poison+dark"]
	var catalog=JSON.parse_string(FileAccess.get_file_as_string("res://SpireFrontier/demo/wildlife.json"))
	for unit in catalog.values():
		for move in unit.moves+unit.get("phase",[]):
			var tag=move.get("element","")
			if tag!="" and not tag in cases:cases.append(tag)
	var pool=["wind","fire","earth","water","ice","volt","dark"]
	for a in pool:
		for b in pool:
			for c in pool:
				if a!=b and b!=c and c!=a:cases.append("+".join([a,b,c]))
	for tag in cases:
		painter.call("apply_to",icon,tag)
		var badge=icon.get_node("SfElements")
		var parts=tag.split("+")
		if badge.tags!=parts or badge.visible!=(parts.size()>1) or not icon.material:
			return fail("badge "+tag)
		if icon.material.get_shader_parameter("channels")!=parts.size():return fail("channels "+tag)
		for i in parts.size():
			if not parts[i] in painter.NAMES or icon.material.get_shader_parameter(["tone_a","tone_b","tone_c"][i])!=painter.COLORS[parts[i]]:
				return fail("palette "+tag)
		if tag=="wind+doom":
			await process_frame
			if painter.NAMES.wind!="风" or painter.NAMES.doom!="灾厄":return fail("ferry")
	for tag in ["","wind+unknown","wind+water+earth+fire"]:
		painter.call("apply_to",icon,tag)
		if icon.material or icon.get_node("SfElements").visible:return fail("stale "+tag)
	painter.call("apply_to",icon,"wind+doom")
	if icon.get_child_count()!=1 or not icon.get_child(0).visible:return fail("reuse")
	print("ELEMENT_INTENTS_DONE cases=",cases.size()," failures=0")
	quit()

func fail(msg):
	printerr("FAIL ",msg)
	quit(1)
