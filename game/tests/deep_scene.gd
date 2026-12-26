extends "res://tests/scene_test.gd"

func z(down,repeat=false):
	var event = InputEventKey.new()
	event.keycode = KEY_Z
	event.pressed = down
	event.echo = repeat
	root.push_input(event,true)

func hold():
	var began = Time.get_ticks_msec()
	z(true)
	z(true,true)
	while Time.get_ticks_msec()-began<game.run.state.rules.deep_hold_ms+90:
		await process_frame
	z(true,true)
	z(false)

func test():
	game = Main.new()
	sandbox_profiles()
	root.add_child(game)
	game.sound = false
	await process_frame
	var run = game.run
	var bank = game.profiles.bank
	var old = game.profiles.capture(game)
	for key in run.Settings.TIME: old.rules.erase(key)
	var cfg = ConfigFile.new()
	cfg.set_value("preset","data",old)
	DirAccess.make_dir_recursive_absolute(bank.folder)
	assert(cfg.save(bank.path(4))==OK and bank.read(4).data.rules==run.state.rules)
	assert(not bank.read(bank.V652).data.rules.time_v2)
	press(KEY_SPACE)
	await hold()
	assert(run.state.turn==1 and not run.state.deep)
	z(true)
	assert(run.state.turn==1)
	z(false)
	assert(run.state.turn==0)
	press(KEY_V)
	assert(game.time_ui.vision and not run.state.insight and game.vision_ui.active(game))
	press(KEY_E)
	assert(not game.intents)
	press(KEY_F2)
	await tap("tab5")
	await tap("huntpage0")
	await tap("huntpage8")
	await tap("deep_depth+")
	await tap("deep_hold_ms-")
	await tap("deep_initial-")
	await capture("v066_tuning")
	await tap("huntpage9")
	await tap("danger_range+")
	await capture("v066_switches")
	assert(bank.read(1).data.rules.deep_depth==9 and bank.write(5,game.profiles.capture(game),"推演测试"))
	assert(bank.read(5).data.rules.danger_range==3)
	press(KEY_ESCAPE)
	press(KEY_R)
	press(KEY_ENTER)
	assert(run.state.focus==99 and run.state.rules.deep_hold_ms==425)
	assert(run.campaign(923))
	var s = run.state
	s.rules.hunt_limit = false
	s.invincible = true
	s.player.pos = Vector2i(20,37)
	s.foes = s.foes.filter(func(f): return f.pos!=s.player.pos)
	game.reset_view()
	assert(run.debug_edit("begin"))
	game.refresh()
	press(KEY_B)
	press(KEY_N)
	assert(game.overlay=="" and s.anchor.turn==0)
	press(KEY_SPACE)
	await capture("v066_normal")
	var mark = game.vision_ui.data.marks
	for p in mark:
		if game.cam.FRAME.grow(-20).has_point(game.cell(p)):
			click(game.cell(p))
			assert(game.vision_ui.selected==mark[p].id)
			break
	press(KEY_V)
	assert(not game.time_ui.vision)
	var turn = s.turn
	await hold()
	assert(s.deep and s.focus==0 and s.turn==turn and game.vision_ui.active(game))
	var original = s.anchor
	run.Growth.grant(s,5)
	press(KEY_U)
	press(KEY_1)
	press(KEY_ENTER)
	await capture("v066_locked")
	assert(game.overlay=="reward" and s.growth.pending.size()==1 and is_same(s.anchor,original))
	press(KEY_ESCAPE)
	var dest = s.board.adj[s.player.pos][0]
	var dir = dest-s.player.pos
	for i in 5:
		if i==0 or i==2: game.step(dir,"move")
		elif i==1: game.step(-dir,"move")
		else: press(KEY_SPACE)
	await create_timer(0.55).timeout
	await capture("v066_deep")
	assert(s.hunt.stage==1 and game.vision_ui.data.tracks.size()>1)
	press(KEY_TAB)
	await capture("v066_overview")
	press(KEY_TAB)
	press(KEY_V)
	assert(not game.time_ui.vision and game.vision_ui.active(game))
	press(KEY_Z)
	assert(run.history.frames.size()==4)
	press(KEY_Z)
	assert(run.state.hunt.stage==0)
	press(KEY_F2)
	var depth = run.history.frames.size()
	game.command("deep_depth+")
	assert(run.history.frames.size()==depth and run.state.rules.deep_depth==8)
	press(KEY_ESCAPE)
	for i in 5: press(KEY_SPACE)
	s = run.state
	var before = run.History.snapshot(s)
	press(KEY_SPACE)
	await capture("v066_cap")
	assert(game.overlay=="deep_confirm" and s==before)
	press(KEY_ESCAPE)
	assert(game.overlay=="" and s==before)
	press(KEY_SPACE)
	await tap("deep_accept")
	assert(not s.deep and s.turn==before.turn+1 and s.focus==5 and run.history.frames.size()==1)
	assert(not game.vision_ui.active(game) and not game.vision_ui.data)
	press(KEY_Z)
	assert(run.state.focus==0 and not run.state.deep)
	press(KEY_SPACE)
	var uncharged = run.History.snapshot(run.state)
	await hold()
	assert(run.state==uncharged and run.history.frames.size()==1)
	death_setup()
	run.state.rules.deep_depth = 2
	await tap("deep")
	press(KEY_SPACE)
	press(KEY_SPACE)
	press(KEY_SPACE)
	assert(game.overlay=="deep_confirm" and run.state.turn==2)
	press(KEY_ESCAPE)
	assert(run.state.deep and run.state.turn==2)
	press(KEY_SPACE)
	press(KEY_ENTER)
	assert(game.overlay=="" and run.state.turn==3 and run.state.hunt.completed==1 and run.state.focus==5)
	death_setup()
	s = run.state
	press(KEY_V)
	await tap("deep")
	assert(s.deep and game.time_ui.vision)
	press(KEY_SPACE)
	press(KEY_SPACE)
	press(KEY_D)
	assert(game.overlay=="deep_confirm")
	await capture("v066_last")
	press(KEY_ENTER)
	assert(game.overlay=="dead" and s.deep and s.player.hp==0)
	await capture("v066_dead")
	press(KEY_Z)
	assert(game.overlay=="" and run.state.player.hp==1 and run.state.deep)
	press(KEY_D)
	press(KEY_ENTER)
	await tap("anchor_return")
	var dead = run.History.snapshot(run.state)
	await capture("v066_retry")
	press(KEY_ESCAPE)
	assert(run.state==dead and game.overlay=="dead")
	press(KEY_T)
	press(KEY_ENTER)
	assert(not run.state.deep and run.state.focus==100 and game.time_ui.vision and run.state.hunt.retry=="death")
	await tap("deep")
	await tap("deep")
	press(KEY_ESCAPE)
	assert(run.state.deep)
	await tap("deep")
	press(KEY_ENTER)
	assert(not run.state.deep and run.state.focus==0 and game.time_ui.vision)
	press(KEY_D)
	assert(game.overlay=="dead" and not run.Anchor.available(run.state))
	press(KEY_ENTER)
	assert(run.state.ended)
	press(KEY_R)
	await process_frame
	assert(not run.state.ended and not run.state.deep)
	await exit_test()
	await trail_view()
	await takeover()
	print("Deep window checks ",total," failures ",failures)
	quit(int(failures>0))

