extends RefCounted
# The campaign owns the quest and the actual card instances. Only the
# current spotlight and the read-only replay are local to this UI.
const ART="res://images/ftue/"
var v
var step=-1
var replay=false
var targets={}

func _init(view):v=view

func resume():
	step=-1
	replay=false
	if v.s.get("stage")!="camp":return
	if v.s.quest=="offered":step=0
	elif v.s.get("intro")=="rank":step=1
	elif v.s.get("intro")=="hearth":step=5
	if step>=0:
		v.tab="deck" if step==5 else ""
		v.district=4
		v.resident=""

func review():
	replay=true
	step=1
	v.render()

func end():
	if not replay:
		v.s.erase("intro")
		v.checkpoint()
	step=-1
	if replay:
		replay=false
		v.render()
	else:
		v.fusion=[]
		v.go("")

func cancel():
	if step==0:v.close_game()
	else:end()

func accept():
	if not v.g.act("accept_intro"):return
	v.checkpoint()
	step=1
	v.render()

func remember(key,b):
	if step>=1 and not replay:targets[key]=b
	return b

func shade(rect):
	if rect.size.x<=0 or rect.size.y<=0:return
	var veil=ColorRect.new()
	veil.color=Color("030914b8")
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	v.put(veil,rect.position.x,rect.position.y,rect.size.x,rect.size.y)

func outline(rect):
	var glow=v.panel(rect.position.x,rect.position.y,rect.size.x,rect.size.y,"ffde7014","ffde75",12)
	glow.get_theme_stylebox("panel").set_border_width_all(3)
	var t=glow.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	t.tween_property(glow,"modulate:a",.52,.55)
	t.tween_property(glow,"modulate:a",1.,.55)

func dim(focus=Rect2()):
	if not focus.has_area():
		shade(Rect2(0,0,1440,810))
		return
	var x=focus.position.x
	var y=focus.position.y
	var w=focus.size.x
	var h=focus.size.y
	shade(Rect2(0,0,1440,y))
	shade(Rect2(0,focus.end.y,1440,810-focus.end.y))
	shade(Rect2(0,y,x,h))
	shade(Rect2(focus.end.x,y,1440-focus.end.x,h))
	outline(focus)

func art(id,at,size):
	return v.Motion.sprite(v.book,v.texture(ART+"ftue_"+id+".png"),at,size)

func note(x,y,title,body,action="",callback=Callable()):
	var board=art("popup",Vector2(x,y),Vector2(650,289))
	v.Motion.appear(board,0.,5)
	v.Native.new(v).caption(title,x-284,y-111,568,57,27,v.GOLD)
	v.tx(body,x-268,y-53,536,107,21,v.IVORY,1,true)
	if action!="":
		var ok=art("confirm_button",Vector2(x,y+100),Vector2(201,65))
		var line=art("confirm_button_outline",Vector2(x,y+100),Vector2(201,65))
		line.hide()
		v.Native.new(v).caption(action,x-93,y+75,186,50,21,v.IVORY)
		var b=v.Native.new(v).hit(action,x-98,y+69,196,62,callback)
		b.name="IntroConfirm"
		b.mouse_entered.connect(line.show)
		b.mouse_exited.connect(line.hide)
		v.Motion.bind(b,ok,1.04)

func arrow(at,angle):
	var tip=art("pointer_arrow",at,Vector2(127,106))
	tip.rotation=angle
	tip.flip_h=step==3
	v.Motion.pulse(tip,1.08)

func trigger(key):
	if not targets.has(key):return
	var b=targets[key]
	if not is_instance_valid(b) or b.disabled:return
	if key=="manage":step=2
	elif key=="rank":step=3
	elif key=="commit":step=5
	elif key.begins_with("stash/"):
		step=4 if v.fusion.size()==2 and key not in v.fusion else 3
	b.pressed.emit()
	if key=="commit" and v.s.get("intro")=="rank":
		step=4
		v.render()

