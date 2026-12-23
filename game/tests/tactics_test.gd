extends SceneTree
const Run = preload("res://core/run.gd")
const Store = preload("res://core/profiles.gd")
const AI = preload("res://core/tactics.gd")
const R = Vector2i.RIGHT
const U = Vector2i.UP
var run = Run.new()
var failures = 0
var total = 0

func check(ok,label):
	total += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func setup(rows,extra={},edges=[]):
	var r = Store.comparison(2,true).rules
	r.staged = false
	r.dual = false
	r.merge({"hunt_enabled":false,"spawn_enabled":false,"period":1,"patrol_period":1,"leash":20,"movement":false,"infinite_energy":true},true)
	r.merge(extra,true)
	run.start(rows,r,edges)
	run.state.invincible = true
	return run.state

func tick():
	var before = run.History.snapshot(run.state)
	var events = run.forecast()
	check(run.forecast()==events and run.state==before,"forecast pure")
	run.wait_turn()
	var after = run.History.snapshot(run.state)
	check(run.rewind() and run.state==before and run.wait_turn() and run.state==after,"exact replay")
	return run.state

func senses():
	var s = setup(["P.E..E..E"],{"sight":2})
	s = tick()
	check(s.foes[0].sees and s.foes[1].known==Vector2i.ZERO and not s.foes[1].sees,"signal")
	check(not s.foes[1].slot and s.foes[2].known==null,"one hop")
	run.attack(R)
	check(not run.events.any(func(e):return e.type=="signal"),"no repeated signals")
	for i in 7: run.wait_turn()
	check(s.foes[1].known==null and s.foes[2].known==null,"stale report expires")
	s = setup(["P.E.E"],{"sight":2},["+-+-+-+-+-+","|. . .|. .|","+-+-+-+-+-+"])
	run.wait_turn()
	check(s.foes[1].known==null,"signal blocked")
	s = setup(["P.E.E"],{"sight":1})
	run.attack(R)
	check(s.foes[1].known==Vector2i.ZERO,"player hit broadcasts")
	s = setup(["P.E.E"],{"sight":1,"power":40})
	run.attack(R)
	check(s.foes.size()==1 and s.foes[0].known==Vector2i.ZERO,"lethal hit notifies without relay")
	s = setup(["P.E.E"],{"sight":2,"broadcast":false})
	run.wait_turn()
	check(s.foes[1].known==null,"notification off")
	s = setup(["P...","..E."],{},["+-+-+-+-+","|. . . .|","+ + +-+-+","|. . . .|","+-+-+-+-+"])
	run.act(R)
	var f = s.foes[0]
	f.hp = 13
	run.act(R)
	run.act(R)
	check(f.last==R and not f.sees and f.mode=="memory","hidden movement")
	for n in range(3,7):
		run.wait_turn()
		check(f.last==R and f.search==6-n and f.mode==("memory" if n<=3 else "search"),"search "+str(n))
	run.wait_turn()
	check(f.known==null and f.last==null and not f.slot and f.hp==13,"forget no heal")
	run.act(-R)
	run.act(-R)
	check(f.sees and f.last==R,"reacquire")
	s = setup([".P..E"],{"chase_range":3})
	run.wait_turn()
	run.act(-R)
	check(s.foes[0].known==null,"distance cutoff")

func combat():
	var s = setup(["...E...","..E.E..",".......","E..P..E",".......","..E.E..","...E..."])
	s = tick()
	var c = run.Pursuit.Group.counts(run)
	check(c.sensed==8 and c.pursuing==5 and c.occupied==2,"independent caps")
	for role in [1,2,3]:
		check(s.foes.filter(func(f):return f.role==role).size()==[0,2,2,1][role],"formation "+str(role))
	check(s.foes.all(func(f):return f.slot or not f.charge),"no seat no charge")
	run.wait_turn()
	var locks = s.foes.filter(func(f):return f.warning>0)
	check(locks.size()==2,"two warns")
	run.attack(R)
	check(locks.all(func(f):return f.warning==1),"lock cannot be stolen")
	run.wait_turn()
	check(locks.all(func(f):return not f.slot and f.cool==1 and not f.charge),"cooldown on release")
	run.wait_turn()
	check(locks.all(func(f):return not f.charge),"individual rest")
	s = setup(["E.P.E"],{"charge_time":1,"attack_max":1,"warning_time":1,"attack_rest":2})
	var order = []
	for i in 8:
		run.wait_turn()
		for e in run.events:
			if e.type=="strike": order.append(e.id)
	check(order==[1,2,1,2],"rotate attack")
	s = setup(["...E...",".......","...P..E"],{"attack_max":1,"charge_time":10,"dry_steps":2})
	run.wait_turn()
	s.foes[0].pos -= R
	for i in 2: run.wait_turn()
	check(s.foes[0].charge==0 and s.foes[1].charge==1,"stale charge released")
	s = setup(["E.P.E"],{"power":40,"attack_max":1})
	run.wait_turn()
	run.attack(-R)
	check(s.foes.size()==1 and s.foes[0].slot,"dead seat released")
	s = setup(["P.E.."],{"movement":true,"charge_time":8})
	for i in 6: run.wait_turn()
	check(s.foes[0].pos==2*R,"no pointless approach")
	s = setup(["P.E.."],{"movement":true,"enemy_max":1,"charge_time":8})
	run.wait_turn()
	check(s.foes[0].pos==R,"can approach for melee")

