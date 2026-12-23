extends SceneTree

const Run = preload("res://core/run.gd")
const U = Vector2i.UP
const R = Vector2i.RIGHT
const D = Vector2i.DOWN
const L = Vector2i.LEFT
var run = Run.new()
var total = 0
var failed = 0

func check(ok,label):
	total += 1
	if not ok:
		printerr("FAIL ",label)
		failed += 1

func setup(rows,changes={},edges=[]):
	var r = run.Settings.defaults()
	r.staged = false
	r.dual = false
	r.spawn_enabled = false
	r.merge(changes,true)
	run.start(rows,r,edges)
	return run.state

func ticks(n):
	for i in n:
		check(run.wait_turn(),"valid wait")

func replay_wait(label):
	var before = run.state.duplicate(true)
	run.wait_turn()
	var after = run.state.duplicate(true)
	check(run.rewind() and run.state==before,label+" undo")
	check(run.wait_turn() and run.state==after,label+" replay")
	return run.state

func phases():
	var s = setup(["P"])
	check(s.rules.sight==7 and s.rules.enemy_max==6 and s.rules.enemy_min==1,"defaults")
	check(run.attack(L) and s.hunt.value==1 and s.stats.misses==1,"whiff")
	check(not run.attack(R) and not run.act(R) and s.hunt.value==1,"invalid")
	ticks(98)
	s = replay_wait("prep")
	check(s.hunt.value==100 and s.hunt.phase=="prep" and s.hunt.left==5,"full prep")
	ticks(4)
	check(s.hunt.phase=="prep" and s.hunt.left==1,"last prep")
	s = replay_wait("start")
	check(s.hunt.phase=="active" and s.hunt.left==20 and s.hunt.started==1,"start")
	ticks(19)
	check(s.turn==124 and s.hunt.left==1,"last wild")
	s = replay_wait("finish")
	check(s.hunt.phase=="rest" and s.hunt.left==5 and s.hunt.value==0,"rest")
	ticks(5)
	check(s.hunt.phase=="cool" and s.hunt.left==30 and s.hunt.value==0,"cool")
	ticks(30)
	check(s.hunt.phase=="normal" and not s.hunt.value,"normal")
	ticks(1)
	check(s.hunt.value==1 and s.hunt.completed==1,"new cycle")
	s = setup(["PEE"],{"enemy_health":8,"pierce":1})
	run.attack(R)
	check(s.hunt.value==9 and s.kills==2,"multi kill once per action")
	s = setup(["PE"],{"enemy_health":8})
	run.act(R)
	check(s.hunt.value==5 and s.stats.moves==1,"ram")
	s = setup(["P......E"],{"movement":false})
	ticks(1)
	check(s.foes[0].charge==1 and run.Pursuit.attack_area(run,s.foes[0],L).size()==6 and Vector2i.ZERO not in run.Pursuit.attack_area(run,s.foes[0],L),"sense seven attack six")
	run.act(R)
	ticks(2)
	check(s.foes[0].warning==1,"locks at six")

