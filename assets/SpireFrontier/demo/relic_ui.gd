extends RefCounted

var v
var cells={}
var selected=""

func _init(view):
	v=view

const Flame=preload("res://SpireFrontier/demo/relic_flame.gd")

func sheet_for(id):
	return v.texture("res://SpireFrontier/demo/art/"+(v.g.world.active[id].atlas+"_relics.png" if v.g.world.active[id].has("atlas") else "astral_relics.png" if v.g.world.active[id].get("astral",false) else "waste_relics.png" if v.g.world.active[id].get("waste",false) else "harbor_relics.png" if v.g.world.active[id].get("harbor",false) else "relics/relics.png"))

func icon_material(k,sz,large=false):
	var id=k.get_slice(":",0)
	var tile=int(v.g.world.active[id].cell)
	var tier=v.g.grade(k)
	var sheet=sheet_for(id)
	var key="relic/%s/%d/%d"%[id,tier,sz]+("/inspect" if large else "")
	if not v.tex_cache.has(key):
		var ink=ShaderMaterial.new()
		ink.shader=preload("res://SpireFrontier/demo/relic_ink.gdshader")
		ink.set_shader_parameter("relic_sheet",sheet)
		if large:ink.set_shader_parameter("padding",1.15)
		var rect=v.g.world.active[id].get("rect",[])
		if rect:ink.set_shader_parameter("region",Vector4(rect[0],rect[1],rect[2],rect[3]))
		ink.set_shader_parameter("tile",Vector2(tile%6,int(tile/6)))
		ink.set_shader_parameter("tier",tier)
		ink.set_shader_parameter("tint",Color(v.C[tier]))
		ink.set_shader_parameter("level",maxf(0.,log(sheet.get_width()/(6.*sz))/log(2.)))
		v.tex_cache[key]=ink
	return v.tex_cache[key]

func icon(k,x,y,sz):
	var sheet=sheet_for(k.get_slice(":",0))
	var art=v.Motion.sprite(v.book,sheet,Vector2(x,y)+Vector2.ONE*sz*.5,Vector2.ONE*sz*1.48)
	art.stretch_mode=TextureRect.STRETCH_SCALE
	art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.material=icon_material(k,sz)

# Use exactly the same details in the native hover tip and the inspector.
# Resolve one page on demand so large vaults do not load every atlas.
func inspecting():
	var screen=v.get_node_or_null("ExpeditionRelicInspection")
	return screen!=null and screen.visible

func dismiss():
	if inspecting():v.get_node("ExpeditionRelicInspection").call("Close")

# While the native replica is unavailable there is no local combat inventory.
# The fallback and its inspector must use the owner's original slot indices.
func support_frame():
	if v.replica=="" and v.s.has("assist") and v.net.frame.get("key")==v.s.assist.key:
		return v.net.frame
	return {}

func charges_left(k,slot,frame=null):
	if not v.g.rechargeable(k):return -1
	if frame:return maxi(0,v.g.charges(k)-frame.relicUses[slot])
	if slot>=0 and v.gear_left.is_valid():
		var left=v.gear_left.call(slot)
		if left>=0:return left
	return v.g.charges(k)

func slot_locked(slot,frame=null):
	if frame:return slot in frame.spentRelics
	return slot>=0 and v.gear_locked.is_valid() and v.gear_locked.call(slot)

func details(k,slot=-1):
	var text=v.g.describe(k)
	var frame=support_frame() if slot>=0 else {}
	if v.g.rechargeable(k):
		var left=charges_left(k,slot,frame)
		var recharge="已充满" if left==v.g.MAX_CHARGE else "再战%d场恢复1点"%(2-v.g.charge_units(k)%2)
		text=text.replace("每次消耗 1 点充能 · ","消耗1点充能。")+"\n充能 %d/%d（%s）"%[left,v.g.MAX_CHARGE,recharge]
	elif slot>=0 and v.g.active_item(k) and not v.g.passive_item(k) and slot_locked(slot,frame):
		text+="\n本场已使用"
	return text

func page(index,keys,combat):
	var k=keys[index]
	var id=k.get_slice(":",0)
	var graft=id in v.g.Pael.RELICS
	var custom=v.g.active_item(k)
	var model=v.g.relic_model(id)
	var tier=v.g.grade(k)
	var note="由佩尔寄养的幼体孵化而成。" if graft else ""
	if custom:
		var biome=v.g.world.active[id].get("biome","")
		note="来自"+biome+"。" if biome else ""
		if v.g.passive_item(k):note+="装备后自动生效。"
		else:note+="在自己的回合，点击遗物图标发动。"
	return {"id":model,"tier":tier,"name":v.g.relic(k)[0],"rarity":v.g.TIERS[tier],
		"text":details(k,index if combat else -1),"note":note,"custom":custom or graft,
		"texture":v.texture("res://SpireFrontier/demo/art/harvest/"+id+".tres") if graft else sheet_for(id) if custom else v.texture("res://images/atlases/relic_atlas.sprites/"+model+".tres"),
		"material":icon_material(k,212,true) if custom else null}

