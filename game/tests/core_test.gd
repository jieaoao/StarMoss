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
	check(s.foes[0].last==null,"wall hides player")
	check(run.rewind() and not run.can_cross(pos,pos+D),"restore walls")
	run.reset()

func _init():
	edge_tests()
	check(run.state.foes.size()==15 and run.state.player.pos==Vector2i(14,18),"map")
	check(run.Nav.explore(run,run.state.player.pos).size()==630,"floor connected")
	var original = run.state.duplicate(true)
	check(not run.act(D) and not run.act(Vector2i.ONE) and run.history.frames.is_empty() and run.state==original,"invalid")
	run.forecast()
	check(run.state==original,"prediction pure")
	run.act(U)
	check(run.state.rng!=original.rng,"patrol random targets")
	var after = run.state.duplicate(true)
	check(run.rewind() and run.state==original and run.act(U) and run.state==after,"patrol replay")
	test_ai()
	test_combat()
	test_energy()
	test_debug()
	setup("P..",{"normal_depth":5,"hunt_depth":5,"clear_gather":false})
	for i in 100:
		run.act(R if i%2==0 else L)
	check(run.history.frames.size() == 5,"bounded")
	for i in 5:
		run.rewind()
	check(run.state.turn == 95 and not run.rewind(),"no resurrection")
	run.act(R)
	check(run.rewind() and not run.rewind() and run.state.turn == 95,"branch")
	run.reset()
	run.act(U)
	run.act(U)
	check(run.debug_edit("normal_depth",-1) and run.history.frames.is_empty() and run.state.rules.normal_depth==0,"capacity edit")
	run.act(D)
	check(not run.rewind(),"no stored frame after edit")
	run.debug_edit("invincible")
	for i in 36:
		run.act(R if i%2==0 else L)
	check(run.state.player.hp==100,"invincibility")
	run.reset()
	for i in 500:
		if run.state.player.hp == 0:
			run.reset()
		var dir = run.DIRS[(i*7 + int(i/5.0))%4]
		original = run.state.duplicate(true)
		if run.act(dir):
			after = run.state.duplicate(true)
			if after.hunt.phase=="active" and (original.hunt.phase!="active" or after.hunt.stage!=original.hunt.stage) or original.hunt.phase=="active" and after.hunt.phase=="rest":
				check(not run.rewind() and after.rules.capacity==5,"phase barrier %d"%i)
			else:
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
	check(initial.beans.values().count("h")==12 and initial.beans.values().count("o")>100 and initial.beans.values().count("v")==10,"shipped beans")
	setup("Pov.",{"normal_depth":2})
	run.act(R)
	var first = run.state.duplicate(true)
	check(first.growth.xp==1 and not first.beans.has(first.player.pos),"bean grants once")
	run.act(R)
	var level = run.state.duplicate(true)
	check(level.growth.level==2 and level.growth.xp==1 and level.growth.needed==7 and level.growth.pending.size()==1,"rare bean")
	check(run.history.frames.size()==2 and run.rewind() and run.state==first,"undo level")
	check(run.act(R) and run.state==level,"same reward after undo")
	check(not run.claim(-1) and not run.claim(3) and run.state==level and run.history.frames.size()==2,"invalid confirm")
	run.debug_edit("xp")
	var stack = run.state.duplicate(true)
	check(stack.growth.level==4 and stack.growth.pending.size()==3 and stack.growth.xp==5 and stack.growth.needed==11,"carry multi-level xp")
	check(stack.growth.pending[0]==level.growth.pending[0] and stack.rng==level.rng,"pending locked and chase independent")
	check(run.history.frames.size()==2 and run.rewind() and run.state==first,"debug xp keeps old frames")
	run.act(R)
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
	check(run.act(L) and run.history.frames.size()==1 and run.rewind() and run.state==committed and not run.rewind(),"post commit history")
	run.reset()
	check(run.state==initial,"reset progression")
	setup("Ph.")
	run.act(R)
	check(run.state.beans.has(Vector2i.RIGHT),"full hp leaves heart")
	run.act(R)
	run.state.player.hp -= 1
	var wounded = run.state.duplicate(true)
	run.act(L)
	check(run.state.player.hp==100 and run.state.beans.is_empty(),"heal capped")
	check(run.rewind() and run.state==wounded,"restore heart")
	setup("Ph",{"period":1,"enemy_health":16})
	run.spawn(R)
	run.act(R)
	check(run.state.player.pos==Vector2i.ZERO and run.state.beans.has(R) and run.state.player.hp==92,"blocked ram leaves heart")
	run.act(R)
	check(run.state.player.pos==R and run.state.beans.is_empty() and run.state.player.hp==99 and run.state.growth.xp==1 and run.state.gold==1,"ram kill then heal")
	setup("PoEE",{"pierce":1,"kill_xp":3,"enemy_health":1,"first_xp":2,"xp_step":0})
	run.attack(R)
	run.act(R)
	check(run.state.kills==2 and run.state.growth.level==4 and run.state.growth.xp==1,"piercing multi kill")
	setup("PE",{"health":1,"first_xp":1,"enemy_health":1})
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
		check(run.state.player.hp == (17 if key=="health" else 2),"health effect")