func watch(key):
	if not targets.has(key):return
	var b=targets[key]
	var at=v.book.get_global_transform().affine_inverse()*b.get_global_transform()*Vector2.ZERO
	var rect=Rect2(at,b.size).grow(4)
	var hit=v.Native.new(v).hit(key,rect.position.x,rect.position.y,rect.size.x,rect.size.y,trigger.bind(key))
	hit.name="Intro_"+key.replace("/","_")
	v.Motion.bind(hit,b,1.025)

func advance():
	if step==2:
		end()
		return
	step+=1
	v.render()

func example():
	dim()
	var k="WanderStrike:0~i" if step==1 else "WanderStrike:1~i"
	var native=v.Native.new(v)
	var piece=native.card_face(v.book,k,v.g.fee_text(k))
	piece.position=Vector2(360,382)
	piece.scale=Vector2.ONE*.96
	native.caption("示范卡牌    ·    不消耗库存",140,610,440,48,17,v.TEAL)
	if step==1:
		note(925,374,"提升卡牌品阶","在「整备牌组」中点击一张牌下方的「升阶」。\n选两张同名、同品阶的副本作为材料。\n例如，普通打击可以从 6 点伤害升至 8 点。","下一步",advance)
	else:hearth()

func hearth():
	note(925,374,"归火","带有「归火」的牌，即使阵亡或放弃远征，\n也会连同升级一起回到营地。\n只有你主动丢弃或用作材料，才会失去它。","我知道了",end)

func draw():
	if step<0:return
	var parent=v.book
	var layer=Control.new()
	layer.name="FirstSteps"
	layer.z_index=85
	layer.mouse_filter=Control.MOUSE_FILTER_STOP
	layer.mouse_force_pass_scroll_events=false
	v.put(layer,0,0,1440,810)
	v.book=layer
	if replay:example()
	else:
		match step:
			0:
				dim()
				var stage=Control.new()
				stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
				stage.clip_contents=true
				v.put(stage,0,0,1440,810)
				v.Camp.new(v).event_view(stage,"neow",Vector2.ZERO,.75)
				note(1020,424,"捏奥的委托   ·   寻找铁甲战士","「游荡者，我听见密林里传来铠甲的响声。\n他被困在强盗营地。\n去吧，帮他杀出重围，带他回来。」","接取任务",accept)
			1:
				dim(Rect2(34,740,288,56))
				note(577,479,"出发前的准备","已接取「寻找铁甲战士」。\n仓库里还有六张打击和六张防御。\n点开「整备牌组」，试着把一张打击升到稀有。")
				arrow(Vector2(249,683),0.)
				watch("manage")
			2:
				dim(Rect2(43,193,158,247))
				note(664,351,"选一张主牌","点击第一张打击下方的「升阶」。\n升阶提高品阶，升级则给卡牌加上「+」。\n两者可以同时保留。")
				arrow(Vector2(251,361),0.)
				watch("rank")
			3:
				dim(Rect2(780,243,540,166))
				note(407,373,"选择两张副本","点选右侧两张仓库里的普通打击。\n升阶需要消耗两张同名、同品阶的牌。\n用仓库里的牌，不会减少出战张数。")
				arrow(Vector2(714,239),0.)
				watch("stash/0")
				watch("stash/1")
			4:
				dim(Rect2(968,642,357,71))
				note(1000,391,"普通打击   →   稀有打击","伤害从 6 点提高到 8 点，主牌保留归火。\n确认后，两张选中的仓库副本将永久消耗。")
				arrow(Vector2(1089,579),0.)
				watch("commit")
			5:
				dim()
				var k=v.s.deck[0]
				var piece=v.Native.new(v).card_face(layer,k,v.g.fee_text(k))
				piece.position=Vector2(360,386)
				piece.scale=Vector2.ONE*.96
				v.Native.new(v).caption("升阶成功    ·    "+v.g.item_title(k),115,613,490,48,21,v.GOLD)
				hearth()
	if step>0 and step<5:
		v.button("结束示范" if replay else "跳过教学",1236,736,160,43,end,5,16).name="IntroSkip"
	v.book=parent
