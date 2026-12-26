extends SceneTree

const Run = preload("res://core/run.gd")
const A = Run.Arms
const V = preload("res://core/vision.gd")
const R = Vector2i.RIGHT
var run = Run.new()

func setup(rows,extra={},edges=[]):
	var r = Run.Settings.defaults()
	r.merge({"movement":false,"spawn_enabled":false,"attacks":false,"initial_energy":30,"normal_depth":6,"enemy_health":200},true)
	r.merge(extra,true)
	run.start(rows,r,edges)
	return run.state

func equip(s,k,g,slot=1):
	var w = A.make(s,k,g)
	s.arms.slots[slot] = w
	assert(A.select(s,slot))
	return w

func _init():
	spear()
	axe()
	hammer()
	loot()
	supply()
	retry()
	print("weapon complete")
	quit()

func spear():
	var s = setup(["PEEEE..."])
	assert(run.attack(R) and s.foes[0].hp==190 and s.foes[1].hp==200)
	assert(run.rewind())
	s = run.state
	equip(s,1,1)
	assert(run.weapon.cells(run,R).size()==3)
	s.growth.pending = [["pierce","length","power"]]
	assert(run.claim(0) and run.weapon.cells(run,R).size()==4)
	assert(run.attack(R) and s.foes.all(func(f): return f.hp==189 and not f.charge and not f.slot))
	for grade in [0,3]:
		s = setup(["P.E."],{"infinite_energy":true,"gather_time":2,"hunt_limit":false})
		assert(run.debug_edit("begin"))
		equip(s,1,grade)
		var f = s.foes[0]
		f.mode = "warning"
		f.charge = 3
		f.locked = [s.player.pos]
		f.warning = 1
		f.slot = true
		assert(run.attack(R) and not f.warning and not f.charge and not f.locked and not f.slot)
		if grade==3:
			assert(s.arms.stop.has(f.id) and not V.build(run).marks.has(f.pos))
			assert(run.attack(R))
		assert(s.arms.guard[f.id]==4)
		f.charge = 2
		f.warning = 6
		f.locked = [s.player.pos]
		assert(not A.interrupt(run,f,5) and f.charge==2)
		for i in 4: assert(run.attack(R) and f.warning==5-i and f.locked)
		assert(not s.arms.guard and s.hunt.stage==1 and run.attack(R))
		assert(not f.warning and not f.charge and s.arms.stats[1].stun==2)
	print("sword, spear, penetration, control and immunity PASS")

func axe():
	var s = setup([".EE","PEE",".EE"],{"infinite_energy":true,"enemy_health":6})
	var w = equip(s,2,0)
	assert(run.attack(R) and s.kills==6 and w.life==1375 and s.player.energy==30)
	assert(s.arms.stats[2].repair==75 and s.arms.stats[2].energy==0)
	s = setup(["PEE"],{"enemy_health":11})
	w = equip(s,2,0)
	w.life = 85
	assert(run.attack(R) and s.kills==2 and s.player.energy==28)
	assert(s.arms.hand==0 and not s.arms.slots[1] and s.arms.stats[2].repair==0)
	assert(run.rewind() and A.current(run.state).life==85 and run.history.audit[2].broken==1)
	assert(run.attack(-R) and A.current(run.state).life==85)
	print("axe capacity, break, repair and refund PASS")

func hammer():
	var walls = []
	for i in 5: walls.append("       ")
	walls[1][2] = "|"
	walls[2][1] = "-"
	var s = setup(["P..",".E."],{},walls)
	equip(s,3,1)
	assert(not run.weapon.cells(run,R).has(Vector2i.ONE))
	walls[1][2] = " "
	assert(run.weapon.cells(run,R).has(Vector2i.ONE))
	s = setup(["P...."])
	var w = equip(s,3,0)
	assert(run.attack(R) and w.swings==1 and w.life==600)
	var other = equip(s,3,0,2)
	run.spawn(R)
	assert(A.select(s,1) and run.attack(R) and w.swings==2 and other.swings==0)
	assert(s.foes[0].pos==R*2 and w.life==500 and not run.attack(R) and w.swings==2)
	s = setup(["PEEE."],{"movement":true})
	equip(s,3,3)
	for f in s.foes: f.wait = 1
	s.foes.reverse()
	var near = s.foes.back()
	near.warning = 1
	near.locked = [s.player.pos]
	assert(run.attack(R))
	assert(s.foes.map(func(f): return f.pos.x)==[4,3,2])
	assert(near.hp==176 and s.foes[0].hp==192 and s.foes[1].hp==192 and s.player.hp==100-s.rules.enemy_power)
	assert(s.arms.stats[3].impact==3 and s.arms.stats[3].push==3)
	s = setup(["PEEE"])
	equip(s,3,3)
	assert(run.attack(R) and s.foes[2].hp==190 and s.foes[1].hp==192 and s.player.hp==100)
	print("hammer whiff, diagonal, chain order, locks, impact dedup PASS")