func test_ai():
	# Lose line of sight while still within five cells. The target stays at the gap.
	setup("P..",{"movement":false,"attacks":false})
	run.start(["P..","..E"],run.state.rules,["+-+-+-+","|. . .|","+ + +-+","|. . .|","+-+-+-+"])
	var watcher = run.state.foes[0]
	run.act(D)
	check(watcher.mode=="alert" and watcher.last==D,"visible through corridor")
	run.act(R)
	run.act(U)
	check(watcher.mode=="chase","one open path at corner")
	run.act(R)
	check(watcher.mode=="memory" and watcher.last==R,"wall starts search")
	for i in 3:
		run.act(D)
		check(watcher.last==R,"blocked actions do not reduce search")
	run.state.rules.movement = true
	watcher.wait = 1
	run.act(L)
	check(watcher.last==R and watcher.mode=="chase","reacquire past corner")
	run.act(R)
	for i in 3:
		run.act(L if i%2==0 else R)
	check(watcher.last!=null,"corner reappears before timeout")
	setup("P...",{"radius":1,"sight":1,"leash":1})
	run.spawn(3*R)
	watcher = run.state.foes[0]
	watcher.pos = R
	watcher.mode = "return"
	watcher.wait = 1
	run.act(R)
	check(watcher.mode=="memory" and watcher.last==Vector2i.ZERO,"return can reacquire through contact")
	setup("P..",{"radius":1,"sight":0,"length":1})
	run.start(["P......E"],run.state.rules)
	watcher = run.state.foes[0]
	watcher.pos = 4*R
	watcher.mode = "return"
	watcher.wait = 1
	watcher.hp = 9
	for i in 5:
		run.act(R if i%2==0 else L)
	check(watcher.area.has(watcher.pos) and watcher.mode=="patrol" and watcher.hp==9,"return home wounded")
	setup("P..",{"movement":false,"attacks":false})
	run.start(["P...","..E."],run.state.rules,["+-+-+-+-+","|. . . .|","+ + +-+-+","|. . . .|","+-+-+-+-+"])
	watcher = run.state.foes[0]
	run.act(R)
	for i in 4:
		run.act(R if i in [0,1,3] else L)
	for i in 3: run.wait_turn()
	check(watcher.mode in ["return","patrol"] and watcher.last==null and watcher.known==null,"lose aggro behind wall")
	setup("P..",{"movement":false,"charging":false})
	run.start(["P....","....E","....."],run.state.rules)
	run.state.rules.enemy_width = 3
	run.act(R)
	check(run.state.foes[0].locked.has(R),"widened lock")
	run.act(D)
	check(run.state.player.hp==88,"widened hit")
	setup("P..",{"movement":false,"attacks":false,"collision":false})
	run.start(["PE"],run.state.rules)
	run.act(R)
	check(run.state.player.hp==100 and run.state.foes[0].hp==30 and not run.state.foes[0].charge,"disabled damage and attacks")
	setup("P...........E")
	var s = run.state
	var f = s.foes[0]
	for i in 12:
		var old = f.pos
		run.act(R if i%2==0 else L)
		check(f.mode=="patrol" and f.area.has(f.pos) and f.charge==0,"patrol")
		check((old!=f.pos)==(i%4==0),"staggered patrol")
	setup("P..E",{"patrol":false})
	s = run.state
	f = s.foes[0]
	s.edges = ["+-+-+-+-+","|. .|. .|","+-+-+-+-+"]
	run.act(R)
	check(f.hp==30 and f.last==null and f.charge==0,"blind wall blocks sight and attack")
	check(run.Pursuit.attack_area(run,f,L)==[R*2],"enemy ray stops at wall")
	check(run.debug_edit("occlusion") and not run.rewind(),"toggle barrier")
	run.act(L)
	check(f.mode=="alert","disable wall vision")
	setup("P.....E",{"sight":2,"length":6})
	s = run.state
	f = s.foes[0]
	run.attack(R)
	check(f.hp==20 and f.mode=="memory" and not f.sees and f.charge==0 and f.last==Vector2i.ZERO,"hit reveals origin without extending sight")
	for i in 7:
		run.wait_turn()
		if i<6:
			check(f.mode==("memory" if i<3 else "search") and f.last==Vector2i.ZERO and f.search==5-i,"search remembers last")
	check(f.last==null and f.mode in ["return","patrol"] and f.hp==20 and not f.charge,"lost aggro no heal")
	run.wait_turn()
	check(f.mode=="patrol","resume")
	setup("P....E",{"sight":4,"radius":0,"leash":4})
	f = run.state.foes[0]
	run.act(R)
	run.act(L)
	check(f.last==null and not f.charge,"force disengage")
	setup("P....E",{"sight":4,"power":1,"movement":false})
	f = run.state.foes[0]
	run.act(R)
	run.act(L)
	check(f.mode=="memory","lost sight")
	run.act(R)
	check(f.mode=="chase","reacquired")
	setup("P....E",{"power":1,"normal_depth":2})
	f = run.state.foes[0]
	run.act(R)
	check(f.wait==2 and f.charge==1,"first tick")
	run.act(L)
	check(f.wait==1 and f.charge==2 and f.pos==5*R,"move while charging")
	run.act(R)
	check(f.wait==3 and f.charge==3 and f.pos==4*R,"third tick moves")
	var before = run.state.duplicate(true)
	run.act(L)
	var locked = run.state.duplicate(true)
	check(f.warning==1 and f.pos==4*R and f.direction==L and f.locked==[3*R,2*R,R,Vector2i.ZERO],"lock on fourth")
	check(not run.act(L) and run.state==locked,"wall does not spend warning")
	run.act(R)
	var fired = run.state.duplicate(true)
	check(fired.player.hp==88 and not f.warning and not f.charge,"hit once")
	check(run.rewind() and run.state==locked and run.rewind() and run.state==before,"rewind strike and lock")
	check(run.act(L) and run.state==locked and run.act(R) and run.state==fired,"repeat strike")
	setup("P...E",{"charge_time":1,"warning_time":2})
	run.start(["P...E","....."],run.state.rules)
	f = run.state.foes[0]
	run.act(R)
	var cells = f.locked.duplicate()
	run.act(D)
	check(f.warning==1 and f.locked==cells,"locked during dodge")
	run.act(R)
	check(run.state.player.hp==100 and f.warning==0 and run.events.back().cells==cells,"miss matches lock")
	setup("P..E",{"charge_time":1,"enemy_health":20,"initial_energy":20})
	run.attack(R)
	run.attack(R)
	check(run.state.foes.is_empty() and run.state.player.hp==100,"kill cancels")
	setup("P.E",{"charge_time":1})
	run.act(R)
	run.act(R)
	check(run.state.player.hp==92 and run.state.foes[0].hp==22,"collision replaces strike")
	setup("P.E",{"enemy_min":2,"charge_time":1,"movement":false})
	run.act(R)
	f = run.state.foes[0]
	check(not f.warning and f.charge==1,"hold ready")
	run.act(L)
	check(f.warning and f.locked.has(Vector2i.ZERO) and not f.locked.has(R),"adjustable enemy blind")