func behavior():
	var s = setup(["..E","P.E","..."],{"movement":false})
	run.debug_edit("begin")
	var f = s.foes[1]
	check(not s.foes[0].wild and f.wild,"initial frontier")
	ticks(1)
	check(f.warning==1 and s.player.hp==100 and not s.foes[0].warning,"one turn lock")
	var before = s.duplicate(true)
	run.act(U)
	check(s.player.hp==100 and not f.warning and s.hunt.highest==0 and s.foes[0].wild,"dodge and expand")
	check(run.rewind() and run.state==before,"frontier rewind")
	run.act(U)
	run.act(D)
	check(run.state.hunt.highest==0 and run.state.foes[0].wild,"no shrink on return")
	s = setup(["P..E","...."],{"hunt_duration":1})
	run.debug_edit("begin")
	ticks(1)
	f = s.foes[0]
	check(f.warning==1 and not f.wild and not f.charge and f.pos==3*R,"exit carries lock")
	ticks(1)
	check(not f.warning and s.player.hp==88 and not f.charge,"release exactly once")
	ticks(1)
	check(f.charge==1 and not f.warning,"normal charge restored")
	s = setup(["P..E"],{"hunt_duration":1,"sight":1})
	run.debug_edit("begin")
	ticks(2)
	f = s.foes[0]
	check(f.mode=="patrol" and not f.warning and not f.wild and s.player.hp==88,"resume after last unseen strike")
	s = setup(["P..E"],{"hunt_max":1,"hunt_prep":1,"charge_time":2,"warning_time":2})
	ticks(2)
	f = s.foes[0]
	var cells = f.locked.duplicate()
	check(f.wild and f.warning==2,"old lock")
	ticks(1)
	check(f.locked==cells and f.warning==1 and s.player.hp==100,"old lock not accelerated")
	ticks(1)
	check(not f.warning and s.player.hp==88 and f.pos==3*R,"strike no move")
	ticks(1)
	check(f.warning==1,"next turn new lock")
	s = setup(["PE",".."],{},["+-+-+","|.|.|","+ + +","|. .|","+-+-+"])
	run.debug_edit("begin")
	ticks(1)
	f = s.foes[0]
	check(f.last==Vector2i.ZERO and not f.warning and f.pos==R+D and s.player.hp==100,"wall detour")
	ticks(1)
	check(f.pos==D and s.player.hp==100,"moves every step")
	ticks(1)
	check(f.hp==22 and s.player.hp==92 and not f.warning,"ram first")
	run.debug_edit("hunt_enabled")
	check(not f.wild and f.charge==0 and s.hunt.phase=="normal","cancel")
	s = setup(["P.E"])
	run.debug_edit("begin")
	run.act(R)
	check(s.player.hp==100 and s.foes[0].warning==1,"yield while hunting")
	run.act(R)
	check(s.player.hp==92 and s.foes[0].hp==22 and s.stats.damage==8,"lock ram dedup")
	s = setup(["..","PE"],{"attacks":false,"movement":false})
	run.debug_edit("begin")
	f = s.foes[0]
	f.pos = R
	ticks(1)
	check(f.wild and f.pos.y<s.hunt.highest,"already joined stays wild above frontier")
	s = setup(["P.............E"],{"attacks":false})
	run.debug_edit("begin")
	ticks(2)
	f = s.foes[0]
	check(f.pos==12*R and f.last==s.player.pos,"ignores leash")
	run.debug_edit("hunt_enabled")
	check(not f.wild and f.last==null and f.wait==4,"no residual target")

func rewards():
	var s = setup(["PEEE"],{"hunt_duration":1,"hunt_goal":1,"pierce":2,"enemy_health":10})
	for n in range(13):
		check(run.Hunt.reward(s.rules,n)==int(n>=3)+int(n>=6)+int(n>=10),"tier")
	run.debug_edit("begin")
	var before = s.duplicate(true)
	run.attack(R)
	var after = s.duplicate(true)
	check(s.complete and s.hunt.total==3 and s.hunt.completed==1 and s.gold==1 and s.coins.size()==3 and s.growth.xp==3,"goal and bonus")
	check(run.rewind() and run.state==before and run.attack(R) and run.state==after,"goal and bonus replay")
	ticks(6)
	check(run.state.gold==1 and run.state.complete and run.state.turn==7,"no duplicate")
	s = setup(["E","P"],{"hunt_duration":1,"enemy_health":10})
	run.debug_edit("begin")
	run.attack(U)
	check(s.kills==1 and not s.hunt.total,"exclude normal")
	s = setup(["PE"],{"hunt_duration":1,"enemy_health":8,"health":8,"bonus_base":3})
	run.debug_edit("begin")
	run.act(R)
	check(not s.hunt.completed and s.hunt.total==1 and not s.gold and not s.player.hp,"mutual death no reward")
	check(run.rewind() and run.state.hunt.total==0 and run.state.player.hp==8,"restore death")
	s = setup(["PE"],{"hunt_duration":1,"enemy_health":8,"bonus_base":3,"hunt_bonus":false})
	run.debug_edit("begin")
	ticks(1)
	check(s.hunt.total==1 and not s.gold and s.hunt.completed==1,"enemy ram kill no bonus toggle")

