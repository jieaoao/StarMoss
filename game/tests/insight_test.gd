extends SceneTree
const Run = preload("res://core/run.gd")
const I = Run.Insight
const A = Run.Anchor
var run = Run.new()

func rules():
	var r = Run.Settings.defaults()
	r.time_v2 = false # v0.6.5.2 snapshot contract
	r.merge({"spawn_enabled":false,"attacks":false,"movement":false,"hunt_limit":false,
		"gather_time":4,"pack_time":2,"rage_time":2,"hunt_rest":1,"hunt_cool":1,
		"hunt_max":1,"capacity":30},true)
	return r

func wait_steps(n):
	for i in n: assert(run.wait_turn())

func _init():
	geometry()
	lifetime()
	rollback()
	no_barriers()
	compare()
	print("insight PASS")
	quit()

func geometry():
	var r = rules()
	r.movement = true
	var edges = []
	for i in 7: edges.append("           ")
	edges[1][2] = "|"
	run.start(["E...E",".....","E...P"],r,edges)
	assert(not I.capture(run) and run.debug_edit("begin"))
	var s = run.state
	var start = Vector2i.ZERO
	var goal = Vector2i(2,0)
	for i in 2:
		var f = s.foes[i]
		f.role = 2
		f.aim = goal
		f.target = goal
	var before = Run.History.snapshot(s)
	var anchor = s.anchor
	assert(I.capture(run) and not I.capture(run))
	var view = s.insight
	assert(view.goals[goal]==2 and view.counts==[1,0,2])
	assert(I.route(run,Vector2i(0,2)).is_empty())
	var path = I.route(run,start)
	assert(path.size()==5 and path.back()==goal)
	for i in range(1,path.size()): assert(run.can_cross(path[i-1],path[i]))
	assert(run.history.frames.is_empty() and is_same(anchor,s.anchor))
	for k in before:
		if k not in ["insight","insight_spent"]: assert(s[k]==before[k],k)
	s.foes[0].pos = Vector2i(1,1)
	s.foes[0].aim = null
	s.foes[0].role = 1
	s.foes[1].locked = [goal]
	s.foes.remove_at(0)
	run.spawn(Vector2i(0,1))
	assert(I.route(run,start)==path and view.marks[start].role==2 and view.marks[start].goal==goal)
	assert(not view.marks.has(Vector2i(0,1)) and view.marks.size()==3)
	run.start(["E.P"],r,["       ","  |    ","       "])
	assert(run.debug_edit("begin"))
	run.state.foes[0].target = Vector2i(2,0)
	assert(I.capture(run) and I.route(run,start).is_empty())
	print("frozen goals, occupancy, barriers and no target PASS")

func lifetime():
	run.start(["P.."],rules())
	wait_steps(1)
	var s = run.state
	assert(not I.capture(run) and s.insight_spent.is_empty())
	run.spawn(Vector2i(2,0))
	assert(I.capture(run) and I.remaining(s)==3)
	assert(not run.act(Vector2i.UP) and I.remaining(s)==3)
	assert(run.debug_edit("insight_enabled") and run.debug_edit("insight_enabled"))
	assert(not I.capture(run) and I.used(s,0))
	wait_steps(1)
	assert(I.remaining(s)==2 and run.history.frames[0].insight.is_empty())
	assert(A.cover(s) and s.anchor.insight.is_empty())
	Run.Growth.grant(s,5)
	assert(run.claim(0) and I.remaining(s)==2 and not I.capture(run))
	wait_steps(2)
	assert(s.insight.is_empty() and not I.capture(run))
	wait_steps(1)
	assert(s.hunt.stage==1 and I.capture(run) and I.remaining(s)==2)
	wait_steps(2)
	assert(s.hunt.stage==2 and s.insight.is_empty() and I.capture(run))
	wait_steps(2)
	assert(s.hunt.phase=="rest" and s.insight.is_empty() and not I.capture(run))
	wait_steps(3)
	assert(s.hunt.started==2 and not I.used(s,0) and I.capture(run))
	assert(run.campaign(923,rules()))
	s = run.state
	s.player.pos = s.board.exits.keys()[0]
	assert(run.debug_edit("begin") and I.capture(run))
	assert(Run.World.travel(run) and run.state.insight.is_empty() and run.state.insight_spent.is_empty())
	print("expiry, phases, switch, upgrade, next hunt, exit PASS")

func rollback():
	for death in [false,true]:
		run.start(["PE"],rules())
		run.state.player.hp = 1
		wait_steps(1)
		assert(I.capture(run))
		wait_steps(4)
		assert(I.capture(run))
		if death:
			assert(run.act(Vector2i.RIGHT) and run.state.player.hp==0 and not I.capture(run))
		assert(A.restore(run))
		var s = run.state
		assert(s.insight.is_empty() and I.used(s,0) and I.used(s,1) and not I.used(s,2))
		assert(not I.capture(run) and s.hunt.retry==("death" if death else "manual"))
		wait_steps(4)
		assert(s.hunt.stage==1 and not I.capture(run))
		wait_steps(2)
		assert(s.hunt.stage==2 and I.capture(run))
		wait_steps(1)
		assert(run.rewind() and run.state.insight.is_empty() and not I.capture(run))
	run.start(["PE"],rules())
	wait_steps(1)
	Run.Growth.grant(run.state,5)
	assert(I.capture(run) and run.claim(0) and A.restore(run) and not I.capture(run))
	print("anchor return, death retry and upgrade sync PASS")

func no_barriers():
	var r = rules()
	for key in ["clear_gather","clear_pack","clear_rage","clear_reward"]: r[key] = false
	run.start(["PE"],r)
	wait_steps(1)
	assert(I.capture(run))
	wait_steps(4)
	assert(I.capture(run))
	wait_steps(2)
	assert(I.capture(run))
	wait_steps(5)
	assert(run.state.hunt.started==2 and I.capture(run))
	for i in 12:
		assert(run.rewind() and run.state.insight.is_empty())
		assert(not I.capture(run))
	assert(run.state.turn==0 and run.state.insight_spent=={1:7,2:1})
	for i in 12:
		wait_steps(1)
		assert(not I.capture(run))
	assert(run.state.hunt.started==2 and not I.used(run.state,1))
	print("rewind through settlement and pre-trigger PASS")

func compare():
	var other = Run.new()
	var r = Run.Settings.defaults()
	r.time_v2 = false
	r.hunt_limit = false
	r.gather_spawn = 1
	r.kill_xp = 6
	r.power = 99
	r.hunt_max = 1
	r.seed = 923
	for model in [run,other]:
		model.start(["PE........","..........","..........","..........",".......E.."],r)
		model.state.invincible = true
	for i in 22:
		for model in [run,other]:
			if i==1: assert(model.attack(Vector2i.RIGHT))
			else: assert(model.wait_turn())
		var s = run.state
		if I.active(s) and not I.used(s,s.hunt.stage):
			assert(I.capture(run))
			for p in s.insight.marks: I.route(run,p)
		for k in s:
			if k not in ["insight_spent","insight"]: assert(s[k]==other.state[k],k)
		assert(run.events==other.events)
	assert(run.state.insight_spent[1]==7 and run.state.rng!=r.seed and run.state.growth.rolls.rng!=r.seed)
	print("seed 923, 22 paired actions, identical combat, RNG, rewards PASS")
