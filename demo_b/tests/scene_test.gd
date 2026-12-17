extends SceneTree
const Main = preload("res://ui/main.gd")
const Route = preload("res://tests/route.gd")
var game
var failures = 0
var total = 0

func _initialize():
	call_deferred("test")

func check(ok,msg):
	total += 1
	if not ok:
		failures += 1
		printerr("FAIL ",msg)

func press(code):
	var e = InputEventKey.new()
	e.pressed = true
	e.keycode = code
	root.push_input(e,true)

func click(x,y):
	var e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(x,y)
	root.push_input(e,true)

func capture(title):
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var file = ProjectSettings.globalize_path("res://../checks/b_"+title+".png").simplify_path()
		check(root.get_texture().get_image().save_png(file)==OK,title)

func test():
	game = Main.new()
	root.add_child(game)
	var run = game.run
	var s = run.state
	await capture("start")
	check(game.arena.first==62,"camera bottom")
	press(KEY_F2)
	await capture("debug")
	click(176,522)
	check(s.invincible,"invincible")
	click(1151,180)
	click(927,180)
	check(s.regions[0].tide.water==4,"height")
	click(1092,223)
	check(s.regions[0].tide.round==2 and s.regions[0].tide.remaining==45,"round")
	click(875,277)
	click(920,313)
	click(1080,365)
	click(1080,406)
	var t = s.regions[0].tide
	check(t.remaining==35 and t.target==8,"settings")
	click(910,465)
	check(t.phase==1 and t.remaining==7,"warning duration")
	click(810,517)
	check(t.phase==2 and t.remaining==12 and t.next_row==3,"trigger")
	click(780,620)
	check(not game.arena.boundaries,"bounds")
	click(780,620)
	click(929,570)
	check(s.current==1 and s.highest==1,"warp two")
	click(1120,572)
	check(s.current==2 and s.highest==2,"warp three")
	click(1100,620)
	press(KEY_ENTER)
	s = run.state
	check(s.turn==0 and s.current==0 and not s.invincible,"restart")
	press(KEY_F2)
	await process_frame
	await process_frame
	click(910,465)
	press(KEY_ESCAPE)
	await capture("warning")
	var saved = s.duplicate(true)
	await create_timer(1.3).timeout
	press(KEY_TAB)
	press(KEY_TAB)
	press(KEY_F2)
	press(KEY_ESCAPE)
	check(run.state==saved and game.arena.flashing,"idle and menus")
	for i in 8:
		press(KEY_RIGHT if i%2==0 else KEY_LEFT)
	check(s.regions[0].tide.phase==2 and s.regions[0].tide.water==0,"start rising")
	press(KEY_Z)
	check(run.state.regions[0].tide.phase==1 and run.state.regions[0].tide.remaining==1,"undo into warning")
	press(KEY_LEFT)
	for i in 4:
		press(KEY_RIGHT if i%2==0 else KEY_LEFT)
	await create_timer(0.5).timeout
	await capture("rise")
	check(run.state.regions[0].tide.water==2 and run.state.player.hp<6,"new water")
	var injured = run.state.duplicate(true)
	press(KEY_Z)
	check(run.state.regions[0].tide.water==1 and run.state.player.hp>injured.player.hp,"undo water and injury")
	press(KEY_LEFT)
	check(run.state==injured,"exact replay")
	press(KEY_F2)
	await process_frame
	await process_frame
	click(1090,516)
	press(KEY_ESCAPE)
	saved = run.state.regions[0].tide.duplicate(true)
	press(KEY_RIGHT)
	check(run.state.paused_tides and run.state.regions[0].tide==saved,"pause action")
	for i in 10:
		if game.overlay=="dead":
			break
		press(KEY_LEFT if i%2==0 else KEY_RIGHT)
	check(game.overlay=="dead","underwater death")
	press(KEY_Z)
	check(game.overlay=="" and run.state.player.hp>0,"undo death")
	press(KEY_R)
	press(KEY_ENTER)
	press(KEY_UP)
	press(KEY_UP)
	saved = run.state.duplicate(true)
	press(KEY_U)
	press(KEY_1)
	press(KEY_ESCAPE)
	check(run.state==saved and run.history.frames.size()==2,"offer preview")
	press(KEY_Z)
	press(KEY_UP)
	check(run.state==saved,"replay offer")
	press(KEY_U)
	press(KEY_1)
	press(KEY_ENTER)
	check(run.history.frames.is_empty() and run.state.regions[0].tide.remaining==58,"confirm")
	press(KEY_R)
	press(KEY_ENTER)
	var route = Route.path(run)
	for dir in route:
		var old = run.state.player.pos
		var from = run.state.current
		var key = [KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT][run.DIRS.find(dir)]
		for retry in 12:
			press(key)
			if run.state.current!=from:
				var arrival = run.state.duplicate(true)
				check(game.arena.first==arrival.player.pos.y-6,"follow")
				await capture("arrival"+str(arrival.current))
				press(KEY_Z)
				check(run.state.current==from and game.arena.first==old.y-6,"camera undo")
				press(key)
				check(run.state==arrival,"replay crossing")
			if run.state.won or run.state.player.hp<=0:
				break
			while run.state.growth.pending.size()>0:
				press(KEY_U)
				press(KEY_1+Route.choose(run))
				press(KEY_ENTER)
			if run.state.player.pos!=old:
				break
		if run.state.player.pos.y==4:
			await capture("goal")
		if run.state.won or run.state.player.hp<=0:
			break
	check(game.overlay=="won" and game.arena.first==0,"keyboard complete")
	await capture("won")
	press(KEY_Z)
	check(game.overlay=="" and not run.state.won,"undo victory")
	press([KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT][run.DIRS.find(route.back())])
	press(KEY_R)
	check(run.state.turn==0 and game.arena.first==62,"restart at finish")
	await create_timer(0.4).timeout
	print("Scene checks ",total," failed ",failures)
	quit(1 if failures else 0)
