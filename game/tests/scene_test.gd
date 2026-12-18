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

func tap(id):
	await process_frame
	await process_frame
	check(game.zones.has(id),"button "+id)
	if game.zones.has(id):
		click(game.zones[id].get_center())

func test():
	game = Main.new()
	root.add_child(game)
	await capture("v042_start")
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
	await capture("v042_preview")
	check(game.intents and game.ranges,"previews")
	click(Vector2(1080,440))
	check(run.state == original,"click undo")
	press(KEY_F2)
	await capture("v042_debug")
	press(KEY_D)
	check(run.state == original,"debug pauses")
	await tap("power+")
	check(run.state.rules.power == 11,"edit")
	await tap("near-")
	check(run.state.rules.blind==0 and run.state.rules.length==4,"min range")
	await tap("spawn")
	check(run.state.foes.size() == 16,"spawn")
	await tap("clear")
	await tap("gold")
	check(run.state.foes.size()==15 and run.state.gold==10,"clear and grant")
	await tap("tab1")
	await tap("charge_time-")
	await capture("v042_enemy")
	check(run.state.rules.charge_time==3,"enemy setting")
	game.lab.profile_path = "user://ui_test_only.cfg"
	await tap("save")
	await tap("defaults")
	check(run.state==original,"restore defaults")
	await tap("load")
	check(run.state.rules.power==11 and run.state.rules.charge_time==3 and run.state.gold==0,"load combat only")
	await tap("tab2")
	await tap("movement")
	check(not run.state.rules.movement,"disable movement")
	await tap("tab3")
	for k in game.lab.LAYERS:
		if not game.lab.layers.get(k,false):
			await tap("view_"+k)
	await capture("v042_layers")
	press(KEY_ESCAPE)
	var f = run.state.foes[0]
	click(game.cell(f.pos))
	await capture("v042_selected")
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
	check(original == run.state,"restart")
	run.start(["PE"],run.state.rules)
	run.state.player.hp = 1
	press(KEY_RIGHT)
	await capture("v042_death")
	check(game.overlay == "dead","death menu")
	press(KEY_Z)
	check(game.overlay == "" and run.state.player.hp == 1,"revive")
	press(KEY_RIGHT)
	press(KEY_ENTER)
	check(game.overlay == "ended" and run.state.ended,"end game")
	press(KEY_R)
	check(original == run.state,"replay")
	game.lab.layers = {"charge":true,"warning":true}
	press(KEY_E)
	press(KEY_Q)
	run.state.foes.clear()
	run.state.player.pos = Vector2i(26,9)
	run.spawn(Vector2i(25,7))
	press(KEY_LEFT)
	var approach = run.state.duplicate(true)
	press(KEY_UP)
	await create_timer(0.55).timeout
	await capture("v042_approach")
	check(run.state.player.hp==100 and run.state.foes[0].hp==20 and not run.state.log[0].contains("撞"),"walk up safely")
	press(KEY_Z)
	check(run.state==approach,"approach undo")
	press(KEY_UP)
	press(KEY_UP)
	check(run.state.player.hp==92 and run.state.foes[0].hp==12 and run.state.log[0].contains("你撞怪"),"player ram feedback")
	press(KEY_R)
	press(KEY_ENTER)
	run.state.foes.clear()
	run.state.rules.period = 1
	run.spawn(run.state.player.pos+Vector2i.LEFT)
	run.spawn(run.state.player.pos+Vector2i.RIGHT)
	press(KEY_LEFT)
	check(run.state.log[0].contains("怪撞你") and run.state.player.hp==84,"enemy ram feedback")
	game.age = 0.22
	check(game.location(run.state.foes[1]).x<game.cell(run.state.foes[1].pos).x,"enemy lunge")
	await create_timer(0.55).timeout
	await capture("v042_rams")
	press(KEY_R)
	press(KEY_ENTER)
	run.start(["P....E","......"],run.state.rules)
	for code in [KEY_RIGHT,KEY_LEFT,KEY_RIGHT,KEY_LEFT]:
		press(code)
	var snapshot = run.state.duplicate(true)
	await create_timer(0.6).timeout
	await capture("v042_lock")
	check(snapshot==run.state and snapshot.foes[0].warning==1,"lock pause")
	press(KEY_DOWN)
	check(run.state.player.hp==100,"dodge")
	press(KEY_Z)
	check(run.state==snapshot,"undo lock")
	press(KEY_R)
	press(KEY_ENTER)
	press(KEY_Q)
	for i in 4:
		var preview = game.markings[4][0]
		press(KEY_UP)
		check(run.events.any(func(e): return e.type=="attack" and e.cells==preview),"Q before stepping")
		check(run.state.foes[11].hp==[30,30,20,10][i],"opening hits")
	press(KEY_Q)
	await create_timer(0.6).timeout
	await capture("v042_lane")
	click(game.cell(Vector2i(14,13)))
	press(KEY_F2)
	await tap("tab3")
	await tap("view_visible")
	await tap("view_attack")
	press(KEY_ESCAPE)
	await capture("v042_inspect")
	click(game.cell(run.state.player.pos))
	check(run.state.foes.any(func(a): return a.warning==1),"default lock")
	press(KEY_LEFT)
	check(run.state.player.hp==100 and run.state.turn==5,"lane dodge")
	press(KEY_Z)
	press(KEY_UP)
	press(KEY_UP)
	check(run.state.player.hp==84 and run.state.gold==1 and run.state.growth.level==2,"lane kill")
	press(KEY_Z)
	check(run.state.gold==0 and run.state.kills==0,"undo coin")
	press(KEY_R)
	press(KEY_ENTER)
	run.start(["v","o","P"],run.state.rules)
	press(KEY_UP)
	press(KEY_UP)
	var leveled = run.state.duplicate(true)
	check(game.overlay=="" and leveled.growth.level==2 and run.history.frames.size()==2,"passive level")
	await capture("v042_level")
	click(Vector2(1100,544))
	check(game.overlay=="reward","open reward")
	press(KEY_1)
	press(KEY_RIGHT)
	press(KEY_Z)
	await capture("v042_reward")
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
	await tap("tab0")
	await capture("v042_growth_debug")
	await tap("xp")
	press(KEY_ESCAPE)
	check(run.history.frames.size()==2 and run.state.growth.pending.size()==3,"debug grant")
	press(KEY_U)
	await capture("v042_stack")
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
	await capture("v042_stats")
	check(game.overlay=="stats","stats")
	press(KEY_TAB)
	check(game.overlay=="","close stats")
	press(KEY_R)
	press(KEY_ENTER)
	game.sound = false
	game.lab.layers = {"charge":true,"warning":true}
	var replay = preload("res://tests/play.gd")
	for code in replay.ROUTE:
		while not run.state.growth.pending.is_empty():
			for key_name in replay.PRIORITY:
				var idx = run.state.growth.pending[0].find(key_name)
				if idx>=0:
					press(KEY_U)
					press(KEY_1+idx)
					press(KEY_ENTER)
					break
		press([KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT]["URDL".find(code)])
		if run.state.player.hp==0:
			break
	await create_timer(0.6).timeout
	await capture("v042_clear")
	check(run.state.foes.is_empty() and run.state.player.hp>0,"keyboard clear")
	press(KEY_Z)
	check(run.state.foes.size()==1,"undo victory")
	await create_timer(0.35).timeout
	print("Scene checks: ",total,", failed: ",failures)
	quit(1 if failures else 0)
