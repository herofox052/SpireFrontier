extends RefCounted

# A physical copy is identified by its container, index and full item key.
# In particular two identical cards can have different seals and wear.
var source=""
var chosen=""
var target=""
var original=""
var erasing=false
var applying=false
var zone="deck"
var selections={}

func pick(v,id):
	if chosen!=id and v.g.world.bonds[chosen].kind!=v.g.world.bonds[id].kind:
		if target.begins_with(zone+"/"):selections[zone]=[target,original]
		target=""
		v.card_scroll.erase("seal_pool")
	chosen=id
	erasing=false
	v.notice=""
	v.render()

func switch_zone(v,next):
	if zone==next:return
	if target:selections[zone]=[target,original]
	zone=next
	select(v,"","")

func select(v,ref,key):
	target=ref
	original=key
	erasing=false
	v.notice=""
	v.render()

func apply(v,erase):
	if target=="" or v.g.copy_at(target)!=original:return
	if erase and not erasing:
		erasing=true
		v.render()
		return
	erasing=false
	# act redraws synchronously. Keep the same physical copy selected after
	# this mutation, but don't silently retarget another card on later refreshes.
	applying=true
	v.act("enchant",target+"/"+("clear" if erase else chosen))
	applying=false

func show(menu):
	var v=menu.v
	var g=v.g
	var person=menu.person
	var rows=g.world.bonds
	var options=rows.keys().filter(func(id):return rows[id].owner==person and rows[id].kind!="charm")
	options.sort_custom(func(a,b):return rows[a].rank<rows[b].rank)
	if source!=person or chosen not in options:
		source=person
		chosen=options[0]
		target=""
		zone="deck"
		selections.clear()
		for area in ["deck","stash"]:v.card_scroll.erase("seal_"+area)
		erasing=false
	if applying:original=g.copy_at(target)
	var spec=rows[chosen]
	for j in options.size():
		var id=options[j]
		var r=rows[id]
		var label=("卡牌" if r.kind=="card" else "遗物")+" · "+r.name
		var b=v.button(label,541+j*201,201,192,47,pick.bind(v,id),1 if chosen==id else 4 if r.kind=="relic" else 0,17)
		b.tooltip_text="声望 %d 级解锁\n"%r.rank+g.Bonds.text(g,id)
		b.name="Inscription_"+id
	v.tx(g.Bonds.text(g,chosen),549,250,782,41,19,v.TEAL,1,true)
	v.ornament(939,295,749)
	if spec.kind=="card":
		cards(menu)
	else:
		relics(menu)

func cards(menu):
	var v=menu.v
	var g=v.g
	var home=v.s.stage=="camp"
	if not home and zone!="deck":
		zone="deck"
		target=""
		erasing=false
	var native=v.Native.new(v)
	var pool=v.s[zone]
	if not target and not pool.is_empty():
		var saved=selections.get(zone,[zone+"/0",pool[0]])
		target=saved[0]
		original=saved[1]
	var live=target!="" and target.get_slice("/",0)==zone and original==g.copy_at(target)
	for i in (2 if home else 1):
		var key=["deck","stash"][i]
		var name="出战牌组" if not i else "卡牌仓库"
		var b=v.button("%s   %d 张"%[name,v.s[key].size()],540+i*155,309,147,37,switch_zone.bind(v,key),3 if zone==key else 0,16)
		b.name="SealZone_"+key
	v.tx("悬停放大   ·   点击选中",842,308,174,38,15,v.DIM,2)
	var root=v.begin_scroll("seal_"+zone,538,354,487,348,ceili(pool.size()/3.)*174)
	var container=v.book
	if pool.is_empty():v.tx("仓库里还没有卡牌" if zone=="stash" else "出战牌组为空",0,125,465,65,20,v.DIM,1)
	for i in pool.size():
		var k=pool[i]
		var ref=zone+"/"+str(i)
		var suffix=zone+"_"+str(i)
		var x=78+(i%3)*155
		var y=76+int(i/3)*174
		var selected=live and target==ref
		if selected:
			v.panel(x-72,y-74,144,170,"80613573","ffce73",13).name="Selected_"+suffix
		var face=native.card_face(container,k,g.fee_text(k))
		face.name="Face_"+suffix
		face.scale=Vector2.ONE*.33
		face.position=Vector2(x,y)
		v.gear_ui.seal_badge(k,x+36,y-70)
		v.tx(g.cname(k),x-72,y+69,144,25,15,v.CARD_COLORS[g.grade(k)],1)
		var hit=native.hit(g.cname(k),x-72,y-74,144,170,select.bind(v,ref,k))
		hit.name="Copy_"+suffix
		hit.mouse_filter=Control.MOUSE_FILTER_PASS
		hit.mouse_entered.connect(magnify.bind(v,hit,k,root))
		v.Motion.bind(hit,face,1.04)
	v.book=root
	v.panel(1034,307,310,396,"091c27ef","84714e",13)
	if not live:
		v.tx("选择一张卡牌",1046,456,286,60,21,v.GOLD,1)
		return
	var slot=int(target.get_slice("/",1))
	var tier=g.grade(original)
	v.tx(("出战" if zone=="deck" else "仓库")+" · 第 %d 张"%(slot+1),1047,312,135,29,16,v.IVORY)
	v.tx(g.label_wear(original),1174,312,156,29,15,v.wear_ink(original),2)
	var preview=native.card_face(root,original,g.fee_text(original))
	preview.name="SealPreview"
	preview.scale=Vector2.ONE*.49
	preview.position=Vector2(1189,445)
	var hover=v.put(Control.new(),1107,342,164,207)
	hover.mouse_default_cursor_shape=Control.CURSOR_HELP
	hover.mouse_entered.connect(magnify.bind(v,hover,original,root))
	if g.Bonds.seal(original):
		v.tx(g.Bonds.note(g,original),1044,550,290,62,16,"e1c6ff",1,true)
		v.tx("解除附魔不返还材料",1044,608,290,32,16,v.RED,1)
	else:
		v.tx(g.TIERS[tier]+" · "+g.cname(original),1044,550,290,31,18,v.CARD_COLORS[tier],1)
		for j in g.Bonds.CARD_COST.size():
			var id=g.Bonds.CARD_COST.keys()[j]
			var mat=g.world.materials[id]
			var count=v.s[mat.stock]
			var need=g.Bonds.CARD_COST[id]
			var x=1046+j*145
			v.material_icon(id,x,592,33)
			v.tx("%s %d/%d"%[mat.name,count,need],x+35,585,112,48,15,v.TEAL if count>=need else v.RED)
	action(menu,1051,644,276)

