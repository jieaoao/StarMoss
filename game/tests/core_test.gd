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
	test_debug()
	setup("P..",{"capacity":5})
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
	check(run.debug_edit("capacity",-5) and run.history.frames.is_empty() and run.state.rules.capacity==0,"capacity edit")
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
	setup("Pov.")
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
	setup("Po.EE",{"pierce":1,"kill_xp":3,"enemy_health":1,"first_xp":2,"xp_step":0})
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
	check(watcher.mode=="search" and watcher.last==R,"wall starts search")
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
	check(watcher.mode=="alert" and watcher.last==Vector2i.ZERO,"return can reacquire")
	setup("P..",{"radius":1,"sight":0,"length":1})
	run.start(["P......E"],run.state.rules)
	watcher = run.state.foes[0]
	watcher.pos = 4*R
	watcher.mode = "return"
	watcher.wait = 1
	watcher.hp = 9
	for i in 4:
		run.act(R if i%2==0 else L)
	check(watcher.area.has(watcher.pos) and watcher.mode=="patrol" and watcher.hp==9,"return home wounded")
	setup("P..",{"movement":false,"attacks":false})
	run.start(["P...","..E."],run.state.rules,["+-+-+-+-+","|. . . .|","+ + +-+-+","|. . . .|","+-+-+-+-+"])
	watcher = run.state.foes[0]
	run.act(R)
	for i in 4:
		run.act(R if i in [0,1,3] else L)
	check(watcher.mode=="return" and watcher.last==null,"lose aggro behind wall")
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
		check((old!=f.pos)==(i%3==0),"staggered patrol")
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
	setup("P.....E",{"sight":2,"length":5,"interval":10})
	s = run.state
	f = s.foes[0]
	run.act(R)
	check(f.hp==20 and f.mode=="alert" and f.charge==1 and f.last==R,"out of sight hit")
	for i in 4:
		run.act(L if i%2==0 else R)
		if i<3:
			check(f.mode=="search" and f.last==R and f.search==3-i,"search remembers last")
	check(f.last==null and f.mode=="return" and f.hp==20 and not f.charge,"lost aggro no heal")
	run.act(L)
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
	check(f.mode=="search","lost sight")
	run.act(R)
	check(f.mode=="chase","reacquired")
	setup("P....E",{"power":1})
	f = run.state.foes[0]
	run.act(R)
	check(f.wait==1 and f.charge==1,"first tick")
	run.act(L)
	check(f.wait==2 and f.charge==2 and f.pos==4*R,"move while charging")
	run.act(R)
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
	setup("P...E",{"charge_time":1,"enemy_health":20})
	run.act(R)
	run.act(R)
	check(run.state.foes.is_empty() and run.state.player.hp==100,"kill cancels")
	setup("P.E",{"charge_time":1})
	run.act(R)
	run.act(R)
	check(run.state.player.hp==92 and run.state.foes[0].hp==12,"collision replaces strike")
	setup("P.E",{"enemy_min":2,"charge_time":1,"movement":false})
	run.act(R)
	f = run.state.foes[0]
	check(not f.warning and f.charge==1,"hold ready")
	run.act(L)
	check(f.warning and f.locked.has(Vector2i.ZERO) and not f.locked.has(R),"adjustable enemy blind")