func spawning():
	var s = setup(["P.....o"],{"spawn_enabled":true})
	s.coins[6*R] = 2
	ticks(4)
	check(s.spawn_left==1 and not s.foes.size(),"normal cadence")
	s = replay_wait("spawn")
	check(s.foes.size()==1 and s.foes[0].pos==6*R and s.foes[0].dynamic and s.next_id==2,"one slot")
	check(s.foes[0].charge==0 and s.foes[0].last==null and s.coins[6*R]==2 and s.beans[6*R]=="o","no action or resource loss")
	ticks(1)
	check(s.foes[0].charge==1,"acts next")
	s = setup(["P......"],{"spawn_enabled":true},["+-+-+-+-+-+-+-+","|.|. . . . . .|","+-+-+-+-+-+-+-+"])
	check(run.Spawn.candidates(run).is_empty() and not run.Spawn.batch(run),"disconnected")
	s = setup(["P..","..."],{"spawn_distance":3},["+-+-+-+","|.|. .|","+ + + +","|. . .|","+-+-+-+"])
	check(R in run.Spawn.candidates(run) and D not in run.Spawn.candidates(run),"path not manhattan")
	s = setup([".............","P............"],{"spawn_enabled":true,"hunt_max":4,"movement":false,"attacks":false})
	ticks(4)
	check(s.spawn_left==1 and s.hunt.phase=="prep","normal into prep retains timer")
	ticks(5)
	check(s.spawn_left==3 and s.foes.size() in [1,2],"reset on wild")
	ticks(2)
	var count = s.foes.size()
	var snap = s.duplicate(true)
	var candidates = run.Spawn.candidates(run)
	run.forecast()
	check(snap==s and candidates.all(func(p): return p.y>=1 and p.x>=6),"preview pure and limited")
	s = replay_wait("wild batch")
	check(s.foes.size()-count in [2,3] and s.foes.slice(count).all(func(f):return f.wild and f.pos in candidates and f.charge==0),"wild cadence")
	run.debug_edit("spawn_enabled")
	count = s.foes.size()
	ticks(10)
	check(s.foes.size()==count and s.spawn_left==0,"disabled")
	run.reset()
	s = run.state
	s.rules.movement = false
	s.rules.attacks = false
	ticks(25)
	check(s.foes.size()==20,"normal cap")
	run.debug_edit("begin")
	ticks(20)
	check(s.foes.size()==30 and s.hunt.phase=="rest" and s.spawn_left==0,"wild cap")
	ticks(5)
	check(s.foes.size()==30 and s.spawn_left==5,"cool resets no cull")
	ticks(10)
	check(s.foes.size()==30 and s.spawn_left==5,"over cap pauses")
	run.debug_edit("remove_dynamic")
	ticks(5)
	check(s.foes.size() in [16,17],"resume below cap")

func stress():
	run.reset()
	var s = run.state
	s.invincible = true
	s.rules.hunt_limit = false
	run.debug_edit("begin")
	while s.foes.size()<30:
		if not run.debug_edit("batch"):
			break
	var start = Time.get_ticks_usec()
	var n = 20
	for i in n:
		run.forecast()
		run.wait_turn()
	print("30 wild start, mean forecast + action ms: ",(Time.get_ticks_usec()-start)/1000.0/n)
	check(s.hunt.completed==1 and s.next_id>=31,"30 pursuit")
	var cfg = ConfigFile.new()
	var path = "user://example_043.cfg"
	cfg.set_value("combat","initial_energy",20)
	cfg.set_value("combat","power",24)
	cfg.save(path)
	var hash_before = FileAccess.get_sha256(path)
	var old = run.Settings.read_profile(path)
	run.reset()
	check(old.rules.power==24 and old.rules.initial_energy==20 and old.rules.wild_interval==3 and run.state.player.energy==10 and hash_before==FileAccess.get_sha256(path),"explicit import")

func _init():
	phases()
	behavior()
	rewards()
	spawning()
	stress()
	print("Hunt checks: ",total,", failed: ",failed)
	quit(1 if failed else 0)
