extends RefCounted

const Nav = preload("res://core/navigation.gd")
const Forward = preload("res://core/forward.gd")

static func clear_target(f):
	f.last = null
	f.charge = 0
	f.search = 0
	f.goal = null
	f.mode = "return"
	f.guard = 0
	f.best = -1
	f.stalled = 0
	f.dry = 0
	f.slot = false
	f.waiting = false

static func opportunity(run,f,p):
	return in_position(run,f.pos,p)

static func in_position(run,pos,p):
	var r = run.state.rules
	var delta = (p-pos).abs()
	if maxi(delta.x,delta.y)>r.enemy_max or mini(delta.x,delta.y)*2>=r.enemy_width: return false
	for d in run.DIRS:
		if p in Forward.rays(run,pos,d,r.enemy_min,r.enemy_max,r.enemy_width): return true
	return false

static func earlier(a,b):
	for i in a.rank.size():
		if a.rank[i]!=b.rank[i]: return a.rank[i]<b.rank[i]
	return false

static func withdraw(s,f):
	clear_target(f)
	f.role = 0
	f.wait = 1+(f.id-1)%s.rules.patrol_period

# After a hunt, release excess targets immediately but stagger the return walks.
# Outstanding locks may temporarily exceed the cap; no fresh attacks displace them.
static func trim(run,after_hunt=false):
	var s = run.state
	if not s.rules.aggro_limit: return
	var remaining = s.rules.aggro_max
	var active = []
	for f in s.foes:
		if f.wild: continue
		if f.warning:
			remaining -= 1
		elif f.last!=null:
			var p = f.last if s.rules.tactics else s.player.pos
			var d = Nav.distance(f.pos,p)
			active.append({"foe":f,"rank":[int(f.guard<=0),int(not opportunity(run,f,p)),d,f.id]})
	if active.size()<=remaining: return
	active.sort_custom(earlier)
	for i in range(maxi(0,remaining),active.size()):
		var f = active[i].foe
		withdraw(s,f)
		if after_hunt: f.retreat = 1+(f.id-1)%s.rules.period

# Reserve existing warnings first. Rank once before anyone moves, never by array order.
static func allocate(run,struck,contacted):
	var s = run.state
	var r = s.rules
	var p = s.player.pos
	var chase = []
	var seats = []
	var seen = {}
	var locks = 0
	for f in s.foes:
		if s.arms.stop.has(f.id): continue
		var was_waiting = f.waiting
		f.waiting = false
		if f.wild: continue
		if not r.aggro_limit and not r.attack_limit:
			f.slot = false
			f.guard = 0
			f.retreat = 0
			continue
		var hit = struck.has(f.id) or f.id==contacted
		var visible = hit or Nav.visible(run,f,p)
		seen[f.id] = visible
		if f.warning:
			locks += 1
			continue
		if f.retreat>0:
			f.retreat -= 1
			if not hit and r.aggro_limit:
				seen[f.id] = false
				continue
			f.retreat = 0
		if f.resting>0:
			f.resting -= 1
			if r.aggro_limit and not hit:
				seen[f.id] = false
				continue
		if hit: f.resting = 0
		var tracking = f.last!=null
		if not visible and (not tracking or f.search<=0 or (r.limited and not Nav.within_home(s,f,p))):
			if tracking: clear_target(f)
			continue
		var dist = Nav.distance(f.pos,p)
		var ready = visible and r.attacks and opportunity(run,f,p)
		var threat = ready or (visible and run.can_cross(f.pos,p))
		if not tracking or threat or f.best<0 or dist<f.best:
			f.stalled = 0
			f.best = dist
		elif r.movement and not (was_waiting and dist<=r.hold_distance+1):
			f.stalled += 1
		if r.aggro_limit and not hit and f.stalled>=maxi(r.stall_steps,2*r.period):
			clear_target(f)
			f.resting = maxi(1,r.protect_steps)
			seen[f.id] = false
			continue
		chase.append({"foe":f,"ready":ready,"dist":dist,"visible":visible,
			"rank":[int(f.guard<=0),int(not hit),int(not threat),int(not visible),dist,int(not tracking),f.id]})
	chase.sort_custom(earlier)
	for i in chase.size():
		var entry = chase[i]
		var f = entry.foe
		if r.aggro_limit and i+locks>=r.aggro_max:
			seen[f.id] = false
			if f.last!=null:
				withdraw(s,f)
			continue
		f.guard = maxi(0,f.guard-1) if f.last!=null else maxi(0,r.protect_steps-1)
		if f.tired or not r.attacks:
			f.slot = false
			f.charge = 0
			continue
		var ready = entry.ready
		if ready or not r.attack_limit: f.dry = 0
		elif f.slot: f.dry += 1
		var stale = f.dry>=r.dry_steps
		seats.append({"foe":f,"stale":stale,"rank":[int(stale),int(not (f.slot and f.charge>0)),
			int(not ready),int(not entry.visible),entry.dist,f.id]})
	seats.sort_custom(earlier)
	for i in seats.size():
		var f = seats[i].foe
		f.slot = not r.attack_limit or (i+locks<r.attack_max and (not seats[i].stale or seats.size()+locks<=r.attack_max))
		if not f.slot:
			f.waiting = true
			f.charge = 0
			f.dry = 0
	return seen

