extends SceneTree

const Main = preload("res://ui/main.gd")
var game
var failures = 0
var total = 0

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../checks"))
	call_deferred("test")

func check(ok, message):
	total += 1
	if not ok:
		printerr("FAIL ",message)
		failures += 1

func press(code,echo=false):
	var event = InputEventKey.new()
	event.keycode = code
	event.echo = echo
	event.pressed = true
	root.push_input(event,true)
	if code==KEY_Z and not echo:
		var release = event.duplicate()
		release.pressed = false
		root.push_input(release,true)

func click(pos):
	var event = InputEventMouseButton.new()
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	root.push_input(event,true)

func capture(name):
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var path = ProjectSettings.globalize_path("res://../checks/"+name+".png")
		var err = root.get_texture().get_image().save_png(path)
		check(err == OK,"capture "+name)

func tap(id):
	await process_frame
	await process_frame
	check(game.zones.has(id),"button "+id)
	if game.zones.has(id):
		click(game.zones[id].get_center())

func sandbox_profiles():
	game.profiles.bank.folder = "user://test_slots_"+str(Time.get_ticks_usec())+"_"+str(OS.get_process_id())

func read_slot(index):
	await tap("tab10")
	await tap("slot"+str(index))
	await tap("slot_read")
	await tap("slot_confirm")

