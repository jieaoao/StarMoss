extends SceneTree

const Run = preload("res://core/run.gd")
const U = Vector2i.UP
const L = Vector2i.LEFT
const R = Vector2i.RIGHT
const D = Vector2i.DOWN
var failures = 0
var total = 0
var run = Run.new()

func check(condition, label):
	total += 1
	if not condition:
		failures += 1
		printerr("FAIL ",label)

func setup(row, changes = {}):
	run.reset()
	var rules = run.state.rules.duplicate()
	rules.merge(changes,true)
	run.start([row],rules)

func _init():
	check(run.state.foes.size() == 6 and run.state.player.pos == Vector2i(10,12),"map")
	var distances = run.Pursuit.distances(run)
	var count = 0
	for row in run.state.map:
		count += row.count(".")
	check(count == distances.size(),"floor connected")
	var original = run.state.duplicate(true)
	check(not run.act(D) and not run.act(Vector2i.ONE) and run.history.frames.size() == 0 and run.state == original,"invalid")
	check(run.act(U) and run.state.foes[3].hp == 1 and run.state.foes[3].wait == 1,"range 4")
	check(run.act(U) and run.state.kills == 1,"attack before pursuit")
	check(run.rewind() and run.rewind() and run.state == original,"global restore")
	setup("#P....E.E#", {"period":20})
	run.act(R)
	check(run.state.foes[0].hp == 1 and run.state.foes[1].hp == 2,"reach")
	setup("P.#E")
	run.act(R)
	check(run.state.foes[0].hp == 2,"wall")
	setup("PE.E",{"period":1})
	check(run.act(R) and run.state.player.pos.x == 0 and run.state.player.hp == 5 and run.state.foes[0].hp == 1,"ram once")
	run.act(R)
	check(run.state.player.pos.x == 1 and run.state.foes.is_empty() and run.state.player.hp == 3,"step in and attack then enemy collision")
	setup("PE",{"health":1,"enemy_health":1})
	check(run.act(R) and run.state.player.hp == 0 and run.state.foes.is_empty() and run.state.player.pos.x == 0,"double KO")
	check(not run.act(R) and run.rewind() and run.state.player.hp == 1 and run.state.foes.size() == 1,"undo death")
	run.act(R)
	run.finish()
	check(not run.rewind() and run.state.ended,"finish locks")
	setup("PE",{"health":1,"capacity":0})
	run.act(R)
	check(not run.rewind(),"zero capacity")
	setup("P.E",{"period":2})
	run.act(R)
	check(run.state.player.hp == 6 and run.state.foes[0].hp == 1,"adjacent")
	setup("P.E",{"period":1,"health":1})
	run.act(R)
	check(run.state.player.hp == 0 and run.state.kills == 1,"enemy initiated lethal")
	setup("P..",{"capacity":5})
	for i in 100:
		run.act(R if i%2==0 else L)
	check(run.history.frames.size() == 5,"bounded")
	for i in 5:
		run.rewind()
	check(run.state.turn == 95 and not run.rewind(),"no resurrection")
	run.act(R)
	check(run.rewind() and not run.rewind() and run.state.turn == 95,"branch")
	setup("P.EE",{"period":10,"pierce":0})
	run.act(R)
	check(run.state.foes[0].hp == 1 and run.state.foes[1].hp == 2,"pierce")
	setup("P...E",{"interval":2,"period":20})
	run.act(R)
	run.act(R)
	check(run.state.foes[0].hp == 1 and run.state.player.cooldown == 0,"cooldown")
	check(run.rewind() and run.state.player.cooldown == 1,"rewind cooldown")
	run.reset()
	var rules = run.state.rules.duplicate()
	rules.period = 1
	run.start(["P...","....","...E"], rules)
	original = run.state.duplicate(true)
	run.forecast()
	check(run.state == original,"intents pure")
	run.act(R)
	var after = run.state.duplicate(true)
	check(after.rng != original.rng and run.rewind() and run.state == original and run.act(R) and run.state == after,"rng reproducible")
	check(run.debug_edit("invincible") and not run.rewind(),"debug barrier")
	# Two reproducible playthroughs on the shipped map, no cheats.
	run.reset()
	for i in 29:
		run.act(U if i%2==0 else D)
	check(run.state.kills==6 and run.state.player.hp==2 and run.state.foes.is_empty(),"default clear")
	check(run.rewind() and run.state.foes.size()==1 and run.act(U) and run.state.kills==6,"undo final kill")
	run.reset()
	for i in 36:
		run.act(R if i%2==0 else L)
	check(run.state.player.hp==0 and run.state.kills==5 and run.state.turn==36,"default defeat")
	check(run.rewind() and run.state.player.hp==1 and run.state.turn==35,"default revive")
	run.reset()
	run.act(U)
	run.act(U)
	check(run.debug_edit("capacity",-5) and run.history.frames.is_empty() and run.state.rules.capacity==0,"capacity edit")
	run.act(D)
	check(not run.rewind(),"no stored frame after edit")
	run.debug_edit("invincible")
	for i in 36:
		run.act(R if i%2==0 else L)
	check(run.state.player.hp==6,"invincibility")
	run.reset()
	for i in 500:
		if run.state.player.hp == 0:
			run.reset()
		var dir = run.DIRS[(i*7 + int(i/5.0))%4]
		original = run.state.duplicate(true)
		if run.act(dir):
			after = run.state.duplicate(true)
			check(run.rewind() and run.state == original and run.act(dir) and run.state == after,"stress replay %d" % i)
			var occupied = [run.state.player.pos]
			for foe in run.state.foes:
				check(run.walkable(foe.pos) and foe.pos not in occupied and foe.hp > 0,"enemy cell")
				occupied.append(foe.pos)
		else:
			check(run.state == original,"invalid immutable")
	print("Core checks: ",total,", failed: ",failures)
	quit(1 if failures else 0)
