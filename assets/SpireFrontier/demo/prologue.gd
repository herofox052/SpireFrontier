extends RefCounted
# A temporary solo encounter, independent of travel, loot and party settlement.
var v
var replay=false
var previous_district=4
var mode=""
var key=""
var error=""
var speech
var page=-1

func _init(view):v=view

func resume():
	replay=false
	mode=""
	if v.tutorial.step!=0:return
	if v.s.get("first_tide",false) or not v.g.native_engine:mode="hall"
	else:mode="launch"

func review():
	if v.net.live or v.net.guest or v.net.hosting or v.net.running or v.inside_engine:return
	previous_district=v.district
	replay=true
	mode="launch"
	v.go("")

func cancel():
	if replay:
		replay=false
		mode=""
		v.district=previous_district
		v.go("help")
	else:v.close_game()

func retry():
	mode="launch"
	v.render()

func draw():
	if mode=="hall":
		hall()
		return
	var sea=v.Motion.sprite(v.book,v.texture(v.Camp.path(3)),v.V*.5,v.V)
	sea.modulate=Color("405568")
	v.Native.new(v).caption("序章    ·    初潮",270,305,900,72,36,v.GOLD)
	if mode=="launch":
		v.tx("潮声从塔底传来。",150,392,1140,55,21,v.IVORY,1)
		start.call_deferred()
	elif mode=="retry":
		v.tx(error,215,382,1010,85,21,v.IVORY,1,true)
		v.button("再战",498,495,210,49,retry,1)
		v.button("返回" if replay else "返回主菜单",730,495,210,49,cancel)

func start():
	if mode!="launch" or not v.opened or v.inside_engine:return
	if not replay:
		v.checkpoint()
		if v.save_error!="":
			error=v.save_error
			mode="retry"
			v.render()
			return
	mode="duel"
	key=Crypto.new().generate_random_bytes(12).hex_encode()
	v.inside_engine=true
	v.book.hide()
	v.launch_engine.call(JSON.stringify(v.g.tide_request(key)))

func result(response):
	clear_speech()
	if response.get("key")==key and response.get("awakened")==true:
		mode="hall"
		if not replay:
			v.s.first_tide=true
			v.checkpoint()
	else:
		mode="retry"
		error=response.get("error","潮水将你送回了岸边。击败涅奥，试着让她记住你。")
		if response.get("retry"):error="已离开序章战斗，再战时会从头开始。"
	v.render()

func clear_speech():
	if is_instance_valid(speech):
		speech.hide()
		speech.queue_free()
	page=-1

func advance():
	if page==0:line(1)
	elif page==1:clear_speech()

# Stay in the native room until the player has read the exchange.
func line(i):
	clear_speech()
	page=i
	var old=v.book
	speech=Control.new()
	speech.name="TideDialogue"
	speech.size=v.V
	speech.z_index=92
	v.field.add_child(speech)
	v.book=speech
	var dim=ColorRect.new()
	dim.color=Color("050c1945")
	v.put(dim,-3000,-3000,7440,6810)
	var text="你竟然杀了我一次。\n呵……游荡者，我已经很久没尝过死亡的滋味了。" if i==0 else "你还有好些本事，连自己都没发现。我喜欢这样的灵魂。\n替我征战高塔吧，游荡者。我把这条命还给你。"
	dialogue(text,"继续" if i==0 else "睁开双眼",advance)
	v.Motion.appear(speech,0.,12)
	v.book=old

func dialogue(text,action,callback):
	v.panel(134,554,1172,184,"081622f7","b1935d",16)
	v.ornament(720,556,735)
	v.ornament(720,736,735)
	v.panel(154,570,4,151,"79cccc","a4e9eb",2)
	v.diary.avatar("捏奥",184,559,54)
	v.Native.new(v).caption("涅奥",252,567,104,44,26,"ffd98c")
	v.tx(text,198,609,865,101,24,v.IVORY,0,true)
	v.button(action,1064,640,195,53,callback,1,20).name="TideNext"

func hall():
	# The actual sanctuary painting and seats, without the normal camp HUD.
	v.district=3
	v.resident=""
	v.camp_ui=v.Camp.new(v)
	v.camp_ui.draw()
	var cover=ColorRect.new()
	cover.color=Color("07102a3a")
	v.put(cover,0,0,1440,810)
	v.Native.new(v).caption("先 古 圣 所",447,41,546,64,36,v.GOLD)
	v.ornament(720,102,420)
	v.Native.new(v).caption("第一份委托   ·   寻找铁甲战士",411,101,618,46,20,v.IVORY)
	dialogue("听，密林里有铠甲碰撞的声音。\n一个战士被困在强盗营地。去和他并肩作战，带他回到这里。","结束回忆" if replay else "接取任务",finish)
	if v.save_error!="":v.tx(v.save_error,330,744,780,46,19,v.IVORY,1)

func finish():
	mode=""
	if replay:
		replay=false
		v.district=previous_district
		v.go("help")
	else:
		v.district=4
		v.tutorial.accept()
