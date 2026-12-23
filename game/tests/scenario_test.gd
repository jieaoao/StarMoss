extends SceneTree
const A = preload("res://scenes.gd")
func _init():
	call_deferred("check")

func check():
	if not OS.get_environment("APPDATA").replace("\\","/").ends_with("/checks/641"):
		printerr("必须使用隔离测试目录 checks/641")
		quit(2)
		return
	var b = A.read(A.BUILTIN)
	print("source ",b.get("core")," ",b.get("version"))
	assert(not b.is_empty() and b.core==A.OLD_CORE)
	for start in A.MARKS:
		var test = A.restore(b,start)
		var end = b.nodes.keys()[b.nodes.keys().find(start)+1]
		for i in range(start,end):
			for choice in b.claims.get(i,[]): assert(test.claim(choice))
			assert(A.act(test,b.route[i]))
		var orig = A.restore(b,end)
		assert(test.state==orig.state,"不一致 %d"%end)
	print("923 nodes and replay matched")
	var ui = load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var normal = ui.run
	var before = normal.state.duplicate(true)
	ui.command("debug")
	ui.command("tab13")
	await process_frame
	await process_frame
	assert(ui.scenes.title.visible)
	ui.command("sc_at83")
	assert(ui.run.state.turn==83 and ui.scenes.active and ui.overlay=="")
	ui.step(Vector2i.ZERO,"wait")
	var after = ui.run.state.duplicate(true)
	ui.command("undo")
	assert(ui.run.state.turn==83)
	ui.step(Vector2i.ZERO,"wait")
	assert(ui.run.state==after)
	ui.command("reset")
	assert(ui.run.state.turn==83)
	ui.command("debug")
	ui.command("sc_mode2")
	ui.command("sc_at76")
	ui.command("debug")
	ui.command("tab0")
	ui.command("power+")
	# Node 76 now crosses directly into gather. Keep history for this fork experiment.
	ui.command("clear_gather")
	ui.command("sc_back")
	ui.command("sc_v")
	ui.command("sc_wall")
	ui.command("sc_foe")
	ui.command("debug")
	ui.step(Vector2i.UP,"attack")
	assert(ui.run.state.turn==77)
	ui.command("undo")
	for d in ui.run.DIRS:
		if ui.run.can_act(d):
			ui.step(d,"move")
			break
	assert(ui.run.state.turn==77)
	ui.command("debug")
	ui.command("sc_save")
	assert(ui.scenes.book.nodes.has(77))
	var expected = ui.run.state.duplicate(true)
	ui.command("sc_at77")
	assert(ui.run.state==expected)
	ui.command("debug")
	ui.command("sc_mode1")
	ui.command("sc_at0")
	assert(ui.run.state.turn==0)
	ui.command("debug")
	ui.command("sc_leave")
	assert(ui.run==normal and ui.run.state==before)
	assert(not FileAccess.file_exists(ui.profiles.bank.path(1)))
	assert(A.read(A.BUILTIN)==b)
	print("takeover, rewind, reset, edit, fork, return PASS")
	quit()