# Keep the cards, inscription description and selected copy visible while reading.
func magnify(v,hit,key,root):
	if not hit.is_visible_in_tree():return
	var old=v.book
	v.book=root
	var inset=v.panel(86,244,398,464,"091c27ff","93784b",14)
	inset.z_index=30
	v.book=inset
	var card=v.Native.new(v).card_face(inset,key,v.g.fee_text(key))
	card.name="Magnified"
	card.scale=Vector2.ONE*.89
	card.position=Vector2(199,211)
	v.tx(v.g.label_wear(key),14,411,370,41,18,v.wear_ink(key),1)
	v.book=old
	hit.mouse_exited.connect(inset.queue_free,CONNECT_ONE_SHOT)

func relics(menu):
	var v=menu.v
	var g=v.g
	var slots=["relics","vault"] if v.s.stage=="camp" else ["relics"]
	var list=[]
	for container in slots:
		for i in v.s[container].size():
			list.append([container+"/"+str(i),v.s[container][i],"佩戴" if container=="relics" else "藏品"])
	var prev=v.begin_scroll("seal_pool",540,316,404,379,64*list.size())
	for i in list.size():
		var entry=list[i]
		var k=entry[1]
		var selected=target==entry[0] and original==k
		var row=v.button("",3,64*i+3,375,57,select.bind(v,entry[0],k),3 if selected else 0,16)
		row.name="Copy_"+entry[0].replace("/","_")
		row.tooltip_text=g.item_title(k)+"\n"+g.describe(k)
		v.icon(k,12,64*i+9,44)
		var mark=g.Bonds.seal(k)
		v.tx(entry[2]+"  ·  "+g.relic(k)[0],67,64*i+2,302,30,17,v.C[g.grade(k)])
		v.tx(g.TIERS[g.grade(k)]+("     "+g.world.bonds[mark].name if mark else ""),67,64*i+29,303,27,15,v.IVORY if selected else v.DIM)
	v.book=prev
	v.panel(963,316,376,381,"0a1b25ed","415763",14)
	if target=="" or original!=g.copy_at(target) or target.get_slice("/",0) not in slots:
		v.tx("选择一件遗物",977,370,348,58,24,v.GOLD,1)
		v.tx("附魔只对选中的这一件生效。每件只能有一个词条。物品丢失后，附魔也会消失。",997,435,307,155,18,v.IVORY,0,true)
		v.tx("声望 %d 级解锁"%g.world.bonds[chosen].rank,977,600,348,47,18,v.TEAL,1)
		return
	v.tx(g.item_title(original),972,346,358,51,19,v.C[g.grade(original)],1,true)
	v.icon(original,1106,401,90)
	if g.Bonds.seal(original):
		v.tx(g.Bonds.note(g,original),990,496,322,78,17,v.IVORY,1,true)
		v.tx("解除附魔不返还材料",975,574,352,36,16,v.RED,1)
	else:
		var costs=g.Bonds.RELIC_COST
		var stocked=costs.keys().all(func(id):return v.s[g.world.materials[id].stock]>=costs[id])
		v.tx("所需材料",978,502,346,38,18,v.GOLD,1)
		v.tx(menu.materials(costs),976,543,350,58,16,v.TEAL if stocked else v.RED,1,true)
	action(menu,1001,624,298)

func action(menu,x,y,w):
	var v=menu.v
	var g=v.g
	var spec=g.world.bonds[chosen]
	var home=v.s.stage=="camp"
	if g.Bonds.seal(original):
		var remove=v.button("确认解除" if erasing else "解除附魔",x,y,w,46,apply.bind(v,true),2,18)
		remove.name="RemoveSeal"
		remove.disabled=not home
		return
	var costs=g.Bonds.CARD_COST if spec.kind=="card" else g.Bonds.RELIC_COST
	var can=g.Bonds.allowed(g,chosen)
	var stocked=costs.keys().all(func(id):return v.s[g.world.materials[id].stock]>=costs[id])
	var label="回营后可附魔" if not home else "声望 %d 级解锁"%spec.rank if not can else "材料不足" if not stocked else "附魔 · "+spec.name
	var button=v.button(label,x,y,w,46,apply.bind(v,false),1,18)
	button.name="ApplySeal"
	button.tooltip_text=menu.cost_tip(costs)
	button.disabled=not home or not can or not stocked