# Wait outside the adjacent ring. Yield a blocked lane when an open side exists.
static func spacing(run,f):
	var p = run.state.player.pos
	var r = run.state.rules
	var distance = Nav.distance(f.pos,p)
	if distance>r.hold_distance+1: return Nav.path(run,f,f.last)
	if distance>=r.hold_distance:
		# Sidestep out of a straight approach lane without moving closer.
		if f.pos.x!=p.x and f.pos.y!=p.y: return []
		for d in run.DIRS:
			var side = f.pos+d
			if side.x==p.x or side.y==p.y: continue
			if Nav.distance(p,side)<=r.hold_distance+1 and run.can_cross(f.pos,side) and not run.foe_at(side):
				return [side]
		return []
	var step = null
	var score = -1
	for d in run.DIRS:
		var q = f.pos+d
		if q==p or not run.can_cross(f.pos,q) or run.foe_at(q): continue
		var n = Nav.distance(p,q)
		if n<distance: continue
		var rank = 2*n+int(q.x!=p.x and q.y!=p.y)
		if rank>score:
			score = rank
			step = q
	return [] if step==null else [step]

static func counts(run):
	var c = {"sensed":0,"pursuing":0,"charging":0,"warning":0,"occupied":0,"near":0,"waiting":0,"wild":0}
	for f in run.state.foes:
		if f.sees: c.sensed += 1
		if f.last!=null or f.warning:
			c.pursuing += 1
			if f.wild: c.wild += 1
		if f.warning: c.warning += 1
		elif f.charge and (run.state.rules.hunt_charge if f.wild else run.state.rules.charging): c.charging += 1
		if f.warning or f.charge or (run.state.rules.tactics and f.slot): c.occupied += 1
		if f.waiting: c.waiting += 1
		if Nav.distance(f.pos,run.state.player.pos)==1 and run.can_cross(f.pos,run.state.player.pos): c.near += 1
	return c

static func counters():
	return {"pursuing":0,"charging":0,"warning":0,"occupied":0,"near":0,
		"turns":0,"ram":0,"strike":0,"surrounded":0}

static func record(run):
	var c = counts(run)
	var t = run.state.stats
	t.pursuing += c.pursuing
	t.charging += c.charging
	t.warning += c.warning
	t.surrounded += int(c.near>=3)
	var s = run.state
	var bucket = s.peaks.hunt if s.hunt.phase=="active" else s.peaks.normal
	bucket.turns += 1
	bucket.surrounded += int(c.near>=3)
	for event in run.events:
		if event.type=="hit" and event.id==0:
			bucket["ram" if event.source=="collision" else "strike"] += event.loss
	for k in ["pursuing","charging","warning","near","occupied"]:
		bucket[k] = maxi(bucket[k],c[k])
