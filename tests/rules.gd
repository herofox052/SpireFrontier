extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
var g=Model.new()
var failures=0
func check(ok,msg):
	if not ok:
		printerr("FAIL ",msg)
		failures+=1

func _initialize():
	var csv=FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	var err=g.setup(csv)
	if err!="":
		printerr(err)
		quit(1)
		return
	check(g.cards.size()==701+(15+56)*4+1662,"table size")
	var priced=Model.new()
	var test_lines=csv.replace("\r","").split("\n")
	var columns=test_lines[1].split(",")
	check(columns.size()==43,"price layout")
	columns[41]="0"
	columns[42]="168"
	test_lines[1]=",".join(columns)
	check(priced.setup("\n".join(test_lines))=="","load prices")
	check(priced.buyback_price("Aggression:0")==0 and priced.buyback_price("Aggression:0+")==168,"independent prices")
	columns[41]=""
	test_lines[1]=",".join(columns)
	check(priced.setup("\n".join(test_lines))=="" and priced.buyback_price("Aggression:0")==null,"blank differs from zero")
	for t in 4:
		var key="Aggression:"+str(t)
		var cost=[3,2,1,1][t]
		var returned=2 if t==3 else 1
		check(g.val(key)[0]==cost and g.val(key+"+")[14]==returned,"aggression tiers")
		check(g.tags(key)=="无" and g.tags(key+"+")=="固有","innate only on upgrade")
		g.fresh()
		g.launch()
		g.s.deck=[key+"+","DefendSilent:0","DefendSilent:0","DefendSilent:0","DefendSilent:0","DefendSilent:0"]
		g.fight("kin_priest","boss")
		var actor=g.my()
		check(g.card(actor.hand[0]).id=="Aggression","innate start")
		actor.trash=[g.make(actor,"DefendSilent:0"),g.make(actor,"PommelStrike:1")]
		if returned==2:actor.trash.append(g.make(actor,"PommelStrike:1"))
		check(g.act("play",0) and actor.str==0 and actor.energy==3-cost and actor.block==6,"pay exact cost")
		check(g.act("end") and actor.str==0 and actor.hand[0].begins_with("PommelStrike:1") and actor.hand[0].ends_with("+"),"retrieve before draw")
		check(actor.trash.all(func(o):return not o.begins_with("PommelStrike")),"no duplication")
		check(actor.hand.filter(func(o):return o.ends_with("+")).size()==returned,"only attack upgraded")
	g.fresh()
	check(g.val("PommelStrike:3+")[1]==23 and g.val("PommelStrike:3+")[4]==4,"pommel")
	check(g.choices("lantern")==[0,1,2,3],"lantern smelting tiers")
	check(g.act("launch") and not g.act("move","13"),"adjacency")
	check(g.act("move",2) and g.act("search_cache") and g.act("take",0) and g.act("pass"),"loot")
	check(g.act("move",5) and not g.act("recruit") and g.s.stage=="map","no rescue")
	check(g.act("move",2) and g.s.stage=="map","no respawn")
	check(g.act("move",0) and g.act("exit") and g.s.crew.size()==1,"evac")
	check(g.act("camp") and not g.act("bench",1),"expensive bench")
	g.s.metal=50
	g.s.ore=20
	g.s.dust=20
	check(g.act("bench",1) and g.act("upgrade",6),"bench")
	check(g.act("launch") and g.act("abandon") and g.s.bag.is_empty(),"death")
	g.fresh()
	g.s.deck.append("PommelStrike:3")
	g.s.deck.append("PommelStrike:3")
	check(not g.act("launch"),"rarity cap")
	g.fresh()
	var g2=Model.new()
	g2.setup(csv)
	g.pair(g2)
	g2.pair(g)
	check(g.act("launch") and g2.act("launch"),"duo start")
	check(g.act("move",1) and g2.act("move",2) and g2.act("search_cache") and g2.s.stage=="loot" and g.s.stage=="battle","split paths")
	check(g.act("end") and g.s.enemy.turn==2,"solo pace")
	g2.act("pass")
	g2.act("move",0)
	g2.act("move",1)
	check(g.together() and g.s.enemy==g2.s.enemy,"join in progress")
	check(g.act("end") and g.s.enemy.turn==2 and g2.act("end") and g.s.enemy.turn==3,"shared enemy step")
	var old=JSON.stringify(g.s)
	g.s.enemy.hp=1
	g.act("use",1)
	check(g.s.stage=="loot" and g2.s.stage=="loot","dual loot")
	g.act("pass")
	g.act("move",0)
	check(g.act("exit") and g2.s.stage=="loot","solo evac")
	g.depart()
	check(g.restore(old) and g.s.enemy.turn==3,"checkpoint")
	var tested=0
	g.fresh()
	g.launch()
	for key in g.cards:
		for extra in ["","+"]:
			g.s.party[0].hp=60
			g.fight("kin_priest","boss")
			var h=g.s.party[0]
			h.hand.push_front(key+extra)
			h.energy=12
			if g.card(key).id=="Midnight":
				var base_cost=g.val(key+extra)[0]
				check(base_cost==[16,14,12,10][g.grade(key)],"midnight tier")
				h.energy=3
				check(not g.act("play",0) and g.reason=="能量不足" and h.energy==3,"midnight insufficient")
				g.s.enemy.burn=base_cost-3
				check(g.cost(h,key+extra)==3,"midnight exhaust discount")
			h.draw=[]
			var result=g.act("play",0)
			check(result or g.reason=="需要同伴在同一场战斗",key+extra)
			for j in 12:
				if g.s.stage!="battle" or h.choices.is_empty():break
				g.act("choose",0)
			if g.s.stage=="battle":g.act("end")
			tested+=1
	print("RULES_DONE ",tested," plays; failures=",failures)
	quit(int(failures>0))
