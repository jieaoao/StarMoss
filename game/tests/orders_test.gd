extends SceneTree
const Run = preload("res://core/run.gd")

func _init():
	var run = Run.new()
	var r = run.Settings.defaults()
	r.merge({"spawn_enabled":false,"hunt_limit":false,"movement":false,"hunt_warning":3},true)
	run.start(["..E..",".....","E.P.E",".....","..E.."],r)
	run.debug_edit("begin")
	run.wait_turn()
	var s = run.state
	assert(s.foes.filter(func(f): return f.warning>0).size()==2)
	var copy = run.History.snapshot(s)
	assert(run.rewind() and run.wait_turn() and copy==run.state)
	s = run.state
	s.rules.gather_seats = 1
	run.wait_turn()
	assert(s.foes.filter(func(f): return f.warning>0).size()==2)
	r.attacks = false
	run.start(["E.......E",".........","....P....",".........","E.......E"],r)
	run.state.board.exits = {Vector2i(1,0):{},Vector2i(7,0):{}}
	run.state.board.kind = "field"
	# Exercise decision inertia without a synthetic path cache.
	s = run.state
	run.debug_edit("begin")
	var team = s.foes
	for f in team: f.sees = true
	run.Pursuit.Orders.assign(run,team,true,{})
	var flank = team.filter(func(f): return f.role==2)
	assert(flank.size()==1 and not s.board.exits.has(flank[0].aim))
	var q = flank[0].aim
	s.hunt.heading = Vector2i.LEFT
	run.Pursuit.Orders.assign(run,team,true,{})
	assert(flank[0].aim==q)
	run.Pursuit.Orders.assign(run,team,true,{flank[0].id:true})
	assert(flank[0].role==1)
	run.start([".E.","EPE",".E."],r)
	run.wait_turn()
	assert(run.state.foes.all(func(f): return f.role==1))
	run.start(["P..E.E.E"],r)
	run.debug_edit("begin")
	run.wait_turn()
	assert(run.state.foes.all(func(f): return f.role in [1,2]))
	r.movement = true
	run.start(["E.......E",".........","...P.....",".........","E.......E"],r)
	run.debug_edit("begin")
	run.act(Vector2i.RIGHT)
	var preview = run.forecast()
	assert(run.wait_turn() and preview==run.events)
	print("orders PASS")
	quit()
