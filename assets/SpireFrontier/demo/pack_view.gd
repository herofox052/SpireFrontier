extends RefCounted

# Inventory order is the engine's potion order. Keep visible row indices
# aligned with that order, including several copies of the same card.
const PER=5
var v
var g
var s

func attach(view):
	v=view
	g=v.g
	s=g.s
	var loot=s.stage=="loot"
	var base=s.stage=="camp"
	var used=g.occupied()
	var capacity=g.capacity()
	v.title("远征收获" if loot else "行囊与装备" if base else "远征背包","药水占 1 容量，卡牌占 2，遗物占 4。材料、出战牌和已装备遗物不占容量。")
	v.image("res://images/relics/bag_of_preparation.png",967,100,62,62)
	v.tx("容量    %d / %d"%[used,capacity],1045,97,325,37,22,v.TEAL if used<capacity else v.GOLD,2)
	v.panel(1044,143,322,13,"07131c","425666",5)
	if used>0:
		var tint="65d5b4" if used<capacity else "e3b266"
		v.panel(1047,146,maxf(5,316*minf(1.,float(used)/capacity)),7,tint,tint,3)
	column(0,s.floor if loot else s.relics,"可拾取" if loot else "已装备遗物")
	column(1,g.contents(),"随身药水" if base else "已携带")
	if loot:
		var amount=0
		for k in s.floor:amount+=g.volume(k)
		v.tx("本次收集    矿石 %d     草药 %d     精华 %d"%s.goods,65,654,580,56,18,v.TEAL)
		if s.floor.size()>1:
			var all_items=v.button("全部收下",787,654,226,54,v.act.bind("take_all"),3,20)
			all_items.disabled=amount+used>capacity
			all_items.tooltip_text="需要 %d 容量"%amount
		v.button("继续探索" if s.floor.is_empty() else "留下剩余物品并离开",1027,654,351,54,v.act.bind("pass"),1,20)
	else:
		if not base and s.stage=="map":v.button("调整牌组",776,654,233,54,v.go.bind("field_deck"),3,20)
		v.button("返回营地" if base else "返回战斗" if s.stage=="battle" else "继续探索",1027,654,351,54,v.go.bind(""),1,20)

func column(side,items,title):
	var x=53+side*678
	v.panel(x,192,652,440,"0e202df4","57717a" if side else "8a734b",12)
	v.tx(title+"   ·   %d"%items.size(),x+21,200,308,48,22,v.TEAL if side else v.GOLD)
	var last=maxi(0,int((items.size()-1)/PER))
	var page=clampi(v.pack_page if side else v.page,0,last)
	if side:v.pack_page=page
	else:v.page=page
	if last>0:
		v.button("‹",x+440,205,58,37,turn.bind(side,-1),0,24).disabled=page==0
		v.tx("%d / %d"%[page+1,last+1],x+500,203,75,40,16,v.IVORY,1)
		v.button("›",x+576,205,58,37,turn.bind(side,1),0,24).disabled=page==last
	if items.is_empty():
		v.tx("暂时没有携带物品" if side else "已收下全部物品" if s.stage=="loot" else "暂无遗物",x+30,368,592,90,21,v.DIM,1)
	for j in PER:
		var i=page*PER+j
		if i>=items.size():break
		row(side,items[i],i,x+13,253+j*74)

func row(side,k,i,x,y):
	var loot=s.stage=="loot"
	var equipped=not side and not loot
	var potion=g.world.potions.has(k)
	var color=v.TEAL if potion else v.C[g.grade(k)]
	v.panel(x,y,626,68,"183142","274453",8)
	v.icon(k,x+9,y+6,56)
	var name=g.item_title(k)
	if not equipped:name+="    ·    占 %d"%g.volume(k)
	if g.is_card(k):name+="    "+g.label_wear(k)
	var detail=g.describe(k)
	var width=355 if potion and side and s.stage!="camp" else 416 if not equipped else 525
	v.tx(name,x+77,y+4,width,30,17,color)
	v.tx(detail,x+77,y+33,width,29,15,v.IVORY)
	var hover=Control.new()
	hover.tooltip_text=name+"\n"+detail
	v.put(hover,x,y,width+76,68)
	if equipped:return
	if not side:
		var pickup=v.button("拾取" if g.fits(k) else "容量不足",x+492,y+12,121,44,v.act.bind("take",i),3)
		pickup.disabled=not g.fits(k)
		return
	if s.stage=="camp":
		v.button("分解 +1 草药",x+483,y+12,132,44,v.act.bind("unbrew",i),4,16)
		return
	if potion:
		var use=v.button("使用",x+439,y+12,84,44,v.act.bind("use",i),3,16)
		use.disabled=s.stage!="battle" and k!="blood_potion"
		if use.disabled:use.tooltip_text="战斗中可用"
	if "@" in k:
		v.tx("出发牌",x+505,y+10,108,45,16,v.DIM,1)
	elif loot:
		v.button("放下",x+527,y+12,86,44,v.act.bind("unpack",i),4,16)
	else:
		v.button("确认丢弃" if v.focus_item==i else "丢弃",x+527,y+12,86,44,discard.bind(i),2,16)
func discard(i):
	if v.focus_item==i:v.act("drop",i)
	else:
		v.focus_item=i
		v.notice="再次点击会永久丢弃该物品。"
		v.render()
func turn(side,step):
	if side:v.pack_page+=step
	else:v.page+=step
	v.focus_item=-1
	v.render()