func test():
	game = Main.new()
	game.fixed_test = true
	sandbox_profiles()
	root.add_child(game)
	# Original multi-step keyboard and debug E recording.
	assert(game.profiles.apply(game,game.profiles.bank.read(game.profiles.bank.V652,true).data,true))
	await capture("v060_fixed_start")
	var run = game.run
	var original = run.state.duplicate(true)
	press(KEY_S)
	check(run.state==original and run.history.frames.is_empty(),"wall")
	press(KEY_DOWN)
	check(run.state.player.pos==original.player.pos and run.state.player.energy==0 and run.state.turn==1 and run.state.log.has("空挥"),"attack wall")
	press(KEY_DOWN,true)
	check(run.state.turn==1,"ignore repeat")
	press(KEY_RIGHT)
	var empty = run.state.duplicate(true)
	press(KEY_LEFT)
	press(KEY_Q)
	press(KEY_UP)
	await capture("v060_fixed_empty")
	check(empty==run.state and run.history.frames.size()==1 and game.hint.contains("能量不足") and not game.markings[4][0].is_empty(),"empty preview no tick")
	press(KEY_Q)
	press(KEY_SPACE)
	check(run.state.turn==2 and run.state.player.energy==0 and run.state.player.pos==original.player.pos,"wait")
	press(KEY_Z)
	check(run.state==empty,"rewind wait")
	press(KEY_Z)
	press(KEY_Z)
	check(run.state==original,"rewind air")
	for code in [KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT]:
		press(code)
		check(run.state.player.attack_dir==run.DIRS[[KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT].find(code)] and run.state.player.pos==original.player.pos and run.state.player.energy==0,"arrows stationary")
		press(KEY_Z)
	press(KEY_W)
	check(run.state.turn==1 and run.state.player.energy==14 and not run.events.any(func(e): return e.type=="attack"),"keyboard move")
	await create_timer(0.32).timeout
	check(run.state.turn == 1,"paused")
	press(KEY_E)
	press(KEY_Q)
	await capture("v060_fixed_preview")
	check(game.intents and game.ranges,"previews")
	click(Vector2(1140,455))
	check(run.state == original,"click undo")
	press(KEY_F2)
	await capture("v060_fixed_debug")
	press(KEY_D)
	check(run.state == original,"debug pauses")
	await tap("power+")
	check(run.state.rules.power == 11,"edit")
	await tap("near+")
	check(run.state.rules.blind==1 and run.state.rules.length==2,"min range")
	await tap("spawn")
	check(run.state.foes.size() == 16,"spawn")
	await tap("clear")
	await tap("gold")
	check(run.state.foes.size()==15 and run.state.gold==10,"clear and grant")
	await tap("tab1")
	await tap("charge_time-")
	await capture("v060_fixed_enemy")
	check(run.state.rules.charge_time==3,"enemy setting")
	await tap("tab4")
	await tap("empty")
	check(run.state.player.energy==0,"empty")
	await tap("infinite_energy")
	await tap("max_energy+")
	await tap("fill")
	check(run.state.player.energy==31 and run.state.rules.infinite_energy,"infinite and fill")
	await tap("initial_energy+")
	await tap("move_gain+")
	await tap("attack_cost+")
	await capture("v060_fixed_energy")
	await tap("tab10")
	game.profiles.field.text = "能量对照"
	await tap("slot_write")
	await read_slot(game.profiles.bank.V652)
	check(run.state==original,"restore defaults")
	await read_slot(4)
	check(run.state.rules.power==11 and run.state.rules.charge_time==3 and run.state.gold==0,"load combat only")
	check(run.state.player.energy==11 and run.state.rules.attack_cost==11 and run.state.rules.move_gain==5 and run.state.rules.infinite_energy,"energy config reload")
	await tap("tab2")
	await tap("movement")
	check(not run.state.rules.movement,"disable movement")
	await tap("tab3")
	for k in game.lab.LAYERS:
		if not game.lab.layers.get(k,false):
			await tap("view_"+k)
	await capture("v060_fixed_layers")
	press(KEY_ESCAPE)
	var f = run.state.foes[0]
	click(game.cell(f.pos))
	await capture("v060_fixed_selected")
	check(game.lab.focus(run.state)==f and game.markings[0][0]==f.area,"selection")
	for y in run.state.map.size():
		for x in run.state.map[y].length():
			var p = Vector2i(x,y)
			check(game.markings[2][0].has(p)==run.Nav.visible(run,f,p),"visible")
	click(game.cell(run.state.player.pos))
	check(not game.lab.focus(run.state),"deselect")
	press(KEY_F2)
	await tap("tab0")
	press(KEY_ESCAPE)
	press(KEY_R)
	press(KEY_ENTER)
	check(run.legacy and run.state.rules.power==11 and not run.state.rules.movement and run.state.rules.infinite_energy,"restart keeps tuned rules")
	press(KEY_F2)
	await read_slot(game.profiles.bank.V652)
	await tap("tab0")
	press(KEY_ESCAPE)
	check(original==run.state,"explicit default")
	run.start(["PE"],run.state.rules)
	run.state.debugged = original.debugged # retain the archived preset's debug flag in this fixture
	run.state.player.hp = 1
	press(KEY_D)
	await capture("v060_fixed_death")
	check(game.overlay == "dead","death menu")
	press(KEY_Z)
	check(game.overlay == "" and run.state.player.hp == 1,"revive")
	press(KEY_D)
	press(KEY_ENTER)
	check(game.overlay == "ended" and run.state.ended,"end game")
	press(KEY_R)
	check(original == run.state,"replay")
	game.lab.layers = {"charge":true,"warning":true}
	run.state.foes.clear()
	run.state.player.pos = Vector2i(26,9)
	run.spawn(Vector2i(25,7))
	press(KEY_A)
	press(KEY_SPACE)
	var approach = run.state.duplicate(true)
	press(KEY_W)
	await create_timer(0.55).timeout
	await capture("v060_fixed_approach")
	check(run.state.player.hp==100 and run.state.foes[0].hp==30 and not run.state.log.has("你撞怪"),"walk up safely")
	press(KEY_Z)
	check(run.state==approach,"approach undo")
	press(KEY_W)
	press(KEY_W)
	check(run.state.player.hp==92 and run.state.foes[0].hp==22 and run.state.log.has("你撞怪"),"player ram feedback")
	press(KEY_R)
	press(KEY_ENTER)
	run.state.foes.clear()
	run.state.rules.period = 1
	run.spawn(run.state.player.pos+Vector2i.LEFT)
	run.spawn(run.state.player.pos+Vector2i.RIGHT)
	press(KEY_A)
	check(run.state.log.has("怪撞你") and run.state.player.hp==84,"enemy ram feedback")
	game.age = 0.22
	check(game.location(run.state.foes[1]).x<game.cell(run.state.foes[1].pos).x,"enemy lunge")
	await create_timer(0.55).timeout
	await capture("v060_fixed_rams")
	press(KEY_R)
	press(KEY_ENTER)
	run.state.rules.period = original.rules.period
	run.start(["P....E","......"],run.state.rules)
	for code in [KEY_D,KEY_A,KEY_D,KEY_A]:
		press(code)
	var snapshot = run.state.duplicate(true)
	await create_timer(0.6).timeout
	await capture("v060_fixed_lock")
	check(snapshot==run.state and snapshot.foes[0].warning==1,"lock pause")
	press(KEY_S)
	check(run.state.player.hp==100,"dodge")
	press(KEY_Z)
	check(run.state==snapshot,"undo lock")
	press(KEY_R)
	press(KEY_ENTER)
	press(KEY_Q)
	for i in 3:
		press(KEY_W)
		check(run.state.foes[11].hp==30 and run.state.player.energy==14+4*i,"opening movement only")
	var all_cells = {}
	for dir in run.DIRS:
		for p in run.weapon.cells(run,dir):
			all_cells[p] = run.foe_at(p)!=null
	check(all_cells==game.markings[4][0] and all_cells[run.state.foes[11].pos],"four direction preview")
	var preview = run.weapon.cells(run,Vector2i.UP)
	await create_timer(0.5).timeout
	await capture("v060_fixed_target")
	press(KEY_UP)
	check(run.events[0].cells==preview and run.state.player.energy==12 and run.state.foes[11].hp==20,"active preview shot")
	press(KEY_Q)
	await create_timer(0.6).timeout
	await capture("v060_fixed_lane")
	click(game.cell(run.state.foes[11].pos))
	press(KEY_F2)
	await tap("tab3")
	await tap("view_visible")
	await tap("view_attack")
	press(KEY_ESCAPE)
	await capture("v060_fixed_inspect")
	click(game.cell(run.state.player.pos))
	check(run.state.foes.any(func(a): return a.warning==1),"default lock")
	press(KEY_UP)
	check(run.state.player.hp==88 and run.state.player.energy==2,"stay in strike")
	press(KEY_Z)
	press(KEY_A)
	check(run.state.player.hp==100 and run.state.player.energy==16 and run.state.turn==5,"dodge and refill")
	press(KEY_D)
	press(KEY_UP)
	press(KEY_UP)
	check(run.state.player.hp==100 and run.state.player.energy==0 and run.state.gold==0 and run.state.kills==1,"lane kill")
	for i in 4:
		if run.state.gold: break
		press(KEY_W)
	check(run.state.gold==1 and run.state.growth.level==2,"coin")
	press(KEY_Z)
	check(run.state.gold==0 and run.state.kills==1,"undo coin")
	press(KEY_R)
	press(KEY_ENTER)
	run.start(["v","o","P"],run.state.rules)
	press(KEY_W)
	press(KEY_W)
	var leveled = run.state.duplicate(true)
	check(game.overlay=="" and leveled.growth.level==2 and run.history.frames.size()==2,"passive level")
	await capture("v060_fixed_level")
	click(Vector2(1100,544))
	check(game.overlay=="reward","open reward")
	press(KEY_1)
	press(KEY_RIGHT)
	press(KEY_Z)
	await capture("v060_fixed_reward")
	check(run.state==leveled and run.history.frames.size()==2,"preview quiet")
	press(KEY_ESCAPE)
	press(KEY_U)
	press(KEY_ENTER)
	check(game.overlay=="reward" and game.selected==-1 and run.state==leveled,"reopen requires pick")
	press(KEY_ESCAPE)
	press(KEY_Z)
	check(run.state.growth.level==1 and run.state.growth.pending.is_empty(),"undo level")
	press(KEY_W)
	check(run.state==leveled,"same choices")
	press(KEY_F2)
	await tap("tab0")
	await capture("v060_fixed_growth_debug")
	await tap("xp")
	press(KEY_ESCAPE)
	check(run.history.frames.size()==2 and run.state.growth.pending.size()==3,"debug grant")
	press(KEY_U)
	await capture("v060_fixed_stack")
	click(Vector2(565,364))
	var key = run.state.growth.pending[0][1]
	var prior = run.state.rules[key]
	await process_frame
	await process_frame
	click(Vector2(720,549))
	check(game.overlay=="" and run.state.growth.pending.size()==2 and run.state.rules[key]>prior and run.history.frames.is_empty(),"mouse confirm")
	press(KEY_U)
	press(KEY_3)
	press(KEY_ENTER)
	check(game.overlay=="" and run.state.growth.pending.size()==1,"keyboard confirm")
	press(KEY_C)
	await capture("v060_fixed_stats")
	check(game.overlay=="stats","stats")
	press(KEY_C)
	check(game.overlay=="","close stats")
	press(KEY_R)
	press(KEY_ENTER)
	game.sound = false
	game.lab.layers = {"charge":true,"warning":true}
	await hunt_ui()
	press(KEY_F2)
	await read_slot(-2) # v0.6.3 map-clear recording
	await tap("tab8")
	await tap("preset0")
	press(KEY_ESCAPE)
	var replay = preload("res://tests/play.gd")
	await keyboard_route(replay.ROUTE)
	await create_timer(0.6).timeout
	await capture("v060_fixed_clear")
	check(run.state.foes.is_empty() and run.state.player.hp>0 and game.overlay=="complete","keyboard clear")
	press(KEY_Z)
	check(run.state.foes.size()==1,"undo victory")
	press(KEY_R)
	press(KEY_ENTER)
	check(not run.state.rules.hunt_enabled,"R keeps quick mode")
	press(KEY_F2)
	await read_slot(-1) # Original input recording uses v0.6.2 rules.
	press(KEY_ESCAPE)
	await keyboard_route(replay.CAUTIOUS)
	await capture("v060_fixed_survivor")
	check(game.overlay=="complete" and not run.state.invincible and run.state.player.hp==75 and run.state.hunt.completed==3,"normal survival")
	await create_timer(0.35).timeout
	print("Scene checks: ",total,", failed: ",failures)
	quit(1 if failures else 0)

