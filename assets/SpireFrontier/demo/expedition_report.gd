extends RefCounted
# Freeze only presentation data. Settlement, XP and inventory transfers remain
# owned by Expedition.finish, even if the player reloads or reopens the report.
static func snapshot(g,won):
	var s=g.s
	var data={"won":won,"area":g.region().title,"sites":maxi(0,s.visited.size()-1),
		"fights":s.cleared,"bosses":s.bosses,"xp":0,"loot":{},"safe":{},"notes":[]}
	var brought={}
	for k in s.get("brought",[])+s.get("departure_potions",[]):
		var id=g.relic_base(k) if g.is_relic(k) else k
		brought[id]=brought.get(id,0)+1
	# Departure cards keep their slot token across repairs, upgrades and swaps.
	# Relic counters and charges aren't different species of loot.
	if won:
		for k in s.relics+s.deck+s.bag:
			if "@" not in k:collect(g,data.loot,k,brought)
	for k in s.safe:collect(g,data.safe,k,{})
	if won and s.rescued:data.notes.append("新居民加入营地    "+"、".join(s.rescued))
	return data

static func collect(g,items,key,brought):
	var mat=g.material_id(key)
	var k=key
	if mat:k="mat/"+mat+"/1"
	elif g.is_card(key):
		k=g.simple(key)+("+" if key.ends_with("+") else "")
	elif g.is_relic(key):k=g.relic_base(key)
	if brought.get(k,0)>0:
		brought[k]-=1
		return
	items[k]=items.get(k,0)+(g.amount(key) if mat else 1)

static func draw(v):
	var g=v.g
	var s=g.s
	var data=s.get("settlement",{})
	var ok=data.get("won",false)
	var tone=v.TEAL if ok else v.RED
	v.panel(118,88,1204,666,"091925f9","ae9262",18)
	v.panel(126,96,1188,650,"102533f7","3d545c",14)
	v.tx("远征结算" if not data else "安全撤离" if ok else "远征失利",171,118,245,55,32,v.GOLD if not data else tone)
	if not data:
		# Legacy reports and the ninth door already have their own narrative.
		var text=s.report.strip_edges()
		var height=ceili(v.font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,985,22).y)+48
		var old=v.begin_scroll("ReportStory",198,207,1044,392,maxi(392,height))
		v.tx(text,18,0,985,maxi(392,height),22,v.IVORY,1,true)
		v.book=old
	else:
		v.tx(data.area,369,126,299,45,22,v.IVORY)
		if ok:v.tx("获得 %d 点经验"%data.xp,857,118,409,55,25,v.GOLD,2)
		else:v.tx("营地仓库和藏品库未受影响",846,124,420,44,19,v.DIM,2)
		v.ornament(720,185,1103)
		for i in 3:
			var x=168+i*373
			v.panel(x,205,358,60,"0a1b28","324d57",9)
			v.tx(["探索地点","完成战斗","击败首领"][i],x+18,213,174,44,18,v.DIM)
			v.tx(str([data.sites,data.fights,data.bosses][i]),x+195,210,142,48,24,v.IVORY,2)
		var old=v.begin_scroll("ReportGoods",167,283,1115,357,357)
		var y=0
		if not ok:y=note(v,y,"归火保留了 %d 张卡牌。你失去了 %d 张卡牌、%d 件遗物及安全箱外的其他物资。"%[data.saved,data.lost,data.gear],v.RED)
		if data.loot:y=section(v,"本次收获",data.loot,y)
		if data.safe:y=section(v,"安全箱带回",data.safe,y)
		if not data.loot and not data.safe:y=note(v,y,"本次没有带回新物品。",v.DIM)
		for phrase in data.notes:y=note(v,y,phrase,v.TEAL)
		v.book.custom_minimum_size.y=maxi(357,y+5)
		v.book=old
	v.ornament(720,658,1103)
	v.button("回到月栖营地",574,677,292,50,v.act.bind("camp"),1,20).name="ReturnFromExpedition"

static func note(v,y,text,color):
	var h=maxi(42,ceili(v.font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,1033,18).y)+18)
	v.tx(text,16,y,1033,h,18,color,0,true)
	return y+h+6

static func section(v,title,items,y):
	v.tx(title,1,y,420,40,21,v.GOLD)
	y+=46
	var g=v.g
	var ordered=[[],[],[],[],[]]
	for k in items:
		if g.material_id(k) in g.world.materials:ordered[0].append(k)
		elif g.is_plan(k):ordered[4].append(k)
		elif k in g.world.potions:ordered[1].append(k)
		elif g.is_relic(k) and k.get_slice(":",0) in g.world.relics:ordered[2].append(k)
		elif g.is_card(k):ordered[3].append(k)
	var i=0
	for kind in ordered.size():
		for k in ordered[kind]:
			var x=(i%3)*365+2
			var top=y+int(i/3)*78
			var tag=["材料","药水","遗物","卡牌","蓝图"][kind]
			var name=""
			var color=v.DIM
			match kind:
				0:name=g.world.materials[g.material_id(k)].name
				1:name=g.world.potions[k][0]
				2:name=g.relic(k)[0]
				3:name=g.cname(k)
				4:
					name=g.plan_name(k)
					tag="药水蓝图" if k.begins_with("plan/potion/") else "遗物蓝图"
					color=v.TEAL
			if kind in [1,2,3]:
				color=v.item_tone(k)
				tag=g.TIERS[g.grade(k)]+" · "+tag
			v.panel(x,top,353,74,"152f3e","35525e",9)
			v.panel(x+10,top+9,56,56,"0b202e","476170",8)
			v.icon(k,x+14,top+13,48,true)
			v.tx(tag,x+79,top+6,186,25,15,color)
			var size=18 if name.length()<=10 else 15
			v.tx(name,x+79,top+29,200,39,size,v.IVORY,0,true)
			v.tx("×%d"%items[k],x+276,top+12,62,50,21,v.GOLD,2).name="Count_"+str(i)
			var hit=Control.new()
			hit.mouse_filter=Control.MOUSE_FILTER_PASS
			hit.tooltip_text=name+" ×"+str(items[k]) + ("\n"+g.describe(k) if kind in [1,2,3] else "")
			v.put(hit,x,top,353,74)
			i+=1
	return y+ceili(i/3.)*78+8
