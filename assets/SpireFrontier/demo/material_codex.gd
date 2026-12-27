extends Control
const Records=preload("res://SpireFrontier/demo/material_records.gd")
var v
var g
var records
var search
var tabs={}
var area=""
var chosen=""
var known_only=false
var known_filter
var tally
var scroller
var content
var detail
var buttons={}
var visible_ids=[]
var blank

func present(view,initial=""):
	v=view
	g=v.g
	records=Records.new(g)
	chosen=initial
	name="MaterialCodex"
	size=v.V
	z_index=60
	v.field.add_child(self)
	var old=v.book
	v.book=self
	var shade=ColorRect.new()
	shade.color=Color("040b12df")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	v.put(shade,-3000,-3000,7440,6810)
	v.panel(42,27,1356,756,"0d1b29","ba9358",19)
	v.panel(50,35,1340,740,"102431","4d5d5c",16)
	v.tx("材料图鉴",82,47,205,57,31,v.GOLD)
	var known=records.rows.keys().filter(g.knows_material).size()
	v.tx("已发现   %d / %d"%[known,records.rows.size()],281,54,240,47,18,v.TEAL)
	v.ornament(712,78,390)
	known_filter=v.button("只看已发现",1023,55,157,43,toggle_known,0,17)
	v.button("关闭   Esc",1197,55,158,43,dismiss,1,17).name="CloseCodex"
	var areas=[""]+g.world.maps.keys()
	var step=1288./areas.size()
	for i in areas.size():
		var key=areas[i]
		var label=g.world.maps[key].title if key else "全部地图"
		tabs[key]=v.button(label,77+step*i,116,step-10,42,filter_map.bind(key),0,17)
	v.panel(73,179,359,573,"0b1b28","455b60",13)
	search=v.edit("","材料、群落、敌人或成品",89,194,326)
	search.name="SearchMaterial"
	search.add_theme_font_size_override("font_size",18)
	search.clear_button_enabled=true
	for state in ["normal","focus"]:
		var style=v.box("091820","5da797" if state=="focus" else "53737f")
		style.content_margin_left=12
		style.content_margin_right=10
		search.add_theme_stylebox_override(state,style)
	search.text_changed.connect(filter_search)
	tally=v.tx("",99,249,176,37,16,v.DIM)
	v.tx("库存",310,249,79,37,16,v.DIM,2)
	scroller=scroll("Materials",86,291,336,444)
	content=scroller.get_child(0)
	v.book=content
	blank=v.tx("没有匹配的材料",0,154,314,53,18,v.DIM,1)
	for id in records.rows:
		var mat=g.world.materials[id]
		var item=Button.new()
		item.name="Entry_"+id
		item.focus_mode=Control.FOCUS_NONE
		item.mouse_filter=Control.MOUSE_FILTER_PASS
		item.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		item.pressed.connect(select.bind(id))
		item.add_theme_stylebox_override("hover",v.box("29505a","7ba19a",9))
		item.add_theme_stylebox_override("pressed",v.box("315967","b2cbb5",9))
		v.put(item,2,0,312,55)
		v.sound_button(item)
		buttons[id]=item
		v.book=item
		v.material_icon(id,11,6,43)
		var known_item=g.knows_material(id)
		var title=v.tx(mat.name,62,3,186,49,17 if mat.name.length()<11 else 14,v.IVORY if known_item else v.DIM)
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		var n=g.s[mat.stock]
		v.tx(str(n) if known_item else "未获",249,2,52,51,16 if known_item else 14,v.TEAL if n else v.DIM,2)
		item.tooltip_text=mat.name+"    营地库存 "+str(n)+"    随身 "+str(g.carried(id))
		v.book=content
	v.book=self
	detail=Control.new()
	detail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(detail,450,179,916,574)
	v.book=old
	filter_map("")
	v.Motion.appear(self,0.,6)

func dismiss():
	hide()
	queue_free()

func scroll(tag,x,y,w,h):
	var panel=ScrollContainer.new()
	panel.name="Scroll_"+tag
	panel.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	v.put(panel,x,y,w,h)
	var rail=panel.get_v_scroll_bar()
	rail.custom_minimum_size.x=12
	rail.add_theme_stylebox_override("scroll",v.box("091621","233941",5))
	rail.add_theme_stylebox_override("grabber",v.box("ac8850","e3c27b",5))
	rail.add_theme_stylebox_override("grabber_highlight",v.box("f2c369","ffdfaf",5))
	var inner=Control.new()
	inner.mouse_filter=Control.MOUSE_FILTER_PASS
	inner.custom_minimum_size=Vector2(w-20,h)
	panel.add_child(inner)
	return panel

