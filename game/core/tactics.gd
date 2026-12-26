extends RefCounted

const Orders = preload("res://core/orders.gd")
const Nav = preload("res://core/navigation.gd")
const Group = preload("res://core/engagement.gd")
const Formation = preload("res://core/formation.gd")
const ROLES = ["巡逻","主攻","牵制","候补"]
const BANDS = Formation.BANDS

static func title(f,r):
	return ["巡逻","追击","围堵","追击"][f.role] if r.dual else ROLES[f.role]

static func reset(f):
	f.hunt_lock = false
	f.decision = 0
	f.aim = null
	f.tired = false
	f.known = null
	f.sees = false
	f.lost = 0
	f.sent = false
	f.role = 0
	f.cool = 0
	f.hold = 0
	f.queue_age = 0
	f.target = null
	f.yielded = 0
	f.sweep = null
	f.unfit = 0

static func sense(run,struck,contacted):
	var s = run.state
	var r = s.rules
	var p = s.player.pos
	var origins = []
	for e in run.events:
		if e.type=="signal_origin": origins.append(e.pos)
	for f in s.foes:
		if f.wild: continue
		var hit = struck.has(f.id) and f.id!=contacted
		var close = not r.limited or (Nav.distance(f.pos,p)<=r.chase_range and (hit or f.id==contacted or Nav.within_home(s,f,p)))
		f.sees = close and Nav.visible(run,f,p)
		f.yielded = maxi(0,f.yielded-1)
		if f.target==f.pos or f.mode=="watch": f.target = null
		if close and (f.sees or hit or f.id==contacted):
			if f.known==null: run.events.append({"type":"alert","id":f.id})
			if f.known!=p: f.target = null
			f.known = p
			f.lost = 0
			f.sweep = null
			if not f.tired and not f.sent and (f.sees or hit):
				if r.broadcast: origins.append(f.pos)
				f.sent = true
		elif f.known!=null:
			if f.lost==0: f.target = null
			f.lost += 1
			if not close or f.lost>r.memory_steps+r.sweep_steps:
				f.known = null
				f.sent = false
				f.sweep = null
				f.lost = 0
	# A recipient learns a single position. It cannot relay or refresh that report.
	for source in origins:
		for other in s.foes:
			if other.tired or other.wild or other.known!=null or other.sent: continue
			if Nav.distance(source,other.pos)>r.signal_range: continue
			if not Nav.clear_line(run,source,other.pos): continue
			if r.limited and (Nav.distance(other.pos,p)>r.chase_range or not Nav.within_home(s,other,p)): continue
			other.known = p
			other.sent = true
			other.lost = 0
			run.events.append({"type":"signal","id":other.id,"from":source})

static func release(f):
	f.slot = false
	f.charge = 0
	f.dry = 0
	f.hold = 0
	f.waiting = false

static func demote(s,f):
	if f.last!=null or f.role:
		Group.withdraw(s,f)
		f.target = null
		f.role = 0
		f.aim = null
		f.decision = 0
		f.hold = 0
		f.queue_age = 0
		f.unfit = 0
	if f.known!=null and f.area.has(f.pos):
		f.mode = "watch"
		f.goal = null
	elif f.mode=="watch":
		f.mode = "return"

static func eligible(run,f,hit):
	var s = run.state
	var r = s.rules
	if f.resting>0 or f.retreat>0:
		f.resting = maxi(0,f.resting-1)
		f.retreat = maxi(0,f.retreat-1)
		if not hit: return {}
		f.resting = 0
		f.retreat = 0
	if f.known==null: return {}
	var dist = Nav.distance(f.pos,f.known)
	var ready = f.sees and r.attacks and Group.opportunity(run,f,f.known)
	var near = ready or (f.sees and r.attacks and Formation.next_shot(run,f))
	var hunting = f.last!=null
	if not hunting or ready or f.best<0 or dist<f.best:
		f.best = dist
		f.stalled = 0
	elif r.movement and f.sees and (f.role==1 or f.role==0 or dist>r[BANDS[f.role]+"_max"]):
		f.stalled += 1
	if f.stalled>=maxi(r.stall_steps,2*r.period) and not hit:
		f.resting = maxi(1,r.protect_steps)
		return {}
	var d = f.pos-f.known
	var side = Vector2i(signi(d.x),0) if absi(d.x)>=absi(d.y) else Vector2i(0,signi(d.y))
	return {"foe":f,"side":side,"dist":dist,"ready":ready,"near":near,
		"rank":[int(not f.sees and not hit),int(f.guard<=0),int(not hit),int(not ready),int(not near),dist,int(not hunting),f.id]}

