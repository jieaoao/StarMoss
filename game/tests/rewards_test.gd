extends SceneTree

const Run = preload("res://core/run.gd")
var run = Run.new()

func _init():
	for modern in [false,true]:
		run = Run.new()
		settlement(modern)
	print("rewards PASS (legacy and current)")
	quit()

func settlement(modern):
	var r = run.Settings.defaults()
	r.time_v2 = modern
	r.merge({"spawn_enabled":false,"movement":false,"hunt_max":2,"gather_time":2,"pack_time":2,"rage_time":2,"hunt_rest":1,"hunt_cool":2,"first_xp":2,"xp_step":0},true)
	run.start(["P"],r)
	var s = run.state
	for i in 8:
		assert(run.wait_turn())
		assert(run.Deep.limit(s)==((3 if s.hunt.phase=="active" else 1) if modern else 5))
		if i%2: assert(not run.rewind())
		else: assert(run.history.frames.size()==1)
	assert(s.gold==3 and s.stats.earned==3 and s.growth.pending.size()==3)
	assert(s.hunt.completed==1 and s.hunt.metrics[2].xp==6)
	for i in 3: run.wait_turn()
	assert(s.hunt.phase=="normal" and s.hunt.value==1 and run.history.frames.size()==(1 if modern else 3))
	assert(run.claim(0) and not run.rewind())
	for key in ["clear_gather","clear_pack","clear_rage","clear_reward"]:
		run.start(["P"],r)
		run.debug_edit(key)
		var n = ["clear_gather","clear_pack","clear_rage","clear_reward"].find(key)
		for i in 2*n+2: run.wait_turn()
		var after = run.History.snapshot(run.state)
		assert(run.rewind() and run.wait_turn() and run.state==after)
	for elapsed in [0,2,4,6]:
		assert(run.campaign(923,r))
		s = run.state
		s.foes = []
		s.beans = {}
		var gate = s.board.exits.keys()[0]
		s.player.pos = s.board.adj[gate][0]
		run.debug_edit("begin")
		s.hunt.kills = 10
		for i in elapsed:
			if i==elapsed-1: assert(run.act(gate-s.player.pos))
			else: run.wait_turn()
		if not elapsed: s.player.pos = gate
		var before = run.History.snapshot(s)
		for i in 4: run.Hunt.prize(s,true)
		assert(s==before)
		assert(run.World.travel(run))
		var dest = run.state
		var index = int(elapsed/2.0)
		assert(dest.gold==[0,0,1,6][index] and dest.stats.earned==dest.gold)
		assert(dest.growth.pending.size()==[0,0,1,6][index])
		assert(dest.records.size()==1 and dest.records[0].earned==dest.gold)
		assert(dest.records[0].hunt_phases[mini(2,index)].early==int(index<3))
		assert(not run.rewind() and not run.World.travel(run))
	run.legacy = true
	run.start(["PE"],r)
	s = run.state
	run.debug_edit("begin")
	s.player.hp = 1
	s.hunt.stage = 2
	s.hunt.left = 1
	run.act(Vector2i.RIGHT)
	assert(s.player.hp==0 and s.gold==0 and s.hunt.completed==0 and s.growth.pending.is_empty())
	assert(run.rewind())
