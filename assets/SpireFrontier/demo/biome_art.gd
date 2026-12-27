extends RefCounted
# Keep map ink, engine combat and the reinforcement preview on the same tile.
static func columns(region):
	return 4 if region=="overgrowth" else 3

static func sheet(view,region):
	var stem={"overgrowth":"","underdocks":"harbor_","wastes":"waste_"}.get(region,region+"_")
	return view.texture("res://SpireFrontier/demo/art/"+stem+"biomes.png")

static func backdrop(view,region,zone):
	var cols=columns(region)
	if zone<0 or zone>=(7 if cols==4 else 5 if region=="factory" else 6):return null
	var source=sheet(view,region)
	if not source:return null
	var art=TextureRect.new()
	art.name="RegionSky"
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_SCALE
	art.texture=source
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://SpireFrontier/demo/biome_backdrop.gdshader")
	mat.set_shader_parameter("grid",Vector2(cols,2))
	mat.set_shader_parameter("tile",Vector2(zone%cols,int(zone/cols)))
	# The map illustrations don't have a common ground line. Reuse only the
	# paving at the foot of the regional battle painting beneath the actors.
	var field={"overgrowth":"ruins","underdocks":"ruins","wastes":"waste"}.get(region,region)
	var paving=view.texture("res://SpireFrontier/demo/art/"+field+"_field.png")
	if paving:mat.set_shader_parameter("paving",paving)
	mat.set_shader_parameter("harbor",region=="underdocks")
	art.material=mat
	return art
