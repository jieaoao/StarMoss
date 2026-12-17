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

func edge_tests():
	run.reset()
	var s = run.state
	var count = 0
	for y in s.map.size():
		for x in s.map[y].length():
			var a = Vector2i(x,y)
			for dir in run.DIRS:
				var b = a+dir
				var open = run.can_cross(a,b)
				check(open==run.can_cross(b,a),"symmetric wall")
				if not run.walkable(b):
					check(not open,"perimeter")
				elif not open:
					count += 1
	check(count>0,"internal edges")
	var pos = s.player.pos
	check(run.walkable(pos+D) and not run.can_cross(pos,pos+D),"both cells playable")
	s.foes.clear()
	run.spawn(pos+D)
	s.foes[0].wait = 1
	var before = s.duplicate(true)
	check(not run.act(D) and before==s and run.history.frames.is_empty(),"blocked bump")
	check(run.weapon.cells(run,D).is_empty(),"blocked ray")
	s.rules.width = 3
	check(not run.weapon.cells(run,R).has(pos+D+R),"blocked side lane")
	s.rules.width = 1
	s.player.pos = pos+U
	check(run.act(D) and s.player.hp==s.rules.health and s.foes[0].hp==s.rules.enemy_health,"no attack or collision through wall")
	check(run.can_cross(pos+D,s.foes[0].pos),"pursuer detours")
	check(run.rewind() and not run.can_cross(pos,pos+D),"restore walls")
	run.reset()

func _init():
	edge_tests()
	check(run.state.foes.size() == 6 and run.state.player.pos == Vector2i(10,12),"map")
	var distances = run.Pursuit.distances(run)
	var count = 0
	for row in run.state.map:
		count += row.count(".")
	check(count == 315 and count == distances.size(),"floor connected")
	var original = run.state.duplicate(true)
	check(not run.act(D) and not run.act(Vector2i.ONE) and run.history.frames.size() == 0 and run.state == original,"invalid")
	check(run.act(U) and run.state.foes[3].hp == 1 and run.state.foes[3].wait == 1,"range 4")
	check(run.act(U) and run.state.kills == 1,"attack before pursuit")
	check(run.rewind() and run.rewind() and run.state == original,"global restore")
	setup("P....E.E", {"period":20})
	run.act(R)
	check(run.state.foes[0].hp == 1 and run.state.foes[1].hp == 2,"reach")
	setup("P.E")
	run.state.edges = ["+-+-+-+","|. .|.|","+-+-+-+"]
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
	for i in 31:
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
	test_growth()
	print("Core checks: ",total,", failed: ",failures)
	quit(1 if failures else 0)

func test_growth():
	run.reset()
	var initial = run.state.duplicate(true)
	check(initial.beans.values().count("h")==6 and initial.beans.values().count("o")>50,"shipped beans")
	run.act(U)
	var first = run.state.duplicate(true)
	check(first.growth.xp==1 and not first.beans.has(first.player.pos),"bean grants once")
	run.act(U)
	var level = run.state.duplicate(true)
	check(level.growth.level==2 and level.growth.xp==0 and level.growth.needed==7 and level.growth.pending.size()==1,"bean plus kill")
	check(run.history.frames.size()==2 and run.rewind() and run.state==first,"undo level")
	check(run.act(U) and run.state==level,"same reward after undo")
	check(not run.claim(-1) and not run.claim(3) and run.state==level and run.history.frames.size()==2,"invalid confirm")
	run.debug_edit("xp")
	var stack = run.state.duplicate(true)
	check(stack.growth.level==4 and stack.growth.pending.size()==3 and stack.growth.xp==4 and stack.growth.needed==11,"carry multi-level xp")
	check(stack.growth.pending[0]==level.growth.pending[0] and stack.rng==level.rng,"pending locked and chase independent")
	check(run.history.frames.size()==2 and run.rewind() and run.state==first,"debug xp keeps old frames")
	run.act(U)
	run.debug_edit("xp")
	check(run.state==stack,"debug replay")
	for i in 3:
		var key = stack.growth.pending[i][i]
		var old_value = run.state.rules[key]
		check(run.claim(i) and run.state.rules[key]==old_value+stack.rules["bonus_"+key],"chosen bonus")
		check(run.state.growth.pending==stack.growth.pending.slice(i+1) and run.state.turn==2,"one FIFO reward")
		check(run.history.frames.is_empty() and run.state.rules.capacity==5 and not run.rewind(),"commit barrier")
	check(not run.claim(0),"empty reward queue")
	var committed = run.state.duplicate(true)
	check(run.act(D) and run.history.frames.size()==1 and run.rewind() and run.state==committed and not run.rewind(),"post commit history")
	run.reset()
	check(run.state==initial,"reset progression")
	setup("Ph.")
	run.act(R)
	check(run.state.beans.has(Vector2i.RIGHT),"full hp leaves heart")
	run.act(R)
	run.state.player.hp -= 1
	var wounded = run.state.duplicate(true)
	run.act(L)
	check(run.state.player.hp==6 and run.state.beans.is_empty(),"heal capped")
	check(run.rewind() and run.state==wounded,"restore heart")
	setup("Ph",{"period":1})
	run.spawn(R)
	run.act(R)
	check(run.state.player.pos==Vector2i.ZERO and run.state.beans.has(R) and run.state.player.hp==5,"blocked ram leaves heart")
	run.act(R)
	check(run.state.player.pos==R and run.state.beans.is_empty() and run.state.player.hp==6 and run.state.growth.xp==3,"ram kill then heal")
	setup("PoEE",{"enemy_health":1,"first_xp":2,"xp_step":0})
	run.act(R)
	check(run.state.kills==2 and run.state.growth.level==4 and run.state.growth.xp==1,"piercing multi kill")
	setup("P.E",{"period":1,"health":1,"first_xp":3})
	run.act(R)
	check(run.state.player.hp==0 and run.state.growth.level==2 and not run.claim(0),"cannot claim when dead")
	check(run.rewind() and run.state.growth.pending.is_empty(),"undo simultaneous death and reward")
	setup("P.o",{"first_xp":1,"xp_step":0})
	run.act(R)
	for i in 10:
		run.debug_edit("xp")
	check(run.state.growth.pending.size()==200,"no small queue limit")
	for offer in run.state.growth.pending:
		check(offer.size()==3 and offer[0]!=offer[1] and offer[1]!=offer[2] and offer[0]!=offer[2],"distinct choices")
	var queued = run.state.duplicate(true)
	run.act(R)
	check(run.rewind() and run.state==queued,"large queue snapshot")
	for key in run.Growth.ATTRS:
		setup("P.")
		run.debug_edit("xp")
		run.state.player.hp = 2
		run.state.growth.pending[0][0] = key
		var old_value = run.state.rules[key]
		check(run.claim(0) and run.state.rules[key]==old_value+run.state.rules["bonus_"+key] and run.state.growth.taken[key]==1,"apply "+key)
		check(run.state.player.hp == (4 if key=="health" else 2),"health effect")
