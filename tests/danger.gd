extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
const Link=preload("res://SpireFrontier/demo/link.gd")
const F=preload("res://SpireFrontier/demo/finale.gd")
const BANDS={
	"overgrowth":[100,200], "underdocks":[100,200],
	"wastes":[115,220], "astral":[115,220],
	"hive":[130,240], "dune":[130,240],
	"factory":[145,250], "ruins":[145,250]
}
var failures=0
var g=Game.new()

func check(ok,msg):
	if not ok:
		failures+=1
		if failures<16:printerr("DANGER_FAIL ",msg)

func gradient(id,low,high):
	var layout=g.s.layout
	check(g.danger(0)==low and g.danger(1)==low,id+" origin")
	check(layout.rings.max()>=11 and g.danger(layout.rings.find(layout.rings.max()))==high,id+" rim")
	for i in layout.rings.size():
		var ring=layout.rings[i]
		var expected=roundi(lerpf(low,high,clampf((ring-1)/10.,0.,1.)))
		var jump=roundi(layout.surges[i]*0.5)
		check(g.base_danger(i)==expected,id+" base "+str(ring))
		check(g.surge(i)==jump and g.danger(i)==mini(high,expected+jump),id+" surge "+str(ring))
	for edge in layout.edges:
		check(absi(g.base_danger(edge[0])-g.base_danger(edge[1]))<=11,id+" smooth neighbours")
	# Old saves have raw spikes, or no spikes at all. Do not reroll either.
	var near=layout.rings.find(2)
	var outer=layout.rings.find(8)
	var rolls=layout.surges.duplicate()
	layout.surges[near]=40
	layout.surges[outer]=75
	check(g.danger(near)==g.base_danger(near)+20 and g.danger(outer)==high,id+" spike cap")
	check(g.restore(JSON.stringify(g.s)) and g.s.layout.surges==layout.surges and g.danger(outer)==high,id+" saved spikes")
	g.s.layout.erase("surges")
	check(g.restore(JSON.stringify(g.s)) and g.danger(outer)==g.base_danger(outer),id+" legacy")
	g.s.layout.surges=rolls

func preview(state,pos,pct):
	# A fixed test move isolates the multiplier from live creature rebalancing.
	var model=Game.new()
	model.world=g.world
	model.cards=g.cards
	model.s=state.duplicate(true)
	model.s.pos=pos
	model.s.relics=[]
	model.fight("distance_probe","normal")
	var label=model.s.map+" "+str(pct)
	check(model.s.enemy.max==pct and model.s.enemy.hp==pct,label+" health")
	var before=model.my().hp
	model.s.enemy.str=2
	model.s.enemy.dex=1
	var hit=floori(8*pct/100.)+2
	check(model.intent()==hit,label+" intent")
	model.enemy_turn()
	check(model.my().hp==before-2*hit,label+" two hits")
	check(model.s.enemy.block==2*(floori(12*pct/100.)+1),label+" two guards")

func battle(id,low,high):
	var ally=Game.new()
	ally.native_engine=true
	ally.world=g.world
	ally.cards=g.cards
	ally.s=g.s.duplicate(true)
	var far=g.s.layout.rings.find(11)
	preview(g.s,1,low)
	preview(g.s,far,high)
	check(g.act("move",1) and g.in_engine() and g.engine_request().percent==low,id+" first fight")
	g.s.pos=far
	check(g.restore(JSON.stringify(g.s)) and g.engine_request().percent==high,id+" distant retry")
	# The reinforcement still stands at the origin. Both requests must use the
	# combat owner's position on the shared map rather than that origin.
	var wire=Link.new(g)
	check(wire.reserve(ally,g,0,1) and g.s.reinforcement["1"].percent==high,id+" seat")
	var mirror={"pos":far,"enemy":{"id":g.s.enemy.id},"battle_key":g.s.battle_key}
	check(ally.engine_request(mirror).percent==high,id+" replica")
	var index=F.MAPS.find(id)
	for boss in [F.wild_id(index),F.gate_id(index),F.LAST]:
		mirror.enemy.id=boss
		check(ally.engine_request(mirror).percent==100,id+" fixed "+boss)

func _initialize():
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	g.world.monsters["distance_probe"]=["Probe",100,[8]]
	g.world.wildlife["distance_probe"]={"moves":[{"name":"Probe","damage":8,"hits":2,"block":12,"blockHits":2}]}
	check(g.tide_request("tide").percent==100,"prologue")
	for id in BANDS:
		g.fresh()
		g.rng.seed=739
		check(g.act("region",id) and g.act("launch"),id+" depart")
		var band=BANDS[id]
		gradient(id,band[0],band[1])
		battle(id,band[0],band[1])
	print("DANGER_DONE maps=",BANDS.size()," failures=",failures)
	quit(1 if failures else 0)
