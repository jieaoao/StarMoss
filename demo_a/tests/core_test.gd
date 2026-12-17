extends SceneTree

const Run = preload("res://core/run.gd")
const Regions = preload("res://core/regions.gd")
const Route = preload("res://tests/route.gd")
const U = Vector2i.UP
const D = Vector2i.DOWN
const L = Vector2i.LEFT
const R = Vector2i.RIGHT
var run = Run.new()
var failures = 0
var total = 0

func check(ok, label):
	total += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func reset():
	run.reset()
	return run.state

func bare():
	var s = reset()
	s.foes.clear()
	s.beans.clear()
	return s

func replay(d):
	var old = run.state.duplicate(true)
	check(run.act(d),"advance")
	var next = run.state.duplicate(true)
	check(run.rewind() and run.state==old,"undo %d"%old.turn)
	check(run.act(d) and run.state==next,"repeat %d"%old.turn)
	return run.state

func maps():
	var s = reset()
	check(s.map.size()==75 and s.goal==Vector2i(10,0) and s.player.pos==Vector2i(10,73),"shape")
	for i in 3:
		s.current = i
		s.player.pos = Vector2i(10,Regions.top(i)+1)
		if not run.walkable(s.player.pos):
			s.player.pos = s.regions[i].spawns[0]
		var dist = run.Pursuit.distances(run)
		var count = 0
		var exits = 0
		var loot = 0
		for y in range(Regions.top(i),Regions.top(i)+25):
			check(s.map[y].length()==21,"width")
			for x in 21:
				var p = Vector2i(x,y)
				if not run.walkable(p):
					continue
				count += 1
				if s.beans.get(p)=="G" and y%25<=7:
					loot += 1
				if y%25==0 and run.can_cross(p,p+U):
					exits += 1
		check(dist.size()==count and count==525,"connected %d"%i)
		check(loot==3 and (exits>=2 or i==2),"resources and paths")
		print("Zone ",i+1," open ",count," exits ",exits," monsters ",s.regions[i].spawns.size())

func timeline():
	for index in 3:
		var s = bare()
		if index:
			run.debug_edit("warp",index)
		s.invincible = true
		s.foes.clear()
		s.player.pos = [Vector2i(10,73),Vector2i(10,48),Vector2i(10,1)][index]
		var r = s.regions[index]
		var steps = [[80,100,130,160],[50,70,100,130],[35,50,75,100]][index]
		var spawned = 0
		for n in range(1,steps[3]+50):
			var d = [U,D][(n-1)%2] if index==0 else [R,L][(n-1)%2]
			s = replay(d)
			r = s.regions[index]
			var level = steps.filter(func(t):return t<=n).size()
			var height = 0
			if level>=2:
				height = 1+floori((mini(n,steps[3])-steps[1])/5.0)+floori(maxi(n-steps[3],0)/3.0)
			check(r.steps==n and r.level==level and r.fog==mini(height,25),"fog %d/%d"%[index,n])
			if run.events.any(func(e):return e.type=="hunter"):
				spawned += 1
			if n==steps[2]:
				var hunter = s.foes[0]
				check(hunter.hunter and hunter.hp==r.hp*5 and hunter.ram==r.ram*2 and hunter.wait==2,"hunter stats")
				check(hunter.pos.y%25==24 and hunter.pos!=s.player.pos and run.walkable(hunter.pos),"valid bottom")
			if n==steps[2]+2:
				check(s.foes[0].pos.y%25<24 or s.foes[0].pos.x!=[3,3,5][index],"hunter moves")
			check(s.player.hp==6 and s.growth.xp==0,"invincibility and hunter xp")
		check(spawned==1,"spawn once")
		print("Zone ",index+1," steps ",r.steps," fog ",r.fog," hunter ",r.hunter)

