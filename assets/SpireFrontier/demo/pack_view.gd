extends RefCounted
# The bag is an ordered list, not a grid. Icon positions have no gameplay
# meaning. Always pass the raw item index to the host and the combat engine.
const Native=preload("res://SpireFrontier/demo/native.gd")
const PAGE=18
var v
var g
var s
var native
var loot
var base
var active=-1
var pinned=false
var highlight
var title
var detail
var discard
var points
var items
var start
var confirming=false

func attach(view):
	v=view
	g=v.g
	s=g.s
	native=Native.new(v)
	loot=s.stage=="loot" and v.tab!="bag"
	base=s.stage=="camp"
	items=g.contents()
	var left=s.floor if loot else s.relics
	var used=g.occupied()
	var limit=g.capacity()
	native.caption(g.region().nodes[s.pos][0] if loot else "行囊",464,115,512,55,28,v.GOLD)
	v.ornament(720,177,312)
	v.sheet_bg(220,208,460,405)
	v.sheet_bg(700,208,520,405)
	v.ink_title("战利品" if loot else "已装备遗物",250,230,398,40,21)
	v.ink_title("随身药水" if base else "行囊",722,230,160,40,21)
	v.image("res://images/relics/bag_of_preparation.png",1018,234,32,32)
	v.tx("%d / %d"%[used,limit],1056,230,110,40,18,v.INK if used<limit else "7c241d",1)
	v.ornament(450,278,338,true)
	v.ornament(960,278,392,true)
	var last=maxi(0,int((left.size()-1)/5))
	v.page=clampi(v.page,0,last)
	if last>0:pages(false,450,560,v.page,last)
	if left.is_empty():v.ink_title("已收齐" if loot else "尚无遗物",260,378,380,48,18)
	for j in 5:
		var idx=5*v.page+j
		if idx>=left.size():break
		var k=left[idx]
		var y=294+53*j
		var name=g.item_title(k)
		var color=ink(k)
		var tx=native.caption(name,335,y+3,245,42,17,color)
		tx.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		tx.z_index=1
		var cb=v.act.bind("take",idx) if loot else func():pass
		var can=not loot or g.fits(k)
		var row=v.ribbon(name,267,y,366,47,cb,g.describe(k) if can else "空间不足","abcbd7" if can else "717b81")
		row.disabled=not can
		if not loot:row.mouse_default_cursor_shape=Control.CURSOR_HELP
		v.icon(k,284,y+3,41)
		if loot and g.added_space(k)>0:
			v.image("res://images/relics/bag_of_preparation.png",561,y+12,22,22)
			native.caption(str(g.added_space(k)),581,y+4,22,40,14,v.IVORY)
	# Only the active item's details and a single discard action are shown.
	var last_page=maxi(0,int((items.size()-1)/PAGE))
	v.pack_page=clampi(v.pack_page,0,last_page)
	start=v.pack_page*PAGE
	if last_page>0:pages(true,960,466,v.pack_page,last_page)
	highlight=v.panel(0,0,59,54,"48311b55","64402cad",12)
	highlight.hide()
	for j in PAGE:
		var i=start+j
		if i>=items.size():break
		var k=items[i]
		var p=cell(j)
		var tile=Control.new()
		tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
		v.put(tile,p.x,p.y,58,54)
		tile.pivot_offset=Vector2(29,27)
		var root=v.book
		v.book=tile
		v.icon(k,7,5,44)
		if g.material_id(k)!="":native.caption(str(g.amount(k)),32,30,31,25,16,"fff4ca")
		if g.is_card(k):
			var tint=ink(k)
			v.panel(9,47,40,3,tint,tint,1)
		v.book=root
		var hit=native.hit(g.item_title(k),p.x,p.y,58,54,interact.bind(i))
		v.Motion.bind(hit,tile,1.13)
		hit.mouse_entered.connect(preview.bind(i))
		hit.tooltip_text=g.item_title(k)+"\n"+g.describe(k)
		hit.gui_input.connect(context.bind(i))
	if items.is_empty():v.ink_title("空空如也",745,371,430,48,18)
	v.ornament(960,506,392,true)
	title=v.tx("",756,517,282,34,17,v.IVORY)
	if not items.is_empty():v.image("res://images/relics/bag_of_preparation.png",1008,523,23,23)
	points=v.tx("",1029,517,32,34,15,v.INK,1)
	detail=v.tx("",756,551,418,39,15,v.INK,0,true)
	discard=v.button("丢弃",1074,518,93,34,drop,2,15)
	discard.hide()
	if not items.is_empty():inspect(clampi(v.focus_item,start,mini(start+PAGE,items.size())-1))
	if s.stage=="loot" and not loot:v.button("返回奖励",620,650,200,46,v.go.bind(""),1,18)
	elif loot:v.button("继续探索",620,650,200,46,v.act.bind("pass"),1,18)
	elif s.stage=="map":v.button("调整牌组",620,650,200,46,v.go.bind("field_deck"),0,18)

func ink(k):
	if g.material_id(k)!="":return v.IVORY
	return v.TEAL if g.world.potions.has(k) else v.C[g.grade(k)]
func cell(j):return Vector2(759+69*(j%6),292+58*int(j/6))
func preview(i):
	if not pinned and not confirming:inspect(i)
func inspect(i):
	if not is_instance_valid(highlight) or i>=items.size():return
	if i!=active:
		confirming=false
		active=i
		discard.text="丢弃"
	if not is_instance_valid(title):return
	var k=items[i]
	highlight.show()
	highlight.position=cell(i-start)
	title.text=g.item_title(k)
	title.add_theme_color_override("font_color",Color(v.INK))
	points.text=str(g.volume(k))
	detail.text=g.compact_text(k)
	if g.is_card(k):detail.text=g.label_wear(k)+"    "+detail.text
	detail.tooltip_text=g.describe(k)
	detail.mouse_filter=Control.MOUSE_FILTER_PASS
	discard.visible="@" not in k
	discard.tooltip_text="返还 1 药草" if base else "留在此处" if s.stage=="loot" else "丢弃整叠" if g.material_id(k)!="" else "丢弃"
func interact(i):
	pinned=not pinned or i!=active
	inspect(i)
	var k=items[i]
	if base:return
	if g.world.potions.has(k):
		if s.stage=="battle" or k=="blood_potion":v.act("use",i)
		else:
			detail.text=g.describe(k)+"    ·    战斗中使用"
	elif s.stage=="map" and g.is_card(k):v.act("field_add",i)
func context(event,i):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		pinned=true
		inspect(i)
func drop():
	if active<0 or active>=items.size():return
	if s.stage!="loot" and not confirming:
		confirming=true
		discard.text="确认丢弃"
		return
	v.act("unbrew" if base else "unpack" if s.stage=="loot" else "drop",active)
func pages(right,cx,y,page,last):
	if page>0:v.button("‹",cx-74,y,40,31,turn.bind(right,-1),0,21)
	native.caption("%d / %d"%[page+1,last+1],cx-34,y,68,30,14,v.DIM)
	if page<last:v.button("›",cx+34,y,40,31,turn.bind(right,1),0,21)
func turn(right,delta):
	if right:v.pack_page+=delta
	else:v.page+=delta
	v.render()
