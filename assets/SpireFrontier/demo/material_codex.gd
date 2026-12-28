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
var selection=""
var use_area
var preview
var choices=[]
var recipe_scroll
var window_start=-1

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
		item.tooltip_text=(mat.name+"    营地库存 "+str(n)+"    随身 "+str(g.carried(id))) if known_item else mat.name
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
	var known=g.knows_material(id)
	v.tx("已发现" if known else "尚未获得",690,26,189,47,19,v.TEAL if known else v.DIM,2)
	v.ornament(458,118,860)
	selection=""
	use_area=null
	choices=[]
	clear_preview()
	if not known:
		v.tx("首次获得后可查看掉落怪物与用途。",131,61,675,39,17,v.DIM)
		v.tx("可能获得的地点",35,128,512,46,21,v.GOLD)
		show_locations(records.locations(id,area),true)
		v.book=old
		return
	v.tx("每格 %d 份     ·     营地库存 %d     ·     随身 %d"%[mat.stack,g.s[mat.stock],g.carried(id)],131,61,555,39,17,v.IVORY)
	v.tx("来源",30,127,270,50,21,v.GOLD)
	var sources={}
	var caches={}
	for src in row.sources:
		if area and src[0]!=area:continue
		if src[2]=="搜刮点":
			var region=g.world.maps[src[0]].title
			if not caches.has(region):caches[region]=[]
			caches[region].append(src[1].get_slice("  ·  ",1))
			continue
		if not sources.has(src[1]):sources[src[1]]=[]
		sources[src[1]].append(src[2])
	for region in caches:
		var zones=caches[region]
		if zones.size()==1:
			var place=region+"  ·  "+zones[0]
			if not sources.has(place):sources[place]=[]
			sources[place].append("搜刮点")
		else:sources[region+"  ·  搜刮点"]=zones
	show_locations(sources,false)
	v.panel(357,139,2,409,"284651","284651",0)
	use_area=Control.new()
	use_area.name="Uses"
	v.put(use_area,373,126,527,432)
	var priority=["已接任务","已接委托","兽印台学习","普通遗物打造","普通药水酿造","设施升级"]
	choices=row.entries.keys()
	priority.reverse()
	for n in priority:
		if n in choices:
			choices.erase(n)
			choices.push_front(n)
	# When searching by a craftable item, open the relevant recipe first.
	var words=records.normalize(search.text.strip_edges()).split(" ",false)
	var best=0
	for category in choices:
		if words.is_empty():break
		for item in row.entries[category]:
			var score=0
			var text=records.normalize(category+" "+item.title)
			for word in words:
				if word in text:score+=1
			if score>best:
				best=score
				selection=category
	if not selection and choices:selection=choices[0]
	v.book=old
	if selection:show_uses(selection)

func show_locations(groups,hidden):
	var width=857 if hidden else 321
	var inner=scroll("Locations",28,181,width,369).get_child(0)
	var old=v.book
	v.book=inner
	var y=0
	for title in groups:
		var text="、".join(groups[title])
		var label_width=width-56
		var h=ceili(v.font.get_multiline_string_size(v.display_name_of(text),HORIZONTAL_ALIGNMENT_LEFT,label_width,17).y)
		var extra=ceili(h/float(maxf(1,v.font.get_height(17))))*4
		var height=maxi(32,h+extra+4)
		v.panel(1,y+1,width-24,height+48,"152e3c","35505a",9)
		v.tx(title,16,y+6,label_width,32,17 if title.length()<16 else 15,v.GOLD)
		var body=v.tx(text,16,y+38,label_width,height,17,v.IVORY,0,true)
		body.vertical_alignment=VERTICAL_ALIGNMENT_TOP
		body.add_theme_constant_override("line_spacing",4)
		y+=height+58
	inner.custom_minimum_size.y=maxi(368,y)
	v.book=old

func clear_preview():
	if is_instance_valid(preview):
		preview.hide()
		preview.queue_free()
	preview=null

func show_card(key):
	clear_preview()
	if not g.is_card(key) or not v.texture("res://scenes/cards/card.tscn"):return
	preview=Control.new()
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	detail.add_child(preview)
	var card=v.Native.new(v).card_face(preview,key,g.fee_text(key))
	card.position=Vector2(182,336)
	card.scale=Vector2.ONE*.96

func step_use(delta):
	show_uses(choices[posmod(choices.find(selection)+delta,choices.size())])

