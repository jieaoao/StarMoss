extends RefCounted

const Nav = preload("res://core/navigation.gd")
const Group = preload("res://core/engagement.gd")
const KEYS = ["gather","pack","rage"]
const NAMES = ["搜捕","围猎","暴走"]

static func param(s,key):
	return s.rules[KEYS[s.hunt.stage]+"_"+key]

static func period(s,f):
	if f.wild: return param(s,"move") if s.rules.staged else s.rules.hunt_period
	return s.rules.period*(s.rules.slow if f.tired else 1)

# Direct witnesses only. Normal flanks use a small, reachable neighbourhood.
# Hunters score junctions against the last two movements and all possible gates.
static func points(run,wild):
	var s = run.state
	var p = s.player.pos
	var radius = s.rules.predict if wild else mini(2,s.rules.plan_radius)
	var queue = [p]
	var depth = {p:0}
	var candidates = []
	var i = 0
	while i<queue.size():
		var q = queue[i]
		i += 1
		var degree = 0
		for d in run.DIRS:
			var a = q+d
			if not run.can_cross(q,a): continue
			degree += 1
			if depth[q]<radius and not depth.has(a):
				depth[a] = depth[q]+1
				queue.append(a)
		if depth[q]<2 or degree<2: continue
		var delta = q-p
		var score = degree
		if wild:
			var exits = s.board.get("exits",{})
			if exits.has(q): continue
			var progress = 0
			for gate in exits:
				progress = maxi(progress,Nav.distance(p,gate)-Nav.distance(q,gate))
			var v = s.hunt.heading*2+s.hunt.prior
			score += progress+delta.x*v.x+delta.y*v.y
		elif delta.x and delta.y: score += 3
		candidates.append([q,score])
	return candidates

# Do not turn a two-cell flank into a detour across the whole map.
static func reachable(run,f,limit):
	var dist = {f.pos:0}
	var queue = [f.pos]
	var head = 0
	while head<queue.size():
		var p = queue[head]
		head += 1
		if dist[p]>=limit: continue
		for d in run.DIRS:
			var q = p+d
			if dist.has(q) or q==run.state.player.pos or not run.can_cross(p,q) or run.foe_at(q): continue
			dist[q] = dist[p]+1
			queue.append(q)
	return dist

static func assign(run,team,wild,struck):
	var s = run.state
	var r = s.rules
	var p = s.player.pos
	var cap = param(s,"count") if wild else r.local_count
	var ratio = param(s,"ratio") if wild else r.local_ratio
	var cycle = param(s,"cycle") if wild else r.local_cycle
	if wild and s.hunt.stage==2:
		var remaining = float(s.hunt.left-1)/maxi(1,r.rage_time-1)
		cap = roundi(cap*remaining)
		ratio = roundi(ratio*remaining)
	cap = mini(cap,mini(team.size()-1,roundi(team.size()*ratio/100.0)))
	var used = {}
	var pending = []
	var options = []
	for f in team:
		f.decision -= 1
		var urgent = struck.has(f.id) or Nav.distance(f.pos,p)<=1
		if f.aim==null or f.aim==f.pos or urgent: f.decision = 0
		if f.role==2 and (cap<=0 or (f.aim!=null and (run.foe_at(f.aim) or Nav.distance(f.aim,p)>r.predict+1))):
			f.decision = 0
		if f.role==2 and used.get(f.aim,0)>=r.junction: f.decision = 0
		if f.decision>0:
			if f.role==2:
				used[f.aim] = used.get(f.aim,0)+1
				cap -= 1
			continue
		var retain = f.role==2
		f.role = 1
		f.aim = p
		f.target = p
		f.decision = cycle
		var dist = Nav.distance(f.pos,p)
		if not urgent and dist<=r.intercept and dist>2 and not (f.slot and Group.opportunity(run,f,p)):
			pending.append({"foe":f,"rank":[int(not retain),int(f.slot),dist,f.id]})
	if cap<=0 or pending.is_empty(): return
	options = points(run,wild)
	if options.is_empty(): return
	pending.sort_custom(Group.earlier)
	for item in pending:
		var f = item.foe
		var best = -999
		var paths = reachable(run,f,r.intercept if wild else mini(r.intercept,r.plan_radius))
		for pair in options:
			var q = pair[0]
			if run.foe_at(q) or used.get(q,0)>=r.junction: continue
			if not paths.has(q): continue
			var dist = paths[q]
			var score = pair[1]-dist
			if score>best:
				best = score
				f.aim = q
		if f.aim==p: continue
		f.role = 2
		f.target = f.aim
		used[f.aim] = used.get(f.aim,0)+1
		cap -= 1
		if cap<=0: break

static func hunters(run,struck,contacted,origin):
	var s = run.state
	var p = s.player.pos
	var team = []
	var seats = []
	var free = param(s,"seats")
	for f in s.foes:
		if s.arms.stop.has(f.id): continue
		if f.warning: free -= 1
		if not f.wild: continue
		f.yielded = maxi(0,f.yielded-1)
		f.sees = Nav.visible(run,f,p) or struck.has(f.id) or contacted==f.id
		if f.sees:
			f.last = p
			f.search = s.rules.search_time
		if f.warning: continue
		f.slot = false
		f.waiting = false
		f.mode = "chase"
		if not f.sees:
			f.role = 1
			f.search = maxi(0,f.search-1)
			if not f.search: f.last = null
			f.target = f.last
			f.aim = f.last
			f.mode = "search"
			f.decision = 0
			continue
		team.append(f)
		var ram = s.rules.collision and s.rules.movement and contacted!=f.id and origin==p and f.wait<=1 and run.can_cross(f.pos,p)
		if s.rules.attacks and not ram and Group.opportunity(run,f,p):
			f.queue_age += 1
			seats.append({"foe":f,"rank":[Nav.distance(f.pos,p)-int(f.queue_age/float(s.rules.wait_bonus)),f.id]})
	# Normal locks also count. An unavailable seat never erases an existing warning.
	for f in s.foes:
		if f.wild or f.warning or s.arms.stop.has(f.id): continue
		if f.slot or (not s.rules.tactics and not f.waiting and Nav.visible(run,f,p)):
			if free>0:
				f.slot = true
				free -= 1
			else:
				f.slot = false
				f.waiting = true
				f.charge = 0
	seats.sort_custom(Group.earlier)
	for i in seats.size():
		var f = seats[i].foe
		f.slot = i<free
		if f.slot: f.queue_age = 0
	for f in team:
		if not f.slot: f.charge = 0
	if s.rules.dual: assign(run,team,true,struck)
