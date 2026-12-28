extends RefCounted
const P=preload("res://SpireFrontier/demo/pael.gd")
const EFFECTS={"pael_gore":"战斗开始时获得活力","pael_hide":"战斗开始时获得格挡","pael_heart":"战斗胜利后恢复生命"}

static func art(v,key,x,y,size):
	v.image("res://SpireFrontier/demo/art/harvest/"+key+".tres",x,y,size,size)

static func camp(v):
	var s=v.s
	var current=P.id(s)
	var points=P.points(s)
	var grade=P.grade(s)
	var home=s.stage=="camp" and v.resident==P.OWNER
	v.tx("血肉寄养",553,190,239,42,23,v.GOLD)
	v.tx("普通远征中占 1 格背包，塔顶战斗不携带",904,190,421,42,17,v.DIM,2)
	v.tx("战胜普通敌人、精英、首领，幼体分别获得 1、2、3 点进化值。\n安全撤离会保留进度，远征失败会失去幼体。",554,236,773,53,17,v.IVORY,0,true)
	var i=0
	for key in P.NAMES:
		var selected=key==current
		var item=P.RELICS[key]
		var x=547+i*263
		v.panel(x,301,252,260,"193640" if selected else "0d1e2b","eac477" if selected else "426374",12)
		art(v,key,x+10,310,70)
		v.tx(item[0],x+87,312,155,31,19,v.GOLD)
		v.tx(EFFECTS[key],x+87,343,160,33,15,v.TEAL)
		v.ornament(x+126,385,209)
		for rank in P.THRESHOLDS.size():
			var y=393+rank*27
			v.tx("%d 点"%P.THRESHOLDS[rank],x+18,y,66,27,16,v.IVORY)
			v.tx(v.g.TIERS[rank],x+91,y,66,27,16,v.C[rank])
			v.tx("+%d"%item[2][rank],x+154,y,77,27,17,v.GOLD if selected and grade==rank else v.IVORY,2)
		var title="选择「%s」"%P.NAMES[key]
		if selected:title="正在寄养" if points>0 or not home else "交还幼体"
		var btn=v.button(title,x+22,511,208,38,v.act.bind("pael_choose","" if selected else key),3 if selected else 1,17)
		btn.name="Choose_"+key
		btn.disabled=not home or points>0
		i+=1
	if not current:
		v.tx("可选 1 个幼体随行。获得进化值后无法更换，达到 10 点后可回营孵化。",553,588,774,80,18,v.TEAL,0,true)
		return
	v.panel(547,578,778,117,"142934","577676",12)
	progress(v,562,590,524,s)
	var text="还需 %d 点进化值才能孵化。"%maxi(0,P.THRESHOLDS[0]-points)
	if grade>=0:
		text="孵化后，「%s」将加入遗物收藏。"%P.RELICS[current][0]
		if grade<3:text+="也可继续培养。"
	v.tx(text,565,643,534,39,16,v.IVORY)
	var caption="回营孵化" if not home else "孵化"+v.g.TIERS[grade]+"遗物" if grade>=0 else "尚未成熟"
	var hatch=v.button(caption,1100,612,205,48,v.act.bind("pael_harvest"),1,18)
	hatch.name="HatchLarva"
	hatch.disabled=not home or not P.can_harvest(s)

static func progress(v,x,y,width,s):
	var grade=P.grade(s)
	var points=P.points(s)
	var next=mini(grade+1,P.THRESHOLDS.size()-1)
	var threshold=P.THRESHOLDS[next]
	var hint="已达到最高品阶" if grade==3 else "下一品阶为"+v.g.TIERS[next]
	v.tx("进化值   %d / %d"%[points,threshold],x,y,223,33,17,v.TEAL).name="PaelProgress"
	v.tx(hint,x+224,y,width-224,33,16,v.GOLD,2)
	v.panel(x,y+39,width,6,"081a24","325764",3)
	if points>0:v.panel(x,y+39,maxf(3,width*minf(1.,float(points)/threshold)),6,"68d2bb","9ce3c7",3)

static func bag(v,x,y,width):
	var s=v.s
	var key=P.id(s)
	var grade=P.grade(s)
	var state="尚未成熟" if grade<0 else "回营可孵化为"+v.g.TIERS[grade]+"遗物"
	v.panel(x,y,width,99,"102934","597577",12).name="PaelBag"
	art(v,key,x+9,y+12,74)
	v.tx("「%s」幼体    ·    占 1 格"%P.NAMES[key],x+89,y+8,243,38,18,v.GOLD)
	v.tx("本次远征  +%d"%P.gained(s),x+331,y+8,168,38,16,v.TEAL)
	v.tx(state,x+488,y+8,width-506,38,16,v.IVORY,2)
	progress(v,x+99,y+39,width-119,s)
