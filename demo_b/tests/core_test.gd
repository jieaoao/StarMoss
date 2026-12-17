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

const Tide = Regions.Tide

func advance(index):
	var dir = (U if run.state.turn%2==0 else D) if index==0 else (R if run.state.turn%2==0 else L)
	return replay(dir).regions[index].tide

func timeline():
	for index in 3:
		var s = bare()
		if index:
			run.debug_edit("warp",index)
		s.invincible = true
		s.foes.clear()
		s.player.pos = [Vector2i(10,73),Vector2i(10,48),Vector2i(10,1)][index]
		var dry = s.regions[index].tide
		var calm = [[60,45,30,20],[40,30,20,15],[25,20,15,10]][index]
		var warning = [8,5,5][index]
		var rise = [3,3,4][index]
		var height = 0
		var t = dry
		for n in [9,9,7][index]:
			var length = calm[mini(n,3)]
			var goal = mini(25,height+rise)
			check(t.round==n+1 and t.completed==n and t.target==goal,"round start")
			for k in length:
				check(t.water==height and t.phase==Tide.CALM and t.remaining==length-k,"calm")
				t = advance(index)
			for k in warning:
				check(t.water==height and t.phase==Tide.WARNING and t.remaining==warning-k,"warning")
				for depth in range(1,26):
					check(Tide.forecast(t,depth)==(depth>height and depth<=goal),"preview exact")
				t = advance(index)
			var ticks = (goal-height)*2
			for k in ticks:
				check(t.phase==Tide.RISING and t.remaining==ticks-k and t.next_row==2-k%2,"rise countdown")
				check(t.water==height+floori(k/2.0) and t.target==goal,"rise height")
				t = advance(index)
			height = goal
			check(t.water==height and t.completed==n+1,"settled")
			check(Tide.danger(t)==mini(4,n+1),"danger cap")
		check(t.phase==Tide.FULL and t.remaining==0 and t.next_row==0 and t.water==25,"full")
		print("Zone ",index+1," full after ",run.state.turn," actions, ",t.completed," rounds")
		var snapshot = t.duplicate(true)
		for i in 10:
			check(advance(index)==snapshot,"stable after full")
		check(run.state.player.hp==6,"invincible")
		run.state.invincible = false
		advance(index)
		check(run.state.player.hp==5,"full still hurts")
		for r in run.state.regions:
			if r.index!=index:
				check(r.tide.water==0 and r.steps==0,"no spill")

func crossings():
	var s = reset()
	s.player.pos = Vector2i(10,50)
	run.debug_edit("phase",2)
	s.foes[0].hp = 1
	var old = s.foes[0].duplicate()
	check(not s.regions[1].active and s.highest==0,"inactive")
	s = replay(U)
	check(s.highest==1 and s.current==1 and s.regions[0].steps==1 and s.regions[1].steps==0,"source time")
	check(s.regions[0].tide.next_row==1 and s.regions[1].tide.remaining==40 and s.foes[0]==old,"partial rise")
	check(s.growth.pending.size()==1 and s.growth.level==1 and run.history.frames.size()==1,"entry free offer")
	var last = s.foes.back()
	check(is_equal_approx(last.hp,2.4) and is_equal_approx(last.ram,1.1),"zone2 scaling")
	var frozen = s.regions[0].duplicate(true)
	s = replay(U)
	s = replay(D)
	s = replay(D)
	check(s.current==0 and s.highest==1 and s.regions[0]==frozen and s.regions[1].tide.remaining==37,"pause on return")
	s = replay(U)
	check(s.growth.pending.size()==1 and s.regions[0].tide.water==1 and s.regions[1].steps==3,"resume, no duplicate")
	s.player.pos = Vector2i(5,25)
	s = replay(U)
	check(s.highest==2 and s.current==2 and s.growth.pending.size()==2,"zone3")
	check(is_equal_approx(s.foes.back().hp,2.8) and is_equal_approx(s.foes.back().ram,1.2),"zone3 scaling")
	s = replay(D)
	s = replay(U)
	check(s.growth.pending.size()==2,"third no repeat")
	check(run.claim(0) and not run.rewind() and s.growth.pending.size()==1 and s.rules.capacity==5,"commit")
	run.debug_edit("warp",0)
	run.debug_edit("spawn")
	check(s.highest==2 and is_equal_approx(s.foes.back().hp,2.8) and s.foes[0]==old,"new only")
	s = bare()
	run.debug_edit("warp",1)
	run.debug_edit("water",1)
	s.player.pos = Vector2i(10,49)
	s = replay(D)
	check(s.player.hp==6,"safe landing")
	s = replay(U)
	check(s.player.hp==5,"flooded landing")
	check(run.rewind() and run.state.player.hp==6 and run.state.current==0,"cross back")
	check(run.rewind() and run.state.current==1,"cross twice")

