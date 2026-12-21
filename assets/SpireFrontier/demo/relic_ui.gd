extends RefCounted

var v
var cells={}
var selected=""

func _init(view):
	v=view

const Flame=preload("res://SpireFrontier/demo/relic_flame.gd")

func sheet_for(id):
	return v.texture("res://SpireFrontier/demo/art/"+(v.g.world.active[id].atlas+"_relics.png" if v.g.world.active[id].has("atlas") else "astral_relics.png" if v.g.world.active[id].get("astral",false) else "waste_relics.png" if v.g.world.active[id].get("waste",false) else "harbor_relics.png" if v.g.world.active[id].get("harbor",false) else "relics/relics.png"))

func icon(k,x,y,sz):
	var id=k.get_slice(":",0)
	var tile=int(v.g.world.active[id].cell)
	var tier=v.g.grade(k)
	var sheet=sheet_for(id)
	var key="relic/%s/%d/%d"%[id,tier,sz]
	if not v.tex_cache.has(key):
		var ink=ShaderMaterial.new()
		ink.shader=preload("res://SpireFrontier/demo/relic_ink.gdshader")
		ink.set_shader_parameter("relic_sheet",sheet)
		var rect=v.g.world.active[id].get("rect",[])
		if rect:ink.set_shader_parameter("region",Vector4(rect[0],rect[1],rect[2],rect[3]))
		ink.set_shader_parameter("tile",Vector2(tile%6,int(tile/6)))
		ink.set_shader_parameter("tier",tier)
		ink.set_shader_parameter("tint",Color(v.C[tier]))
		ink.set_shader_parameter("level",maxf(0.,log(sheet.get_width()/(6.*sz))/log(2.)))
		v.tex_cache[key]=ink
	var art=v.Motion.sprite(v.book,sheet,Vector2(x,y)+Vector2.ONE*sz*.5,Vector2.ONE*sz*1.48)
	art.stretch_mode=TextureRect.STRETCH_SCALE
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.material=v.tex_cache[key]

func flame(x,y,seed,points=-1,resting=false):
	var wick=Flame.new()
	wick.pulse=seed*.41
	wick.points=points
	wick.resting=resting
	return v.put(wick,x,y,1,1)

# Inventory slots are indexed by the original expedition loadout. Duplicate
# relics have independent charges, even when passive icons are interleaved.
func mount(inventory):
	cells.clear()
	var prev=v.book
	var tray=inventory
	if v.s.relics.filter(v.g.active_item).size()>10:
		var scroll=ScrollContainer.new()
		scroll.name="ExpeditionRelicScroll"
		scroll.custom_minimum_size=Vector2(670,88)
		scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		inventory.add_child(scroll)
		tray=HBoxContainer.new()
		tray.add_theme_constant_override("separation",3)
		scroll.add_child(tray)
	for i in v.s.relics.size():
		var key=v.s.relics[i]
		if not v.g.active_item(key):continue
		var b=Button.new()
		b.name="Gear_"+str(i)
		b.custom_minimum_size=Vector2.ONE*64
		b.flat=true
		b.focus_mode=Control.FOCUS_NONE
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		b.tooltip_text=v.g.item_title(key)+"\n"+v.g.describe(key)
		tray.add_child(b)
		if tray!=inventory:b.mouse_filter=Control.MOUSE_FILTER_PASS
		var inner=Control.new()
		inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		inner.pivot_offset=Vector2(32,32)
		b.add_child(inner)
		v.book=inner
		v.icon(key,6,3,52)
		if v.g.passive_item(key):
			b.mouse_default_cursor_shape=Control.CURSOR_ARROW
			continue
		var charged=v.g.rechargeable(key)
		var wick=flame(32,56,i,v.g.charges(key) if charged else -1)
		cells[i]={"button":b,"flame":wick,"key":key,"charged":charged,"tip":b.tooltip_text}
		v.Motion.bind(b,inner,1.16)
		v.sound_button(b)
		b.pressed.connect(trigger.bind(i))
	v.book=prev
	refresh()

func trigger(i):
	if v.use_gear.is_valid() and v.use_gear.call(i):
		v.sfx("gain")
		v.Motion.burst(v,v.field.get_local_mouse_position(),Color(v.GOLD),14)
		refresh()

