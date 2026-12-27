extends RefCounted

# The inventory row is selected by container and slot, not by name. Include
# its full key so that a refresh cannot accidentally target a different copy.
var source=""
var chosen=""
var target=""
var original=""
var erasing=false

func pick(v,id):
	if chosen!=id and v.g.world.bonds[chosen].kind!=v.g.world.bonds[id].kind:
		target=""
		v.card_scroll.erase("seal_pool")
	chosen=id
	erasing=false
	v.notice=""
	v.render()

func select(v,ref,key):
	target=ref
	original=key
	erasing=false
	v.notice=""
	v.render()

func apply(v,erase):
	if erase and not erasing:
		erasing=true
		v.render()
		return
	if v.g.copy_at(target)!=original:return
	erasing=false
	v.act("enchant",target+"/"+("clear" if erase else chosen))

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
		erasing=false
	var spec=rows[chosen]
	var card=spec.kind=="card"
	var home=v.s.stage=="camp"
	for j in options.size():
		var id=options[j]
		var r=rows[id]
		var label=("卡牌" if r.kind=="card" else "遗物")+" · "+r.name
		var b=v.button(label,541+j*201,201,192,47,pick.bind(v,id),1 if chosen==id else 4 if r.kind=="relic" else 0,17)
		b.tooltip_text="声望 %d 级解锁\n"%r.rank+g.Bonds.text(g,id)
		b.name="Inscription_"+id
	v.tx(g.Bonds.text(g,chosen),549,254,782,56,19,v.TEAL,1,true)
	v.ornament(939,317,749)
	var slots=["deck","stash"] if card else ["relics","vault"]
	var labels=["出战","仓库"] if card else ["佩戴","藏品"]
	var list=[]
	for j in slots.size():
		var container=slots[j]
		if not home and j:continue
		for i in v.s[container].size():
			list.append([container+"/"+str(i),v.s[container][i],labels[j]])
	var prev=v.begin_scroll("seal_pool",540,338,404,356,64*list.size())
	for i in list.size():
		var entry=list[i]
		var k=entry[1]
		var selected=target==entry[0] and original==k
		var row=v.button("",3,64*i+3,375,57,select.bind(v,entry[0],k),3 if selected else 0,16)
		row.name="Copy_"+entry[0].replace("/","_")
		row.tooltip_text=g.item_title(k)+"\n"+g.describe(k)
		v.icon(k,12,64*i+9,44)
		var mark=g.Bonds.seal(k)
		var title=g.cname(k) if card else g.relic(k)[0]
		v.tx(entry[2]+"  ·  "+title,67,64*i+2,302,30,17,v.C[g.grade(k)])
		var sub=g.label_wear(k) if card else g.TIERS[g.grade(k)]
		v.tx(sub+("     "+rows[mark].name if mark else ""),67,64*i+29,303,27,15,v.IVORY if selected else v.DIM)
	v.book=prev
	v.panel(963,337,376,360,"0a1b25ed","415763",14)
	var live=target!="" and original==g.copy_at(target) and target.get_slice("/",0) in slots
	if not live:
		v.tx("选择一张卡牌" if card else "选择一件遗物",977,370,348,58,24,v.GOLD,1)
		v.tx("附魔只对选中的这一件生效。每件只能有一个词条。物品丢失后，附魔也会消失。",997,435,307,155,18,v.IVORY,0,true)
		v.tx("声望 %d 级解锁"%spec.rank,977,600,348,47,18,v.TEAL,1)
		return
	var existing=g.Bonds.seal(original)
	v.tx(g.item_title(original),972,346,358,51,19,v.C[g.grade(original)],1,true)
	v.icon(original,1106,401,90)
	if existing:
		v.tx(g.Bonds.note(g,original),990,496,322,78,17,v.IVORY,1,true)
		v.tx("解除附魔不返还材料",975,574,352,36,16,v.RED,1)
		v.button("确认解除" if erasing else "解除附魔",1001,624,298,51,apply.bind(v,true),2,18).disabled=not home
		return
	var costs=g.Bonds.CARD_COST if card else g.Bonds.RELIC_COST
	var can=g.Bonds.allowed(g,chosen)
	var stocked=costs.keys().all(func(id):return v.s[g.world.materials[id].stock]>=costs[id])
	v.tx("所需材料",978,502,346,38,18,v.GOLD,1)
	v.tx(menu.materials(costs),976,543,350,58,16,v.TEAL if stocked else v.RED,1,true)
	var label="回营后可附魔" if not home else "声望 %d 级解锁"%spec.rank if not can else "材料不足" if not stocked else "附魔 · "+spec.name
	var action=v.button(label,1001,624,298,51,apply.bind(v,false),1,18)
	action.name="ApplySeal"
	action.tooltip_text=menu.cost_tip(costs)
	action.disabled=not home or not can or not stocked