func test_combat():
	for dir in run.DIRS:
		for dist in [1,2,3,4,5]:
			setup("P",{"movement":false})
			var rows = []
			for i in 11:
				rows.append("...........")
			rows[5] = ".....P....."
			run.start(rows,run.state.rules)
			var origin = run.state.player.pos
			run.spawn(origin+dir*dist)
			var preview = run.weapon.cells(run,dir)
			var before = run.state.duplicate(true)
			check(run.attack(dir) and run.state.player.pos==origin and run.state.player.hp==100,"stationary attack")
			check(run.state.foes[0].hp==(20 if dist<=3 else 30),"active range %s %d"%[dir,dist])
			check(run.events[0].cells==preview and preview[0]==origin+dir and preview.back()==origin+mini(dist,3)*dir,"preview matches hit cells")
			var after = run.state.duplicate(true)
			check(run.rewind() and run.state==before and run.attack(dir) and run.state==after,"replay attack")
	setup("PEE",{"movement":false})
	run.act(R)
	check(run.state.foes[1].hp==30 and not run.events.any(func(e): return e.type=="attack"),"no shot on failed bump")
	setup("PEE",{"movement":false,"enemy_health":8})
	run.act(R)
	check(run.state.kills==1 and run.state.player.pos==R and run.state.player.energy==14 and run.state.foes[0].hp==8,"ram kill moves without shooting")
	setup("P...",{"movement":false,"width":3})
	run.start(["P...","..E."],run.state.rules,["+-+-+-+-+","|. . . .|","+-+ + + +","|. . . .|","+-+-+-+-+"])
	run.attack(R)
	check(run.state.foes[0].hp==30,"wide side lane blocked at origin")
	setup("P.EEEE",{"movement":false})
	run.attack(R)
	var s = run.state
	check(s.foes[0].hp==20 and s.foes[1].hp==30 and s.foes[2].hp==30,"second tile is first valid target")
	setup("P...E",{"movement":false})
	run.debug_edit("xp")
	run.state.growth.pending[0][0] = "length"
	check(run.claim(0) and run.attack(R) and run.state.foes[0].hp==20,"reach upgrade")
	setup("PE",{"health":8,"enemy_health":8})
	run.act(R)
	check(run.state.player.hp==0 and run.state.foes.is_empty() and run.state.player.pos.x==0,"mutual death")
	check(not run.act(R) and run.rewind() and run.state.player.hp==8 and run.state.foes.size()==1,"undo death")
	run.act(R)
	run.finish()
	check(not run.rewind() and run.state.ended,"finish locks")
	setup("EPE",{"period":1})
	run.state.foes[1].hp = 8
	run.act(L)
	check(run.state.player.hp==84 and run.state.coins[2*R]==1,"enemy collision drop")
	test_contact_priority()
	setup("P..E",{"enemy_health":10,"kill_xp":0,"normal_depth":4})
	run.state.beans[3*R] = "o"
	run.state.coins[3*R] = 2
	var start = run.state.duplicate(true)
	run.attack(R)
	check(run.state.growth.xp==0 and run.state.coins[3*R]==3,"coin stack no xp")
	run.act(R)
	run.act(R)
	run.act(R)
	check(run.state.gold==3 and run.state.growth.xp==1 and run.state.coins.is_empty(),"bean plus coins")
	check(run.rewind() and run.state.gold==0 and run.state.coins[3*R]==3 and run.rewind() and run.rewind() and run.rewind() and run.state==start,"undo pickup and drop")

