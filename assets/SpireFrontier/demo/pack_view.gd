extends RefCounted
const PaelUI=preload("res://SpireFrontier/demo/pael_ui.gd")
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
var drop_label="丢弃"
var drop_hint=""
var display

func attach(view):
	v=view
	g=v.g
	s=v.s
	native=Native.new(v)
	base=s.stage=="camp"
	relics=v.tab=="relics"
	stores=v.tab=="stores"
	var tabs=["bag","deck" if base else "field_deck" if s.stage in ["map","loot"] else "pile_deck","relics","stores"]
	native.caption("远征行囊" if not base else "出发整备",83,76,187,60,26,v.GOLD)
	for j in tabs.size():
		var key=tabs[j]
		v.button(["背包","牌组" if base else "牌组与耐久","遗物","营地物资" if base else "材料对照"][j],307+j*155,84,147,44,v.go.bind(key),1 if key==v.tab else 0,17)
	v.button("材料图鉴",927,84,147,44,v.open_codex,4,17).name="PackCodex"
	v.keepsakes.shortcut(1082,84,117,44)
	if s.stage in ["map","loot"] and g.Chronicle.box_size(s)>0:
		v.button("安全箱  %d / %d"%[s.safe.size(),g.Chronicle.box_size(s)],1207,84,146,44,v.go.bind("locker"),3,17)
	if stores and not base:
		materials()
		return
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
		var total=g.relic_limit() if relics else g.potion_limit() if base else g.capacity()
		var used=s.relics.size() if relics else g.occupied()
		var top="已装备" if relics else "随身药水" if base else "随身物品"
		v.tx(top,128,188,209,46,21,v.GOLD)
		if relics:
			var gift=g.Chronicle.tide_key(s.bless) if base and s.bless else s.get("loan","")
			if gift:
				v.panel(287,188,350,42,"302540","9975af",10).name="BlessingSlot"
				v.icon(gift,302,196,26)
				v.tx("额外赐福   ·   "+g.item_title(gift),347,188,281,42,16,"edceff")
				var tip=Control.new()
				tip.tooltip_text=g.describe(gift)
				v.put(tip,287,188,350,42)
		else:
			var progress=v.tx(("背包  " if base else "")+g.capacity_progress(),321,188,318,46,16,v.DIM,1)
			progress.mouse_filter=Control.MOUSE_FILTER_PASS
			progress.tooltip_text="初始 24 格，每 %d 级增加 %d 格，至 %d 级。\n储君回营增加 6 格。巡林人声望每 5 级增加 1 格，28 级再加 1 格。\n常驻上限 %d 格。出发时佩戴的药水腰带可在远征中额外扩容。"%[g.BAG_INTERVAL,g.BAG_GROWTH,g.BAG_LEVEL_CAP,g.BAG_LIMIT]
		v.tx("不限   ·   %d 件"%used if total<0 else "%d  /  %d"%[used,total],632,188,201,46,19,v.TEAL if total<0 or used<total else v.GOLD,2)
		v.panel(128,239,704,5,"253b46","253b46",2)
		if used and total>0:v.panel(128,239,maxf(3,704.*minf(1.,float(used)/total)),5,"ebbe78" if relics else "69cfbe","6da3a5",2)
		var list=s.relics if relics else g.contents()
		var extra=base or relics
		if not extra and g.Pael.slots(s):
			PaelUI.bag(v,128,255,704)
			section("bag",list,364,298,8,0)
		else:
			section("relics" if relics else "potions" if base else "bag",list,252 if relics else 265,172 if relics else 157 if extra else 397,5 if relics else 8,total if relics and base else 0)
		if extra:
			v.ornament(483,427,694)
			v.tx(("遗物收藏" if base else "背包遗物") if relics else "药水储备",128,442,260,39,19,v.GOLD)
			if base and relics:
				var caps=[]
				for t in [2,3]:
					caps.append("%s遗物 %d/%d 件"%[g.TIERS[t],g.worn_count(t),g.Growth.relics(s.lv,t)])
				v.tx("    ".join(caps),322,442,403,39,16,v.TEAL,1)
			var stock=s.bag.filter(g.is_relic) if not base else s.vault if relics else s.bottles
			v.tx(("%d 件" if relics else "%d 瓶")%stock.size(),650,442,182,39,17,v.DIM,2)
			section("spares" if not base else "vault" if relics else "bottles",stock,492,166,8,0)
	display=Control.new()
	display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(display,915,165,438,515)
	if s.stage=="loot":
		if g.at_cache() and v.net.running:
			drop_label="放回共享列表"
			drop_hint="放回后，同一搜刮点的队友也能拿取。"
		else:
			drop_label="放回搜刮点" if g.at_cache() else "放回奖励列表"
			drop_hint=drop_label
	discard=v.button(drop_label,1044,604,176,43,drop,3 if s.stage=="loot" else 2,16)
	discard.hide()
	if not items.is_empty():inspect(0)
	else:
		native.caption("暂无物品",930,363,403,66,22,v.DIM)
		v.ornament(1134,447,193)
	if s.stage=="loot":v.button("返回搜刮" if g.at_cache() else "返回奖励",612,704,216,43,v.go.bind(""),1,17)
	elif not base:v.button("返回战斗" if s.stage=="battle" else "继续探索",612,704,216,43,v.go.bind(""),1,17)
	else:
		var hint="悬停查看物资用途" if stores else "点击装备或卸下   ·   右键查看详情" if v.inspect_relic.is_valid() and relics else "点击装备或卸下   ·   右键固定升阶预览" if relics else "点击药水放入储备或随身携带"
		native.caption(hint,173,702,552,43,16,v.DIM)

