extends "res://tests/scene_test.gd"

func mouse(button,down):
	var e = InputEventMouseButton.new()
	e.position = Vector2(412,391)
	e.button_index = button
	e.pressed = down
	root.push_input(e,true)

func shot(id):
	await capture("v061_"+id)

func benchmark():
	var start = Time.get_ticks_usec()
	for i in 30:
		game.queue_redraw()
		await RenderingServer.frame_post_draw
	print("overview ",game.run.state.board.w," average frame ms ",(Time.get_ticks_usec()-start)/30000.0)

func test():
	game = Main.new()
	sandbox_profiles()
	root.add_child(game)
	game.sound = false
	var run = game.run
	game.atlas.profile = "user://test_only_atlas.cfg"
	await shot("start")
	var pic = root.get_texture().get_image()
	var pixels = {}
	for x in range(50,900,3):
		for y in range(120,710,4):
			var rgb = pic.get_pixel(x,y).to_html(false)
			pixels[rgb] = pixels.get(rgb,0)+1
	check(pixels.get("090e1a",0)<2000,"floor visible at spawn")
	check(run.state.foes.size()==80 and run.state.board.w==40 and run.state.board.h==75,"default")
	press(KEY_F2)
	await tap("tab9")
	await tap("map_seed")
	for code in [KEY_6,KEY_0,KEY_2,KEY_ENTER]: press(code)
	await tap("map_tab1")
	await tap("map_gates+")
	await tap("map_gates+")
	await shot("terrain")
	await tap("map_tab2")
	await shot("population")
	await tap("map_save")
	await tap("map_defaults")
	await tap("map_load")
	check(game.atlas.pending.gates==2 and game.atlas.draft.seed==602,"preset")
	await tap("map_new")
	await tap("map_tab0")
	check(run.state.board.seed==602 and run.state.board.exits.size()==2,"fixed seed")
	var edges = run.state.edges
	await tap("map_apply")
	check(edges==run.state.edges,"same")
	await shot("atlas")
	await tap("map_tab4")
	await shot("report")
	await tap("map_tab3")
	await tap("map_view_shortest")
	await tap("map_view_hot")
	await shot("layers")
	press(KEY_ESCAPE)
	var before = run.History.snapshot(run.state)
	press(KEY_TAB)
	await shot("route")
	await benchmark()
	check(game.cam.overview and game.cam.FRAME.has_point(game.cell(Vector2i.ZERO)) and game.cam.FRAME.has_point(game.cell(Vector2i(39,74))),"fit")
	click(game.cell(run.state.foes[3].pos))
	check(game.lab.target==run.state.foes[3].id,"select")
	click(game.cell(run.state.player.pos))
	press(KEY_TAB)
	mouse(MOUSE_BUTTON_WHEEL_UP,true)
	var follow_zoom = game.cam.scale
	check(follow_zoom>1 and game.cam.follow,"wheel keeps following")
	var player = run.state.player.pos
	check(is_equal_approx(game.cell(player).x,game.cam.FRAME.get_center().x),"zoom centered on player")
	press(KEY_D)
	check(run.state.player.pos==player+Vector2i.RIGHT and is_equal_approx(game.cell(run.state.player.pos).x,game.cam.FRAME.get_center().x),"follow after move")
	press(KEY_Z)
	check(game.cam.follow and game.cam.scale==follow_zoom and run.state==before,"follow after rewind")
	press(KEY_TAB)
	press(KEY_TAB)
	check(game.cam.follow and game.cam.scale==follow_zoom,"tab restores zoom")
	mouse(MOUSE_BUTTON_WHEEL_DOWN,true)
	check(game.cam.follow and is_equal_approx(game.cam.scale,1.0),"zoom out keeps following")
	mouse(MOUSE_BUTTON_WHEEL_UP,true)
	var old = game.cam.offset
	mouse(MOUSE_BUTTON_MIDDLE,true)
	var drag = InputEventMouseMotion.new()
	drag.position = Vector2(462,431)
	drag.relative = Vector2(50,40)
	root.push_input(drag,true)
	mouse(MOUSE_BUTTON_MIDDLE,false)
	check(game.cam.scale>1 and game.cam.offset!=old and not game.cam.follow,"zoom and pan")
	await shot("zoom")
	var cursor = Vector2(412,391)
	var anchor = (cursor-game.cam.offset)/game.cam.scale
	mouse(MOUSE_BUTTON_WHEEL_UP,true)
	var free_zoom = game.cam.scale
	check(not game.cam.follow and free_zoom>follow_zoom and anchor.is_equal_approx((cursor-game.cam.offset)/free_zoom),"free zoom under pointer")
	press(KEY_X)
	check(game.cam.follow and game.cam.scale==free_zoom and is_equal_approx(game.cell(player).x,game.cam.FRAME.get_center().x),"X keeps free zoom")
	mouse(MOUSE_BUTTON_WHEEL_DOWN,true)
	check(game.cam.follow and is_equal_approx(game.cam.scale,follow_zoom) and before==run.state and not run.history.frames.size(),"pure")
	await shot("follow")
	press(KEY_F2)
	await tap("map_view_hot")
	await tap("map_view_shortest")
	await tap("map_tab0")
	await tap("map_shop")
	press(KEY_ESCAPE)
	press(KEY_SPACE)
	var n = run.history.frames.size()
	press(KEY_F)
	await shot("shop")
	check(game.overlay=="facility","shop dialog")
	press(KEY_ESCAPE)
	check(not game.overlay and n==run.history.frames.size(),"free view")
	press(KEY_F2)
	await tap("map_size5")
	await tap("map_apply")
	press(KEY_ESCAPE)
	press(KEY_TAB)
	await shot("huge")
	await benchmark()
	check(run.state.foes.size()==288 and game.cam.FRAME.has_point(game.cell(Vector2i(89,119))),"stress fit")
	press(KEY_F2)
	await tap("map_fixed")
	check(run.state.board.is_empty() and run.state.foes.size()==15,"old")
	await tap("map_tab0")
	await tap("map_load")
	await tap("map_new")
	await tap("tab0")
	await tap("invincible")
	await tap("tab9")
	await tap("map_exit")
	await tap("tab8")
	await tap("begin")
	press(KEY_ESCAPE)
	for i in 10: press(KEY_SPACE)
	await create_timer(0.6).timeout
	await shot("wild")
	press(KEY_F2)
	await tap("tab9")
	await tap("map_tab4")
	await shot("pressure")
	await tap("map_tab0")
	await tap("map_new")
	check(run.state.invincible,"new map retains invincible")
	await tap("tab9")
	await tap("map_tab0")
	press(KEY_ESCAPE)
	if DisplayServer.get_name()!="headless": root.size = Vector2i(960,600)
	await create_timer(0.35).timeout
	await shot("window")
	if DisplayServer.get_name()!="headless": root.size = Vector2i(1280,800)
	await create_timer(0.25).timeout
	for i in 14:
		var s = run.state
		var b = s.board
		if b.kind=="field":
			press(KEY_F2)
			await tap("map_exit")
			press(KEY_ESCAPE)
			if i==0:
				var prev = b.shortest[-2]
				s.player.pos = prev
				var dir = b.shortest.back()-prev
				press([KEY_W,KEY_D,KEY_S,KEY_A][run.DIRS.find(dir)])
				await shot("exit")
				check(game.overlay=="exit","auto exit")
				press(KEY_ESCAPE)
				check(run.history.frames.size()==1 and not game.overlay,"cancel")
				press(KEY_Z)
				check(run.state.player.pos==prev,"undo exit")
				press([KEY_W,KEY_D,KEY_S,KEY_A][run.DIRS.find(dir)])
			else:
				press(KEY_F)
		else:
			if i<5: await shot(b.kind)
			for step in 9:
				press(KEY_W)
				if b.kind=="boss" and step==3:
					press(KEY_F)
					check(game.overlay=="facility","boss interact")
					press(KEY_ENTER)
					check(s.defeated,"boss down")
		check(game.overlay=="exit","door %d"%i)
		var turn = run.state.turn
		press(KEY_ENTER)
		press(KEY_D)
		if i==0:
			await create_timer(0.21).timeout
			await shot("transition")
		for j in 100:
			if not game.transition: break
			await create_timer(0.02).timeout
		check(run.state.turn==turn and run.history.frames.is_empty() and game.cam.follow,"no tick")
		if run.state.ended: break
	await create_timer(0.25).timeout
	await shot("final")
	check(game.overlay=="final" and run.state.cleared==9 and run.state.stages_done==3,"final")
	await tap("next_record")
	check(game.atlas.page==1,"browse")
	press(KEY_ENTER)
	check(not run.state.ended and run.state.turn==0 and not game.overlay,"new run")
	print("World scene checks ",total," failed ",failures)
	quit(int(failures>0))
