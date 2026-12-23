extends RefCounted

const Orders = preload("res://core/orders.gd")
const Nav = preload("res://core/navigation.gd")
const Dice = preload("res://core/random.gd")

static func policy(s):
	if (not s.board.is_empty() and s.board.kind!="field") or not s.rules.spawn_enabled or s.hunt.phase=="rest":
		return ""
	return "wild" if s.hunt.phase=="active" else "spawn"

static func reset(s):
	var key = policy(s)
	s.spawn_left = s.rules[key+"_interval"] if key else 0
	if key=="wild" and s.rules.staged: s.spawn_left = Orders.param(s,"spawn")

# One bounded flood fill, ignoring temporary occupants for distance only.
# Parent insertion order is breadth-first. Preview and spawning share eligibility.
static func candidates(run):
	var s = run.state
	var origin = s.player.pos
	var tree = Nav.explore(run,origin)
	var dist = {origin:0}
	var occupied = {}
	for f in s.foes:
		occupied[f.pos] = true
	var options = []
	for p in tree:
		if p==origin:
			continue
		dist[p] = dist[tree[p]]+1
		if occupied.has(p) or dist[p]<s.rules.spawn_distance:
			continue
		if s.hunt.phase=="active" and not run.Hunt.eligible(s,p):
			continue
		if s.hunt.phase=="active" and s.rules.staged and s.rules.reinforce:
			if s.board.get("exits",{}).has(p) or s.board.get("nodes",{}).has(p): continue
			if Nav.distance(p,origin)<s.rules.spawn_distance: continue
			var degree = 0
			var crowded = false
			for d in run.DIRS:
				if run.can_cross(p,p+d):
					degree += 1
					if occupied.has(p+d): crowded = true
			if crowded or degree<2: continue
		options.append(p)
	return options

static func batch(run):
	var s = run.state
	var key = policy(s)
	if not key or s.foes.size()>=s.rules[key+"_cap"]:
		return 0
	var pools = [[],[],[],[]]
	var tactical = key=="wild" and s.rules.staged and s.rules.reinforce
	for p in candidates(run):
		if tactical:
			var far = Nav.distance(p,s.player.pos)>=s.rules.spawn_distance*2
			var corridor = 0
			for d in run.DIRS:
				if run.can_cross(p,p+d): corridor += 1
			pools[int(not far)*2+int(corridor>2)].append(p)
			continue
		var delta = p-s.player.pos
		var forward = s.player.move_dir
		var rank = 1 if delta.x*forward.x+delta.y*forward.y>0 else 0
		if Nav.clear_line(run,s.player.pos,p):
			rank += 2
		pools[rank].append(p)
	var amount = Dice.choose(s,range(s.rules[key+"_min"],s.rules[key+"_max"]+1))
	var limit = mini(amount,s.rules[key+"_cap"]-s.foes.size())
	var count = 0
	for pool in pools:
		while count<limit and not pool.is_empty():
			var point = Dice.choose(s,pool)
			pool.erase(point)
			if tactical and s.foes.any(func(f): return Nav.distance(f.pos,point)<=1): continue
			run.spawn(point,false,true)
			count += 1
	return count

static func advance(run):
	var s = run.state
	var key = policy(s)
	if not key or s.foes.size()>=s.rules[key+"_cap"]:
		return
	s.spawn_left -= 1
	if s.spawn_left<=0:
		batch(run)
		reset(s)
