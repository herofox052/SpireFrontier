extends RefCounted
const Native=preload("res://SpireFrontier/demo/native.gd")
var v
var g
var s
var native
var base
var relics
var stores
var items=[]
var tiles=[]
var selected
var active=-1
var pinned=false
var confirming=false
var discard
var display

func attach(view):
	v=view
	g=v.g
	s=v.s
	native=Native.new(v)
	base=s.stage=="camp"
	relics=v.tab=="relics"
	stores=base and v.tab=="stores"
	var tabs=["bag","relics","stores"] if base else ["bag","relics"]
	native.caption("远征行囊" if not base else "出发整备",87,76,242,60,27,v.GOLD)
	for j in tabs.size():
		var key=tabs[j]
		v.button(["背包","遗物","营地物资"][j],462+j*177,84,166,44,v.go.bind(key),1 if key==v.tab else 0,17)
	v.panel(83,165,802,522,"0c1c29ed","7b7057",17)
	v.panel(915,165,438,522,"0e202bf2","867151",17)
	if stores:
		native.caption("库存",106,187,132,44,21,v.GOLD)
		var goods=[]
		for id in g.world.materials:
			var n=s[g.world.materials[id].stock]
			goods.append(g.stack(id,n))
		section("stock",goods,250,402,8,0)
	else:
		var total=g.RELIC_LIMIT if relics else g.capacity()
		var used=s.relics.size() if relics else g.occupied()
		var top="已装备" if relics else "随身药水" if base else "随身物品"
		v.tx(top,128,188,209,46,21,v.GOLD)
		v.tx("%d  /  %d"%[used,total],632,188,201,46,19,v.TEAL if used<total else v.GOLD,2)
		v.panel(128,239,704,5,"253b46","253b46",2)
		if used:v.panel(128,239,maxf(3,704.*minf(1.,float(used)/total)),5,"ebbe78" if relics else "69cfbe","6da3a5",2)
		var list=s.relics if relics else g.contents()
		var extra=base
		section("relics" if relics else "potions" if base else "bag",list,265,157 if extra else 397,8,g.RELIC_LIMIT if relics else 0)
		if extra:
			v.ornament(483,427,694)
			v.tx("遗物收藏" if relics else "药水储备",128,442,260,39,19,v.GOLD)
			var stock=s.vault if relics else s.bottles
			v.tx("%d 件"%stock.size(),650,442,182,39,17,v.DIM,2)
			section("vault" if relics else "bottles",stock,492,166,8,0)
	display=Control.new()
	display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(display,915,165,438,515)
	discard=v.button("丢弃",1044,604,176,43,drop,2,16)
	discard.hide()
	if not items.is_empty():inspect(0)
	else:
		native.caption("暂无物品",930,363,403,66,22,v.DIM)
		v.ornament(1134,447,193)
	if s.stage=="loot":v.button("返回奖励",612,704,216,43,v.go.bind(""),1,17)
	elif not base:v.button("返回战斗" if s.stage=="battle" else "继续探索",612,704,216,43,v.go.bind(""),1,17)
	else:
		var hint="悬停查看物资用途" if stores else "点击遗物装备或卸下" if relics else "点击药水放入储备或随身携带"
		native.caption(hint,173,702,552,43,16,v.DIM)

func section(zone,list,y,height,columns,minimum):
	var count=maxi(list.size(),minimum)
	if not count:
		native.caption("暂无物品",233,y+31,486,42,17,v.DIM)
		return
	var saved=v.begin_scroll(zone,117,y,743,height,ceili(count/float(columns))*86+7)
	for j in count:
		var x=11+90*(j%columns)
		var top=5+86*int(j/columns)
		if j>=list.size():
			v.panel(x,top,74,74,"132330","655a49",14)
			native.caption("◇",x,top,74,74,30,"837057")
			continue
		var k=list[j]
		var mat=g.material_id(k)
		var i=items.size()
		items.append({"key":k,"zone":zone,"idx":j})
		var tone="65857f" if mat else "687e94" if g.world.potions.has(k) and g.grade(k)==0 else v.C[g.grade(k)]
		var tile=v.panel(x,top,74,74,"192e3be8",tone,13)
		tile.pivot_offset=Vector2(37,37)
		tiles.append(tile)
		var row=v.book
		v.book=tile
		v.icon(k,10,8,54)
		if mat:
			native.caption(str(g.amount(k)),23,43,51,29,17,v.GOLD)
			if g.amount(k)==0:tile.modulate=Color("aaaab1")
		if g.is_card(k):v.panel(12,65,50,3,tone,tone,1)
		v.book=row
		var hit=native.hit(g.item_title(k),x,top,74,74,interact.bind(i))
		hit.mouse_filter=Control.MOUSE_FILTER_PASS
		hit.mouse_entered.connect(preview.bind(i))
		hit.gui_input.connect(context.bind(i))
		v.Motion.bind(hit,tile,1.08)
	v.book=saved

