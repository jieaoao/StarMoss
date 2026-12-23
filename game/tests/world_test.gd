extends SceneTree

const Run = preload("res://core/run.gd")
const W = Run.World
const Paths = preload("res://core/paths.gd")
var run = Run.new()
var failures = 0
var checks = 0

# Force an otherwise impossible invalid spawn on all ordinary attempts.
class FaultyBoard extends Run:
	var invalid = 2
	func can_cross(a:Vector2i,b:Vector2i) -> bool:
		if invalid>0 and state.map.size()==15 and state.edges[0][0]=="+" and a==state.player.pos:
			invalid -= 1
			state.edges[0][0] = " "
			return false
		return super.can_cross(a,b)

func check(ok,label):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func maps():
	var c = W.Config.read_config()
	for size in W.Config.SIZES+[Vector2i(15,15),Vector2i(39,64)]:
		c.w = size.x
		c.h = size.y
		check(W.load_zone(run,c,W.spec(126),false),"generate")
		var s = run.state
		var b = s.board
		check(b.w==size.x and b.h==size.y and b.dist.size()==size.x*size.y,"dimensions")
		check(s.foes.size()==roundi(90.0*size.x*size.y/3375),"scaled count")
		for f in s.foes:
			check(b.dist[f.pos]>=8 and f.warning==0,"initial safety")
		check(s.rng==s.rules.seed and s.growth.rolls.rng==s.rules.seed,"streams")
		check(W.load_zone(run,c,W.spec(126),false) and run.state==s,"seed replay")
		check(W.load_zone(run,c,W.spec(127),false) and run.state.edges!=s.edges,"different layout")
	c = W.Config.read_config()
	c.gates = 2
	check(W.load_zone(run,c,W.spec(148),false),"two gates")
	var b = run.state.board
	check(b.exits.size()==2 and b.exits.values()[0].theme_id!=b.exits.values()[1].theme_id,"distinct")
	check(b.nodes.values().count("商店")==2 and b.w==40 and b.h==75 and run.state.foes.size()==80 and run.state.rules.spawn_cap==107 and run.state.rules.wild_cap==160,"standard")
	for p in b.exits:
		W.load_zone(run,c,W.spec(148),false)
		run.state.player.pos = p
		check(W.travel(run) and run.state.board.theme_id==b.exits[p].theme_id and run.state.board.seed==b.exits[p].seed,"choice")
	c.auto_count = 0
	c.enemies = 7
	c.normal = 11
	c.wild = 19
	c.walls = 80
	c.w = 15
	c.h = 15
	c.nodes = 20
	c.rooms = 0
	c.retries = 1
	check(W.load_zone(run,c,W.spec(1),false) and run.state.foes.size()==7 and run.state.rules.spawn_cap==11 and run.state.rules.wild_cap==19,"manual count")
	var previous = run.state
	check(not W.load_zone(run,{},W.spec(1),false) and is_same(previous,run.state),"missing world configuration keeps map")
	var bad = FaultyBoard.new()
	check(W.load_zone(bad,c,W.spec(555),false) and bad.state.board.fallback and bad.state.board.errors.size()==2,"forced fallback")

