extends SceneTree
var ui
var out
var fails=0
var measured=0
var longest=0

func check(ok,msg):
	if ok:return
	fails+=1
	if fails<=12:printerr("FAIL ",msg)

func _initialize():call_deferred("verify")

func snap(tag):
	await create_timer(.35).timeout
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(tag+".png"))

func fit(label):
	measured+=1
	var lines=label.get_line_count()
	check(lines<=label.get_visible_line_count(),"height "+str(label.size)+" "+str(lines)+" "+str(label.get_visible_line_count())+" "+label.text)
	if label.autowrap_mode==TextServer.AUTOWRAP_OFF:
		var width=ui.font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
		check(width<=label.size.x,"width "+str(label.size)+" "+label.text)

func verify():
	var args=OS.get_cmdline_user_args()
	out=args[1]
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.demo_test=true
	ui.sheet=FileAccess.get_file_as_string(args[0])
	root.add_child(ui)
	var g=ui.g
	var c=g.Chronicle
	g.s.quest="done"
	g.s.crew=c.PEOPLE.duplicate()
	g.s.lv=40
	g.advances=[["",39,40]]
	ui.go("deck")
	await snap("level")
	ui.accept_advances()
	g.advances=[["",1,44],[c.N,0,28]]
	ui.render()
	await process_frame
	var receipts=ui.book.get_node("Scroll_advance").find_children("*","Label",true,false)
	for label in receipts:fit(label)
	check(receipts.any(func(l):return "卡组能携带的神话卡上限从 2 张提高到 3 张" in l.text),"tier cap")
	check(receipts.any(func(l):return "能携带的神话遗物上限" in l.text),"relic cap")
	check(receipts.any(func(l):return "药水总数从 31 瓶提高到 32 瓶" in l.text),"potion total")
	check(not receipts.any(func(l):return "神话药水" in l.text or "传说药水" in l.text),"no potion tier rewards")
	ui.accept_advances()
	ui.go("bag")
	await process_frame
	var pack=ui.book.find_children("*","Label",true,false)
	check(pack.any(func(l):return "药水储备" in l.text) and not pack.any(func(l):return "神话药水" in l.text or "传说药水" in l.text),"camp pouch only displays total potion cap")
	for who in c.PEOPLE:
		g.s.rep[who]=c.XP[-1]
		ui.diary.open(3,who)
		await process_frame
		for label in ui.book.get_node("Scroll_levels").find_children("*","Label",true,false):fit(label)
		if who==c.N:await snap("levels")
	g.s.crew=[c.N,c.I]
	ui.diary.open(0,c.N,c.N)
	await snap("quest")
	# Exercise all trail and location descriptions without advancing any story.
	var guide=ui.book.get_node_or_null("ObjectiveText")
	if not guide:printerr("FAIL objective missing");quit(1);return
	var description=ui.book.find_child("MissionDescription",true,false)
	var speech=ui.book.find_child("Speech",true,false)
	for k in c.LINES:
		for idx in g.world.story.lines[k].size():
			g.s.tales[k]=idx
			var row=g.world.story.lines[k][idx]
			if g.world.story.meta[k].join:
				description.text=ui.display_name_of(row.description)
				fit(description)
				var lines=[row.prompt,row.end]
				for lead in row.get("trail",[]):
					if lead.has("prompt"):lines.append(lead.prompt)
				for line in lines:
					speech.text="「"+ui.display_name_of(line)+"」"
					speech.add_theme_font_size_override("font_size",18 if line.length()<=48 else 17)
					fit(speech)
			for n in row.get("trail",[row]).size():
				g.s.leads[k]=n
				var step=c.story(g,k)
				var text=c.objective_text(g,step)
				if step.has("enemy") or step.has("site"):
					check("前往"+g.world.maps[step.get("map","overgrowth")].title in text,"destination "+text)
					if step.has("site"):check("的" in text and step.action in text,"action "+text)
					if step.get("reveal",false):check(step.ally in text,"announced ally")
					if step.get("more",false):check(row.proof not in text,"hidden proof")
					guide.text=ui.display_name_of(text)
					fit(guide)
					longest=maxi(longest,guide.get_line_count())
		g.s.leads.clear()
		g.s.tales[k]=0
	print("GROWTH_UI_DONE labels=",measured," longest_guide=",longest," failures=",fails)
	fixture.release()
	quit(int(fails>0))
