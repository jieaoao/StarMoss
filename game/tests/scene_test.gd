extends SceneTree

const Main = preload("res://ui/main.gd")
var game
var failures = 0
var total = 0

func _initialize():
	call_deferred("test")

func check(ok, message):
	total += 1
	if not ok:
		printerr("FAIL ",message)
		failures += 1

func press(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)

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

func test():
	game = Main.new()
	root.add_child(game)
	await capture("start")
	var run = game.run
	var original = run.state.duplicate(true)
	press(KEY_DOWN)
	check(run.state == original,"wall")
	press(KEY_W)
	check(run.state.turn == 1,"keyboard move")
	await create_timer(0.32).timeout
	check(run.state.turn == 1,"paused")
	press(KEY_E)
	press(KEY_Q)
	await capture("preview")
	check(game.intents and game.ranges,"previews")
	click(Vector2(1080,440))
	check(run.state == original,"click undo")
	press(KEY_F2)
	await capture("debug")
	press(KEY_D)
	check(run.state == original,"debug pauses")
	click(Vector2(843,248))
	check(run.state.rules.power == 2,"edit")
	click(Vector2(777,525))
	check(run.state.foes.size() == 7,"spawn")
	press(KEY_ESCAPE)
	press(KEY_R)
	press(KEY_ENTER)
	check(original == run.state,"restart")
	run.start(["PE"],run.state.rules)
	run.state.player.hp = 1
	press(KEY_RIGHT)
	await capture("death")
	check(game.overlay == "dead","death menu")
	press(KEY_Z)
	check(game.overlay == "" and run.state.player.hp == 1,"revive")
	press(KEY_RIGHT)
	press(KEY_ENTER)
	check(game.overlay == "ended" and run.state.ended,"end game")
	press(KEY_R)
	check(original == run.state,"replay")
	press(KEY_UP)
	press(KEY_UP)
	var leveled = run.state.duplicate(true)
	check(game.overlay=="" and leveled.growth.level==2 and run.history.frames.size()==2,"passive level")
	await capture("level")
	click(Vector2(1100,544))
	check(game.overlay=="reward","open reward")
	press(KEY_1)
	press(KEY_RIGHT)
	press(KEY_Z)
	await capture("reward")
	check(run.state==leveled and run.history.frames.size()==2,"preview quiet")
	press(KEY_ESCAPE)
	press(KEY_U)
	press(KEY_ENTER)
	check(game.overlay=="reward" and game.selected==-1 and run.state==leveled,"reopen requires pick")
	press(KEY_ESCAPE)
	press(KEY_Z)
	check(run.state.growth.level==1 and run.state.growth.pending.is_empty(),"undo level")
	press(KEY_UP)
	check(run.state==leveled,"same choices")
	press(KEY_F2)
	await capture("growth_debug")
	click(Vector2(505,651))
	press(KEY_ESCAPE)
	check(run.history.frames.size()==2 and run.state.growth.pending.size()==3,"debug grant")
	press(KEY_U)
	await capture("stack")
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
	press(KEY_TAB)
	await capture("stats")
	check(game.overlay=="stats","stats")
	press(KEY_TAB)
	check(game.overlay=="","close stats")
	await create_timer(0.35).timeout
	print("Scene checks: ",total,", failed: ",failures)
	quit(1 if failures else 0)
