extends SceneTree

const Run = preload("res://core/run.gd")
const A = Run.Anchor
var run = Run.new()

func rules():
	var r = Run.Settings.defaults()
	r.time_v2 = false # v0.6.5.1 B/N contract
	r.merge({"hunt_max":1,"spawn_enabled":false,"movement":false,"attacks":false,
		"gather_time":2,"pack_time":2,"rage_time":2,"first_xp":1,"xp_step":0,
		"hunt_rest":1,"hunt_cool":1,"base_gold":3,"base_xp":5},true)
	return r

func _init():
	snapshots()
	claims()
	deaths()
	awards()
	travel()
	replay()
	print("anchor PASS")
	quit()

func snapshots():
	var r = rules()
	run.start(["Po.E"],r)
	assert(run.act(Vector2i.RIGHT))
	var s = run.state
	var a = s.anchor
	assert(a.turn==1 and a.log==s.log and a.growth.pending.size()==1 and a.beans.is_empty())
	assert(a.foes[0].wild and a.foes==s.foes and not is_same(a.foes[0].locked,s.foes[0].locked))
	for k in ["anchor","history","board","map","edges","records"]: assert(not a.has(k))
	assert(run.history.frames.is_empty())
	run.forecast()
	assert(run.wait_turn() and run.history.frames.size()==1)
	assert(is_same(run.history.frames[0].anchor,a))
	var before = Run.History.snapshot(s)
	assert(A.cover(s) and not A.cover(s))
	assert(s.turn==before.turn and s.rng==before.rng and s.foes==before.foes and run.history.frames.size()==1)
	assert(s.anchor.turn==2 and s.hunt.covered)
	assert(run.rewind() and is_same(run.state.anchor,a) and A.can_cover(run.state))
	for i in 4: assert(run.wait_turn())
	assert(run.state.hunt.stage==2 and is_same(run.state.anchor,a) and not run.rewind())
	assert(A.restore(run))
	s = run.state
	assert(s.turn==1 and s.hunt.stage==0 and s.hunt.retry=="manual" and s.anchor.is_empty())
	assert(s.foes==a.foes and s.growth==a.growth and s.player==a.player and not run.rewind())
	assert(not A.restore(run) and not A.cover(s))
	assert(run.wait_turn() and run.rewind() and run.state.hunt.retry=="manual")
	for k in ["anchor_enabled","anchor_enabled","anchor_xp_pct"]: assert(run.debug_edit(k,1))
	assert(not A.restore(run) and run.state.hunt.cut_xp==25)
	r.anchor_enabled = false
	run.start(["P"],r)
	assert(run.wait_turn() and run.debug_edit("anchor_enabled") and not A.restore(run))
	print("snapshot, coverage, cross-stage and switch PASS")

func claims():
	run.start(["Poo."],rules())
	assert(run.wait_turn())
	var s = run.state
	var first = s.anchor
	assert(run.act(Vector2i.RIGHT) and is_same(first,s.anchor))
	assert(not run.claim(5) and is_same(first,s.anchor))
	assert(run.claim(0) and s.anchor.turn==2 and A.can_cover(s) and not run.rewind())
	assert(run.act(Vector2i.RIGHT) and A.cover(s))
	var covered = s.anchor
	assert(run.debug_edit("anchor_enabled") and run.claim(1))
	assert(not is_same(s.anchor,covered) and run.debug_edit("anchor_enabled"))
	var confirmed = s.growth.duplicate(true)
	assert(not A.can_cover(s) and not run.rewind() and run.wait_turn())
	assert(A.restore(run) and run.state.growth==confirmed and not run.claim(1))
	Run.Growth.grant(run.state,1)
	assert(run.claim(2) and not A.restore(run) and run.state.hunt.retry=="manual")
	print("upgrade boundary PASS")

func deaths():
	for enabled in [true,false]:
		for cap in [0,5]:
			var r = rules()
			r.anchor_enabled = enabled
			r.capacity = cap
			run.start(["PE"],r)
			run.state.player.hp = 1
			for i in 6: assert(run.wait_turn())
			assert(run.state.hunt.left==1 and run.state.hunt.stage==2)
			assert(run.act(Vector2i.RIGHT))
			var s = run.state
			assert(not s.ended and s.player.hp==0 and s.hunt.completed==0 and s.hunt.receipt.is_empty())
			assert(s.gold==0 and not A.can_cover(s) and A.available(s)==enabled)
			if cap:
				assert(run.rewind() and run.state.hunt.retry=="" and run.act(Vector2i.RIGHT))
			else: assert(not run.rewind())
			assert(A.restore(run)==enabled)
			if enabled:
				assert(run.state.hunt.retry=="death" and run.state.turn==1 and not run.rewind())
				assert(run.act(Vector2i.RIGHT) and not A.restore(run))
			run.finish()
			assert(run.state.ended and not A.restore(run) and not run.rewind())
	run.start(["PE"],rules())
	run.state.player.hp = 1
	assert(run.wait_turn() and A.restore(run) and run.act(Vector2i.RIGHT))
	assert(not A.restore(run) and run.rewind() and run.state.hunt.retry=="manual")
	# Last action death, retry, then actually survive and receive exactly one net award.
	run.start(["PE"],rules())
	run.state.player.hp = 1
	for i in 6: assert(run.wait_turn())
	assert(run.act(Vector2i.RIGHT) and A.restore(run))
	for i in 6: assert(run.wait_turn())
	assert(run.state.hunt.completed==1 and run.state.gold==2 and run.state.growth.pending.size()==4)
	assert(run.state.hunt.metrics[2].retry=="death" and run.state.hunt.metrics[0].return_used=="death")
	run.start(["PE"],rules())
	run.state.player.hp = 1
	assert(run.wait_turn() and run.act(Vector2i.RIGHT) and A.available(run.state))
	run.finish()
	assert(run.state.anchor.is_empty() and not run.rewind())
	run.start(["PE"],rules())
	run.state.player.hp = 1
	assert(run.act(Vector2i.RIGHT) and run.state.anchor.is_empty())
	print("death matrix and forfeiture PASS")

