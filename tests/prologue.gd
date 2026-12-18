extends SceneTree
var snapshot=""
var launches=[]
var ui
var failures=0

func check(ok,label):
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func _initialize():call_deferred("test")
func fresh_ui():
	ui=load("res://SpireFrontier/demo/frontier.tscn").instantiate()
	ui.sheet=FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])
	ui.embedded=true
	ui.read_save=func():return snapshot
	ui.write_save=func(data):
		snapshot=data
		return true
	ui.launch_engine=func(payload):launches.append(JSON.parse_string(payload))
	root.add_child(ui)
	ui.open_game()
	await process_frame
	await process_frame

func reopen():
	ui.close_game()
	ui.queue_free()
	await process_frame
	await fresh_ui()

func test():
	var args=OS.get_cmdline_user_args()
	var fixture=load(get_script().resource_path.get_base_dir()+"/installed.gd").new()
	fixture.mount(args[2],args[3])
	await fresh_ui()
	check(launches.size()==1 and ui.inside_engine and ui.s.quest=="offered","straight into first battle")
	var first=launches[0]
	check(first.encounter=="SfFirstTideFight" and first.deck.size()==18 and first.percent==100 and first.relics.is_empty() and first.potions.is_empty(),"solo scene")
	var before=ui.s.duplicate(true)
	ui.engine_return(JSON.stringify({"retry":true}))
	check(ui.s==before and ui.tide.mode=="retry" and not ui.inside_engine,"manual quit")
	ui.tide.retry()
	await process_frame
	check(launches.size()==2 and launches[1].key!=first.key,"new key")
	ui.engine_return(JSON.stringify({"key":first.key,"awakened":true}))
	check(ui.s==before and ui.tide.mode=="retry","stale outcome")
	ui.tide.retry()
	await process_frame
	ui.engine_return(JSON.stringify({"key":launches[-1].key,"awakened":false}))
	check(ui.s==before and ui.tide.mode=="retry","early loss")
	ui.tide.retry()
	await process_frame
	ui.tide_fallen()
	check(ui.tide_speaking(),"dialogue")
	ui.tide.advance()
	ui.tide.advance()
	check(not ui.tide_speaking(),"dialogue ends")
	ui.engine_return(JSON.stringify({"key":launches[-1].key,"awakened":true}))
	before.first_tide=true
	check(ui.tide.mode=="hall" and ui.s==before and ui.district==3,"no death or victory settlement")
	await reopen()
	check(launches.size()==4 and ui.tide.mode=="hall" and ui.s==before,"resume at commission")
	ui.tide.finish()
	check(ui.s.quest=="search" and ui.tutorial.step==1 and ui.district==4,"rank tutorial")
	ui.tutorial.end()
	await reopen()
	check(ui.tutorial.step==-1 and ui.tide.mode=="" and launches.size()==4,"one time only")
	ui.s.wins=6
	ui.s.deck[0]="Backflip:0+"
	before=ui.s.duplicate(true)
	ui.tide.review()
	await process_frame
	check(launches[-1].deck==first.deck,"independent replay kit")
	ui.engine_return(JSON.stringify({"key":launches[-1].key,"awakened":true}))
	ui.tide.finish()
	check(ui.tab=="help" and ui.district==4 and ui.s==before,"no mutation on replay")
	ui.go("")
	ui.backup_save=func(_data):return true
	ui.reset_profile()
	await process_frame
	check(launches.size()==6 and ui.inside_engine and not ui.s.has("first_tide"),"reset to fight")
	print("PROLOGUE_DONE failures=",failures)
	fixture.release()
	quit(failures)
