extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
const EXPECTED=["战士","猎人","亡灵契约师","储君","愚者","故障机器人"]
var failures=0
var maps=0
var offers=0

func check(ok,label):
	if ok:return
	failures+=1
	if failures<10:printerr("FAIL ",label)

func verify_pool(g,mentor):
	var choices=g.s.offers[0] if g.s.offers else []
	check(g.s.stage=="loot" and choices.size()==3,"three choices "+mentor)
	var seen=[]
	for card in choices:
		var c=g.card(card)
		check(c.who==mentor and c.name not in seen and c.name not in ["打击","防御"],"wrong class or duplicate "+card)
		check(g.valid_card(card) and not c.get("inactive",false) and "联机" not in g.tags(card),"invalid "+card)
		seen.append(c.name)
	offers+=1

func trial(g,disabled):
	var expected=EXPECTED.duplicate()
	if g.watcher:expected.append("观者")
	for area in g.world.maps:
		var close={}
		for seed_value in 16:
			g.fresh()
			g.s.map=area
			g.rng.seed=seed_value
			check(g.act("launch"),"start "+area)
			var m=g.region()
			var found={}
			for i in m.nodes.size():
				var node=m.nodes[i]
				if node[3]!="echo":continue
				var event=m.events[node[4]]
				var owner=event.choices[0].mentor
				check(owner in expected and not found.has(owner) and event.name==node[0],"site "+area+owner)
				if m.rings[i]<=4:close[owner]=true
				found[owner]=i
			check(found.size()==expected.size(),"all classes "+area)
			check(g.Jobs.site(m,"静默猎手")==found.get("猎人",-2) and m.rings[found["猎人"]]>=6,"hunter site")
			if seed_value==0:
				check(m.events[4].choices[0].mentor=="战士" and m.events[5].choices[0].mentor=="猎人","old IDs")
				check(g.Route.generate(m.generator,m.seed)==g.s.layout,"same seed "+area)
				for i in 80:
					check(not m.events[g.roll_story("")].choices.any(func(c):return c.has("mentor")),"not in ordinary events")
			var snapshot=g.s.duplicate(true)
			for mentor in found:
				g.s=snapshot.duplicate(true)
				var pos=found[mentor]
				g.s.pos=pos
				var prev=g.neighbors()[0]
				g.s.pos=prev
				check(g.act("move",pos) and g.s.stage=="event" and g.s.event_id==m.nodes[pos][4],"enter "+mentor)
				if seed_value==0:
					var save=JSON.stringify(g.s)
					check(g.restore(save) and g.s.event_id==m.nodes[pos][4],"restore "+mentor)
					if mentor=="观者":
						check(disabled.restore(save) and not disabled.act("event",0) and "Watcher" in disabled.reason,"Watcher disabled mid-expedition")
						check(disabled.act("event",1) and disabled.s.stage=="map","safe alternative")
				check(g.act("event",0),"choose "+mentor)
				verify_pool(g,mentor)
				if seed_value==0:
					g.s.relics=["driftwood:3"]
					check(g.act("reroll") and not g.act("reroll"),"single driftwood reroll "+mentor)
					verify_pool(g,mentor)
				check(g.act("reward",0) and g.act("pass"),"take "+mentor)
				g.s.pos=prev
				check(g.act("move",pos) and g.s.stage=="map","once per site "+mentor)
			maps+=1
		check(close.size()>2,"varied positions "+area)

func _initialize():
	var sheet=FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	var disabled=Game.new()
	disabled.native_engine=true
	check(disabled.setup(sheet)=="","disabled setup")
	trial(disabled,disabled)
	var enabled=Game.new()
	enabled.native_engine=true
	enabled.watcher=true
	check(enabled.setup(sheet)=="","enabled setup")
	check(enabled.fingerprint!=disabled.fingerprint,"compatible roster required")
	trial(enabled,disabled)
	print("TRAVELER_ECHOES maps=",maps," offers=",offers," failures=",failures)
	quit(int(failures>0))