func refresh():
	if cells.is_empty() or not v.gear_state.is_valid():return
	var state=v.gear_state.call()
	var enabled=state==1 and not is_instance_valid(v.battle_chart)
	if v.replica!="" and (v.net.frame.get("ack",-1)!=v.net.last_order or v.mirror_picks!=""):enabled=false
	for i in cells:
		var cell=cells[i]
		var b=cell.button
		if not is_instance_valid(b):continue
		var locked=state>=0 and v.gear_locked.is_valid() and v.gear_locked.call(i)
		var remaining=v.gear_left.call(i) if cell.charged else -1
		var empty=remaining==0 if cell.charged else locked
		b.disabled=empty or locked or not enabled
		b.modulate=Color("857d7ec6") if empty else Color.WHITE if enabled else Color("bebaba")
		cell.flame.visible=cell.charged or not b.disabled
		cell.flame.points=remaining
		var status=("充能耗尽" if cell.charged else "本场已使用") if empty else "等待行动" if b.disabled else "点击发动"
		if cell.get("status")!=status or cell.get("left")!=remaining:
			cell.status=status
			cell.left=remaining
			var info="\n"+v.g.charge_label(cell.key,remaining) if cell.charged else ""
			b.tooltip_text=cell.tip+info+"\n"+status

func open(k=""):
	selected=v.g.relic_base(k) if k else ""
	v.go("smelt")

func choose(k):
	selected=k
	v.notice=""
	v.render()

func smelt():
	var g=v.g
	var s=g.s
	v.title("遗物熔铸","")
	v.button("锻造",65,173,240,46,v.open_work.bind(0),0,19)
	v.button(g.world.benches[2][0],325,173,240,46,v.open_work.bind(2),0,19)
	v.button("遗物熔铸",585,173,240,46,open,1,19).disabled=true
	v.tx("普通 ×2   ›   稀有 ×3   ›   传说 ×4   ›   神话",854,173,520,46,18,v.GOLD,2)
	var stock={}
	for item in s.vault+s.relics:
		var k=g.relic_base(item)
		if g.next_relic(k)!="":stock[k]=stock.get(k,0)+1
	if stock.is_empty():
		v.tx("仓库与装备栏里没有可熔铸的遗物",160,330,1120,70,24,v.IVORY,1)
		return
	var keys=stock.keys()
	keys.sort_custom(func(a,b):return stock[a]>=g.smelt_count(a) and stock[b]<g.smelt_count(b))
	if not selected in stock:selected=keys[0]
	v.panel(64,245,576,466,"101f2aef","72533a")
	var prev=v.begin_scroll("smelt",79,261,551,434,keys.size()*84)
	for i in keys.size():
		var k=keys[i]
		var y=i*84
		var ready=stock[k]>=g.smelt_count(k)
		var row=v.panel(1,y,521,77,"29434a" if k==selected else "172a35","c59855" if k==selected else "354453")
		v.icon(k,23,y+10,56)
		v.tx(g.item_title(k),100,y+14,303,47,20,v.C[g.grade(k)])
		v.tx("%d / %d"%[stock[k],g.smelt_count(k)],411,y+14,81,47,19,v.TEAL if ready else v.DIM,2)
		var hit=v.Native.new(v).hit(k,1,y,521,77,choose.bind(k),g.describe(k))
		v.Motion.bind(hit,row,1.008)
	v.book=prev
	var from=selected
	var result=g.next_relic(from)
	var need=g.smelt_count(from)
	var spare=mini(need,g.smelt_options(s.vault,from).size())
	var ready=stock[from]>=need
	v.panel(663,245,712,466,"101f2af7","936e46")
	v.ornament(1019,282,431)
	for i in 2:
		var k=[from,result][i]
		var cx=852+i*334
		v.icon(k,cx-58,313,116)
		v.tx(g.item_title(k),cx-154,445,308,42,21,v.C[g.grade(k)],1)
		v.tx(g.describe(k),cx-143,491,286,77,17,v.IVORY,1,true)
	if g.rechargeable(result):v.tx("成品自带 2 点充能",894,410,250,37,15,v.TEAL,1)
	v.tx("›",984,334,70,71,56,v.GOLD,1)
	var hint="还缺 %d 件同名同品阶遗物"%(need-stock[from])
	if ready:
		hint="消耗仓库中的 %d 件，成品存入仓库"%need if spare==need else "消耗仓库 %d 件、已装备 %d 件，成品自动装备"%[spare,need-spare]
	v.tx(hint,685,566,668,43,18,v.GOLD if ready and spare<need else v.DIM,1)
	v.button("熔铸",899,625,240,51,v.act.bind("smelt",from),1,21).disabled=not ready
