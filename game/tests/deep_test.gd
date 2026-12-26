extends SceneTree

const Run = preload("res://core/run.gd")
const D = Run.Deep
const A = Run.Anchor
const R = Vector2i.RIGHT
var run = Run.new()

func rules():
	var r = Run.Settings.defaults()
	r.merge({"movement":false,"attacks":false,"spawn_enabled":false,"hunt_limit":false},true)
	return r

func waits(n):
	for i in n: assert(run.wait_turn())

func _init():
	limits()
	boundary()
	retry_full()
	retry_partial()
	trajectories()
	replay()
	print("deep PASS")
	quit()

func limits():
	var r = rules()
	r.deep_initial = 60
	r.hunt_max = 4
	run.start(["P.."],r)
	assert(not D.begin(run))
	waits(3)
	assert(run.history.frames.size()==1 and run.rewind() and not run.rewind())
	waits(2)
	var s = run.state
	assert(s.focus==60 and s.anchor.focus==60 and not run.rewind())
	assert(not A.cover(s) and not A.restore(run) and not D.begin(run))
	waits(4)
	assert(run.history.frames.size()==3 and s.focus==80)
	for i in 3: assert(run.rewind())
	assert(not run.rewind() and run.state.focus==65)
	waits(4)
	assert(not run.rewind() and run.state.hunt.stage==1)
	waits(3)
	assert(D.begin(run) and not run.rewind() and run.state.focus==0)
	waits(8)
	assert(D.full(run.state) and not run.wait_turn() and run.state.focus==0)
	for i in 8: assert(run.rewind())
	assert(not run.rewind() and run.state.deep and run.state.focus==0 and run.state.hunt.stage==1)
	assert(D.stop(run) and not D.begin(run) and run.history.frames.is_empty())
	waits(12)
	assert(run.state.hunt.phase=="rest" and run.state.focus==60 and not run.rewind())
	waits(2)
	assert(run.state.focus==60 and run.history.frames.size()==1)
	print("ordinary 1/3/1, cost, charge, trial depth PASS")

func boundary():
	var r = rules()
	r.gather_time = 2
	r.pack_time = 2
	r.rage_time = 2
	r.clear_reward = false
	for limit in [6,8]:
		r.deep_depth = limit
		run.start(["PE"],r)
		run.state.player.hp = 1
		assert(run.debug_edit("begin") and D.begin(run))
		waits(5)
		assert(D.last(run.state) and run.act(R))
		assert(run.state.player.hp==0 and run.state.deep and not run.state.hunt.receipt and run.state.focus==0)
		assert(run.rewind() and run.state.player.hp==1 and run.state.hunt.stage==2)
		assert(run.wait_turn())
		var s = run.state
		assert(not s.deep and s.focus==(25 if limit==8 else 0) and s.hunt.completed==1)
		assert(not run.rewind() and s.gold==3 and s.hunt.bonus_xp==6)
		var paid = Run.History.snapshot(s)
		Run.Hunt.finish(run)
		D.settled(run)
		assert(s==paid and not D.stop(run))
	r.deep_depth = 2
	run.start(["P."],r)
	assert(run.debug_edit("begin") and D.begin(run))
	waits(2)
	assert(not run.act(-R,"move",true) and D.full(run.state))
	assert(run.act(R,"move",true) and run.state.turn==3 and run.state.focus==5)
	assert(run.rewind() and not run.state.deep and run.state.focus==0 and not run.rewind())
	r.deep_depth = 8
	r.deep_cost = 40
	r.deep_refund = 50
	run.start(["P"],r)
	assert(run.debug_edit("begin") and D.begin(run))
	assert(D.stop(run) and run.state.focus==60 and D.begin(run))
	waits(6)
	assert(run.state.focus==25)
	print("cap, exact limit, natural refund, last-step death and replay PASS")