func death_setup():
	var run = game.run
	var r = run.Settings.defaults()
	r.merge({"attacks":false,"movement":false,"spawn_enabled":false,"gather_time":1,"pack_time":1,"rage_time":1},true)
	run.legacy = true
	run.start(["PE....................","......................","......................","......................"],r)
	run.state.player.hp = 1
	game.reset_view()
	assert(run.debug_edit("begin"))
	game.refresh()

func exit_test():
	var run = game.run
	assert(run.campaign(923))
	var s = run.state
	s.foes.clear()
	s.player.pos = s.board.exits.keys()[0]
	game.reset_view()
	assert(run.debug_edit("begin") and run.Deep.begin(run))
	game.refresh()
	press(KEY_F)
	await capture("v066_exit")
	press(KEY_ESCAPE)
	assert(s.deep and s.focus==0)
	press(KEY_F)
	press(KEY_ENTER)
	await create_timer(1.1).timeout
	assert(not run.state.deep and run.state.focus==0 and run.state.records.size()==1 and not run.rewind())

func trail_view():
	var run = game.run
	assert(run.campaign(923))
	var s = run.state
	s.foes.clear()
	s.rules.spawn_enabled = false
	s.rules.hunt_limit = false
	var path = s.board.shortest.slice(40,47)
	s.player.pos = path[0]
	game.reset_view()
	assert(run.debug_edit("begin") and run.Deep.begin(run))
	for i in range(1,6): game.step(path[i]-path[i-1],"move")
	run.spawn(path[6])
	var f = s.foes.back()
	f.warning = 2
	f.mode = "warning"
	f.locked = [path[5],path[4]]
	game.refresh()
	await create_timer(0.45).timeout
	await capture("v066_trails")
	var data = game.vision_ui.data
	assert(data.tracks[0].size()==5 and data.locked.has(path[4]) and not data.next.has(path[4]))
	press(KEY_Z)
	assert(game.vision_ui.data.tracks[0].size()==4 and game.vision_ui.data.locked.is_empty())
	await tap("deep")
	press(KEY_ENTER)

func takeover():
	var panel = game.scenes
	var normal = game.run
	panel.scan()
	panel.mode = 2
	panel.load_node(game,76)
	assert(panel.active and game.run.state.rules.time_v2 and game.run.state.turn==76)
	press(KEY_SPACE)
	assert(game.run.state.hunt.phase=="active")
	await hold()
	assert(game.run.state.deep)
	press(KEY_R)
	assert(game.run.state.turn==76 and not game.run.state.deep and not game.run.history.frames)
	panel.leave(game)
	assert(game.run==normal and not game.run.state.deep)
	check(true,"takeover")