func crossings():
	var s = reset()
	s.player.pos = Vector2i(10,50)
	run.debug_edit("steps",129)
	s.foes[0].hp = 1
	var old = s.foes[0].duplicate()
	s = replay(U)
	check(s.highest==1 and s.current==1 and s.regions[0].steps==130 and s.regions[1].steps==0,"count source")
	check(s.regions[0].hunter=="alive" and s.regions[0].fog==7 and s.foes[0]==old,"source paused")
	check(s.growth.pending.size()==1 and s.growth.level==1 and run.history.frames.size()==1,"entry free offer")
	var last = s.foes.filter(func(f):return f.home==1)[0].duplicate()
	check(is_equal_approx(last.hp,2.4) and is_equal_approx(last.ram,1.1),"zone2 scaling")
	var frozen = s.regions[0].duplicate(true)
	var hunter = s.foes.filter(func(f):return f.hunter)[0].duplicate()
	s = replay(U)
	check(s.regions[0]==frozen and hunter==run.foe_at(hunter.pos),"paused during other actions")
	s = replay(D)
	s = replay(D)
	check(s.current==0 and s.highest==1 and s.regions[0]==frozen and s.regions[1].steps==3,"return keeps highest")
	s = replay(U)
	check(s.growth.pending.size()==1 and s.regions[0].steps==131 and s.regions[1].steps==3,"return no reward")
	s.player.pos = Vector2i(5,25)
	s = replay(U)
	check(s.highest==2 and s.current==2 and s.growth.pending.size()==2,"third entry")
	check(is_equal_approx(s.foes.back().hp,2.8) and is_equal_approx(s.foes.back().ram,1.2),"zone3 scaling")
	s = replay(D)
	s = replay(U)
	check(s.growth.pending.size()==2,"third no repeat")
	check(run.claim(0) and not run.rewind() and s.growth.pending.size()==1 and s.rules.capacity==5,"confirm")
	run.debug_edit("warp",0)
	run.debug_edit("spawn")
	check(s.highest==2 and is_equal_approx(s.foes.back().hp,2.8) and s.foes[0]==old,"new only")
	s = bare()
	s.player.pos = Vector2i(10,50)
	run.debug_edit("warp",1)
	run.debug_edit("stage",2)
	s.player.pos = Vector2i(10,49)
	s = replay(D)
	check(s.player.hp==6,"leave toxic tile")
	s = replay(U)
	check(s.player.hp==5.5,"return to toxic tile")

