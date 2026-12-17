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
		var file = ProjectSettings.globalize_path("res://../checks/a_"+title+".png").simplify_path()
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
	click(1095,298)
	check(s.regions[0].steps==130 and s.regions[0].hunter=="alive","hunter stage click")
	click(180,522)
	check(s.invincible,"old debug location")
	click(1060,236)
	check(s.regions[0].steps==131,"steps")
	click(1060,360)
	check(s.regions[0].fog==8,"height")
	click(800,425)
	check(not s.regions[0].enabled,"toggle")
	click(800,425)
	click(800,552)
	check(not game.arena.boundaries,"bounds")
	click(800,552)
	press(KEY_ESCAPE)
	press(KEY_UP)
	press(KEY_UP)
	press(KEY_DOWN)
	check(run.Regions.until_fog(s,s.regions[0])==2,"preview next row")
	press(KEY_E)
	await create_timer(0.3).timeout
	await capture("fog")
	var saved = s.duplicate(true)
	await create_timer(0.7).timeout
	press(KEY_TAB)
	press(KEY_TAB)
	press(KEY_F2)
	press(KEY_ESCAPE)
	check(run.state==saved,"idle and menus")
	press(KEY_R)
	press(KEY_ENTER)
	press(KEY_F2)
	await process_frame
	await process_frame
	click(1020,298)
	for i in 2:
		click(1150,236)
	for i in 9:
		click(1060,236)
	press(KEY_ESCAPE)
	press(KEY_UP)
	check(game.hint.contains("追猎者") and run.state.regions[0].hunter=="alive","spawn alert")
	check(run.state.player.hp==5.5,"half-point fog hit")
	await capture("alert")
	press(KEY_Z)
	check(run.state.regions[0].hunter=="none","undo hunter")
	press(KEY_F2)
	await process_frame
	await process_frame
	for i in 5:
		click(361,390)
	press(KEY_ESCAPE)
	for i in 9:
		if game.overlay=="dead":
			break
		press(KEY_RIGHT if i%2==0 else KEY_LEFT)
	check(game.overlay=="dead","death dialog")
	press(KEY_Z)
	check(game.overlay=="" and run.state.player.hp>0,"undo death")
	press(KEY_R)
	press(KEY_ENTER)
	s = run.state
	press(KEY_F2)
	await process_frame
	await process_frame
	click(1111,489)
	check(s.current==2 and s.highest==2 and s.regions[2].active,"warp")
	press(KEY_ESCAPE)
	press(KEY_R)
	press(KEY_ENTER)
	press(KEY_E)
	check(run.state.current==0 and not run.state.invincible,"reset")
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
