extends SceneTree

# Synthetic saves only. Exercise the same JSON boundary as an ordinary resume.
const Model=preload("res://SpireFrontier/demo/expedition.gd")
const C=preload("res://SpireFrontier/demo/chronicle.gd")
var g=Model.new()
var failures=0
var progress_cases=0
var proofs=0

func check(ok,label):
	if not ok:
		failures+=1
		if failures<20:printerr("FAIL ",label)
	return ok

func home(k):
	g.fresh()
	g.s.quest="done"
	g.s.crew.append(C.I)
	var req=g.world.story.meta[k].requires
	if req and req not in g.s.crew:g.s.crew.append(req)
	# An unrelated accepted side quest must survive every conversion.
	g.s.tales[C.I]=3
	g.s.taking.append(C.I)

func legacy(k,done):
	g.s.story_rev=2
	g.s.erase("legacy_missions")
	g.s.tales[k]=done
	if done==9:g.s.crew.append(g.world.story.meta[k].join)
	else:g.s.taking.append(k)
	return reload_save(k+" old="+str(done))

func reload_save(label):
	return check(g.restore(JSON.stringify(g.s)) and g.s.story_rev==3 and g.s.tales[C.I]==3 and C.I in g.s.taking,"reload "+label)

func expected(k,done):
	var count=0
	for n in g.world.story.meta[k].steps:
		if n<=done:count+=1
	return count

func progress(k):
	var meta=g.world.story.meta[k]
	var rows=g.world.story.lines[k]
	check(meta.steps.size()==rows.size() and meta.steps[0]==1 and meta.steps[-1]==9,"kept steps "+k)
	check(rows[-1].get("join")==meta.join and rows[-1].has("enemy"),"final battle "+k)
	for done in range(10):
		home(k)
		if not legacy(k,done):continue
		progress_cases+=1
		var pos=expected(k,done)
		var label=k+" old="+str(done)
		check(g.s.tales[k]==pos and not g.s.legacy_missions and not g.s.get("arrivals",[]),"convert "+label)
		check(g.s.rep[C.N]==0,"no reward on load "+label)
		if done<9:
			check(k in g.s.taking and meta.join not in g.s.crew and C.story(g,k).title==rows[pos].title,"active "+label)
		else:
			check(g.s.crew.count(meta.join)==1 and not g.act("begin_story",k) and not g.act("story_done",k),"already home "+k)
		if done!=8:continue
		check(not g.act("story_done",k) and meta.join not in g.s.crew,"must fight "+k)
		g.s.proven.append(k)
		check(g.act("story_done",k) and g.s.arrivals==[meta.join],"welcome "+k)
		if not reload_save("joined "+k):continue
		check(not g.act("story_done",k) and g.s.crew.count(meta.join)==1 and g.s.tales[k]==rows.size() and g.s.rep[C.N]==rows[-1].xp,"join once "+k)

func retired_proofs(k):
	var retired=g.world.story.retired[k]
	for key in retired:
		home(k)
		var label=k+" proof="+key
		var old=retired[key]
		var pos=expected(k,int(key)-1)
		g.s.proven.append(k)
		if not legacy(k,int(key)-1) or not reload_save(label):continue
		proofs+=1
		check(g.s.legacy_missions.get(k)==int(key) and C.story(g,k).proof==old.proof and C.ready(g,k),"keep "+label)
		check(g.act("story_done",k) and not g.act("story_done",k) and g.s.rep[C.N]==old.xp,"credit once "+label)
		check(k not in g.s.taking and k not in g.s.proven and k not in g.s.legacy_missions and g.s.tales[k]==pos,"clear "+label)
		check(g.act("begin_story",k) and C.story(g,k).title==g.world.story.lines[k][pos].title,"next "+label)

func field():
	# The hunter's old eighth mission was a three-stage investigation.
	# Its replacement is the final rescue. An old lead must never win it.
	var k=C.N
	var old=g.world.story.retired[k]["8"]
	var final_row=g.world.story.lines[k][-1]
	for mode in ["exit","death","battle"]:
		home(k)
		if not check(g.act("region",old.map) and g.act("launch"),"field "+mode):continue
		g.s.leads[k]=1
		if not legacy(k,7):continue
		if not check(C.story(g,k).get("step")==2 and C.story(g,k).enemy==old.trail[1].enemy,"resume second lead"):continue
		if mode=="battle":
			g.fight(old.trail[1].enemy,"elite")
			check(k in g.s.hunts,"hunt old target")
			if not reload_save("legacy battle"):continue
			check(g.settle({"key":g.s.battle_key,"win":true,"hp":41,"growth":0,"used":[],"hunt":0}),"win old battle")
			if g.s.stage=="loot":check(g.act("pass"),"skip loot")
			if not check(C.story(g,k).get("step")==3,"advance to third lead"):continue
			g.s.pos=C.target(g,k)
			check(g.s.pos>0 and g.act("inspect_site",C.LINES.find(k)) and k in g.s.found,"obtain old proof")
			if not reload_save("proof in field"):continue
		check(g.finish(mode!="death") and reload_save("report "+mode) and g.act("camp"),"return "+mode)
		if mode=="battle":
			check(k in g.s.proven and g.act("story_done",k) and g.act("begin_story",k),"credit trail")
		check(k in g.s.taking and k not in g.s.legacy_missions and C.story(g,k).enemy==final_row.enemy and not C.ready(g,k) and C.H not in g.s.crew,"rescue still required "+mode)

	# A retired single-fight objective can have a hunt without a lead.
	k="寻·巡林人·萨因"
	old=g.world.story.retired[k]["4"]
	home(k)
	if not check(g.act("launch"),"hunt launch"):return
	g.fight(old.enemy,"elite")
	g.s.hunts=[k]
	if not legacy(k,3):return
	check(g.s.legacy_missions.get(k)==4 and C.story(g,k).enemy==old.enemy,"preserve active hunt")
	if not check(g.settle({"key":g.s.battle_key,"win":true,"hp":41,"growth":0,"used":[],"hunt":0}) and k in g.s.found,"hunt proof"):return
	# The same save made just after victory has only found, no leads or hunts.
	g.s.taking.erase(k)
	if not legacy(k,3):return
	check(k in g.s.found and not C.ready(g,k) and g.s.legacy_missions.get(k)==4,"unextracted proof")
	check(g.finish(false) and reload_save("lost proof") and k not in g.s.legacy_missions and k not in g.s.proven,"drop proof on death")

func _initialize():
	g.native_engine=true
	if check(g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup"):
		for k in C.LINES:
			if not g.world.story.meta[k].join:continue
			progress(k)
			retired_proofs(k)
		field()
		check(progress_cases==160 and proofs>0,"all recruitment lines")
	print("RECRUITMENT_DONE progress=",progress_cases," proofs=",proofs," failures=",failures)
	quit(int(failures>0))
