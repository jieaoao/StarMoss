extends RefCounted

const Orders = preload("res://core/orders.gd")
const Nav = preload("res://core/navigation.gd")
const Group = preload("res://core/engagement.gd")
const BANDS = ["","front","flank","reserve"]

static func next_shot(run,f):
	for d in run.DIRS:
		var q = f.pos+d
		if q!=f.known and run.can_cross(f.pos,q) and not run.foe_at(q) and Group.in_position(run,q,f.known): return true
	return false

static func search_point(run,f):
	for i in 4:
		var q = f.known+run.DIRS[(i+f.id)%4]
		if q!=f.pos and q!=f.previous and run.can_cross(f.known,q) and not run.foe_at(q): return q
	return f.known

static func priority(f):
	return f.role if f.role>0 else 5

static func can_yield(run,f,other,spent,contacted):
	return (run.state.rules.yield_lane and other.wild==f.wild and not other.warning and other.wait<=1
		and not spent.has(other.id) and not other.retreat and not other.yielded and other.id!=contacted
		and (priority(other)>priority(f) or (f.wild and f.role==other.role and f.id<other.id)) and (other.mode!="patrol" or run.state.rules.patrol))

static func sidestep(run,f,blocker,reserved):
	var d = blocker.pos-f.pos
	var side = Vector2i(-d.y,d.x)
	for dir in [side,-side,d]:
		var q = blocker.pos+dir
		if q==run.state.player.pos or reserved.has(q) or q==blocker.previous: continue
		if run.can_cross(blocker.pos,q) and not run.foe_at(q): return q
	return null

# Bounded search using only the monster's own observation. Each cell remembers
# its first step, so later moves can replan around a newly occupied tile.
static func plan(run,f,reserved,spent,contacted):
	var r = run.state.rules
	if r.dual and f.sees:
		if f.role==2 or f.wild or (f.aim!=null and f.aim!=f.last):
			f.target = f.aim if f.aim!=null else f.last
			var route = Nav.path(run,f,f.target)
			if not route.is_empty() and not run.foe_at(route[0]):
				if f.role!=2: return route
				var range_limit = r.intercept if f.wild else mini(r.plan_radius,r.intercept)
				if Nav.distance(f.pos,f.target)<=range_limit and route[0]!=run.state.player.pos: return route
			f.decision = 0
			if f.wild and Nav.distance(f.pos,f.last)>r.intercept: return []
	var target = f.last
	if f.mode=="search" and f.sweep!=null: target = f.sweep
	if target==null: return []
	var visible = f.sees
	var band = "front" if r.dual else BANDS[f.role]
	var low = r[band+"_min"]
	var high = r[band+"_max"]
	var shooter = f.role==1 and r.attacks and visible and (not r.dual or f.slot)
	if shooter:
		low = clampi(low,r.enemy_min,r.enemy_max)
		high = clampi(high,low,r.enemy_max)
	var queue = [f.pos]
	var first = {f.pos:f.pos}
	var cost = {f.pos:0}
	var best = f.pos
	var best_score = 10000000
	var cursor = 0
	var initial = Nav.distance(f.pos,target)
	while cursor<queue.size():
		var q = queue[cursor]
		cursor += 1
		var steps = cost[q]
		var dist = Nav.distance(q,target)
		var score = dist*12+steps*2
		if visible:
			var gap = maxi(0,maxi(low-dist,dist-high))
			score = gap*12+steps*2
			if shooter:
				if not Group.in_position(run,q,target): score += 120+dist*3
			elif not r.dual and f.role==2:
				if q.x==target.x or q.y==target.y: score += 5
				for other in reserved:
					if (other-target).sign()==(q-target).sign(): score += 7
			if q!=f.pos and dist==1 and initial>1 and r.attacks and r.enemy_max>1: score += 18
		if q!=f.pos and first[q]==f.previous:
			score += 7
			if f.yielded: score += 120
		if q!=f.pos and run.foe_at(first[q]): score += 3
		if visible:
			if q==f.target: score -= 2
			if reserved.has(q): score += 25
			for pos in reserved:
				if Nav.distance(pos,q)==1: score += 3
		if score<best_score:
			best_score = score
			best = q
		if score<=0: break
		if steps>=r.plan_radius: continue
		for d in run.DIRS:
			var next = q+d
			if first.has(next) or not run.can_cross(q,next) or (visible and next==target): continue
			var other = run.foe_at(next)
			if other and (steps>0 or not can_yield(run,f,other,spent,contacted) or sidestep(run,f,other,reserved)==null): continue
			first[next] = next if q==f.pos else first[q]
			cost[next] = steps+1
			queue.append(next)
	f.target = best
	if best==f.pos:
		if (visible and initial>high) or (not visible and initial>0):
			f.target = target
			return Nav.path(run,f,target)
		return []
	return [first[best]]

static func move(run,f,dest):
	run.events.append({"type":"pursue","id":f.id,"from":f.pos,"to":dest})
	if run.paths!=null: run.paths.update(f.pos,dest)
	run.occupancy.erase(f.pos)
	run.occupancy[dest] = f
	f.previous = f.pos
	f.pos = dest

static func advance(run,f,bumped,ram_ready,ctx):
	var r = run.state.rules
	if ctx.spent.has(f.id) or not r.movement: return
	f.wait -= 1
	if f.wait>0:
		if f.target==null: plan(run,f,ctx.reserved,ctx.spent,ctx.contacted)
		if f.target!=null: ctx.reserved[f.target] = true
		return
	f.wait = Orders.period(run.state,f)
	if bumped: return
	# Adjacent rams have priority on a stationary hero. Never enter a fresh landing.
	if f.sees and run.can_cross(f.pos,run.state.player.pos) and not ram_ready:
		f.wait = 1
		return
	if ram_ready and r.collision and f.sees:
		var p = run.state.player.pos
		run.events.append({"type":"pursue","id":f.id,"from":f.pos,"to":p})
		run.Damage.collide(run.state,f,run.events,f)
		return
	var steps = plan(run,f,ctx.reserved,ctx.spent,ctx.contacted)
	if f.target!=null: ctx.reserved[f.target] = true
	if steps.is_empty(): return
	var dest = steps[0]
	if dest==run.state.player.pos:
		f.wait = 1
		return
	var blocker = run.foe_at(dest)
	if blocker:
		if not can_yield(run,f,blocker,ctx.spent,ctx.contacted): return
		var free = sidestep(run,f,blocker,ctx.reserved)
		if free==null: return
		move(run,blocker,free)
		blocker.wait = r.patrol_period if blocker.mode in ["patrol","watch"] else Orders.period(run.state,blocker)
		blocker.yielded = r.yield_rest
		blocker.target = free
		if blocker.mode=="watch" and not blocker.area.has(free): blocker.mode = "return"
		ctx.spent[blocker.id] = true
		run.events.append({"type":"yield","id":blocker.id})
	move(run,f,dest)
