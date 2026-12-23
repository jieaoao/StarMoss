extends "res://tests/scene_test.gd"

func test():
	game = Main.new()
	sandbox_profiles()
	root.add_child(game)
	await process_frame
	var run = game.run
	press(KEY_F2)
	await tap("tab5")
	await tap("huntpage0")
	await capture("v065_switch")
	await tap("clear_pack")
	for i in range(1,8):
		await tap("huntpage"+str(i))
		if i==4:
			await tap("pack_time+")
			await capture("v065_pack")
	assert(run.state.rules.pack_time==10 and not run.state.rules.clear_pack)
	var auto = game.profiles.bank.read(1).data
	assert(auto.rules.pack_time==10 and not auto.rules.clear_pack)
	press(KEY_ESCAPE)
	press(KEY_R)
	press(KEY_ENTER)
	assert(run.state.rules.pack_time==10 and not run.state.rules.clear_pack)
	var s = run.state
	s.foes = []
	s.rules.spawn_enabled = false
	s.player.pos = s.board.exits.keys()[0]
	run.debug_edit("begin")
	for i in 5: game.step(Vector2i.ZERO,"wait")
	await capture("v065_active")
	var before = run.History.snapshot(s)
	for i in 3:
		press(KEY_F)
		assert(game.overlay=="exit")
		press(KEY_ESCAPE)
		assert(run.state==before)
	run.debug_edit("xp")
	press(KEY_U)
	press(KEY_ESCAPE)
	assert(not run.history.frames.is_empty())
	press(KEY_U)
	press(KEY_1)
	press(KEY_ENTER)
	assert(run.history.frames.is_empty() and game.scenes.trail.claims.has(s.turn))
	press(KEY_F)
	press(KEY_ENTER)
	await create_timer(0.9).timeout
	assert(run.state.records.size()==1 and run.state.records[0].hunt_phases.back().early==1)
	print("rework scene PASS ",failures)
	quit(int(failures>0))
