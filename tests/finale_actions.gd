extends SceneTree
const Actor=preload("res://SpireFrontier/demo/finale_actor.gd")
const Action=preload("res://SpireFrontier/demo/finale_action.gd")
var failures=0

func check(ok,text):
	if not ok:
		failures+=1
		printerr("FAIL ",text)

func _initialize():
	call_deferred("trial")

func trial():
	var args=OS.get_cmdline_user_args()
	var rows=[]
	var shots=args.size()>4
	RenderingServer.set_default_clear_color(Color("19222f"))
	for i in range(19):
		if i==16:continue
		var actor=Actor.new()
		root.add_child(actor)
		actor.form(i)
		actor.process_mode=Node.PROCESS_MODE_DISABLED
		var subject=actor.lamp if i in [9,18] else actor
		var motion=subject.motion
		check(motion.ident==i and motion.keys.size()==6,"form %s"%i)
		check(motion.material is ShaderMaterial,"ink %s"%i)
		for mode in [.32,.16,0.]:
			var base=subject.position
			actor.perform("Attack",mode)
			var visited={}
			for n in 51:
				if n==1:actor.perform("Attack",mode)
				if n==roundi(mode*60.):
					check(motion.visible and motion.key==3,"impact %s %s"%[i,mode])
				if motion.active:
					visited[motion.key]=true
					check(subject.position.is_equal_approx(base),"root drift %s"%i)
					check(motion.texture!=null and motion.visible,"missing texture %s"%i)
				subject._process(1./60.)
			check(not motion.active and motion.visible==motion.ready_pose,"recover %s"%i)
			if mode>0.:check(visited.size()==6,"skipped frame %s"%i)
		actor.perform("Cast")
		subject._process(.21)
		actor.perform("Attack")
		actor.perform("Hit")
		subject._process(.11)
		check(motion.key==3,"interrupted by hit %s"%i)
		subject._process(.8)
		subject._process(.8)
		if shots:
			rows.append(actor)
			actor.hide()
		else:actor.free()
	var lamp=Actor.new()
	root.add_child(lamp)
	lamp.form(9)
	lamp.perform("Attack")
	lamp.form(18)
	check(Action.BEATS.size()==18,"coverage")
	check(lamp.lamp.motion.ident==18 and not lamp.lamp.motion.active,"swallowed")
	lamp.sync(5,2,[1,2,1,1,3,0,0,0])
	if shots:await RenderingServer.frame_post_draw
	lamp.free()
	if shots:
		for page in 3:
			for k in 6:
				var actor=rows[page*6+k]
				actor.show()
				actor.scale=Vector2.ONE*.60
				actor.position=Vector2(284+476*(k%3),343+401*int(k/3))
				actor.perform("Attack")
				var subject=actor.lamp if actor.lamp else actor
				subject._process(.32)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(args[1]+"/actions-%d.png"%page)
			for k in 6:rows[page*6+k].hide()
		for actor in rows:actor.free()
	print("FINALE_ACTIONS forms=18 speeds=3 failures=",failures)
	quit(1 if failures else 0)