func test_debug():
	run.reset()
	run.act(U)
	check(run.debug_edit("spawn") and run.state.foes.size()==16 and run.history.frames.is_empty(),"spawn")
	check(run.debug_edit("clear") and run.state.foes.size()==15 and not run.state.kills,"clear test only")
	for k in run.Settings.FLAGS:
		var original = run.state.rules[k]
		check(run.debug_edit(k) and run.state.rules[k]!=original,"toggle "+k)
	for k in run.Settings.LIMITS:
		var n = run.state.rules[k]
		var delta = 1 if k in ["spawn_min","wild_min","front_min"] else 2
		if n+delta>run.Settings.LIMITS[k][1]: delta = -delta
		check(run.debug_edit(k,delta) and run.state.rules[k]==n+delta,"edit "+k)
	run.debug_edit("invincible")
	var path = "user://test_only_04.cfg"
	check(run.Settings.save_profile(run.state,path),"save")
	var loaded = run.Settings.read_profile(path)
	check(loaded.rules==run.state.rules and loaded.invincible,"reload")
	run.reset()
	check(run.state.rules.power==10 and not run.state.invincible,"factory unchanged")

func test_contact_priority():
	# Same corridor and move timing as the report. Left detects the hero,
	# then up takes the tile both actors would try to enter.
	run.reset()
	var s = run.state
	s.foes.clear()
	s.player.pos = Vector2i(26,9)
	run.spawn(Vector2i(25,7))
	run.act(L)
	run.wait_turn()
	check(s.foes[0].wait==1 and s.foes[0].charge==2,"pursuit due")
	var before = s.duplicate(true)
	run.act(U)
	check(s.player.hp==100 and s.player.pos==Vector2i(25,8) and s.growth.xp==1,"player gets the contested tile")
	check(s.foes[0].pos==Vector2i(25,7) and s.foes[0].hp==30 and s.foes[0].charge==3 and s.foes[0].wait==1,"no auto attack; movement still ready")
	check(not run.events.any(func(e): return e.type in ["collision","pursue"]),"no phantom contact")
	var after = s.duplicate(true)
	check(run.forecast().any(func(e): return e.type=="collision" and e.attacker!=0) and s==after,"stationary next turn forecast")
	check(run.rewind() and run.state==before and run.act(U) and run.state==after,"contested replay")
	run.act(U)
	check(run.state.player.hp==92 and run.state.foes[0].hp==22 and run.state.player.pos==Vector2i(25,8),"player ram once")
	check(run.events.filter(func(e): return e.type=="collision").size()==1,"no second ram")
	run.rewind()
	run.act(D)
	check(run.state.player.hp==100 and run.state.foes[0].warning==1,"retreat allows new warning without collision")

	setup("EPE",{"period":1,"charge_time":1})
	run.act(L)
	var other = run.state.foes[1]
	check(other.warning==0 and other.charge==1 and other.hp==22 and run.state.player.hp==84,"adjacent ram before new warning")
	check(run.events.any(func(e): return e.type=="collision" and e.attacker==other.id),"enemy initiated")
	check(run.rewind() and run.state.player.hp==100 and run.state.foes[1].hp==30,"restore both rams")
	setup("EPE",{"period":1,"charge_time":1})
	run.state.edges = ["+-+-+-+","|. .|.|","+-+-+-+"]
	run.act(L)
	check(run.state.player.hp==92 and run.state.foes[1].hp==30,"wall prevents adjacent ram")
	setup("EPE",{"period":1,"enemy_health":8})
	run.act(L)
	check(run.state.player.hp==92 and run.state.player.pos==Vector2i.ZERO and run.state.foes[0].pos==2*R and run.state.gold==1,"ram kill safe, other foe holds firing distance")
	setup("P.E",{"period":1,"charge_time":1})
	run.act(R)
	check(run.state.player.hp==100 and run.state.foes[0].warning==1,"approach can start a warning")
	run.act(L)
	check(run.state.player.hp==88,"locked strike still hits new position")
	setup("P.E",{"period":1})
	run.start(["..E","P.E","..E"],run.state.rules)
	run.act(R)
	check(run.state.player.hp==100 and run.state.foes[1].hp==30,"approach through group")
	setup("P.E",{"period":1})
	run.start([".E.","P.E",".E."],run.state.rules)
	run.act(R)
	check(run.state.player.hp==100 and run.state.foes.all(func(f): return f.wait==1),"all contenders yield")

