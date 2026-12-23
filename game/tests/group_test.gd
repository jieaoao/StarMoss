extends SceneTree

const Run = preload("res://core/run.gd")
const Store = preload("res://core/profiles.gd")
const Group = preload("res://core/engagement.gd")
const R = Vector2i.RIGHT
const U = Vector2i.UP
var run = Run.new()
var failures = 0
var total = 0

func check(ok,msg):
	total += 1
	if not ok:
		printerr("FAIL ",msg)
		failures += 1

func setup(extra={}):
	var r = Store.comparison(2).rules
	r.staged = false
	r.dual = false
	r.merge({"spawn_enabled":false,"patrol":false,"movement":false,"infinite_energy":true,"sight":20,"leash":20},true)
	r.merge(extra,true)
	var rows = []
	for y in 13: rows.append("......P......" if y==6 else ".............")
	run.start(rows,r)
	for dir in run.DIRS: run.spawn(run.state.player.pos+dir*2)
	return run.state

func check_repeat():
	var before = run.History.snapshot(run.state)
	var forecast = run.forecast()
	check(run.state==before and run.forecast()==forecast,"preview pure")
	run.wait_turn()
	var after = run.History.snapshot(run.state)
	check(run.rewind() and run.state==before and run.wait_turn() and run.state==after,"rewind all")

func group():
	var s = setup({"charge_time":8})
	var a = s.foes
	a[2].pos += Vector2i.DOWN
	a[3].pos += Vector2i.LEFT*2
	run.wait_turn()
	var c = Group.counts(run)
	check(c.pursuing==3 and c.charging==2 and c.waiting==1 and a[3].last==null,"3 / 2 priority")
	run.state.rules.length = 4
	run.attack(-R)
	check(a[3].last==null and a[2].guard==1,"guard")
	run.wait_turn()
	run.attack(-R)
	check(a[3].last!=null and a[2].last==null and a[3].charge==0,"hit replaces farthest")
	s.rules.power = 100
	run.attack(U)
	check(s.foes.size()==3 and Group.counts(run).charging==2,"death reclaims")
	check_repeat()
	s = setup()
	run.wait_turn()
	run.wait_turn()
	check(Group.counts(run).warning==2 and s.foes[2].charge==0,"shared budget")
	var locked = s.foes[0].locked.duplicate()
	run.attack(-R)
	check(s.foes[0].locked==locked and s.foes[0].warning==1,"warning protected")
	run.wait_turn()
	check(s.stats.strike_taken==24 and s.stats.ram_taken==0 and Group.counts(run).charging==0,"resolve both")
	s = setup({"attack_max":1,"dry_steps":2,"charge_time":8})
	run.wait_turn()
	s.foes[0].pos += R
	run.wait_turn()
	run.wait_turn()
	check(s.foes[0].charge==0 and s.foes[1].charge==1,"stale seat handed off")
	s.rules.sight = 0
	s.rules.leash = 0
	s.rules.radius = 0
	run.wait_turn()
	check(Group.counts(run).pursuing==0 and Group.counts(run).charging==0,"lost aggro")
	s = setup({"movement":true,"period":1,"attacks":false,"stall_steps":2,"aggro_max":1})
	s.foes[0].stalled = 2
	s.foes[0].last = s.player.pos
	s.foes[0].best = 1
	run.wait_turn()
	check(s.foes[0].last==null and s.foes[0].resting>0 and s.foes[1].last!=null,"blocked pursuit")
	s = setup({"movement":true,"period":1,"charge_time":8})
	for i in 4: s.foes[i].pos = s.player.pos+run.DIRS[i]
	run.wait_turn()
	check(s.stats.ram_taken==24 and s.stats.surrounded==1 and s.foes[2].waiting,"waiting ram")
	check(s.foes[2].charge==0 and s.foes[2].hp==22,"ram trades once")
	s = setup({"movement":true,"period":1,"aggro_max":4})
	run.act(-U)
	check(s.player.hp==100 and not run.foe_at(s.player.pos),"landing priority")
	s = setup({"movement":true,"period":1,"charge_time":8})
	run.wait_turn()
	check(run.Nav.distance(s.foes[2].pos,s.player.pos)in [2,3] and s.foes[2].pos.x!=s.player.pos.x,"yield lane at two or three tiles")

