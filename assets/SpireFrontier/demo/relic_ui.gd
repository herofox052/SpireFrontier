extends RefCounted

var v
var cells={}
var selected=""

func _init(view):
	v=view

const Flame=preload("res://SpireFrontier/demo/relic_flame.gd")

func icon(k,x,y,sz):
	var id=k.get_slice(":",0)
	var tile=int(v.g.world.active[id].cell)
	var tier=v.g.grade(k)
	var sheet=v.texture("res://SpireFrontier/demo/art/relics/relics.png")
	var key="relic/%s/%d/%d"%[id,tier,sz]
	if not v.tex_cache.has(key):
		var ink=ShaderMaterial.new()
		ink.shader=preload("res://SpireFrontier/demo/relic_ink.gdshader")
		ink.set_shader_parameter("tile",Vector2(tile%6,int(tile/6)))
		ink.set_shader_parameter("tier",tier)
		ink.set_shader_parameter("tint",Color(v.C[tier]))
		ink.set_shader_parameter("level",maxf(0.,log(sheet.get_width()/(6.*sz))/log(2.)))
		v.tex_cache[key]=ink
	var art=v.Motion.sprite(v.book,sheet,Vector2(x,y)+Vector2.ONE*sz*.5,Vector2.ONE*sz*1.48)
	art.stretch_mode=TextureRect.STRETCH_SCALE
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.material=v.tex_cache[key]

func flame(x,y,seed):
	var wick=Flame.new()
	wick.pulse=seed*.41
	return v.put(wick,x,y,1,1)

# Inventory slots are indexed by the original expedition loadout. Duplicate
# relics have independent charges, even when passive icons are interleaved.
func mount(inventory):
	cells.clear()
	var prev=v.book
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
		inventory.add_child(b)
		var inner=Control.new()
		inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
		inner.pivot_offset=Vector2(32,32)
		b.add_child(inner)
		v.book=inner
		v.icon(key,6,3,52)
		cells[i]=[b,flame(32,55,i),b.tooltip_text]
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
	var enabled=state>=0 and (state&1024)!=0 and not is_instance_valid(v.battle_chart)
	if v.replica!="" and (v.net.frame.get("ack",-1)!=v.net.last_order or v.mirror_picks!=""):enabled=false
	for i in cells:
		var b=cells[i][0]
		if not is_instance_valid(b):continue
		var spent=state>=0 and (state&(1<<i))!=0
		b.disabled=spent or not enabled
		b.modulate=Color("665f60ac") if spent else Color.WHITE if enabled else Color("bebaba")
		cells[i][1].visible=enabled and not spent
		var status="本场已使用" if spent else "点击发动" if enabled else "等待行动"
		if b.get_meta("charge_status","")!=status:
			b.set_meta("charge_status",status)
			b.tooltip_text=cells[i][2]+"\n"+status

func open(k=""):
	selected=k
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
	for k in s.vault+s.relics:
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
	var spare=mini(need,s.vault.count(from))
	var ready=stock[from]>=need
	v.panel(663,245,712,466,"101f2af7","936e46")
	v.ornament(1019,282,431)
	for i in 2:
		var k=[from,result][i]
		var cx=852+i*334
		v.icon(k,cx-58,313,116)
		v.tx(g.item_title(k),cx-154,445,308,42,21,v.C[g.grade(k)],1)
		v.tx(g.describe(k),cx-143,491,286,77,17,v.IVORY,1,true)
	v.tx("›",984,334,70,71,56,v.GOLD,1)
	var hint="还缺 %d 件同名同品阶遗物"%(need-stock[from])
	if ready:
		hint="消耗仓库中的 %d 件，成品存入仓库"%need if spare==need else "消耗仓库 %d 件、已装备 %d 件，成品自动装备"%[spare,need-spare]
	v.tx(hint,685,566,668,43,18,v.GOLD if ready and spare<need else v.DIM,1)
	v.button("熔铸",899,625,240,51,v.act.bind("smelt",from),1,21).disabled=not ready