func keyboard_route(route):
	var run = game.run
	var replay = preload("res://tests/play.gd")
	for code in route:
		while not run.state.growth.pending.is_empty():
			for key_name in replay.PRIORITY:
				var idx = run.state.growth.pending[0].find(key_name)
				if idx>=0:
					press(KEY_U)
					press(KEY_1+idx)
					press(KEY_ENTER)
					break
		var keys = [KEY_W,KEY_D,KEY_S,KEY_A] if code==code.to_upper() else [KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT]
		var turn = run.state.turn
		press(KEY_SPACE if code=="." else keys["URDL".find(code.to_upper())])
		check(run.state.turn==turn+1,"one action per key")
		if run.state.player.hp==0:
			break
		if run.state.turn%50==0:
			await process_frame

func hunt_ui():
	var run = game.run
	press(KEY_F2)
	await read_slot(-3) # Archived preparation and survival routes.
	await tap("tab8")
	for i in 4:
		await tap("preset"+str(i))
		check(run.state.rules.hunt_enabled==(i>=2) and run.state.rules.spawn_enabled==(i%2==1) and run.state.turn==0,"preset")
	await capture("v060_fixed_modes")
	await tap("batch")
	check(run.state.foes.size()>15,"batch")
	await tap("remove_dynamic")
	check(run.state.foes.size()==15,"remove")
	await tap("boost")
	check(run.state.hunt.value==90,"boost")
	await tap("zero")
	await tap("prepare")
	press(KEY_ESCAPE)
	await capture("v060_fixed_prep")
	for i in 5:
		press(KEY_W)
	check(run.state.hunt.phase=="active" and run.state.hunt.left==20,"active after full prep")
	var snapshot = run.state.duplicate(true)
	await capture("v060_fixed_start_hunt")
	press(KEY_C)
	await tap("report")
	await capture("v060_fixed_report")
	press(KEY_ESCAPE)
	press(KEY_F2)
	await tap("tab3")
	await tap("view_line")
	await tap("view_spots")
	press(KEY_ESCAPE)
	await capture("v060_fixed_geometry")
	check(snapshot==run.state and game.markings[8]==run.Spawn.candidates(run),"pause and pure geometry")
	press(KEY_Z)
	check(run.state.hunt.phase=="prep","undo phase")
	press(KEY_W)
	check(run.state==snapshot,"repeat phase")
	press(KEY_F2)
	await tap("view_line")
	await tap("view_spots")
	await tap("tab5")
	await capture("v060_fixed_hunt")
	for k in game.lab.HUNT:
		if k!="meter": await tap(k+"+")
	for k in ["hunt_charge","hunt_vision","hunt_limit","hunt_enabled"]:
		await tap(k)
	check(run.state.foes.all(func(f):return not f.wild),"off")
	await tap("tab6")
	await capture("v060_fixed_spawn")
	for k in game.lab.SPAWN.keys()+game.lab.WILD.keys():
		await tap(k+"+")
	await tap("spawn_enabled")
	await tap("tab7")
	await capture("v060_fixed_bonus")
	for k in game.lab.BONUS:
		await tap(k+"+")
	await tap("hunt_bonus")
	var custom = run.state.rules.duplicate(true)
	await tap("tab10")
	await tap("slot5")
	await tap("slot_write")
	await read_slot(0)
	await read_slot(5)
	check(run.state.rules==custom and custom.wild_interval==4 and custom.hunt_goal==4 and custom.gold_3==4 and not custom.spawn_enabled,"hunt config")
	await read_slot(-3)
	await tap("tab8")
	await tap("begin")
	await tap("stop")
	press(KEY_ESCAPE)
	await capture("v060_fixed_rest")
	check(run.state.hunt.phase=="rest","debug end")
	press(KEY_F2)
	await tap("skip_rest")
	await tap("skip_cool")
	check(run.state.hunt.phase=="normal","skips")
	await tap("preset3")
	press(KEY_ESCAPE)
	run.debug_edit("invincible")
	var peak = 0
	for i in 500:
		if game.overlay=="complete":
			break
		press(KEY_SPACE)
		peak = maxi(peak,run.state.foes.size())
		if run.state.hunt.phase=="active" and run.state.hunt.left==9 and run.state.hunt.started==1:
			await create_timer(0.6).timeout
			await capture("v060_fixed_active")
	await capture("v060_fixed_success")
	print("Invincible waiting: ",run.state.turn," turns, peak ",peak," foes, ",run.state.hunt)
	check(game.overlay=="complete" and run.state.hunt.completed==3 and peak==30,"full goal")
	press(KEY_ENTER)
	press(KEY_SPACE)
	check(game.overlay=="" and run.state.hunt.left==4,"continue after goal")
	press(KEY_Z)
	press(KEY_Z)
	check(not run.state.complete and run.state.hunt.phase=="active","undo completion")
