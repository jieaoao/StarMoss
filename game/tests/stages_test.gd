extends SceneTree
const Run = preload("res://core/run.gd")
var run = Run.new()

func _init():
	var r = run.Settings.defaults()
	r.merge({"spawn_enabled":false,"power":99,"pierce":5,"movement":false,"hunt_limit":false,
		"gather_time":1,"pack_time":1,"rage_time":1,"hunt_rest":2,"hunt_cool":4,"hunt_warning":4},true)
	run.start(["PEEE"],r)
	var s = run.state
	s.rules.alert_pct = 95
	s.hunt.value = 93
	assert(s.hunt.value<run.Hunt.alert(s.rules) and run.Hunt.possible(s)==6)
	run.attack(Vector2i.RIGHT)
	assert(s.hunt.phase=="active" and s.hunt.left==1 and s.hunt.kills==0 and s.hunt.recent.is_empty())
	for i in 3:
		assert(s.hunt.stage==i)
		run.wait_turn()
	assert(s.hunt.phase=="rest" and s.hunt.completed==1)
	for i in 6: run.wait_turn()
	assert(s.hunt.phase=="normal" and s.hunt.value==2)
	run.start(["..E..",".....","E.P.E",".....","..E.."],r)
	s = run.state
	s.rules.gather_seats = 4
	s.rules.pack_seats = 1
	s.rules.rage_seats = 1
	run.debug_edit("begin")
	for i in 3:
		run.wait_turn()
		assert(s.foes.all(func(f): return f.warning==4-i))
	assert(s.foes.all(func(f): return f.tired and not f.wild))
	run.wait_turn()
	assert(not run.events.any(func(e): return e.type=="signal"))
	run.wait_turn()
	assert(s.stats.damage==48 and s.foes.all(func(f): return not f.tired))
	assert(s.hunt.metrics[3].damage==48)
	run.wait_turn()
	assert(run.events.any(func(e): return e.type=="signal") or s.foes.all(func(f): return f.sent))
	run.start(["P"],r)
	s = run.state
	assert(run.Hunt.pulse(s,1)==0 and run.Hunt.pulse(s,2)==6 and run.Hunt.pulse(s,3)==0)
	for i in 6: run.Hunt.pulse(s,0)
	assert(run.Hunt.pulse(s,15)==18)
	run.Hunt.enter(run,"cool")
	s.hunt.value = 99
	for i in 4: run.wait_turn()
	assert(s.hunt.phase=="normal" and s.hunt.value==99)
	run.wait_turn()
	assert(s.hunt.phase=="active")
	r.spawn_enabled = true
	run.start(["P."],r)
	run.debug_edit("begin")
	assert(run.Spawn.candidates(run).is_empty() and run.Spawn.batch(run)==0)
	print("stages PASS")
	quit()