func show_uses(group):
	if not is_instance_valid(use_area):return
	clear_preview()
	recipe_scroll=null
	window_start=-1
	for child in use_area.get_children():
		child.hide()
		child.queue_free()
	var old=v.book
	v.book=use_area
	var rows=records.rows[chosen].entries
	v.tx("用途",5,0,96,44,21,v.TEAL)
	if not group:
		v.tx("选择分类",80,0,250,44,18,v.IVORY)
		v.button("返回",417,2,98,41,show_uses.bind(selection),0,17)
		v.book=scroll("UseGroups",3,54,521,372).get_child(0)
		for i in choices.size():
			var label=choices[i]
			v.button(label+"  ·  "+str(rows[label].size()),i%2*249+3,3+int(i/2)*54,241,46,show_uses.bind(label),1 if selection==label else 0,16)
		v.book.custom_minimum_size.y=maxi(373,ceili(choices.size()/2.)*54+6)
	else:
		selection=group
		var items=rows[group].duplicate()
		v.button("‹",89,1,48,44,step_use.bind(-1),0,22)
		var picker=v.button(group+"（"+str(items.size())+" 项）  ▾",143,1,316,44,show_uses.bind(""),1,17)
		picker.name="Categories"
		picker.tooltip_text="选择用途分类"
		v.button("›",465,1,48,44,step_use.bind(1),0,22)
		var terms=records.normalize(search.text.strip_edges()).split(" ",false)
		if terms:
			var hits=[]
			var rest=[]
			for item in items:
				if relevance(item,terms)>0:hits.append(item)
				else:rest.append(item)
			items=hits+rest
		v.tx("制作或交付目标",11,50,300,33,16,v.DIM)
		v.tx("每次需要",371,50,118,33,16,v.DIM,2)
		recipe_scroll=scroll("Recipes",3,87,522,342)
		recipe_scroll.get_child(0).custom_minimum_size.y=maxi(342,items.size()*69)
		recipe_scroll.get_v_scroll_bar().value_changed.connect(window.bind(recipe_scroll,items))
		window(0,recipe_scroll,items)
	v.book=old

# Basic materials can have hundreds of recipes. Keep just the visible rows
# and one spare on either side, while the rail represents the entire list.
func window(offset,sc,items):
	if not is_instance_valid(sc) or sc!=recipe_scroll:return
	var start=maxi(0,int(offset/69.)-1)
	if window_start==start:return
	window_start=start
	clear_preview()
	var old=v.book
	var root=sc.get_child(0)
	var end=mini(start+8,items.size())
	for child in root.get_children():
		var index=child.get_meta("index")
		if index<start or index>=end:
			root.remove_child(child)
			child.queue_free()
	for i in range(start,end):
		var tag="Usage"+str(i)
		if root.has_node(tag):continue
		var holder=Control.new()
		holder.name=tag
		holder.set_meta("index",i)
		holder.mouse_filter=Control.MOUSE_FILTER_PASS
		holder.position.y=i*69
		holder.size=Vector2(499,68)
		root.add_child(holder)
		v.book=holder
		draw_use(items[i],i)
	v.book=old

func relevance(item,words):
	var score=0
	var text=records.normalize(item.title)
	for word in words:
		if word in text:score+=1
	return score

func draw_use(item,i):
	var key=item.key
	var y=1
	var kind=item.kind
	var title=item.title
	var hint=title
	var tone=v.IVORY
	v.panel(1,y,495,62,"152f3d","365462",9)
	v.panel(10,y+6,50,50,"091c2b","446272",7)
	match kind:
		"card","potion","relic":
			v.icon(key,13,y+9,44,true)
			tone=v.item_tone(key)
			hint=g.item_title(key)+"\n"+g.describe(key)
		"material":v.material_icon(key,13,y+9,44)
		"seal":
			v.keepsakes.icon(key,13,y+9,44)
			hint=title+"\n"+g.Bonds.text(g,key)
		"meal":v.material_icon("herb",13,y+9,44)
		"bench":v.material_icon(["ore","essence","ore","herb","energy","mawler_tooth","stone"][int(key)],13,y+9,44)
		_:v.tx("令" if kind=="quest" else "◆",10,y+6,50,50,21,v.GOLD,1)
	v.tx(title,74,y+3,295,56,18 if title.length()<=15 else 16,tone,0,true)
	if item.count>0:
		v.material_icon(chosen,379,y+15,32)
		v.tx("×"+str(item.count),417,y+2,61,58,19,v.GOLD,2).name="Amount_"+str(i)
	else:v.tx("收藏",398,y+2,78,58,17,v.DIM,2)
	var hit=Control.new()
	hit.mouse_filter=Control.MOUSE_FILTER_PASS
	hit.name="Use_"+str(i)
	if kind=="card":
		hit.mouse_entered.connect(show_card.bind(key))
		hit.mouse_exited.connect(clear_preview)
	else:hit.tooltip_text=v.display_name_of(hint)
	v.put(hit,1,y,495,62)