func toggle_known():
	known_only=not known_only
	known_filter.text="显示全部" if known_only else "只看已发现"
	v.Motion.skin(known_filter,3 if known_only else 0)
	filter_search(search.text)

func filter_map(key):
	area=key
	for id in tabs:v.Motion.skin(tabs[id],1 if area==id else 0)
	filter_search(search.text)

func filter_search(query):
	visible_ids=records.matching(query,area,known_only)
	tally.text="共 %d 种"%visible_ids.size()
	blank.visible=visible_ids.is_empty()
	for id in buttons:buttons[id].hide()
	var y=1
	for id in visible_ids:
		buttons[id].position.y=y
		buttons[id].show()
		y+=60
	content.custom_minimum_size.y=maxi(444,y)
	if chosen not in visible_ids:chosen=visible_ids.front() if visible_ids else ""
	select(chosen)
	scroller.set_deferred("scroll_vertical",maxi(0,visible_ids.find(chosen)*60-120))

func select(id):
	chosen=id
	for key in visible_ids:
		buttons[key].add_theme_stylebox_override("normal",v.box("304a4b","d1ad68",9) if key==id else v.box("142b39","223e4b",9))
	for n in detail.get_children():
		n.hide()
		n.queue_free()
	var old=v.book
	v.book=detail
	v.panel(0,0,916,573,"0b1b28","455b60",13)
	if not id:
		v.tx("试试其他地图或关键词",56,229,804,60,22,v.DIM,1)
		v.book=old
		return
	var row=records.rows[id]
	var mat=g.world.materials[id]
	v.panel(22,17,86,86,"192f3a","997c4d",12)
	v.material_icon(id,30,25,70)
	v.tx(mat.name,130,12,577,52,26,v.GOLD)
	v.tx("每格 %d 份     ·     营地库存 %d     ·     随身 %d"%[mat.stack,g.s[mat.stock],g.carried(id)],131,61,552,39,17,v.IVORY)
	v.tx("已发现" if g.knows_material(id) else "尚未获得",690,26,189,47,19,v.TEAL if g.knows_material(id) else v.DIM,2)
	v.ornament(458,118,860)
	var sources={}
	for src in row.sources:
		if area and src[0] and src[0]!=area:continue
		if not sources.has(src[1]):sources[src[1]]=[]
		sources[src[1]].append(src[2])
	column(23,"来源",sources,v.GOLD)
	column(472,"用途",row.uses,v.TEAL)
	v.book=old

func column(x,heading,groups,tone):
	v.tx(heading,x+6,123,383,41,20,tone)
	var viewport=scroll(heading,x,169,429,384)
	var old=v.book
	v.book=viewport.get_child(0)
	var y=0
	var titles=groups.keys()
	if heading=="用途":
		if "事件交付" in titles:
			titles.erase("事件交付")
			titles.append("事件交付")
		for first in ["常见用途","已接委托","已接任务"]:
			if first in titles:
				titles.erase(first)
				titles.push_front(first)
	for title in titles:
		var lines=groups[title]
		var text="\n".join(lines) if heading=="来源" or title in ["常见用途","事件交付","已接任务","已接委托"] else "　".join(lines)
		var ink=v.font
		var text_height=ceili(ink.get_multiline_string_size(v.display_name_of(text),HORIZONTAL_ALIGNMENT_LEFT,369,17).y)
		var extra=ceili(text_height/float(maxf(1,ink.get_height(17))))*4
		var height=maxi(35,text_height+extra+7)
		v.panel(2,y+1,401,height+48,"142d3a","34505b",9)
		v.tx(title,17,y+7,371,32,17,tone)
		var body=v.tx(text,17,y+38,369,height,17,v.IVORY,0,true)
		body.vertical_alignment=VERTICAL_ALIGNMENT_TOP
		body.add_theme_constant_override("line_spacing",4)
		y+=height+58
	v.book.custom_minimum_size.y=maxi(384,y)
	v.book=old
