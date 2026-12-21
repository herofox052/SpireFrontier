extends RefCounted

const SHEET=preload("res://SpireFrontier/demo/art/finale/doors.png")
const CAMP=preload("res://SpireFrontier/demo/art/finale/camp_gate.png")

# Keep each painted portal intact. The gutter falls above the image midpoint.
static func cell(i):
	return Rect2(384*(i%4)+1,0 if i<4 else 496,382,494 if i<4 else 526)

static func portrait(i):
	var art=AtlasTexture.new()
	art.atlas=SHEET
	art.region=cell(i)
	art.filter_clip=true
	return art