func retry_full():
	var r = rules()
	r.gather_time = 2
	r.pack_time = 2
	r.rage_time = 2
	r.clear_gather = false
	r.clear_reward = false
	run.start(["PE"],r)
	var s = run.state
	s.growth.pending = [["power","ram","length"],["health","pierce","length"]]
	assert(run.claim(0))
	s.player.hp = 1
	s.hunt.value = r.hunt_max-1
	waits(1)
	var start = s.anchor
	assert(start.turn==1 and start.focus==100 and not start.has("anchor"))
	waits(2)
	assert(s.hunt.stage==1 and run.claim(0) and s.rules.health>r.health)
	assert(is_same(start,s.anchor) and D.begin(run))
	Run.Growth.grant(s,15)
	assert(not run.claim(0))
	s.gold = 55
	waits(2)
	s.player.hp = 1
	assert(run.act(R) and s.hunt.stage==2 and A.available(s))
	assert(A.restore(run))
	s = run.state
	assert(s.focus==100 and s.hunt.retry=="death" and s.hunt.cut_gold==25 and not s.deep)
	assert(s.growth==start.growth and s.gold==start.gold and s.stats==start.stats and s.player==start.player)
	assert(s.rules==start.rules and s.rng==start.rng and s.foes==start.foes and not run.rewind())
	assert(s.discarded.retries==1 and s.discarded.turns==5 and run.claim(1))
	assert(s.rules.pierce==r.pierce+r.bonus_pierce and D.begin(run))
	assert(run.act(R) and not A.restore(run) and run.rewind())
	waits(6)
	assert(run.state.gold==2 and run.state.hunt.bonus_xp==4 and run.state.focus==25)
	print("retry 100, original choices, reselect, second death, reduced award PASS")

func retry_partial():
	for early in [true,false]:
		var r = rules()
		r.deep_initial = 60
		r.clear_pack = false
		r.clear_rage = false
		r.clear_reward = false
		r.base_gold = 7
		r.base_xp = 11
		assert(run.campaign(923,r))
		var s = run.state
		s.foes.clear()
		s.player.pos = s.board.exits.keys()[0]
		var d = s.board.adj[s.player.pos][0]-s.player.pos
		run.spawn(s.player.pos+d)
		s.player.hp = 1
		assert(run.debug_edit("begin"))
		waits(8)
		assert(s.focus==100 and D.begin(run) and run.act(d) and A.restore(run))
		s = run.state
		assert(s.focus==60 and not D.begin(run) and not run.rewind())
		waits(14)
		if early:
			assert(D.begin(run) and run.World.travel(run))
			s = run.state
			assert(not s.deep and s.focus==0 and s.gold==2 and s.records[0].hunt_phases.back().xp==4)
			assert(not run.World.travel(run) and not run.rewind())
			assert(run.debug_edit("begin") and s.anchor.focus==0)
		else:
			waits(6)
			assert(s.gold==5 and s.hunt.bonus_xp==8 and run.rewind())
			assert(not run.state.anchor and run.state.hunt.retry=="death")
			assert(run.wait_turn() and run.state.gold==5 and run.state.hunt.bonus_xp==8)
	print("retry 60, carry across zones, early/full settlement PASS")

func trajectories():
	var r = rules()
	run.start(["P...E"],r)
	assert(run.debug_edit("begin") and D.begin(run))
	assert(run.act(R) and run.act(-R) and run.act(R))
	assert(run.attack(R) and run.wait_turn() and run.state.hunt.stage==1)
	var lines = D.tracks(run)
	assert(lines[0].size()==3 and lines[0][0]==lines[0][2] and not lines.has(1))
	for i in 3: assert(run.rewind())
	assert(run.state.hunt.stage==0 and D.tracks(run)[0].size()==2)
	assert(run.wait_turn() and D.tracks(run)[0].size()==2)
	assert(D.stop(run) and D.tracks(run).is_empty())
	print("overlapping trails, wait, attack, branching PASS")

func replay():
	var r = rules()
	r.movement = true
	r.attacks = true
	r.spawn_enabled = true
	r.gather_spawn = 1
	r.gather_time = 2
	r.pack_time = 2
	r.rage_time = 5
	r.power = 99
	r.kill_xp = 6
	r.seed = 923
	run.start(["PE........","..........","....E.....","..........","......E..."],r)
	run.state.invincible = true
	assert(run.debug_edit("begin") and D.begin(run))
	var start = Run.History.snapshot(run.state)
	assert(run.attack(R))
	waits(5)
	var after = Run.History.snapshot(run.state)
	var lines = D.tracks(run)
	assert(lines.size()>=2 and after.next_id>start.next_id and after.rng!=start.rng and after.growth.rolls!=start.growth.rolls)
	assert(not lines.has(1))
	for id in lines:
		for pair in lines[id]: assert(run.can_cross(pair[0],pair[1]))
	for i in 6: assert(run.rewind())
	assert(not run.rewind() and D.tracks(run).is_empty())
	assert(run.attack(R))
	waits(5)
	for k in after:
		if k!="discarded": assert(run.state[k]==after[k],k)
	assert(D.tracks(run)==lines and run.state.discarded.turns==6)
	print("monster trails, kill, spawn, RNG, cross-stage replay PASS")