func inspect_slot(index,keys,combat=false):
	if not v.inspect_relic.is_valid() or inspecting() or index<0 or index>=keys.size():return
	v.inspect_relic.call(index,keys.duplicate(),combat)

func right_click(event,index,keys,combat):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		inspect_slot(index,keys,combat)
		v.get_viewport().set_input_as_handled()

func show_tip(b,k,slot):
	if not is_instance_valid(b) or not b.is_visible_in_tree() or inspecting():return
	var text=details(k,slot)
	var action=slot>=0 and can_activate(k) and not b.disabled
	if action:text+="\n左键发动    右键查看"
	elif slot>=0 and not can_activate(k):text+="\n点击查看"
	else:text+="\n右键查看"
	v.tip_relic.call(b,v.g.relic_base(k),v.g.item_title(k),text)

func attach(b,k,index,keys,combat=false):
	if not v.tip_relic.is_valid():return
	b.tooltip_text=""
	b.mouse_entered.connect(show_tip.bind(b,k,index if combat else -1))
	b.mouse_exited.connect(v.tip_relic.bind(b,"","",""))
	b.gui_input.connect(right_click.bind(index,keys,combat))

func flame(x,y,seed,points=-1,resting=false):
	var wick=Flame.new()
	wick.pulse=seed*.41
	wick.points=points
	wick.resting=resting
	return v.put(wick,x,y,1,1)

# Native combat merges copies of the same model. A seal must still be
# inspectable on each original slot, even if its base relic is dormant.
func tray_item(key):return key.get_slice(":",0) in v.g.Pael.RELICS or v.g.active_item(key) or v.g.Bonds.seal(key)!=""
func can_activate(key):return v.g.active_item(key) and not v.g.passive_item(key)

func seal_badge(key,x,y):
	if not v.g.Bonds.seal(key):return
	v.panel(x,y,21,21,"302449","d2aae8",7)
	v.tx("印",x,y-1,21,22,14,"f2daff",1)

# Inventory slots are indexed by the original expedition loadout. Duplicate
# relics have independent charges, even when passive icons are interleaved.
func mount(inventory):
	cells.clear()
	var prev=v.book
	var tray=inventory
	var charms=v.g.Bonds.worn(v.s)
	var room=10-charms.size()
	if v.s.relics.filter(tray_item).size()>room:
		var scroll=ScrollContainer.new()
		scroll.name="ExpeditionRelicScroll"
		scroll.custom_minimum_size=Vector2(67*room,88)
		scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		inventory.add_child(scroll)
		tray=HBoxContainer.new()
		tray.add_theme_constant_override("separation",3)
		scroll.add_child(tray)
	for i in v.s.relics.size():
		var key=v.s.relics[i]
		if not tray_item(key):continue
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
		if v.g.active_item(key) or key.get_slice(":",0) in v.g.Pael.RELICS:v.icon(key,6,3,52)
		else:
			v.panel(6,4,52,52,"211d32","af8bcb",10)
			v.icon(key,13,11,38)
		seal_badge(key,42,0)
		attach(b,key,i,v.s.relics,true)
		if not can_activate(key):
			v.Motion.bind(b,inner,1.16)
			b.pressed.connect(inspect_slot.bind(i,v.s.relics,true))
			continue
		var charged=v.g.rechargeable(key)
		var wick=flame(32,56,i,v.g.charges(key) if charged else -1)
		cells[i]={"button":b,"flame":wick,"key":key,"charged":charged,"tip":b.tooltip_text}
		v.Motion.bind(b,inner,1.16)
		v.sound_button(b)
		b.pressed.connect(trigger.bind(i))
	for id in charms:v.keepsakes.badge(inventory,id,0,0,64)
	v.book=prev
	refresh()

func trigger(i):
	if inspecting():return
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
		var locked=state>=0 and slot_locked(i)
		var remaining=charges_left(cell.key,i) if cell.charged else -1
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
			if not v.tip_relic.is_valid():b.tooltip_text=cell.tip+info+"\n"+status
			elif b.is_inside_tree() and b.get_viewport().gui_get_hovered_control()==b:show_tip(b,cell.key,i)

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
		attach(hit,k,i,keys)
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
