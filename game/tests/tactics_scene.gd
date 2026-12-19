extends "res://tests/scene_test.gd"

func test():
	game = Main.new()
	sandbox_profiles()
	var bank = game.profiles.bank
	var old = bank.defaults()
	old.rules.aggro_max = 4
	old.rules.search_time = 9
	old.rules.power = 19
	for k in bank.Settings.TACTICS: old.rules.erase(k)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(bank.folder))
	var cfg = ConfigFile.new()
	cfg.set_value("preset","data",old)
	cfg.save(bank.path(5))
	var old_hash = FileAccess.get_md5(bank.path(5))
	root.add_child(game)
	var run = game.run
	press(KEY_F2)
	await read_slot(5)
	var r = run.state.rules
	check(r.aggro_max==4 and r.search_time==9 and r.power==19 and r.tactics,"063 custom settings")
	await read_slot(-2)
	check(not run.state.rules.tactics and run.state.rules.aggro_max==3,"previous defaults")
	await read_slot(0)
	check(run.state.rules.tactics and run.state.rules.aggro_max==5 and run.state.rules.attack_max==2,"064 defaults")
	await tap("tab12")
	await tap("plan4")
	await tap("plan_apply")
	check(run.state.rules.tactics and run.state.rules.power==11 and run.state.foes.size()==40,"new 03 shortcut")
	await tap("brain0")
	await capture("v064_sense")
	for id in ["broadcast","signal_range+","memory_steps+","sweep_steps+","chase_range+","sight+"]:
		await tap(id)
	await tap("brain1")
	for id in ["aggro_max+","attack_max+","seat_guard+","attack_rest+","dry_steps+","wait_bonus+"]:
		await tap(id)
	await tap("brain2")
	await capture("v064_roles")
	for id in ["yield_lane","front_count+","front_max+","flank_max+","reserve_max+","plan_radius+","yield_rest+"]:
		await tap(id)
	await tap("brain3")
	for k in game.lab.brain.VIEWS:
		if not game.lab.layers.get(k,false): await tap("view_"+k)
	await capture("v064_layers")
	var tuned = game.profiles.capture(game)
	check(tuned.rules.aggro_max==6 and tuned.rules.attack_max==3 and tuned.rules.front_count==3 and not tuned.rules.yield_lane and not tuned.rules.broadcast,"edit")
	await tap("tab10")
	await tap("slot4")
	await tap("slot_write")
	check(bank.read(4).data==tuned and bank.read(1).data==tuned,"manual + auto")
	press(KEY_ESCAPE)
	press(KEY_R)
	press(KEY_ENTER)
	check(tuned==game.profiles.capture(game),"R")
	game.queue_free()
	await process_frame
	game = Main.new()
	game.profiles.bank.folder = bank.folder
	root.add_child(game)
	run = game.run
	check(game.profiles.capture(game)==tuned,"restart")
	press(KEY_F2)
	await read_slot(0)
	await read_slot(4)
	check(game.profiles.capture(game)==tuned and FileAccess.get_md5(bank.path(5))==old_hash,"old intact + new roundtrip")
	press(KEY_ESCAPE)
	run.start(["...........",".....E.....","...........","..E..P..E..","...........","....E..E...","..........."],run.state.rules)
	game.reset_view()
	press(KEY_SPACE)
	var before = run.History.snapshot(run.state)
	await capture("v064_marks")
	press(KEY_F2)
	await tap("tab12")
	await tap("brain1")
	await capture("v064_limits")
	check(run.state==before,"pause with overlays")
	press(KEY_ESCAPE)
	press(KEY_Z)
	check(run.state.turn==0,"undo")
	press(KEY_SPACE)
	check(run.state==before,"same replay")
	print("Tactics UI checks ",total," failed ",failures)
	quit(int(failures>0))