static func recruit(run,entry):
	var f = entry.foe
	var r = run.state.rules
	var fresh = f.last==null
	if fresh:
		f.wait = Orders.period(run.state,f)
		f.guard = r.protect_steps
		f.goal = null
	f.guard = maxi(0,f.guard-1)
	f.last = f.known
	f.search = r.memory_steps+r.sweep_steps-f.lost
	if not f.sees: f.target = f.last
	f.mode = ("alert" if fresh else "chase") if f.sees else ("memory" if f.lost<=r.memory_steps else "search")
	if f.mode=="search":
		if f.sweep==null or f.sweep==f.pos:
			f.sweep = Formation.search_point(run,f)
		f.target = f.sweep
	if f.tired or not f.sees or not r.attacks or f.cool>0:
		release(f)
		f.queue_age = 0
		return false
	if entry.ready:
		f.dry = 0
		f.unfit = 0
	elif f.slot: f.dry += 1
	if f.dry>=r.dry_steps:
		release(f)
		f.unfit = maxi(1,r.seat_guard)
	if f.unfit>0:
		f.unfit -= 1
		return false
	if not f.slot: f.queue_age += 1
	entry.rank = [int(f.hold<=0),int(not entry.ready),int(not entry.near),
		entry.dist-mini(r.chase_range,int(f.queue_age/float(r.wait_bonus))),int(not f.slot),f.id]
	return true

static func allocate(run,struck,contacted):
	var s = run.state
	var r = s.rules
	sense(run,struck,contacted)
	var candidates = []
	var active = []
	var seats = []
	var by_role = [[],[],[],[]]
	var locks = 0
	var sides = {}
	for f in s.foes:
		if f.wild or s.arms.stop.has(f.id): continue
		if f.warning:
			f.guard = maxi(0,f.guard-1)
			f.last = f.known
			if not r.dual or not f.role: f.role = 1
			f.slot = true
			f.waiting = false
			f.mode = "warning"
			locks += 1
			continue
		var entry = eligible(run,f,struck.has(f.id) or f.id==contacted)
		if entry.is_empty(): demote(s,f)
		else: candidates.append(entry)
	var limit = r.aggro_max if r.aggro_limit else s.foes.size()
	# Prefer different approaches among otherwise similar candidates.
	while active.size()+locks<limit and not candidates.is_empty():
		var index = 0
		if candidates.size()+active.size()+locks>limit or active.size()<r.front_count+r.flank_count+r.reserve_count:
			for j in candidates.size():
				var e = candidates[j]
				e.rank[5] = e.dist+sides.get(e.side,0)
				if Group.earlier(e,candidates[index]): index = j
		var chosen = candidates.pop_at(index)
		sides[chosen.side] = sides.get(chosen.side,0)+1
		active.append(chosen)
		if recruit(run,chosen): seats.append(chosen)
	for e in candidates: demote(s,e.foe)
	seats.sort_custom(Group.earlier)
	var available = (r.attack_max if r.attack_limit else seats.size()+locks)-locks
	if (r.dual or r.staged) and s.hunt.phase=="active":
		var remaining = Orders.param(s,"seats")-locks
		for foe in s.foes:
			if foe.wild and foe.warning: remaining -= 1
		available = mini(available,remaining)
	for i in seats.size():
		var f = seats[i].foe
		if i>=available:
			release(f)
			continue
		if not f.slot: f.hold = r.seat_guard
		f.hold = maxi(0,f.hold-1)
		f.slot = true
		f.queue_age = 0
	if r.dual:
		var team = []
		for e in active:
			var f = e.foe
			f.waiting = not f.slot and r.attacks and f.sees and f.cool==0
			f.cool = maxi(0,f.cool-1)
			if f.sees: team.append(f)
			else:
				f.role = 1
				f.aim = null
				f.decision = 0
		Orders.assign(run,team,false,struck)
		for f in s.foes:
			if f.wild: continue
			if not f.role: f.cool = maxi(0,f.cool-1)
			by_role[f.role].append(f)
		return by_role[1]+by_role[2]+by_role[0]
	var slots = [0,maxi(0,r.front_count-locks),r.flank_count,r.reserve_count]
	for e in active:
		var f = e.foe
		f.role = 0
		if f.slot and slots[1]>0:
			f.role = 1
			slots[1] -= 1
	for e in active:
		var f = e.foe
		f.waiting = not f.slot and r.attacks and f.sees and f.cool==0
		if f.role==0:
			for role in [1,2,3]:
				if slots[role]>0:
					f.role = role
					slots[role] -= 1
					break
			if f.role==0: f.role = 3 if r.reserve_count else (2 if r.flank_count else 1)
		if f.cool>0: f.cool -= 1
	for f in s.foes:
		if f.wild: continue
		if f.role==0 and f.cool>0: f.cool -= 1
		by_role[f.role].append(f)
	return by_role[1]+by_role[2]+by_role[3]+by_role[0]
