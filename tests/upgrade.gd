extends SceneTree

var g=preload("res://SpireFrontier/demo/expedition.gd").new()
var failures=0
func check(ok,msg):
	if not ok:
		failures+=1
		printerr("FAIL ",msg)

func _initialize():
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","load")
	var prices=[[6,3,2],[11,6,3],[18,9,6],[28,14,10]]
	for t in 4:
		for suffix in ["~i","!hearth~2",""]:
			g.fresh()
			var key="WanderStrike:"+str(t)+suffix
			g.s.deck[0]=key
			var c=prices[t]
			g.s.metal=c[0]
			g.s.water=c[1]
			g.s.dust=c[2]
			if t>0:
				g.s.bench[1]=t
				var locked=JSON.stringify(g.s)
				check(not g.act("upgrade",0) and "刻印台" in g.reason and JSON.stringify(g.s)==locked,"bench "+key)
			g.s.bench[1]=t+1
			for mat in ["metal","water","dust"]:
				g.s[mat]-=1
				var before=JSON.stringify(g.s)
				check(not g.act("upgrade",0) and before==JSON.stringify(g.s),"atomic "+mat)
				g.s[mat]+=1
			check(g.act("upgrade",0) and g.s.deck[0]==key+"+" and not g.s.metal+g.s.water+g.s.dust,"cost "+key)
			check(not g.act("upgrade",0) and g.restore(JSON.stringify(g.s)),"once "+key)
			var card=g.engine_cards(g.s.deck)[0]
			check(card.tier==t and card.plus and card.up[1]==9+t*2,"battle "+key)
	g.fresh()
	check(g.act("fuse","deck/0,stash/0,stash/1") and not g.act("upgrade",0),"promoted gift gate")
	g.s.bench[1]=2
	g.s.metal=11
	g.s.dust=3
	check(g.act("upgrade",0) and g.val(g.s.deck[0])[1]==11,"promoted gift price")
	g.fresh()
	check(g.act("upgrade",0) and g.act("fuse","deck/0,stash/0,stash/1") and g.s.deck[0]=="WanderStrike:1~i+" and g.val(g.s.deck[0])[1]==11,"plus before fuse")
	g.fresh()
	g.s.rep[g.Chronicle.N]=32
	# Two legendary starter sweeps fill the first-level quota.
	while g.limit(2)<3 and g.s.lv<40:g.s.lv+=1
	g.s.deck[8]="WanderStrike:2~i"
	for i in range(9,18):g.s.deck[i]+="+"
	check(g.act("bless","neows_talisman") and g.act("launch") and g.s.loan_upgrades==[8] and g.val(g.s.deck[8])[1]==13,"one loan even below bench")
	check(g.restore(JSON.stringify(g.s)) and g.act("abandon") and g.act("camp") and g.s.deck[8]=="WanderStrike:2~i" and g.s.deck[9].ends_with("+"),"remove only loan")
	print("UPGRADE_DONE failures=",failures)
	quit(int(failures>0))