func movement():
	run.campaign(906)
	var s = run.state
	s.invincible = true
	run.debug_edit("hunt_limit")
	# Exercise replay across every transition with the barriers switched off.
	for k in ["clear_pack","clear_rage","clear_reward"]: run.debug_edit(k)
	run.debug_edit("begin")
	for i in 20:
		if i in [0,9,19]:
			var search = Paths.new()
			search.setup(s)
			for f in s.foes:
				var route = run.Nav.path(run,f,s.player.pos)
				check(search.next(f.pos,s.player.pos)==route.slice(0,1),"same first step")
		var before = run.History.snapshot(s)
		run.forecast()
		check(s==before,"preview")
		run.wait_turn()
		var used = {s.player.pos:true}
		var starts = {}
		for f in before.foes: starts[f.id] = f.pos
		for f in s.foes:
			var orig = starts.get(f.id,f.pos)
			check(not used.has(f.pos) and (orig==f.pos or run.can_cross(orig,f.pos)),"no overlap and one step")
			used[f.pos] = true
		check(is_same(before.board,s.board) and is_same(run.history.frames.back().edges,s.edges),"static map reused")
		var after = run.History.snapshot(s)
		check(run.rewind() and run.state==before and run.wait_turn() and run.state==after,"hunt and spawn replay")
		s = run.state
	check(s.hunt.phase=="rest" and s.foes.all(func(f):return not f.wild),"released")
	run.campaign(906)
	s = run.state
	run.debug_edit("begin")
	check(s.foes.all(func(f):return f.wild==(f.pos.y>=s.hunt.highest)),"frontier")
	var tile = s.board.shortest[1]
	for kind in ["o","v","h"]:
		s.beans[tile] = kind
		s.coins[tile] = 3
		s.player.hp = 70
		var before = run.History.snapshot(s)
		check(run.act(tile-s.player.pos) and s.stats.earned==3 and s.stats.blue+s.stats.rare+s.stats.healed>0,"sources")
		check(run.rewind() and run.state==before,"stats undo")
		s = run.state
	s.player.pos = s.board.exits.keys()[0]
	s.hunt.kills = 10
	s.player.energy = 7
	s.gold = 12
	run.Growth.grant(s,30)
	run.claim(0)
	var g = s.growth.duplicate(true)
	var r = s.rules.duplicate()
	check(W.travel(run),"escape")
	var new_s = run.state
	check(new_s.growth==g and new_s.rules==r and new_s.gold==12 and new_s.player.hp==70 and new_s.player.energy==7 and new_s.rng==s.rng,"inherit")
	check(new_s.past.started==1 and new_s.past.completed==0 and new_s.hunt.value==0 and new_s.spawn_left==5 and not new_s.coins.size(),"no escape bonus")
	new_s.player.hp = 0
	new_s.player.pos = new_s.board.exits.keys()[0]
	check(not W.travel(run),"no dead transfer")

func walk_to(goal):
	var s = run.state
	var route = W.Survey.path(run.Nav.explore(run,s.player.pos),goal)
	for i in range(1,route.size()):
		var count = 0
		while s.player.pos!=route[i] and count<40:
			if not run.act(route[i]-s.player.pos): return false
			count += 1
		if s.player.pos!=route[i]: return false
	return s.player.pos==goal

func normal_route():
	run.campaign(602)
	var s = run.state
	var reached = walk_to(s.board.shortest.back())
	check(not s.invincible and (reached or s.player.hp==0),"default route resolves")
	print("Default shortest walk, steps ",s.turn,", hp ",s.player.hp,", reached ",reached)
	if not reached:
		var last = run.History.snapshot(s)
		check(run.rewind() and run.state.player.hp>0 and not run.state.ended,"random map death undo")
		check(run.act(s.board.shortest[s.board.shortest.find(run.state.player.pos)+1]-run.state.player.pos) and run.state==last,"death replay")

func journey():
	run.campaign(602)
	run.state.invincible = true
	for i in 14:
		var s = run.state
		var b = s.board
		var turns = s.turn
		if b.kind!="field":
			check(s.foes.is_empty() and s.spawn_left==0,"safe")
		if b.kind=="boss":
			check(walk_to(b.nodes.keys()[0]),"reach boss")
			s.defeated = true
		if b.kind=="rest":
			check(b.nodes.size()==5 and s.growth.pending.size()>0 and run.claim(0),"safe upgrade")
		check(walk_to(b.shortest.back()),"walk to gate")
		if b.kind!="field":
			check(not s.hunt.value and s.foes.is_empty(),"no safe ticks")
		print(W.title(b)," turns ",s.turn-turns," shortest ",b.shortest.size()-1," kills ",s.kills)
		check(W.travel(run) and not run.rewind() and run.state.turn==s.turn,"one way")
		if run.state.ended: break
	var result = run.state
	check(result.complete and result.records.size()==14 and result.cleared==9 and result.stages_done==3,"3 stages")
	var tally = 0
	for log in result.records: tally += log.steps
	check(tally==result.turn and not run.wait_turn(),"total")
	print("Invincible full route ",tally," steps, ",result.kills," kills, ",result.growth.level," levels")
func _init():
	maps()
	movement()
	normal_route()
	journey()
	print("World checks: ",checks,", failed: ",failures)
	quit(int(failures>0))