func section(zone,list,y,height,columns,minimum):
	var count=maxi(list.size(),minimum)
	if not count:
		native.caption("暂无物品",233,y+31,486,42,17,v.DIM)
		return
	var wide=columns==5
	var saved=v.begin_scroll(zone,117,y,743,height,ceili(count/float(columns))*(82 if wide else 86)+7)
	for j in count:
		var x=35+143*(j%columns) if wide else 11+90*(j%columns)
		var top=5+(82 if wide else 86)*int(j/columns)
		if j>=list.size():
			v.panel(x,top,74,74,"132330","655a49",14)
			native.caption("◇",x,top,74,74,30,"837057")
			continue
		var k=list[j]
		var mat=g.material_id(k)
		if zone=="stock" and mat and not g.knows_material(mat):
			v.panel(x,top,74,74,"101d29","384957",13)
			native.caption("?",x,top,74,74,31,"8198a7")
			continue
		var i=items.size()
		var idx=j
		if zone=="spares":
			var which=j
			for b in s.bag.size():
				if not g.is_relic(s.bag[b]):continue
				if which==0:
					idx=b
					break
				which-=1
		items.append({"key":k,"zone":zone,"idx":idx})
		var tone="65857f" if mat else "687e94" if g.world.potions.has(k) and g.grade(k)==0 else v.item_tone(k)
		var tile=v.panel(x,top,74,74,"192e3be8",tone,13)
		tile.pivot_offset=Vector2(37,37)
		tiles.append(tile)
		var row=v.book
		v.book=tile
		v.icon(k,10,8,54)
		v.gear_ui.seal_badge(k,54,0)
		if g.rechargeable(k):v.gear_ui.flame(37,63,i,g.charges(k),true)
		if mat:
			native.caption(str(g.amount(k)),23,43,51,29,17,v.GOLD)
			if g.amount(k)==0:tile.modulate=Color("aaaab1")
		if g.is_card(k):
			var left=g.uses(k)
			var ink=v.wear_ink(k)
			v.panel(6,49,62,22,"0e1e2af9","2c3c45",6)
			native.caption("无限" if left<0 else "%d/%d"%[left,g.durability(k)],6,48,62,23,14,ink,2)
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
		discard.text=drop_label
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
	var tone=v.TEAL if potion else v.GOLD if mat else v.item_tone(k)
	var seal=g.Bonds.note(g,k)
	if g.is_card(k):
		var piece=native.card_face(display,k,g.fee_text(k))
		var shift=45 if seal else 0
		piece.position=Vector2(219,142-shift*.5)
		piece.scale=Vector2.ONE*(.49 if seal else .56)
		native.caption(g.item_title(k),17,269-shift,404,40,21,tone)
		native.caption(g.label_wear(k),21,312-shift,396,44,19,v.wear_ink(k))
		v.wear_bar(k,99,366-shift,240)
		if seal:v.tx(seal,22,330,394,65,16,"e2baff",1,true)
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
		var shift=69 if seal else 0
		var sz=109 if seal else 136
		v.icon(k,219-sz*.5,53 if seal else 84,sz)
		if g.rechargeable(k):
			v.gear_ui.flame(219,232-shift,0,g.charges(k))
			native.caption(g.charge_label(k),11,304-shift,416,35,16,v.TEAL)
		native.caption(g.item_title(k),10,249-shift,418,46,23,tone)
		if not g.rechargeable(k):v.ornament(219,307-shift,274)
		var text=g.base_description(k)
		if g.is_relic(k) and not mat:
			var copies=s.relics.filter(func(key):return key.get_slice(":",0)==k.get_slice(":",0))
			if copies.size()>1 and not g.active_item(k) and k.get_slice(":",0) not in g.Chronicle.TIDES:
				var combined=0
				for key in copies:combined+=g.relic_power(key)
				text+="\n已装备 %d 件   ·   合计 +%d"%[copies.size(),combined]
		if mat:
			var tips={"stone":"升级设施、修复卡牌","herb":"酿制药水、升级药房","water":"修复卡牌、酿制药水","ore":"打造遗物、炼金升阶、升级营地设施","essence":"学习力量、锻造遗物","energy":"学习力量、升级设施，也可在炼金釜转化获得","wind":"风系敌人掉落，部分传说与神话卡的学习材料"}
			text=tips.get(mat,g.describe(k))
			text+="\n每格最多 %d 份"%g.world.materials[mat].stack
		var top=(337 if g.rechargeable(k) else 317)-shift
		var detail=v.tx(text,23,top,392,397-top-shift,15 if text.length()>42 else 17,v.IVORY,1,true)
		detail.tooltip_text=text+("\n"+seal if seal else "")
		detail.mouse_filter=Control.MOUSE_FILTER_PASS
		if seal:v.tx(seal,22,330,394,65,16,"e2baff",1,true)
	var hint=""
	if relics and base:
		var next=g.next_relic(k)
		if next:
			if g.world.craft.relic.has(k.get_slice(":",0)):
				v.button("炼金升阶",24,448,192,44,v.open_cauldron.bind(item.zone+"/"+str(item.idx)),1,16)
				v.button("同名熔铸",225,448,192,44,v.gear_ui.open.bind(k),0,16)
			else:v.button("前往熔铸",112,452,214,39,v.gear_ui.open.bind(k),1,16)
		else:hint="已达最高品质"
	elif relics and s.stage in ["map","loot"]:
		hint="点击卸入背包" if item.zone=="relics" else "点击装备"
	elif item.zone=="bag" and g.is_relic(k):hint="点击装备" if s.stage in ["map","loot"] else "战斗结束后可装备"
	elif item.zone=="bag" and potion:hint="点击使用" if s.stage=="battle" or k.get_slice(":",0)=="blood_potion" else "战斗中使用"
	elif item.zone=="bag" and g.is_card(k) and s.stage in ["map","loot"]:hint="点击加入牌组"
	if mat and stores:
		v.button("查看来源与用途",107,449,224,43,v.open_codex.bind(mat),4,17)
	if hint:native.caption(hint,42,400,356,34,15,v.DIM)
	v.book=old
	discard.visible=item.zone in ["bag","potions"] and not g.protected_item(k)
	discard.tooltip_text="返还 1 药草" if base else drop_hint if drop_hint else "丢弃整叠" if mat else "丢弃"

