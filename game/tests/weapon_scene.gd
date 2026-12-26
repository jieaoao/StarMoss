extends "res://tests/scene_test.gd"

const A = preload("res://core/arms.gd")
const Run = preload("res://core/run.gd")

func test():
	game = Main.new()
	sandbox_profiles()
	root.add_child(game)
	game.sound = false
	await process_frame
	var run = game.run
	var bank = game.profiles.bank
	var old = game.profiles.capture(game)
	for k in run.Settings.ARMS: old.rules.erase(k)
	var c = ConfigFile.new()
	c.set_value("preset","data",old)
	DirAccess.make_dir_recursive_absolute(bank.folder)
	assert(c.save(bank.path(4))==OK and bank.read(4).data.rules==run.state.rules)
	assert(not bank.read(bank.V66).data.rules.weapon_version)
	press(KEY_F2)
	await tap("tab0")
	await tap("tab14")
	await tap("arms_page2")
	await tap("axe_base0+")
	await tap("arms_kind")
	await tap("arms_grade")
	await tap("arms_give")
	assert(game.lab.tab==14)
	assert(run.state.arms.slots[1].grade==1 and bank.read(1).data.rules.axe_base0==4)
	press(KEY_ESCAPE)
	press(KEY_E)
	assert(A.current(run.state).kind==2 and not game.intents)
	press(KEY_Q)
	assert(not run.state.arms.hand and not game.ranges)
	press(KEY_R)
	press(KEY_ENTER)
	assert(run.state.rules.axe_base0==4 and not run.state.arms.slots[1])
	assert(run.campaign(923))
	var s = run.state
	s.foes.clear()
	s.rules.spawn_enabled = false
	s.rules.movement = false
	s.rules.attacks = false
	s.rules.normal_depth = 5
	s.player.energy = 30
	var p = Vector2i(20,37)
	s.player.pos = p
	var dir = s.board.adj[p][0]-p
	var next = p+dir
	run.spawn(next)
	var f = s.foes[0]
	f.hp = 5
	f.warning = 4
	f.locked = [next,p]
	s.arms.carriers[f.id] = A.make(s,2,3)
	for k in [1,2,3]: s.arms.slots[k] = A.make(s,k,k-1)
	game.reset_view()
	game.refresh()
	press(KEY_V)
	press(KEY_2)
	assert(game.markings[4][0].has(next) and not game.vision_ui.data.carriers)
	press(KEY_4)
	assert(A.current(s).kind==3 and s.turn==0)
	press(KEY_1)
	assert(run.debug_edit("begin") and Run.Deep.begin(run))
	game.refresh()
	assert(game.vision_ui.active(game))
	assert(game.vision_ui.data.carriers.has(next))
	var snapshot = Run.History.snapshot(s)
	game.step(dir,"attack")
	assert(A.here(s).is_empty() and s.arms.floor.has(next) and not s.foes)
	A.scatter(s,next,A.make(s,3,0))
	var killed = Run.History.snapshot(s)
	game.step(dir,"move")
	assert(A.here(s).size()==2 and run.history.frames.size()==2)
	press(KEY_F)
	press(KEY_F)
	assert(game.overlay=="ground")
	press(KEY_RIGHT)
	press(KEY_3)
	assert(game.armory.pick==1)
	press(KEY_F)
	assert(game.overlay=="" and A.current(s).kind==3 and A.current(s).grade==0)
	press(KEY_G)
	assert(A.here(s).size()==3 and not s.arms.hand and s.turn==2)
	press(KEY_Z)
	assert(run.state.arms==killed.arms and game.reverse.active and game.reverse.moves.has(0))
	press(KEY_Z)
	assert(run.state.arms==snapshot.arms and game.reverse.revive.has(f.id))
	assert(not game.intel.notice)
	game.step(Vector2i.ZERO,"wait")
	assert(not game.reverse.active)
	await tap("deep")
	press(KEY_ENTER)
	assert(not game.vision_ui.data.carriers)
	s = run.state
	s.player.pos = s.board.exits.keys()[0]
	A.scatter(s,s.player.pos,A.make(s,2,0))
	game.refresh()
	press(KEY_F)
	await tap("use_site")
	assert(game.overlay=="exit")
	press(KEY_ESCAPE)
	run.Growth.grant(s,5)
	press(KEY_U)
	press(KEY_2)
	assert(game.overlay=="reward" and game.selected==1 and not s.arms.hand)
	press(KEY_ESCAPE)
	var b = game.scenes.A.create(s,"武器测试","")
	game.scenes.A.mark(b,s,"装备")
	var restored = game.scenes.A.restore(b,s.turn)
	assert(restored and restored.state.arms==s.arms)
	await lethal_push()
	print("weapon window PASS ",total," failed ",failures)
	quit(int(failures>0))

func lethal_push():
	var run = game.run
	assert(run.campaign(923))
	var s = run.state
	s.foes.clear()
	s.rules.movement = false
	s.rules.spawn_enabled = false
	s.player.energy = 30
	var p = Vector2i(20,37)
	s.player.pos = p
	run.spawn(p+Vector2i.DOWN)
	var f = s.foes[0]
	f.hp = 8
	s.arms.carriers[f.id] = A.make(s,1,1)
	s.arms.slots[1] = A.make(s,3,3)
	s.arms.slots[1].life = 100
	s.arms.hand = 1
	game.reset_view()
	game.refresh()
	var start = Run.History.snapshot(s)
	press(KEY_DOWN)
	var end = p+Vector2i.DOWN*2
	assert(s.arms.floor.has(end) and not s.foes and not s.arms.hand)
	press(KEY_Z)
	var reverse = game.reverse
	assert(run.state==start and reverse.active and reverse.hidden(game,f.id))
	assert(reverse.moves[f.id][0]==end and reverse.moves[f.id][2]>reverse.revive[f.id])
	assert(reverse.cues.any(func(c): return c[0]==end and c[1].begins_with("收回") and c[2]<reverse.revive[f.id]))
	while game.age<reverse.duration*reverse.revive[f.id]: await process_frame
	await capture("v067_lethal")
	assert(run.state==start)
	press(KEY_SPACE)
	assert(not reverse.active and run.state.turn==1)
	check(true,"lethal reverse")