func preview(i):
	if not pinned and not confirming:inspect(i)

func inspect(i):
	if not is_instance_valid(display) or i<0 or i>=items.size():return
	if active!=i:
		confirming=false
		discard.text="丢弃"
	active=i
	if is_instance_valid(selected):
		selected.hide()
		selected.queue_free()
	var item=items[i]
	var k=item.key
	var mat=g.material_id(k)
	var potion=g.world.potions.has(k)
	var old=v.book
	v.book=tiles[i]
	selected=v.panel(-3,-3,80,80,"ffdf8917","ffe09e",15)
	for child in display.get_children():
		child.hide()
		child.queue_free()
	v.book=display
	var tone=v.TEAL if potion else v.GOLD if mat else v.C[g.grade(k)]
	if g.is_card(k):
		var piece=native.card_face(display,k,g.fee_text(k))
		piece.position=Vector2(219,142)
		piece.scale=Vector2.ONE*.56
		native.caption(g.item_title(k),17,269,404,40,21,tone)
		native.caption(g.label_wear(k),21,323,396,44,17,v.DIM)
	else:
		var halo=GradientTexture2D.new()
		halo.width=256
		halo.height=256
		halo.gradient=Gradient.new()
		halo.gradient.colors=PackedColorArray([Color(tone,.27),Color(tone,0.)])
		halo.fill=GradientTexture2D.FILL_RADIAL
		halo.fill_from=Vector2(.5,.5)
		halo.fill_to=Vector2(.99,.5)
		v.Motion.sprite(display,halo,Vector2(219,160),Vector2(310,310))
		v.ornament(219,46,263)
		v.icon(k,151,84,136)
		native.caption(g.item_title(k),10,249,418,46,23,tone)
		v.ornament(219,307,274)
		var text=g.describe(k)
		if mat:
			var tips={"stone":"升级设施、修复卡牌","herb":"酿制药水、升级药房","ore":"升级各类营地设施","essence":"学习力量、锻造遗物","energy":"学习力量、升级设施","wind":"风系敌人掉落，部分传说与神话卡的学习材料"}
			text=tips.get(mat,g.describe(k))
			text+="\n每格最多 %d 份"%g.world.materials[mat].stack
		v.tx(text,40,327,358,80,18,v.IVORY,1,true)
	var hint=""
	if relics:hint="装备中" if item.zone=="relics" else "收藏中"
	elif item.zone=="bag" and potion:hint="点击使用" if s.stage=="battle" or k.get_slice(":",0)=="blood_potion" else "战斗中使用"
	elif item.zone=="bag" and g.is_card(k) and s.stage=="map":hint="点击加入牌组"
	if hint:native.caption(hint,42,395,356,34,15,v.DIM)
	v.book=old
	discard.visible=item.zone in ["bag","potions"] and "@" not in k
	discard.tooltip_text="返还 1 药草" if base else "放回奖励列表" if s.stage=="loot" else "丢弃整叠" if mat else "丢弃"

func context(event,i):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		pinned=not pinned or i!=active
		inspect(i)

func interact(i):
	var lock=not pinned or i!=active
	inspect(i)
	var item=items[i]
	if base and not stores:
		v.act({"relics":"stow","vault":"wear","potions":"bottle_out","bottles":"bottle_in"}[item.zone],item.idx)
		return
	if item.zone=="bag":
		if g.world.potions.has(item.key) and (s.stage=="battle" or item.key.get_slice(":",0)=="blood_potion"):
			v.act("use",item.idx)
			return
		if s.stage=="map" and g.is_card(item.key):
			v.act("field_add",item.idx)
			return
	pinned=lock

func drop():
	if active<0 or active>=items.size() or not discard.visible:return
	if s.stage!="loot" and not confirming:
		confirming=true
		discard.text="确认丢弃"
		return
	v.act("unbrew" if base else "unpack" if s.stage=="loot" else "drop",items[active].idx)