func context(event,i):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		pinned=not pinned or i!=active
		inspect(i)
		if g.is_relic(items[i].key) and v.inspect_relic.is_valid():
			var lot=items.filter(func(item):return g.is_relic(item.key))
			v.gear_ui.inspect_slot(lot.find(items[i]),lot.map(func(item):return item.key))
			v.get_viewport().set_input_as_handled()

func interact(i):
	var lock=not pinned or i!=active
	inspect(i)
	var item=items[i]
	if base and not stores:
		v.act({"relics":"stow","vault":"wear","potions":"bottle_out","bottles":"bottle_in"}[item.zone],item.idx)
		return
	if not base and s.stage in ["map","loot"] and g.is_relic(item.key):
		v.act("field_stow" if item.zone=="relics" else "field_wear",item.idx)
		return
	if item.zone=="bag":
		if g.world.potions.has(item.key) and (s.stage=="battle" or item.key.get_slice(":",0)=="blood_potion"):
			v.act("use",item.idx)
			return
		if s.stage in ["map","loot"] and g.is_card(item.key):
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

func materials():
	v.panel(81,155,1278,533,"0c1c29ee","827354",17)
	var ids=g.world.materials.keys()
	var stock_order=ids.duplicate()
	ids.sort_custom(func(a,b):return g.carried(a)>g.carried(b) if g.carried(a)!=g.carried(b) else stock_order.find(a)<stock_order.find(b))
	for j in 2:
		var x=115+j*624
		v.tx("材料",x+24,166,220,46,19,v.IVORY)
		v.tx("营地库存",x+290,166,132,46,17,v.GOLD,1)
		v.tx("随身",x+431,166,115,46,17,v.TEAL,1)
	var root=v.begin_scroll("materials",103,216,1239,446,ceili(ids.size()/2.)*58+5)
	for i in ids.size():
		var id=ids[i]
		var mat=g.world.materials[id]
		var x=9+i%2*624
		var y=2+int(i/2)*58
		var n=g.carried(id)
		v.panel(x,y,576,53,"193b42" if n else "142935","366564" if n else "253e49",8)
		if not n and not g.knows_material(id):
			v.tx("?",x+13,y+2,42,48,24,v.DIM,1)
			v.tx("未发现",x+68,y+2,220,48,17,v.DIM)
			continue
		v.material_icon(id,x+13,y+5,42)
		v.tx(mat.name,x+68,y+2,220,48,17,v.IVORY)
		v.tx(str(s[mat.stock]),x+293,y+2,132,48,18,v.GOLD,1)
		v.tx(str(n),x+434,y+2,115,48,18,v.TEAL if n else v.DIM,1)
		var select=native.hit(mat.name,x,y,576,53,v.open_codex.bind(id),"查看来源与用途")
		select.mouse_filter=Control.MOUSE_FILTER_PASS
	v.book=root
	v.button(("返回搜刮" if g.at_cache() else "返回奖励") if s.stage=="loot" else "返回战斗" if s.stage=="battle" else "继续探索",617,706,206,43,v.go.bind(""),1,17)