func hazards():
	var s = bare()
	var initial = s.duplicate(true)
	check(not run.act(D) and s==initial and run.history.frames.is_empty(),"wall")
	run.debug_edit("water",25)
	run.spawn(Vector2i(14,73))
	var enemy = s.foes[0]
	run.act(L)
	run.act(L)
	check(enemy.hp==2 and enemy.pos==Vector2i(13,73) and enemy.wait==2,"enemy walks underwater")
	var submerged = s.duplicate(true)
	check(not run.act(D) and s==submerged,"underwater wall")
	s = bare()
	run.debug_edit("phase",1)
	s.player.pos = Vector2i(10,50)
	s = replay(U)
	check(s.regions[0].tide.remaining==7,"leave in warning")
	s = replay(D)
	check(s.regions[0].tide.remaining==7,"return in warning")
	s = replay(D)
	check(s.regions[0].tide.remaining==6,"resume in warning")
	var target = Vector2i(11,73)
	for key in ["o","h","G"]:
		s = bare()
		s.player.hp = 3
		s.beans[target] = key
		run.debug_edit("phase",1)
		s = replay(R)
		check(not s.beans.has(target),"collect in warning")
		check(s.player.hp==(5 if key=="h" else 3),"heart")
		check(s.growth.pending.size()==(1 if key=="G" else 0),"rich")
		run.rewind()
		check(run.state.beans[target]==key,"restore bean")
		run.debug_edit("water",2)
		s = replay(R)
		check(s.player.hp==2 and s.beans[target]==key and s.growth.xp==0 and s.growth.level==1,"underwater locked")
		s = replay(L)
		s = replay(U)
		check(s.player.hp==1,"no damage on exit")
	s = bare()
	s.rules.health = 21
	s.player.hp = 21
	s.beans[target] = "G"
	run.debug_edit("water",1)
	run.debug_edit("phase",2)
	s = replay(L)
	s = replay(R)
	check(s.regions[0].tide.water==2 and s.player.hp==18 and s.beans.has(target),"covered now")
	check(run.events.filter(func(e):return e.type=="water").size()==1,"one exposure")
	s = replay(R)
	check(s.player.hp==15 and s.beans.has(target),"unavailable")
	check(run.rewind() and run.rewind() and run.state.player.hp==21 and not Regions.submerged(run.state,target),"water reversal")
	s = bare()
	s.beans[target] = "o"
	run.debug_edit("water",1)
	run.debug_edit("interval",-1)
	run.debug_edit("phase",2)
	s = replay(R)
	check(s.player.hp==5 and not s.beans.has(target) and s.growth.xp==1,"last moment pickup")
	check(run.rewind() and run.state.beans.has(target) and run.state.player.hp==6,"restore last moment")
	s = bare()
	run.debug_edit("water",2)
	run.spawn(target)
	s = replay(R)
	check(s.player.pos==Vector2i(10,73) and s.player.hp==4 and s.foes[0].hp==1,"ram plus water")
	s = replay(R)
	check(s.player.pos==target and s.player.hp==2 and s.foes.is_empty() and s.growth.xp==3,"kill and ram")
	s = replay(L)
	s = replay(R)
	check(s.player.hp==0 and not run.act(L) and run.rewind() and run.state.player.hp==1,"death undo")
	s = bare()
	run.debug_edit("round",4)
	run.debug_edit("calm",-10)
	run.debug_edit("warning",-5)
	run.debug_edit("rise",2)
	run.debug_edit("interval",1)
	var t = s.regions[0].tide
	check(t.round==5 and t.completed==4 and t.remaining==10 and t.target==5,"round and edits")
	run.debug_edit("pause")
	var saved = t.duplicate(true)
	run.act(R)
	check(t==saved and s.turn==1,"pause")
	run.debug_edit("pause")
	run.debug_edit("phase",1)
	check(t.remaining==3,"warning edit")
	run.debug_edit("skip")
	check(t.remaining==15 and t.next_row==3,"fast trigger")
	run.debug_edit("skip")
	check(t.round==6 and t.water==5 and t.target==10 and t.remaining==15,"fourth plus")
	run.debug_edit("water",19)
	run.debug_edit("phase",2)
	check(t.target==25 and t.remaining==3,"partial final")
	for i in 3:
		run.act(L if i%2==0 else R)
	check(t.phase==Tide.FULL and not run.debug_edit("skip"),"full debug lock")
	check(run.debug_edit("water",-1) and t.phase==Tide.CALM,"debug lower")

func route_test():
	var s = reset()
	check(s.rules.interval==1 and s.regions[0].tide.table[0].interval==2,"independent clocks")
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
	print("Route ",path.size()," turn ",s.turn," hp ",s.player.hp," levels ",s.growth.level," kills ",s.kills," counts ",s.regions.map(func(r):return r.steps)," water ",s.regions.map(func(r):return r.tide.water))
	check(s.won and not s.invincible and not run.act(D) and run.rewind() and not run.state.won,"normal completion")
	s = bare()
	s.invincible = true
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
	print("B checks ",total," failed ",failures)
	quit(1 if failures else 0)
