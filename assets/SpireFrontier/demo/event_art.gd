extends RefCounted

# Printed slots stay stable when events move in the encounter lists.
# Original sheets are packed continuously. New ordinary events append six
# slots per region on dedicated sheets so legacy event IDs keep their art.
const RANGES={
	"overgrowth":[0,19],"underdocks":[19,29],"wastes":[48,12],"astral":[60,12],
	"hive":[72,12],"dune":[84,12],"factory":[96,12],"ruins":[108,12],
	"echo":[162,5]
}
const APPENDED_PAGES={"underdocks":20,"wastes":21,"astral":22,"hive":23,"dune":24,"factory":25,"ruins":26}
const EDGE=preload("res://SpireFrontier/demo/event_edge.gdshader")

static func illustration(id:String) -> AtlasTexture:
	var area=id.get_slice("_",0)
	var slot=id.get_slice("_",1)
	if not RANGES.has(area) or not slot.is_valid_int():return null
	var offset=int(slot)
	if offset<0 or id!="%s_%02d"%[area,offset]:return null
	var index=RANGES[area][0]+offset
	var extra=offset-RANGES[area][1]
	if extra>=0:
		if not APPENDED_PAGES.has(area) or extra>=6:return null
		index=APPENDED_PAGES[area]*6+extra
	# Only the open encounter owns a reference to its sheet. Don't pin the full
	# collection in the interface texture cache during long expeditions.
	var page=load("res://SpireFrontier/demo/art/events/page%02d.png"%int(index/6))
	if not page is Texture2D:return null
	var tile=page.get_size()/Vector2(3,2)
	var art=AtlasTexture.new()
	art.atlas=page
	art.region=Rect2(Vector2(index%3,int(index%6/3))*tile,tile).grow(-6)
	art.filter_clip=true
	return art

static func present(target:TextureRect,id:String):
	target.texture=illustration(id)
	target.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	target.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	target.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	target.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	target.size=Vector2(928,928)
	target.pivot_offset=target.size*.5
	target.position=Vector2(454,599)-target.pivot_offset
	var ink=ShaderMaterial.new()
	ink.shader=EDGE
	target.material=ink
