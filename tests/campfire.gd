extends SceneTree
const Model=preload("res://SpireFrontier/demo/expedition.gd")
var g=Model.new()
var failures=0
func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	for t in 4:
		g.fresh()
		var key="Backflip:"+str(t)
		var cap=[80,60,35,20][t]
		var price=1+3*t
		check(g.uses(key)==cap and g.repair_cost(key)==price,"wear "+key)
		check(g.valid_card(key+"~"+str(cap)) and not g.valid_card(key+"~"+str(cap+1)),"valid "+key)
		if t!=3:
			var rank=g.promoted(key+"!hearth~"+str(cap-1)+"+")
			check(g.valid_card(rank) and g.uses(rank)==g.durability(rank) and rank.ends_with("+") and g.has_keyword(rank,g.HEARTH),"promoted "+key)
		g.s.stash=[key+"!hearth~0+"]
		g.s.metal=price-1
		check(not g.act("repair",100) and g.s.metal==price-1,"cost "+key)
		g.s.metal+=1
		check(g.act("repair",100) and g.s.metal==0 and g.s.stash==[key+"!hearth+"],"fix "+key)
	g.fresh()
	g.s.deck[0]="PommelStrike:0!hearth~1+"
	g.s.deck[1]="Backflip:1~3"
	g.s.stash=["Backflip:0"]
	check(g.act("camp_swap","0/0") and g.s.deck[0]=="Backflip:0" and g.act("camp_swap","0/0"),"camp exchange")
	check(g.act("launch"),"launch")
	g.my().hp=20
	g.s.bag=["mat/stone/3","FeralBite:3!hearth~0+","mat/stone/6"]
	check(not g.act("fire_repair","deck/0") and g.act("move",4),"campfire only")
	check(g.my().hp==38 and g.fires_left()==2,"healing and charges")
	var old=g.s.duplicate(true)
	check(not g.act("fire_repair","bag/1") and g.s==old,"no charge on failure")
	check(not g.act("fire_repair","deck/5") and not g.act("fire_repair","deck/1/2"),"reject gift and bad ref")
	g.s.bag.append("mat/stone/2")
	var dry=g.s.duplicate(true)
	check(not g.act("fire_repair","bag/1") and g.s==dry,"water missing")
	g.s.bag.append_array(["mat/water/2","mat/water/2"])
	check(g.act("fire_repair","bag/1") and g.s.bag==["mat/stone/1","FeralBite:3!hearth+"] and g.s.metal==6,"split stacks and moved slot")
	g.s.bag.append("mat/water/1")
	check(g.restore(JSON.stringify(g.s)) and g.fires_left()==1,"persist")
	check(g.act("fire_repair","deck/0") and g.s.deck[0]=="PommelStrike:0!hearth@0+" and g.s.departure[0]=="PommelStrike:0!hearth+" and g.carried("stone")==0,"preserve departure")
	g.s.bag.append("mat/stone/10")
	check(not g.act("fire_repair","deck/1") and g.restore(JSON.stringify(g.s)),"no third repair")
	g.s=old
	check(g.act("move",0) and g.act("move",4) and g.my().hp==38 and not g.fires_left(),"no farming")
	g.fresh()
	g.s.stash=["FeralBite:3~21","Backflip:1~2+"]
	check(g.restore(JSON.stringify(g.s)) and g.s.stash==["FeralBite:3~20","Backflip:1~2+"],"wear bounds")
	g.fresh()
	g.s.stash=["FeralBite:3~4","Backflip:1~2+","PommelStrike:2!hearth~10+","Backflip:0~0"]
	g.s.deck[2]="PommelStrike:0~33+"
	check(g.act("launch"),"old departure")
	g.s.erase("wear_version")
	g.s.bag.append("Backflip:1~18")
	check(g.restore(JSON.stringify(g.s)) and g.s.stash==["FeralBite:3~19","Backflip:1~42+","PommelStrike:2!hearth~33+","Backflip:0~0"],"old wear preserves use count")
	check(g.s.deck[2]=="PommelStrike:0~78@2+" and g.s.departure[2]=="PommelStrike:0~78+" and g.s.bag.back()=="Backflip:1~58","in-flight migration")
	check(g.restore(JSON.stringify(g.s)) and g.uses(g.s.deck[2])==78 and g.uses(g.s.deck[0])==-1,"only migrate once")
	g.fresh()
	g.s.relics=["anchor:0","blood_vial:1","lantern:0"]
	g.s.vault=["vajra:0"]
	check(g.relic_limit()==10 and g.act("launch") and g.relic_limit()==-1,"slots")
	g.s.bag.append_array(["vajra:1","anchor:2","strawberry:1"])
	check(not g.act("field_wear",0) and g.act("field_wear",2) and g.s.relics.size()==4,"four equipped")
	check(g.act("field_wear",2) and g.s.relics[4]=="anchor:2" and g.bonus("初始格挡")==19,"stacked relics")
	check(g.act("field_stow",0) and not g.act("drop",3) and g.act("field_wear",2) and g.maxhp()==71,"protect old and grow")
	g.my().hp=70
	check(g.act("field_stow",4) and g.my().hp==60,"clamp on stow")
	var field=JSON.stringify(g.s)
	check(g.act("abandon") and g.s.relics.is_empty() and g.s.vault==["vajra:0"],"defeat")
	check(g.restore(field) and g.act("move",4) and g.act("move",0) and g.act("exit"),"escape")
	check(g.s.relics.size()==6 and "anchor:2" in g.s.relics and "vajra:1" in g.s.relics and g.s.vault==["vajra:0"] and "strawberry:1" in g.s.relics and "anchor:0" in g.s.relics,"retain equipped and fill empty slots")
	g.act("camp")
	check(g.act("launch") and g.act("move",1),"native scouting")
	var sight=["nibbit","axe_ruby_raider","bogus"]
	check(g.settle({"key":g.s.battle_key,"win":true,"hp":41,"growth":0,"used":[],"hunt":0,"observed":sight}) and g.s.seen==sight.slice(0,2),"store real species")
	check(g.act("pass") and g.act("abandon") and g.act("camp") and g.restore(JSON.stringify(g.s)) and g.s.seen==sight.slice(0,2),"keep discoveries")
	print("CAMPFIRE_DONE failures=",failures)
	quit(failures)