func test_combat():
	for dir in run.DIRS:
		for dist in [2,3,4,5]:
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
			check(run.act(dir) and run.state.player.pos==origin+dir,"move first")
			check(run.state.foes[0].hp==(20 if dist<=4 else 30),"pre-move range %s %d"%[dir,dist])
			check(run.events[0].cells==preview and preview[0]==origin+2*dir and preview.back()==origin+mini(dist,4)*dir,"preview matches hit cells")
			var after = run.state.duplicate(true)
			check(run.rewind() and run.state==before and run.act(dir) and run.state==after,"replay attack")
	setup("PEE",{"movement":false})
	run.act(R)
	check(run.state.foes[1].hp==30 and not run.events.any(func(e): return e.type=="attack"),"no shot on failed bump")
	setup("PEE",{"movement":false,"enemy_health":8})
	run.act(R)
	check(run.state.kills==2 and run.state.player.pos==R,"ram kill then fire from origin")
	setup("P...",{"movement":false,"width":3})
	run.start(["P...","..E."],run.state.rules,["+-+-+-+-+","|. . . .|","+-+ + + +","|. . . .|","+-+-+-+-+"])
	run.act(R)
	check(run.state.foes[0].hp==30,"wide side lane blocked at origin")
	setup("P.EEEE",{"movement":false})
	run.act(R)
	var s = run.state
	check(s.foes[0].hp==20 and s.foes[1].hp==30 and s.foes[2].hp==30,"second tile is first valid target")
	setup("P...E",{"interval":2,"movement":false})
	run.act(R)
	run.act(R)
	check(run.state.foes[0].hp==20 and run.state.player.cooldown==0 and run.rewind() and run.state.player.cooldown==1,"cooldown")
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
	setup("P..E",{"enemy_health":10,"kill_xp":0})
	run.state.beans[3*R] = "o"
	run.state.coins[3*R] = 2
	var start = run.state.duplicate(true)
	run.act(R)
	check(run.state.growth.xp==0 and run.state.coins[3*R]==3,"coin stack no xp")
	run.act(R)
	run.act(R)
	check(run.state.gold==3 and run.state.growth.xp==1 and run.state.coins.is_empty(),"bean plus coins")
	check(run.rewind() and run.state.gold==0 and run.state.coins[3*R]==3 and run.rewind() and run.rewind() and run.state==start,"undo pickup and drop")

func test_debug():
	run.reset()
	run.act(U)
	check(run.debug_edit("spawn") and run.state.foes.size()==16 and run.history.frames.is_empty(),"spawn")
	check(run.debug_edit("clear") and run.state.foes.size()==15 and not run.state.kills,"clear test only")
	for k in run.Settings.FLAGS:
		check(run.debug_edit(k) and not run.state.rules[k],"toggle "+k)
	for k in run.Settings.LIMITS:
		var n = run.state.rules[k]
		check(run.debug_edit(k,2) and run.state.rules[k]==n+2,"edit "+k)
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
	check(s.foes[0].wait==1 and s.foes[0].charge==1,"pursuit due")
	var before = s.duplicate(true)
	run.act(U)
	check(s.player.hp==100 and s.player.pos==Vector2i(25,8) and s.growth.xp==1,"player gets the contested tile")
	check(s.foes[0].pos==Vector2i(25,7) and s.foes[0].hp==20 and s.foes[0].charge==2 and s.foes[0].wait==1,"only normal attack; movement still ready")
	check(not run.events.any(func(e): return e.type in ["collision","pursue"]),"no phantom contact")
	var after = s.duplicate(true)
	check(run.forecast().any(func(e): return e.type=="collision" and e.attacker!=0) and s==after,"stationary next turn forecast")
	check(run.rewind() and run.state==before and run.act(U) and run.state==after,"contested replay")
	run.act(U)
	check(run.state.player.hp==92 and run.state.foes[0].hp==12 and run.state.player.pos==Vector2i(25,8),"player ram once")
	check(run.events.filter(func(e): return e.type=="collision").size()==1,"no second ram")
	run.rewind()
	run.act(D)
	check(run.state.player.hp==100 and run.state.foes[0].pos==Vector2i(25,8),"retreat allows pursuit into vacated tile")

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
	check(run.state.player.hp==92 and run.state.foes[0].pos==R and run.state.gold==1,"move after ram kill still safe")
	setup("P.E",{"period":1,"charge_time":1})
	run.act(R)
	check(run.state.player.hp==100 and run.state.foes[0].warning==1,"approach can start a warning")
	run.act(L)
	check(run.state.player.hp==88,"locked strike still hits new position")
	setup("P.E",{"period":1})
	run.start(["..E","P.E","..E"],run.state.rules)
	run.act(R)
	check(run.state.player.hp==100 and run.state.foes[1].hp==20,"approach through group")
	setup("P.E",{"period":1})
	run.start([".E.","P.E",".E."],run.state.rules)
	run.act(R)
	check(run.state.player.hp==100 and run.state.foes.all(func(f): return f.wait==1),"all contenders yield")