func yielding():
	for allow in [true,false]:
		var s = setup([".......","P..EE..","......."],{"movement":true,"period":1,"yield_lane":allow,"enemy_max":3,"charge_time":9,"attack_max":1,"aggro_max":1})
		var a = s.foes[1]
		var b = s.foes[0]
		a.last = s.player.pos
		a.guard = 2
		var before = b.pos
		s = tick()
		a = s.foes[1]
		b = s.foes[0]
		check((a.pos==before)==allow,"yield switch")
		if allow:
			check(b.pos.x==before.x and b.pos.y!=before.y and b.yielded>0,"side first")
			check(run.events.filter(func(e):return e.type=="pursue" and e.id==b.id).size()==1,"one move per foe")
	var s = setup(["P..EEE"],{"movement":true,"enemy_max":2,"aggro_max":1})
	s.foes[2].last = s.player.pos
	s.foes[2].guard = 2
	run.wait_turn()
	check(s.foes[2].pos==R*5 and not run.events.any(func(e):return e.type=="yield"),"dead end no push chain")

func spacing():
	var s = setup([".............",".............","......E......",".............","..E...P...E..",".............","..E.......E..",".............","............."],{"movement":true,"charge_time":8,"dry_steps":12})
	var traces = {}
	var repeats = 0
	var advances = 0
	for i in 20:
		run.wait_turn()
		for e in run.events:
			if e.type!="pursue" or e.to==s.player.pos: continue
			advances += 1
			var t = traces.get(e.id,[])
			t.append(e.to)
			if t.size()>=4 and t[-1]==t[-3] and t[-2]==t[-4]: repeats += 1
			traces[e.id] = t
	check(advances>0 and repeats==0,"open formation avoids oscillation")
	s = setup(["P..EE."],{"movement":true,"charge_time":9,"enemy_max":3,"aggro_max":1})
	s.foes[1].last = s.player.pos
	s.foes[1].guard = 2
	run.wait_turn()
	check(s.foes[0].pos==R*2 and s.foes[1].pos==R*3,"back up in corridor")
	s = setup(["P..EE."],{"movement":true,"charge_time":9,"enemy_max":3,"aggro_max":1})
	s.foes[1].last = s.player.pos
	s.foes[1].guard = 2
	s.foes[0].wait = 2
	run.wait_turn()
	check(s.foes[0].pos==R*3 and s.foes[0].wait==1,"not due cannot yield")
	run.wait_turn()
	check(s.foes[1].pos==R*3,"wait for next move")
	s = setup(["P.E."],{"charge_time":1,"warning_time":2})
	run.wait_turn()
	var lock = s.foes[0].locked.duplicate()
	run.debug_edit("enemy_max",1)
	check(s.foes[0].locked==lock and s.foes[0].warning==2,"F2 keeps issued lock")
	run.wait_turn()
	run.wait_turn()
	check(run.events.any(func(e):return e.type=="strike" and e.cells==lock),"resolve original cells")

func check_hunt():
	var s = setup(["..E..",".....","E.P.E",".....","..E.."],{"hunt_enabled":true,"hunt_limit":false,"hunt_duration":1})
	run.debug_edit("begin")
	s = tick()
	check(s.hunt.phase=="rest" and run.Pursuit.Group.counts(run).warning==4,"inherited locks")
	s = tick()
	check(run.Pursuit.Group.counts(run).warning==4,"no stolen hunt warning")
	s = tick()
	check(run.events.filter(func(e):return e.type=="strike").size()==4,"all resolve")
	s = tick()
	check(run.Pursuit.Group.counts(run).occupied==2 and s.foes.all(func(f):return not f.wild),"normal limits after hunt")

func walk():
	for n in 5:
		var p = Store.comparison(2,true)
		p.locked = true
		p.start.seed = 612+n
		p.invincible = true
		check(Store.launch(run,p),"start 03")
		var s = run.state
		var i = 1
		var route = s.board.shortest
		while i<route.size() and s.turn<200:
			var dir = route[i]-s.player.pos
			if run.foe_at(route[i]) and run.can_fire(): run.attack(dir)
			else: run.act(dir)
			if s.player.pos==route[i]: i += 1
			var occupied = {s.player.pos:true}
			var unique = true
			for f in s.foes:
				if occupied.has(f.pos): unique = false
				occupied[f.pos] = true
			check(unique,"no overlap")
			var moved = {}
			for e in run.events:
				if e.type=="pursue":
					check(not moved.has(e.id) and run.can_cross(e.from,e.to),"one legal step")
					moved[e.id] = true
			if s.hunt.phase=="normal":
				var c = run.Pursuit.Group.counts(run)
				check(c.pursuing<=5 and c.occupied<=2,"strict caps")
		check(i==route.size() and run.World.travel(run) and not run.rewind(),"next zone")
		check(run.state.foes.all(func(f):return f.known==null and not f.cool and not f.role),"clear memory")

func compare():
	for modern in [false,true]:
		var sums = [0,0,0,0,0,0]
		for n in 10:
			var p = Store.comparison(2,modern)
			p.locked = true
			p.start.seed = 612+n
			check(Store.launch(run,p),"sample")
			var s = run.state
			var i = 1
			var route = s.board.shortest
			while i<route.size() and s.turn<160 and s.player.hp:
				var dir = route[i]-s.player.pos
				if run.foe_at(route[i]) and run.can_fire(): run.attack(dir)
				else: run.act(dir)
				if s.player.pos==route[i]: i+=1
			var b = s.peaks.normal
			var vals = [int(i==route.size()),b.pursuing,b.charging,b.ram,b.strike,b.surrounded]
			for k in vals.size(): sums[k] += vals[k]
		print("sample modern ",modern," ",sums)

func _init():
	senses()
	combat()
	yielding()
	spacing()
	check_hunt()
	walk()
	compare()
	print("Tactics checks ",total," failed ",failures)
	quit(int(failures>0))