func hunting():
	var s = setup({"hunt_limit":false,"hunt_duration":1})
	run.debug_edit("begin")
	run.wait_turn()
	check(s.hunt.phase=="rest" and Group.counts(run).warning==4,"hunt locks survive")
	run.wait_turn()
	check(Group.counts(run).warning==4,"no lock stolen")
	run.wait_turn()
	check(s.stats.strike_taken==48 and s.peaks.normal.strike==48 and s.peaks.hunt.warning==4,"all locks settle once")
	run.wait_turn()
	check(Group.counts(run).pursuing==3 and Group.counts(run).charging==2,"limits return")
	check_repeat()
	s = setup({"hunt_limit":false,"hunt_duration":1,"enemy_max":1})
	run.debug_edit("begin")
	run.wait_turn()
	check(Group.counts(run).pursuing<=3,"hunt exit demotes unlocked")
	run.debug_edit("aggro_limit")
	run.debug_edit("attack_limit")
	run.wait_turn()
	check(Group.counts(run).charging==4,"unlimited baseline")

func plans():
	for index in [2,0,1,3]:
		var p = Store.comparison(index)
		p.locked = true
		p.start.seed = 612
		check(Store.launch(run,p),"load")
		var s = run.state
		check(s.foes.size()==(32 if index%2 else 40),"population")
		s.invincible = true
		var route = s.board.shortest
		var i = 1
		while i<route.size() and s.turn<200:
			var dir = route[i]-s.player.pos
			if run.foe_at(route[i]) and run.can_fire(): run.attack(dir)
			else: run.act(dir)
			if s.player.pos==route[i]: i+=1
			if s.hunt.phase=="normal" and index>=2:
				var c = Group.counts(run)
				check(c.pursuing<=3 and c.charging+c.warning<=2,"ordinary ceilings")
			if s.turn==12:
				check_repeat()
				check(run.rewind(),"restore path")
				s = run.state
		print(Store.PLANS[index]," steps ",s.turn," ordinary ",s.peaks.normal," hunt peak ",s.peaks.hunt.pursuing)
		check(i==route.size() and run.World.travel(run),"travel")
		check(run.state.peaks.normal.pursuing==0 and run.history.frames.is_empty() and run.state.records.back().peaks==s.peaks,"zone reset")

func sample():
	for index in [2,0,1,3]:
		var sums = [0,0,0,0,0,0]
		for n in 5:
			var p = Store.comparison(index)
			p.locked = true
			p.start.seed = 612+n
			check(Store.launch(run,p),"sample launch")
			var s = run.state
			var route = s.board.shortest
			var i = 1
			while i<route.size() and s.turn<160 and s.player.hp:
				var dir = route[i]-s.player.pos
				if run.foe_at(route[i]) and run.can_fire(): run.attack(dir)
				else: run.act(dir)
				if s.player.pos==route[i]: i+=1
			var b = s.peaks.normal
			var vals = [int(i==route.size()),b.pursuing,b.charging,s.stats.ram_taken,s.stats.strike_taken,s.stats.surrounded]
			for k in vals.size(): sums[k] += vals[k]
			check(s.stats.ram_taken+s.stats.strike_taken==s.stats.damage,"damage split")
			if index>=2: check(b.pursuing<=3 and b.occupied<=2,"normal ceiling")
		print(Store.PLANS[index]," five samples: ",sums)

func _init():
	for path in OS.get_cmdline_user_args():
		check(Store.new().read_file(path).get("data")==Store.comparison(2,true),"match existing 03")
	group()
	hunting()
	plans()
	sample()
	print("Group checks ",total," failed ",failures)
	quit(int(failures>0))
