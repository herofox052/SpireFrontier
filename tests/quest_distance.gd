extends SceneTree
const Game=preload("res://SpireFrontier/demo/expedition.gd")
const C=preload("res://SpireFrontier/demo/chronicle.gd")
var failures=0

func check(ok,label):
	if not ok:
		failures+=1
		if failures<10:printerr("FAIL ",label)

func _initialize():
	var g=Game.new()
	g.native_engine=true
	check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	var count=0
	var visits=[]
	var fights=[]
	var camps=[]
	var travel=0
	for map in g.world.maps:
		var config=g.world.maps[map].generator
		for seed_value in 32:
			g.fresh()
			g.s.map=map
			g.rng.seed=seed_value
			check(g.act("launch"),"launch "+map)
			var m=g.region()
			var steps=g.Route.road_steps(m.nodes.size(),m.edges)
			check(steps.min()==0 and steps[0]==0 and steps.count(0)==1,"roads connected")
			for edge in m.edges:
				check(absi(steps[edge[0]]-steps[edge[1]])<=1,"shortest road")
			check(m.quest_sites.size()==6,"all near landmarks moved")
			for key in m.quest_sites:
				var i=m.quest_sites[key]
				check(m.nodes[int(key)][3]==config.places[key][1],"starter facilities kept")
				check(m.nodes[i][0]==config.places[key][0] and m.nodes[i][3]==config.places[key][1],"name and function")
				check(steps[i]>=6 and m.rings[i]>=5 and i not in m.camp and m.biomes[i]<0,"distant and distinct")
			if config.raiders:
				check(m.camp.size()==3 and steps[g.objective()]>=5,"rescue")
				camps.append(steps[g.objective()])
			if seed_value==0:
				check(g.Route.generate(config,m.seed)==g.s.layout,"seed "+map)
				check(g.restore(JSON.stringify(g.s)) and m.quest_sites==g.s.layout.quest_sites,"reload "+map)
			for k in C.LINES:
				g.s.taking=[k]
				var rows=g.world.story.lines[k]
				for idx in rows.size():
					var row=rows[idx]
					if row.get("map","overgrowth")!=map or not row.has("proof"):continue
					g.s.tales[k]=idx
					for j in row.get("trail",[row]).size():
						g.s.leads[k]=j
						var step=C.story(g,k)
						var goal=C.target(g,k)
						check(goal>0 and steps[goal]>0,"locate "+row.title+" "+map)
						if goal<0:continue
						if step.has("site"):
							check(steps[goal]>=6 and m.nodes[goal][0] in C.objective_text(g,step),"signpost "+row.title)
							visits.append(steps[goal])
							travel+=steps[goal]
						else:
							check(steps[goal]>=4 and step.enemy in g.encounter_rates(g.encounter_pool(goal)),"enemy "+row.title)
							fights.append(steps[goal])
				g.s.leads.clear()
			count+=1
	check(count==256 and visits and fights and camps,"all maps")
	print("QUEST_DISTANCE maps=",count," investigation=",visits.size()," range=",visits.min(),"-",visits.max()," mean=",float(travel)/visits.size()," hunts=",fights.size()," range=",fights.min(),"-",fights.max()," rescue=",camps.min(),"-",camps.max()," failures=",failures)
	quit(int(failures>0))
