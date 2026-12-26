extends SceneTree

const Run = preload("res://core/run.gd")
const Vision = preload("res://core/vision.gd")

func _init():
	var run = Run.new()
	var r = Run.Settings.defaults()
	r.hunt_limit = false
	r.spawn_enabled = false
	var edges = []
	for i in 9: edges.append("           ")
	edges[1][2] = "|"
	run.start(["E....",".....","....E","..P.."],r,edges)
	var s = run.state
	var f = s.foes[0]
	var other = s.foes[1]
	var before = Run.History.snapshot(s)
	var empty = Vision.build(run)
	assert(empty.next.is_empty() and empty.goals.is_empty() and empty.race.is_empty() and s==before)
	f.role = 2
	f.aim = Vector2i(2,1)
	f.target = f.aim
	f.wait = 1
	f.last = s.player.pos
	var ordinary = Vision.build(run,f.id)
	assert(ordinary.route.size()==4 and ordinary.route[1]==Vector2i(0,1))
	assert(ordinary.race and ordinary.race.hero>0 and ordinary.race.foe>0)
	assert(ordinary.goals[f.aim]==1 and ordinary.next.has(Vector2i(0,1)))
	assert(not ordinary.tracks and not ordinary.danger)
	for i in range(1,ordinary.route.size()): assert(run.can_cross(ordinary.route[i-1],ordinary.route[i]))
	assert(run.debug_edit("begin") and run.Deep.begin(run))
	f.role = 2
	f.aim = Vector2i(2,1)
	f.target = f.aim
	f.last = s.player.pos
	f.wait = 1
	f.slot = true
	other.warning = 1
	other.locked = [Vector2i(0,1)]
	before = Run.History.snapshot(s)
	var enhanced = Vision.build(run,f.id)
	assert(enhanced.danger.size()>0 and enhanced.locked.has(Vector2i(0,1)))
	assert(not enhanced.next.has(Vector2i(0,1)) and not enhanced.danger.has(Vector2i(0,1)))
	assert(not enhanced.danger.has(Vector2i(1,0)) and s==before)
	assert(run.history.frames.is_empty() and run.events.is_empty())
	print("vision junction, wall, attack precedence PASS")
	for seed_value in [923,924]:
		var control = Run.new()
		assert(run.campaign(seed_value) and control.campaign(seed_value))
		for model in [run,control]:
			model.state.invincible = true
			model.state.rules.hunt_limit = false
		for i in 28:
			for model in [run,control]:
				if i==4: assert(model.debug_edit("begin"))
				if i==7: assert(model.Deep.begin(model))
				if i==14:
					assert(model.rewind() and model.rewind() and model.Deep.stop(model))
			var a = Run.History.snapshot(run.state)
			var v = Vision.build(run,run.state.foes[0].id)
			assert(run.state==a and run.history.frames.size()==control.history.frames.size())
			if not a.deep: assert(v.tracks.is_empty() and v.danger.is_empty())
			var d = run.state.board.adj[run.state.player.pos][0]-run.state.player.pos
			for model in [run,control]:
				if i%4==1 and model.can_fire(): assert(model.attack(d))
				elif i%2==0: assert(model.act(d))
				else: assert(model.wait_turn())
			assert(run.state==control.state and run.events==control.events)
	print("vision on/off: two seeds x 28 paired actions identical, including RNG, reward, rewind PASS")
	quit()