func test_energy():
	setup("Po..E",{"movement":false})
	var s = run.state
	check(s.player.energy==10 and s.rules.max_energy==30 and s.rules.period==3 and s.rules.patrol_period==4,"defaults")
	var initial = s.duplicate(true)
	check(not run.act(L) and not run.attack(Vector2i.ONE) and s==initial and run.history.frames.is_empty(),"invalid inputs")
	s.coins[R] = 1
	check(run.act(R) and s.growth.xp==1 and s.gold==1 and s.player.energy==14 and s.foes[0].hp==30,"move collect once no attack")
	check(run.rewind() and run.state.player.energy==10 and run.state.coins.has(R),"undo move")
	run.act(R)
	run.act(L)
	run.act(R)
	run.act(L)
	run.act(R)
	check(run.state.player.energy==30 and run.state.turn==5,"cap")
	for shot in 3:
		check(run.attack(L),"full energy shot")
	check(not run.attack(L) and run.state.turn==8,"fourth shot denied")
	setup("PE",{"movement":false,"charge_time":2,"initial_energy":20,"normal_depth":2})
	s = run.state
	check(run.attack(R) and s.player.hp==100 and s.foes[0].hp==20 and s.player.energy==10,"adjacent shot no automatic collision")
	var before = s.duplicate(true)
	check(run.attack(L) and s.player.energy==0 and s.foes[0].warning==1 and s.log.has("空挥"),"exact cost wall miss")
	var locked = s.duplicate(true)
	check(not run.attack(R) and s==locked and run.history.frames.size()==2,"no free tick or snapshot")
	check(run.rewind() and run.state==before and run.attack(L) and run.state==locked,"replay whiff")
	check(run.wait_turn() and run.state.player.energy==0 and run.state.player.hp==88 and run.state.turn==3,"wait resolves lock")
	check(run.rewind() and run.state==locked,"undo wait")
	setup("PE",{"period":1})
	run.attack(R)
	check(run.state.foes[0].hp==12 and run.state.player.hp==92 and run.state.player.energy==0,"ram after attack")
	setup("PE",{"period":1,"health":8})
	before = run.state.duplicate(true)
	run.attack(R)
	check(run.state.player.hp==0 and run.rewind() and run.state==before,"undo fatal attack")
	setup("PE",{"period":1,"enemy_health":10,"first_xp":1})
	before = run.state.duplicate(true)
	run.attack(R)
	var kill = run.state.duplicate(true)
	check(kill.foes.is_empty() and kill.growth.level==2 and kill.coins[R]==1 and kill.player.energy==0 and kill.player.hp==100,"shot kills before ram")
	check(run.rewind() and run.state==before and run.attack(R) and run.state==kill,"reward replay")
	setup("PE",{"period":1})
	run.act(R)
	check(run.state.player.energy==10 and run.state.turn==1,"failed ram no energy")
	setup("PE",{"period":1})
	run.wait_turn()
	check(run.state.player.hp==92 and run.state.foes[0].hp==22 and run.state.player.energy==10,"wait ram")
	setup("P.E",{"movement":false})
	run.state.edges = ["+-+-+-+","|.|. .|","+-+-+-+"]
	check(run.attack(R) and run.events[0].cells.is_empty() and run.state.foes[0].hp==30 and run.state.player.energy==0,"wall air swing")
	setup("P...",{"width":3,"movement":false})
	run.start([".E..","P.E.","...E"],run.state.rules)
	run.attack(R)
	check(run.state.foes.all(func(f): return f.hp==20),"wide lanes hit")
	setup("PEE",{"blind":1,"length":1,"movement":false})
	run.attack(R)
	check(run.state.foes[0].hp==30 and run.state.foes[1].hp==20,"custom minimum")
	setup("P..E",{"initial_energy":20})
	run.attack(R)
	run.attack(L)
	run.wait_turn()
	check(run.state.foes[0].pos==R*3 and run.state.foes[0].charge==3,"hold firing position on missed shot")
	run.wait_turn()
	check(run.state.foes[0].warning==1 and not run.attack(R),"zero energy warning")
	run.debug_edit("fill")
	check(run.state.player.energy==30 and run.history.frames.is_empty(),"fill")
	run.debug_edit("empty")
	run.debug_edit("infinite_energy")
	check(run.attack(R) and run.state.player.energy==0 and run.state.turn==5,"unlimited costs turn")
	run.debug_edit("energy",23)
	check(run.state.player.energy==23,"partial energy")
	var path = "user://legacy_fixture.cfg"
	var fixture = ConfigFile.new()
	var old = {"power":14,"ram":11,"enemy_health":40,"blind":2,"length":7,"period":2,"patrol_period":3,"interval":6}
	for k in old:
		fixture.set_value("combat",k,old[k])
	fixture.save(path)
	var hash_before = FileAccess.get_sha256(path)
	var profile = run.Settings.read_profile("user://missing_043_fixture.cfg",path)
	var r = profile.rules
	check(profile.legacy and r.power==14 and r.enemy_health==40 and r.ram==11 and not r.has("interval"),"legacy values")
	check(r.blind==0 and r.length==3 and r.period==3 and r.patrol_period==4 and r.initial_energy==10 and not r.infinite_energy,"new baseline")
	check(hash_before==FileAccess.get_sha256(path),"legacy intact")
	# Mixed action replay under real patrol RNG, including resource starvation.
	run.reset()
	for i in 120:
		if run.state.player.hp<=0:
			run.reset()
		var kind = ["move","attack","wait","attack","move","move","attack"][i%7]
		var dir = Vector2i.ZERO if kind=="wait" else run.DIRS[(i+int(i/7.0))%4]
		var prior = run.state.duplicate(true)
		var history_size = run.history.frames.size()
		if run.act(dir,kind):
			var result = run.state.duplicate(true)
			var cap = result.rules.hunt_depth if result.hunt.phase=="active" else result.rules.normal_depth
			check(result.turn==prior.turn+1 and run.history.frames.size()==mini(history_size+1,cap),"single tick "+kind)
			check(run.rewind() and run.state==prior and run.act(dir,kind) and run.state==result,"mixed replay "+kind)
		else:
			check(run.state==prior and run.history.frames.size()==history_size,"no change "+kind)
	setup("P...E",{"initial_energy":23,"move_gain":7,"attack_cost":12,"max_energy":27})
	run.act(R)
	check(run.state.player.energy==27 and run.state.log.has("向右移动  能量+4"),"partial refill")
	run.attack(L)
	check(run.state.player.move_dir==R and run.state.player.attack_dir==L and run.state.player.energy==15,"independent directions")
	run.attack(R)
	var starved = run.state.duplicate(true)
	check(run.state.player.energy==3 and not run.attack(R) and run.state==starved,"insufficient nonzero")
	run.debug_edit("max_energy",-20)
	check(run.state.rules.initial_energy==7 and run.state.player.energy==3,"clamp initial")
	setup("PEE",{"movement":false})
	run.debug_edit("xp")
	run.state.growth.pending[0][0] = "pierce"
	check(run.claim(0) and run.attack(R) and run.state.foes.all(func(f): return f.hp==20),"pierce upgrade")
