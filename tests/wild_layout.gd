extends SceneTree

const ROOT="res://SpireFrontier/demo/"
const Actor=preload("res://SpireFrontier/demo/wild_actor.tscn")
const Layout=preload("res://SpireFrontier/demo/wild_layout.gd")
var failures=0
var seats=0

func check(ok,msg):
	if not ok:
		failures+=1
		if failures<25:printerr("LAYOUT_FAIL ",msg)

func check_scene(code):
	var path=ROOT+code+".tscn"
	var stage=load(path).instantiate()
	var rects=[]
	var has_ground=false
	for marker in stage.get_children():
		if not marker is Marker2D:continue
		var label=code+" "+str(marker.name)
		var cap=Layout.cell(path,str(marker.name))
		var area=Rect2(marker.position-Vector2(cap.x*.5,cap.y),Vector2(cap.x,cap.y))
		check(marker.has_meta("actor_limit") and cap.z==marker.position.x,label+" slot")
		check(area.position.x>=894 and area.end.x<=1904 and area.position.y>=150 and area.end.y<=765,label+" safe area")
		for other in rects:check(not area.grow(4.).intersects(other),label+" target overlap")
		rects.append(area)
		has_ground=has_ground or absf(marker.position.y-740)<=14
		seats+=1
	check(has_ground,code+" player baseline")
	if code=="gate_squad":
		# Native LivingShield has a 380px life bar and a high intent, even in a two-row team.
		var front=stage.get_node("Seat0").position
		var left=stage.get_node("Seat1").position
		var cannon=stage.get_node("Seat2").position
		var lizard=stage.get_node("Seat3").position
		var flag=stage.get_node("Seat4").position
		check(front.x-left.x>=400 and flag.x-front.x>=295,"native shield life bar spacing")
		check(cannon.y>=358 and cannon.x-front.x>=225,"gunner clears HUD and shield")
		for shield in [front,left]:
			check(absf(shield.x-lizard.x)>=195 and shield.y-lizard.y>=410,"lizard clears native head and intent")
	stage.free()

func check_actor(id,data):
	var unit=Actor.instantiate()
	var bounds=unit.configure(id,data.size,"auto/1","")
	check(Layout.insets.has(id) and unit.frames.size()==3,"measured "+id)
	check(maxf(unit.footprint.x,unit.footprint.y)>=154.,"solo visible size "+id)
	for i in 3:
		unit.change(i)
		var art=unit.art
		var crop=Layout.frame(id,i,art.texture.get_size())
		var origin=(art.offset-art.texture.get_size()*.5+crop.position)*art.scale
		var extent=origin+crop.size*art.scale
		check(absf(origin.x+extent.x)<.01 and crop.has_area(),"paint centered "+id)
		if i==0:
			check(absf(extent.y)<.01 and extent.x*2<=bounds.x+.1 and -origin.y-unit.anchor.y<=bounds.y+.1,"target encloses resting pose "+id)
	if id in ["building_golem","glass_moth"]:
		unit.change_form("black_golem" if id=="building_golem" else "shell_moth")
		check(unit.footprint.x<=bounds.x and unit.footprint.y<=bounds.y,"transformation "+id)
	unit.free()

func _initialize():
	var models=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"wildlife.json"))
	for id in models:check_actor(id,models[id])
	for i in range(2,9):check_scene("waste"+str(i))
	for scene in ["fae_trial","flagship","gate_squad","grove_court","infinity","jiao_pool","loom_mother","prism_drake","stele","toad_nest"]:
		check_scene(scene)
	check(models.size()==232 and Layout.formations.size()==17,"coverage")
	print("WILD_LAYOUT_DONE actors=",models.size()," seats=",seats," failures=",failures)
	quit(int(failures>0))