func loot():
	var s = setup(["PE..."],{"enemy_health":10})
	equip(s,3,1)
	var reward = A.make(s,2,1)
	s.arms.carriers[1] = reward
	A.scatter(s,R*2,A.make(s,3,2))
	var first = Run.History.snapshot(s)
	assert(run.attack(R) and s.kills==1 and s.coins.has(2*R) and s.arms.floor[2*R][1].id==reward.id)
	var killed = Run.History.snapshot(s)
	assert(run.rewind() and run.state==first and run.attack(R) and run.state==killed)
	assert(run.act(R))
	s = run.state
	equip(s,1,0,2)
	var before = Run.History.snapshot(s)
	assert(run.act(R) and A.here(s).size()==1 and A.select(s,3) and A.take(s))
	assert(A.current(s).id==reward.id and A.discard(s) and A.here(s).size()==2)
	assert(not A.take(s,2) and A.take(s,1) and A.select(s,0) and not A.take(s))
	assert(run.rewind() and run.state==before)
	assert(run.rewind() and run.state==killed and run.rewind() and run.state==first)
	print("loot identities, kill after push, pickup, swap and reverse PASS")

func supply():
	var plain = Run.new()
	var r = Run.Settings.defaults()
	r.weapons_enabled = false
	assert(plain.campaign(923,r) and run.campaign(923))
	var s = run.state
	var a = s.arms
	assert(a.carriers.size() in [13,14] and a.floor.size()==1 and not plain.state.arms.floor)
	assert(s.foes==plain.state.foes and s.rng==plain.state.rng and s.growth==plain.state.growth and s.beans==plain.state.beans)
	for w in a.carriers.values(): assert(w.grade<3)
	assert(not V.build(run).carriers)
	s.rules.supply_rate = 100
	var tiles = s.board.shortest
	for i in [1,2]: run.spawn(tiles[i],false,true)
	assert(a.assigned==1 and a.carriers.has(s.foes[-2].id) and not a.carriers.has(s.foes[-1].id))
	assert(run.debug_edit("begin") and not V.build(run).carriers and Run.Deep.begin(run))
	assert(V.build(run).carriers.size()==a.carriers.size())
	assert(Run.Deep.stop(run) and not V.build(run).carriers)
	var held = equip(s,3,1)
	held.swings = 3
	s.player.pos = s.board.exits.keys()[0]
	assert(run.World.travel(run) and A.current(run.state)==held and not run.state.arms.assigned)
	print("streams, supply, visibility and carry PASS")

func retry():
	var s = setup(["PE.."],{"enemy_health":10,"hunt_limit":false})
	var w = equip(s,3,1)
	w.life = 100
	s.arms.carriers[1] = A.make(s,1,2)
	s.player.hp = 1
	assert(run.debug_edit("begin") and Run.Deep.begin(run))
	assert(run.attack(R))
	assert(Run.Deep.tracks(run)[1]==[[R,2*R]])
	var end = Run.History.snapshot(s)
	assert(run.rewind() and run.attack(R))
	s = run.state
	assert(s.arms==end.arms and s.rng==end.rng and s.growth==end.growth)
	run.spawn(R)
	assert(run.act(R) and not s.player.hp and Run.Anchor.restore(run))
	s = run.state
	assert(s.hunt.retry=="death" and s.arms.carriers.has(1) and not s.arms.floor)
	assert(A.current(s).life==100 and not A.current(s).swings and run.history.audit[3].broken==2)
	print("trial rollback and death retry PASS")
