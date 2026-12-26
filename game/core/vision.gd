extends RefCounted

const Nav = preload("res://core/navigation.gd")
const Orders = preload("res://core/orders.gd")
const Paths = preload("res://core/paths.gd")
const Forward = preload("res://core/forward.gd")
const Deep = preload("res://core/deep.gd")

# Read assigned destinations only. No AI tick, exit search, simulated input or RNG.
static func target(f):
	if f.role==2 and f.aim!=null: return f.aim
	if f.target!=null: return f.target
	if f.aim!=null: return f.aim
	if f.mode in ["chase","memory","search"]: return f.last
	return null

static func movable(s,f):
	return s.rules.movement and not f.warning and not f.retreat and not f.waiting and f.mode!="watch"

static func estimate(s,f,n):
	if n==0: return 0
	return maxi(1,f.wait)+(n-1)*Orders.period(s,f)

static func path(run,f,dest):
	if dest==null or not movable(run.state,f): return []
	var result = [f.pos]
	for p in Nav.path(run,f,dest):
		if not run.can_cross(result.back(),p): return []
		result.append(p)
	if result.back()!=dest: return []
	return result

static func race(run,f,route,dist,best):
	if route.size()<2: return
	var s = run.state
	# Only junctions on a real interception route. Prefer a close race.
	for i in range(1,route.size()):
		var p = route[i]
		if not dist.has(p) or dist[p]==0: continue
		var degree = 0
		for d in run.DIRS:
			if run.can_cross(p,p+d): degree += 1
		if degree<3: continue
		var eta = estimate(s,f,i)
		var score = absi(eta-dist[p])*3+maxi(eta,dist[p])
		if score>=best.get("score",2147483647): continue
		best.merge({"score":score,"cell":p,"hero":dist[p],"foe":eta,"id":f.id},true)

static func distances(run,radius):
	var p = run.state.player.pos
	var q = [p]
	var dist = {p:0}
	var head = 0
	while head<q.size():
		p = q[head]
		head += 1
		if dist[p]>=radius: continue
		for d in run.DIRS:
			var a = p+d
			if dist.has(a) or not run.can_cross(p,a): continue
			dist[a] = dist[p]+1
			q.append(a)
	return dist

static func danger(run,f,mark,tiles):
	var s = run.state
	var r = s.rules
	var horizon = r.danger_range
	if f.warning or f.retreat or f.tired: return
	if mark.next!=null and r.collision and f.wait<=horizon:
		tiles[mark.next] = true
	if not r.attacks or f.waiting or f.last==null or f.cool>=horizon: return
	if (f.wild and r.staged or not f.wild and r.tactics) and not f.slot: return
	var delay = r.hunt_warning if f.wild else r.warning_time
	var charge = maxi(1,r.charge_time-f.charge) if (r.hunt_charge if f.wild else r.charging) else 1
	var origins = []
	if charge+delay<=horizon: origins.append(f.pos)
	if mark.next!=null and maxi(1,f.wait)+charge+delay<=horizon: origins.append(mark.next)
	for origin in origins:
		for dir in run.DIRS:
			for p in Forward.rays(run,origin,dir,r.enemy_min,r.enemy_max,r.enemy_width):
				tiles[p] = true

# Reverse distances are shared by all hunters targeting the hero. Adjacency is
# the same can_cross-validated graph used by monster movement.
static func approach(s,occupied):
	var root = s.player.pos
	var result = {root:0}
	var queue = [root]
	var cursor = 0
	while cursor<queue.size():
		var p = queue[cursor]
		cursor += 1
		for q in s.board.adj[p]:
			if occupied.has(q) or result.has(q): continue
			result[q] = result[p]+1
			queue.append(q)
	return result

static func build(run,selected=-1):
	var s = run.state
	var v = {"marks":{},"goals":{},"next":{},"race":{},"danger":{},"locked":{},
		"route":[],"selected":{},"tracks":{},"counts":[0,0,0]}
	v.carriers = {}
	if s.deep and s.rules.weapons_enabled:
		for f in s.foes:
			if s.arms.carriers.has(f.id): v.carriers[f.pos] = true
	var search = null
	if s.board.has("links"):
		search = Paths.new()
		search.setup(s)
	var dist = {}
	var occupied = {}
	var field = {}
	for f in s.foes: occupied[f.pos] = true
	for f in s.foes:
		for p in f.locked: v.locked[p] = true
		if s.arms.stop.has(f.id): continue
		var dest = target(f)
		var role = 0
		if s.rules.dual: role = 2 if f.role==2 else int(f.role>0)
		elif f.mode in ["chase","search","memory"]: role = 1
		if dest==null and role==0 and f.id!=selected and not f.wild: continue
		var mark = {"role":role,"goal":dest,"id":f.id,"pos":f.pos,"next":null,"eta":-1}
		v.counts[role] += 1
		v.marks[f.pos] = mark
		if role==2 and dest!=null: v.goals[dest] = v.goals.get(dest,0)+1
		var route = []
		if dest!=null and movable(s,f):
			if role==2 or f.id==selected or not search:
				route = path(run,f,dest)
				if route: mark.eta = estimate(s,f,route.size()-1)
			if role==2 and route:
				if not dist: dist = distances(run,s.rules.intercept+route.size())
				race(run,f,route,dist,v.race)
			var next = null
			if route.size()>1: next = route[1]
			elif search and dest==s.player.pos:
				if not field: field = approach(s,occupied)
				var best = 2147483647
				for q in s.board.adj[f.pos]:
					var value = field.get(q,2147483647)
					if value<best:
						next = q
						best = value
			elif search and dest!=f.pos:
				var step = search.next(f.pos,dest)
				if step: next = step[0]
			if next!=null and run.can_cross(f.pos,next) and not occupied.has(next):
				mark.next = next
				if f.wait<=1 and next!=s.player.pos: v.next[next] = true
		if f.id==selected:
			v.selected = mark
			v.route = route
		if s.deep and s.rules.danger_enabled: danger(run,f,mark,v.danger)
	for p in v.locked:
		v.next.erase(p)
		v.danger.erase(p)
	if s.deep and s.rules.trails_enabled: v.tracks = Deep.tracks(run)
	return v
