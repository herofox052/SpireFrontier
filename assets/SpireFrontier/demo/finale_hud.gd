extends Control

const Stage=preload("res://SpireFrontier/demo/lantern_stage.gd")
var v
var select
var replica=false
var last_form=-1
var frame
var key=""
var fx
var body
var hints
var options_now
var selected
var result
var prefix
var callout
var under=-1
var on_painting=false
var pressed_door=-1
# Keep the grip reachable even when folding a panel against the right edge.
var anchor=Vector2(24,133)
var folded=false
var dragging=false
var grab=Vector2.ZERO
var memo=[]
var handle
var fold
func _place():
	if not is_instance_valid(frame):return
	frame.position=anchor.clamp(Vector2(4,58),size-frame.size-Vector2(4,4))

func _toggle():
	dragging=false
	folded=not folded
	v.set_meta("boss_fold",folded)
	key=""
	present.callv(memo)

func _input(event):
	if not is_instance_valid(body) or not is_visible_in_tree() or is_instance_valid(v.battle_chart):return
	if not event is InputEventMouseMotion and not event is InputEventMouseButton:return
	if is_instance_valid(frame) and frame.is_visible_in_tree():
		var local=get_global_transform_with_canvas().affine_inverse()*event.position
		var here=local-frame.position
		if dragging:
			if event is InputEventMouseMotion:
				dragging=bool(event.button_mask&MOUSE_BUTTON_MASK_LEFT)
				if dragging:
					anchor=local-grab
					_place()
					anchor=frame.position
					v.set_meta("boss_anchor",anchor)
			elif event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:dragging=false
			get_viewport().set_input_as_handled()
			return
		if frame.get_rect().has_point(local):
			pressed_door=-1
			if here.y<42 and here.x<frame.size.x-74 and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
				grab=here
				dragging=true
				get_viewport().set_input_as_handled()
			return
	if last_form in [16,17] and fx:
		var door=fx.door_at(event.position) if last_form==17 else fx.plan_at(event.position)
		if door!=under:
			under=door
			if last_form==17:fx.hover_door=door
			else:fx.hover_plan=door
			_preview(door)
		if not replica and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:pressed_door=door
			else:
				if door>=0 and door==pressed_door:_pick(door)
				pressed_door=-1
		return
	if replica or not on_painting:return
	var part=body.aim_at(event.position)
	if part>=options_now.size():part=-1
	if part!=under:
		under=part
		_preview(under)
	# Never consume this event. The original card targeting and energy checks
	# still run for the same creature, whether using drag or click-to-play.
	if part>=0 and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		_pick(part)


func init_boss(art,choose,is_replica):
	v=get_parent().get_parent()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1440,810)
	anchor=v.get_meta("boss_anchor",anchor)
	folded=v.get_meta("boss_fold",false)
	select=choose
	replica=is_replica
	last_form=art
	if art==16:
		fx=preload("res://SpireFrontier/demo/finale_fx.gd").new()
		fx.font=v.font
		add_child(fx)

