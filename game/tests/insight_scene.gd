extends "res://tests/scene_test.gd"

func mouse(button,down):
	var event = InputEventMouseButton.new()
	event.position = Vector2(420,350)
	event.button_index = button
	event.pressed = down
	root.push_input(event,true)

func test():
	game = Main.new()
	sandbox_profiles()
	root.add_child(game)
	game.sound = false
	await process_frame
	var run = game.run
	var bank = game.profiles.bank
	var saved = game.profiles.capture(game)
	for k in run.Settings.INSIGHT: saved.rules.erase(k)
	var cfg = ConfigFile.new()
	cfg.set_value("preset","data",saved)
	assert(DirAccess.make_dir_recursive_absolute(bank.folder)==OK)
	assert(cfg.save(bank.path(4))==OK)
	assert(bank.read(4).data.rules==run.state.rules and not bank.read(bank.V651).data.rules.insight_enabled)
	var legacy_rules = bank.read(bank.V652).data.rules
	assert(game.profiles.apply(game,bank.read(bank.V652).data,false))
	press(KEY_V)
	assert(game.overlay=="" and not game.intel.notice.is_empty())
	press(KEY_F2)
	press(KEY_V)
	assert(game.overlay=="debug" and run.state.insight_spent.is_empty())
	await tap("tab5")
	await tap("huntpage0")
	await tap("huntpage9")
	await tap("insight_enabled")
	assert(not bank.read(1).data.rules.insight_enabled)
	await tap("insight_enabled")
	await tap("insight_turns+")
	assert(bank.write(5,game.profiles.capture(game),"洞察") and bank.read(5).data.rules.insight_turns==4)
	press(KEY_ESCAPE)
	press(KEY_R)
	press(KEY_ENTER)
	assert(run.state.rules.insight_turns==4)
	assert(run.campaign(923,legacy_rules))
	game.reset_view()
	var s = run.state
	s.rules.spawn_enabled = false
	s.rules.hunt_limit = false
	s.player.pos = Vector2i(20,37)
	s.invincible = true
	var p = s.player.pos
	s.foes = s.foes.filter(func(f): return run.Nav.distance(f.pos,p)>10)
	assert(run.debug_edit("begin"))
	var tree = run.Nav.explore(run,p)
	var near = []
	for q in tree:
		if run.Nav.distance(p,q)==7: near.append(q)
	assert(near.size()>=8)
	for i in 7:
		run.spawn(near[i*3%near.size()])
	var first = s.foes[-7]
	var second = s.foes[-6]
	var goal = first.pos
	for i in 4: goal = tree[goal]
	for f in s.foes:
		f.role = 1
		f.target = p
	for f in [first,second]:
		f.role = 2
		f.aim = goal
		f.target = goal
	s.foes.back().role = 0
	s.foes.back().target = null
	s.foes[-2].locked = [tree[first.pos],tree[tree[first.pos]]]
	s.foes[-2].warning = 2
	game.refresh()
	var before = run.History.snapshot(s)
	var original = s.anchor
	await tap("scan")
	await capture("v0652_confirm")
	press(KEY_V,true)
	press(KEY_SPACE)
	press(KEY_ESCAPE)
	assert(s==before and not game.intel.shown)
	press(KEY_V)
	press(KEY_ENTER)
	press(KEY_V,true)
	assert(game.intel.visible(s) and is_same(original,s.anchor))
	assert(run.history.frames.is_empty() and s.insight.turn==s.turn)
	await capture("v0652_map")
	click(game.cell(first.pos))
	assert(game.intel.selected==first.pos and game.intel.path.size()>=5)
	await capture("v0652_route")
	press(KEY_TAB)
	await capture("v0652_whole")
	click(game.cell(second.pos))
	assert(game.intel.selected==second.pos and game.lab.target==-1)
	press(KEY_TAB)
	mouse(MOUSE_BUTTON_WHEEL_UP,true)
	mouse(MOUSE_BUTTON_MIDDLE,true)
	var motion = InputEventMouseMotion.new()
	motion.position = Vector2(430,375)
	motion.relative = Vector2(10,25)
	root.push_input(motion,true)
	mouse(MOUSE_BUTTON_MIDDLE,false)
	assert(not game.cam.follow and game.cam.scale>1)
	press(KEY_X)
	click(game.cell(first.pos))
	var path = game.intel.path.duplicate()
	var pos = first.pos
	first.target = null
	first.role = 1
	s.foes.erase(first)
	click(game.cell(pos))
	click(game.cell(pos))
	assert(game.intel.path==path and s.insight.marks[pos].role==2)
	assert(s.turn==before.turn and s.rng==before.rng and s.growth==before.growth)
	await tap("scan")
	assert(not game.intel.shown)
	press(KEY_SPACE)
	assert(run.Insight.remaining(s)==2)
	press(KEY_V)
	assert(game.intel.visible(s) and game.intel.path==path)
	await capture("v0652_stale")
	press(KEY_N)
	press(KEY_ESCAPE)
	assert(game.intel.visible(s))
	press(KEY_F2)
	await tap("tab5")
	await tap("huntpage0")
	await tap("huntpage9")
	await capture("v0652_debug")
	press(KEY_ESCAPE)
	press(KEY_Z)
	assert(run.state.insight.is_empty() and not game.intel.shown and run.Insight.used(run.state,0))
	press(KEY_V)
	assert(game.overlay=="" and not game.intel.shown)
	for i in 5: press(KEY_SPACE)
	press(KEY_V)
	assert(game.intel.visible(run.state))
	press(KEY_N)
	press(KEY_ENTER)
	assert(run.state.insight_spent[1]==3 and run.state.insight.is_empty() and not game.intel.shown)
	press(KEY_R)
	press(KEY_ENTER)
	assert(run.state.insight_spent.is_empty() and not game.intel.shown)
	# Actual assignments on the standard field, in addition to the overlap fixture.
	assert(run.campaign(923,legacy_rules))
	s = run.state
	s.player.pos = Vector2i(20,37)
	game.reset_view()
	assert(run.debug_edit("begin"))
	game.refresh()
	press(KEY_V)
	assert(game.overlay=="scan" and not game.intel.assigned(s))
	press(KEY_ESCAPE)
	press(KEY_SPACE)
	assert(game.intel.assigned(s))
	press(KEY_V)
	await tap("scan_confirm")
	var chosen = false
	for spot in s.insight.marks:
		if not game.cam.FRAME.grow(-16).has_point(game.cell(spot)): continue
		if run.Insight.route(run,spot).size()<4: continue
		click(game.cell(spot))
		chosen = true
		break
	assert(chosen and game.intel.path.size()>=4)
	await capture("v0652_actual")
	print("actual hunt counts (unknown, chase, block) ",s.insight.counts)
	press(KEY_F2)
	game.command("tab13")
	game.command("sc_at83")
	assert(game.scenes.active and game.run.state.insight.is_empty() and game.run.state.insight_spent.is_empty())
	press(KEY_F2)
	game.command("sc_leave")
	assert(game.run==run and s.insight.is_empty() and run.Insight.used(s,0))
	print("insight UI checks ",total," failures ",failures)
	quit(int(failures>0))