func hazards():
	var s = bare()
	run.debug_edit("height",2)
	for i in 12:
		s = replay(R if i%2==0 else L)
		check(s.player.hp==6.0-(i+1)*0.5,"half point per step")
	check(run.rewind() and run.state.player.hp==0.5,"undo final half point")
	s = bare()
	run.debug_edit("steps",99)
	var before = s.duplicate(true)
	check(not run.act(D) and s==before and run.history.frames.is_empty(),"blocked action")
	s.rules.health = 21
	s.player.hp = 21
	s = replay(R)
	check(s.regions[0].fog==1 and s.player.hp==21,"first row")
	for i in 5:
		s = replay(L if i%2==0 else R)
	check(s.player.hp==20 and s.regions[0].fog==2,"round up to half point")
	s = replay(U)
	check(s.player.hp==20,"exit")
	s.player.hp = 1
	s = replay(D)
	check(s.player.hp==0 and not run.act(U) and run.rewind() and run.state.player.hp==1,"poison death and recovery")
	run.debug_edit("fog")
	s = replay(D)
	check(s.player.hp==1,"off")
	s = bare()
	run.debug_edit("hunter")
	check(not run.debug_edit("hunter"),"manual unique")
	var hunter = s.foes[0]
	hunter.pos = Vector2i(7,72)
	hunter.wait = 1
	s = replay(L)
	check(s.foes[0].pos in [Vector2i(8,72),Vector2i(7,73)],"chase")
	s.foes[0].pos = Vector2i(7,72)
	s.foes[0].wait = 1
	s.player.pos = Vector2i(9,73)
	s = replay(R)
	check(s.foes[0].wait==2,"hunter cooldown")
	s.foes[0].pos = Vector2i(7,73)
	s.foes[0].wait = 1
	s.player.pos = Vector2i(6,71)
	s = replay(R)
	check(s.foes[0].pos==Vector2i(7,72) and not run.can_cross(Vector2i(7,73),s.foes[0].pos),"wall bypass")
	var blocked = s.duplicate(true)
	check(not run.act(D) and s==blocked,"wall still blocks hero")
	var hp_before = s.foes[0].hp
	s.player.pos = Vector2i(7,70)
	s = replay(D)
	check(s.foes[0].hp==hp_before,"wall shields hunter")
	s.foes[0].pos = Vector2i(9,73)
	s.foes[0].wait = 1
	s.player.pos = Vector2i(10,73)
	s = replay(U)
	check(s.foes[0].pos in [Vector2i(9,72),Vector2i(10,73)],"wall move")
	s.foes[0].pos = Vector2i(11,73)
	s.foes[0].hp = 1
	s.player.pos = Vector2i(10,73)
	s = replay(R)
	check(s.player.hp==4 and s.foes.is_empty() and s.regions[0].hunter=="dead" and s.growth.xp==0,"hunter ram no loot")
	run.debug_edit("stage",3)
	check(s.foes.is_empty() and not run.debug_edit("hunter"),"no revival")
	s = bare()
	run.debug_edit("hunter")
	s.foes[0].pos = Vector2i(10,71)
	s.foes[0].hp = 1
	s = replay(U)
	check(s.foes.is_empty() and s.growth.xp==0,"hunter ranged no loot")
	s = bare()
	s.player.pos = Vector2i(4,73)
	run.debug_edit("hunter")
	s.foes[0].pos = Vector2i(3,73)
	s.foes[0].wait = 1
	s = replay(L)
	check(s.player.hp==4 and s.foes[0].hp==9 and s.player.pos.x==4,"one collision")
	s.foes[0].wait = 1
	s.player.pos = Vector2i(5,73)
	s = replay(L)
	check(s.player.hp==2 and s.foes[0].hp==7,"enemy collision")
	s = reset()
	s.player.pos = Vector2i(2,53)
	s = replay(L)
	check(s.growth.level==2 and s.growth.pending.size()==1 and not s.beans.has(s.player.pos),"rich bean")
	check(run.rewind() and run.state.beans[Vector2i(1,53)]=="G" and run.state.growth.pending.is_empty(),"rich undo")

func route_test():
	var s = reset()
	check(s.rules.interval==1 and s.rules.fog_interval==5,"independent clocks")
	run.act(U)
	run.act(U)
	check(s.kills==1 and s.growth.level==2 and s.player.cooldown==0,"attack every step")
	s = reset()
	var path = Route.path(run)
	for dir in path:
		var old = s.player.pos
		for retry in 12:
			s = replay(dir)
			if s.won or s.player.hp<=0:
				break
			while not s.growth.pending.is_empty():
				check(run.claim(Route.choose(run)),"route choice")
			if old!=s.player.pos:
				break
		if s.won or s.player.hp<=0:
			break
	print("Route ",path.size()," turn ",s.turn," hp ",s.player.hp," levels ",s.growth.level," counts ",s.regions.map(func(r):return r.steps))
	check(s.won and not s.invincible and not run.act(D) and run.rewind() and not run.state.won,"normal completion")
	s = bare()
	for i in 100:
		run.act(R if i%2==0 else L)
	for i in 5:
		check(run.rewind(),"limited history")
	check(run.state.turn==95 and run.state.regions[0].steps==95 and not run.rewind(),"truncation")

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
	maps()
	timeline()
	crossings()
	hazards()
	route_test()
	print("A checks ",total," failed ",failures)
	quit(1 if failures else 0)