func present(title,detail,options,choice,turn,info,form,actor,parts,tactic=""):
	# Only sequenced battle cues trigger transitions on a mirror. Its first
	# snapshot may already show the lantern's heart or the architect's hand.
	last_form=form
	body=actor
	if fx:
		fx.durability=parts
		fx.present(title,detail,options,choice,turn,form)
	body.show_meters(v.font,turn,choice)
	var targets=body.zones()
	var stamp=str([title,detail,options,choice,turn,info,targets.keys(),tactic])

	if key==stamp:return
	key=stamp
	memo=[title,detail,options,choice,turn,info,form,actor,parts,tactic]
	hints=info
	options_now=options
	selected=choice
	under=-1
	on_painting=not targets.is_empty()
	var controls=[]
	for i in options.size():
		# A phase can replace weak spots with an actual decision. Keep
		# currency, rescue, passing through the door, and ability choices.
		var physical=last_form==17
		match last_form:
			0,2,5,8:physical=true
			3:physical=i<3
			4,6:physical=options.size()>2
			11:physical=i in [0,2]
			13:physical=i<2
			14:physical=on_painting
		if options.size()>1 and not physical and not i in targets:controls.append(i)
	if frame:
		frame.hide()
		frame.queue_free()
	frame=Control.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var prev=v.book
	v.book=frame
	frame.name="MechanicPanel"
	result=null
	var x=0
	var y=0
	var w=382 if folded else 692
	var paired=last_form==7 and parts.size()>2 and parts[2]!=0 and parts[0]>0 and parts[0]<4
	var legends=["","欧洛巴斯","佩尔","诺奴佩普","特兹塔卡拉","坦克斯","涅奥","瓦库"]
	if paired:
		controls.clear()
		for i in range(4-parts[0]):
			controls.append(choice&(~(1<<i)))
			controls.append(choice|(1<<i))
	var cells=controls.size()
	var rows=2 if cells>4 else 1 if cells else 0
	var cols=ceili(cells/2.) if rows==2 else cells
	if paired and cells>2:
		rows=2
		cols=int(cells/2)
	var prompt="由发起战斗的玩家选择" if replica else "拖动攻击牌瞄准部位" if on_painting else "点击选择行动"
	if paired and not replica:prompt="每组选一份赐福归还"
	var gates=last_form==17 and options.size()>0 and title!="封顶"
	if gates and not replica:prompt="点击要抹去的门"
	var detail_h=_height_for(detail,w-118,16)
	var tactic_h=_height_for(tactic,w-118,16) if tactic!="" else 0
	var h=56+detail_h+tactic_h
	var tail=0
	if options.size():
		tail=57
		for text in info:tail=maxi(tail,17+_height_for(text,w-205,15))
	var total=44 if folded else h+rows*39+tail+8
	frame.size=Vector2(w,total)
	_place()
	var paper=v.panel(0,0,w,total,"111827fa","997343",9)
	paper.mouse_filter=Control.MOUSE_FILTER_STOP
	var edge=paper.get_theme_stylebox("panel")
	edge.shadow_color=Color("06081399")
	edge.shadow_size=7
	edge.shadow_offset=Vector2(2,4)
	v.panel(3,3,w-6,38,"332936","513c3a",7)
	v.panel(9,7,83,30,"654228","9e794b",6)
	v.tx("第 %d 轮"%turn,10,6,81,31,16,"ffde90",1)
	var wide=w-185 if folded else w-376
	var heading=v.tx(title,106,2,wide,39,clampi(int(wide/maxi(1,title.length())),13,20),"fff0c6")
	if not folded:v.tx(prompt if cells or on_painting or gates else "敌方行动",w-285,6,194,32,15,"d6c1ad",2)
	handle=Control.new()
	handle.name="DragTitle"
	handle.mouse_default_cursor_shape=Control.CURSOR_MOVE
	handle.tooltip_text=title+"   ·   拖动标题栏移动面板"
	v.put(handle,0,0,w-74,42)
	fold=v.button("展开" if folded else "收起",w-71,6,62,32,_toggle,4,15)
	fold.name="FoldMechanics"
	if folded:
		handle.tooltip_text=title+"\n"+detail+("\n"+tactic if tactic else "")+"\n拖动标题栏移动面板"
		v.book=prev
		return
	_band(48,"敌方行动",detail,detail_h,"ebc18c")
	if tactic!="":_band(48+detail_h,"附加效果",tactic,tactic_h,"ffa899")
	for k in cells:
		var i=controls[k]
		var pitch=(w-24.)/cols
		var caption="归还"+legends[parts[0]*2+k]+"的赐福" if paired else options[i]
		var txt=("◆  " if i==choice else "")+caption
		var col=int(k/2) if paired and rows==2 else k%cols
		var row=k%2 if paired and rows==2 else int(k/cols)
		var px=clampi(int((pitch-24.)/maxi(1,txt.length())),13,17)
		var b=v.button(txt,x+14+col*pitch,y+h+row*39,pitch-5,33,_pick.bind(i),1 if i==choice else 3,px)
		b.mouse_entered.connect(_preview.bind(i))
		b.mouse_exited.connect(_preview.bind(-1))
		if replica:b.mouse_default_cursor_shape=Control.CURSOR_ARROW
	if options.size():
		var line=y+h+rows*39+1
		v.panel(x+10,line,w-20,tail-3,"153039","3f6464",6)
		prefix=v.tx("",x+12,line,171,tail-3,16,"ffdc8f",1)
		result=v.tx("",x+187,line,w-203,tail-3,15,"e3f6ec",0,true)
		_preview(-1)
	v.book=prev

func _height_for(text,width,px):
	var extent=v.font.get_multiline_string_size(v.display_name_of(text),HORIZONTAL_ALIGNMENT_LEFT,width,px,-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
	return maxi(32,ceili(extent.y)+10+int(extent.y/px)*2)

func _band(y,title,text,h,color):
	v.panel(16,y+5,3,h-10,color,color,1)
	v.tx(title,26,y,74,h,16,color)
	v.tx(text,101,y,574,h,16,"f0e9dd",0,true)

func _preview(option):
	if not is_instance_valid(result) or not hints.size():return
	var i=selected if option<0 else option
	if i>=hints.size():return
	var now=i==selected
	prefix.text=options_now[i] if on_painting or last_form==17 else "当前选择" if now else "选择后"
	prefix.add_theme_font_size_override("font_size",clampi(int(162./maxi(prefix.text.length(),1)),12,16))
	if on_painting:prefix.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	prefix.add_theme_color_override("font_color",Color("ffdc8f") if now else Color("7fdef5"))
	result.text=hints[i]
	if is_instance_valid(body) and body.has_method("preview"):body.preview(option)

func _pick(i):
	if not replica and select.is_valid():select.call(i)

func bite():
	var jaws=Stage.new()
	jaws.battle=true
	jaws.teeth_only=true
	jaws.swallow=0.
	jaws.font=v.font
	jaws.process_mode=Node.PROCESS_MODE_PAUSABLE
	add_child(jaws)
	jaws.tone("roar")
	var timer=jaws.create_tween()
	timer.tween_interval(2.4)
	timer.tween_callback(jaws.queue_free)

func announce(message):
	if fx and fx.announce(message):return
	if is_instance_valid(callout):callout.queue_free()
	callout=Control.new()
	callout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(callout)
	var prev=v.book
	v.book=callout
	v.panel(-15,272,1470,130,"090b1ae9","e1b569",0)
	v.tx(message,50,277,1340,120,38 if message.length()<22 else 26,"fbe5ac",1,true)
	v.book=prev
	callout.modulate.a=0.
	var anim=callout.create_tween()
	anim.tween_property(callout,"modulate:a",1.,.15)
	anim.tween_interval(2.04 if message.begins_with("救援单位「") else 1.36)
	anim.tween_property(callout,"modulate:a",0.,.37)
	anim.tween_callback(callout.queue_free)
