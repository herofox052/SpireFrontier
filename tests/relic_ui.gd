extends SceneTree

# Exercise both relic trays without opening a run, contacting Steam or reading a profile.
class Fixture:
	extends "res://SpireFrontier/demo/view.gd"
	func icon(_k,_x,_y,_sz):pass

class Support:
	var frame={"key":"fixture","spentRelics":[2,4],"relicUses":[0,0,0,1,2,0,0,0,0,0],"active":true,"ack":0,"pick":[]}
	var live=true
	var last_order=0
	var orders=[]
	func send_order(op,id,target):
		orders.append([op,id,target])
		last_order+=1

var failures=0
var inspected=[]
var tips=[]
func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():call_deferred("test")
func test():
	var v=Fixture.new()
	check(v.g.setup(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))=="","setup")
	v.book=Control.new()
	root.add_child(v.book)
	v.net=Support.new()
	var ui=v.gear_ui
	var native=v.Native.new(v)
	v.s.relics=["anchor:0","raven_pin:3","grove_bow:1","grove_crown:1","grove_crown:1","grove_bow:1"]
	v.s.assist={"key":"fixture"}
	var frame=v.net.frame
	v.inspect_relic=func(i,keys,combat):inspected.append([i,keys[i],combat])
	v.tip_relic=func(_b,_id,_title,text):tips.append(text)
	# A missing engine reports no charges and locked gear. The support frame must win.
	v.gear_left=func(_i):return 0
	v.gear_locked=func(_i):return true
	var slots={}
	for i in range(1,6):
		var before=v.book.get_child_count()
		var b=native.support_relic(i,i*60,0,frame)
		slots[i]=b
		ui.show_tip(b,v.s.relics[i],i)
		var hint=tips.back()
		match i:
			1:
				check(not b.disabled and "被动" in hint and "4" in hint and "发动" not in hint,"passive effect")
				check(v.book.get_child_count()==before+1,"passive has no activation flame")
				b.pressed.emit()
				check(inspected==[[1,"raven_pin:3",true]] and v.net.orders.is_empty(),"inspect only")
			2:check(b.disabled and "本场已使用" in hint and "8" in hint and "2" in hint and "风" in hint,"spent bow")
			3:check(not b.disabled and "充能 1/3" in hint and "发动" in hint,"charged copy")
			4:check(b.disabled and "充能 0/3" in hint and "发动" not in hint,"empty duplicate")
			5:check(not b.disabled and "每场一次" in hint and "发动" in hint,"unused duplicate")
	slots[3].pressed.emit()
	check(v.net.orders==[["relic",3,-1]],"unfiltered original slot")
	check(native.support_relic(5,0,0,frame).disabled,"await host acknowledgement")
	frame.ack=1
	frame.pick=[{}]
	check(native.support_relic(5,0,0,frame).disabled,"picking")
	frame.pick=[]
	frame.active=false
	check(native.support_relic(5,0,0,frame).disabled,"enemy turn")
	frame.active=true
	v.net.live=false
	check(native.support_relic(5,0,0,frame).disabled,"disconnected")
	v.s.erase("assist")
	v.gear_left=func(i):return 1 if i==3 else 0
	v.gear_locked=func(i):return i in [1,2,4]
	v.gear_state=func():return 1
	var tray=Control.new()
	root.add_child(tray)
	ui.mount(tray)
	check(ui.cells.keys()==[2,3,4,5],"only active inventory slots have flames")
	check(ui.cells[2].button.disabled and not ui.cells[5].button.disabled,"independent bows")
	check(ui.cells[3].flame.points==1 and not ui.cells[3].button.disabled and ui.cells[4].button.disabled,"independent charges")
	tray.get_node("Gear_1").pressed.emit()
	check(inspected.size()==2 and inspected.back()==[1,"raven_pin:3",true],"native passive inspection")
	v.gear_state=func():return 0
	ui.refresh()
	check(ui.cells[3].button.disabled and ui.cells[5].button.disabled,"native wait")
	tray.free()
	v.book.free()
	v.free()
	print("RELIC_UI_DONE failures=",failures)
	quit(int(failures>0))