func awards():
	for use in [false,true]:
		var r = rules()
		for key in ["clear_gather","clear_pack","clear_rage","clear_reward"]: r[key] = false
		r.capacity = 12
		run.start(["P"],r)
		run.state.gold = 41
		assert(run.wait_turn() and run.rewind() and run.state.anchor.is_empty())
		assert(run.wait_turn() and run.wait_turn())
		if use: assert(A.restore(run) and not run.rewind())
		else: assert(A.cover(run.state))
		while run.state.hunt.phase=="active": assert(run.wait_turn())
		var s = run.state
		var gold = 2 if use else 3
		var xp = 4 if use else 5
		assert(s.gold==41+gold and s.stats.earned==gold and s.growth.pending.size()==xp)
		assert(s.hunt.metrics[2].xp==xp and s.hunt.metrics[2].gold==gold and s.anchor.is_empty())
		assert(s.hunt.metrics[2].retry==("manual" if use else ""))
		var paid = Run.History.snapshot(s)
		Run.Hunt.finish(run)
		Run.Hunt.pay(s,false)
		assert(s==paid and run.rewind() and run.state.gold==41)
		assert(A.available(run.state)==(not use) and run.wait_turn() and run.state==paid)
		for i in 3: assert(run.wait_turn())
		assert(run.state.hunt.started==2 and A.can_cover(run.state) and run.state.hunt.cut_gold==0)
	for pair in [[1,1],[0,0],[3,5],[2,6]]:
		var r = rules()
		r.base_gold = pair[0]
		r.base_xp = pair[1]
		run.start(["P"],r)
		assert(run.wait_turn() and A.restore(run))
		var s = run.state
		var net = Run.Hunt.prize(s)
		assert(net==[pair[0]-roundi(pair[0]*0.25),pair[1]-roundi(pair[1]*0.25)])
		s.rules.hunt_bonus = false
		assert(Run.Hunt.prize(s)==[0,0])
	var r = rules()
	r.anchor_gold_pct = 100
	r.anchor_xp_pct = 0
	run.start(["P"],r)
	assert(run.wait_turn() and A.restore(run) and run.debug_edit("stop"))
	assert(run.state.stats.earned==0 and run.state.growth.pending.size()==5)
	print("settlement, replay, rounding and next round PASS")

func travel():
	for elapsed in [4,6]:
		var r = rules()
		r.base_gold = 7
		r.base_xp = 11
		assert(run.campaign(923,r))
		var s = run.state
		s.foes = []
		s.beans = {}
		var gate = s.board.exits.keys()[0]
		s.player.pos = s.board.adj[gate][0]
		assert(run.wait_turn() and A.restore(run))
		s = run.state
		s.hunt.kills = r.kills_1
		for i in elapsed-1: assert(run.wait_turn())
		assert(run.act(gate-s.player.pos))
		var before = Run.History.snapshot(s)
		for i in 3: Run.Hunt.prize(s,true)
		assert(s==before)
		var gold = 2 if elapsed==4 else 6
		var xp = 4 if elapsed==4 else 11+r.xp_1-roundi((11+r.xp_1)*0.25)
		assert(run.World.travel(run))
		s = run.state
		var m = s.records[0].hunt_phases[2]
		assert(m.early==int(elapsed==4) and m.retry=="manual" and m.gold==gold and m.xp==xp)
		assert(s.gold==gold and s.stats.earned==gold and s.growth.pending.size()==xp)
		assert(s.anchor.is_empty() and not run.rewind() and not run.World.travel(run))
	print("early and last-step exit PASS")

func replay():
	var r = rules()
	r.power = 99
	r.kill_xp = 2
	r.spawn_enabled = true
	r.wild_interval = 1
	r.gather_spawn = 1
	r.gather_time = 5
	run.start(["PE........","..........","..........","..........",".........."],r)
	assert(run.wait_turn())
	var start = run.state.anchor
	assert(run.attack(Vector2i.RIGHT) and run.act(Vector2i.RIGHT))
	var branch = Run.History.snapshot(run.state)
	assert(branch.gold>=r.drop and branch.stats.combat==2 and branch.growth.pending.size()==2)
	assert(branch.rng!=start.rng and branch.growth.rolls!=start.growth.rolls)
	assert(A.restore(run) and run.state.gold==0 and run.state.growth.level==1)
	assert(run.state.rng==start.rng and run.state.growth.rolls==start.growth.rolls)
	assert(run.attack(Vector2i.RIGHT) and run.act(Vector2i.RIGHT))
	for k in ["foes","player","rng","stats","growth","coins","beans","next_id","contacts","spawn_left","gold"]:
		assert(run.state[k]==branch[k],k)
	print("branch rollback and deterministic replay PASS")
