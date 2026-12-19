extends RefCounted

const Group = preload("res://core/engagement.gd")
const Dice = preload("res://core/random.gd")
const Damage = preload("res://core/damage.gd")
const Nav = preload("res://core/navigation.gd")
const Forward = preload("res://core/forward.gd")
const MODES = {"patrol":"巡逻","alert":"警觉","chase":"追击","warning":"预警","search":"搜索","return":"返回"}

static func label(f,r):
	if f.warning: return "预警"
	if f.retreat: return "撤离"
	if f.waiting: return "等候"
	if f.charge and (r.hunt_charge if f.wild else r.charging): return "蓄力"
	return MODES[f.mode]

static func create(run,pos,test):
	var s = run.state
	return {"id":s.next_id, "test":test, "wild":false, "dynamic":false, "pos":pos, "home":pos, "hp":s.rules.enemy_health,
		"area":Nav.territory(run,pos), "goal":null, "previous":null, "last":null,
		"mode":"patrol", "wait":1+(s.next_id-1)%s.rules.patrol_period,
		"retreat":0,"guard":0,"resting":0,"stalled":0,"best":-1,"dry":0,"slot":false,"waiting":false,
		"search":0,"charge":0,"warning":0,"locked":[],"direction":Vector2i.ZERO}

static func attack_area(run,f,d):
	var r = run.state.rules
	return Forward.rays(run,f.pos,d,r.enemy_min,r.enemy_max,r.enemy_width)

static func route(run,f):
	if f.retreat: return []
	if f.waiting and f.mode!="search": return Group.spacing(run,f)
	match f.mode:
		"patrol":
			return Nav.path(run,f,f.goal,f.area) if run.state.rules.patrol else []
		"return":
			return Nav.path(run,f,f.home)
		"warning":
			return []
		_:
			return Nav.path(run,f,f.last)

static func patrol_target(run,f):
	var options = []
	for p in f.area:
		if p!=f.pos and p!=f.previous and not run.foe_at(p):
			options.append(p)
	if options.is_empty():
		return f.previous if f.area.has(f.previous) else null
	return Dice.choose(run.state,options)

static func calm(f):
	Group.clear_target(f)

static func unlock(f):
	f.slot = false
	f.dry = 0
	f.warning = 0
	f.direction = Vector2i.ZERO
	f.locked = []
	f.charge = 0

static func observe(run,f,struck):
	var s = run.state
	var p = s.player.pos
	if struck or Nav.visible(run,f,p):
		if f.last==null:
			f.mode = "alert"
			f.wait = s.rules.hunt_period if f.wild else s.rules.period
			f.goal = null
			run.events.append({"type":"alert","id":f.id})
		else:
			f.mode = "chase"
		f.last = p
		f.search = s.rules.search_time
		return true
	if f.last!=null:
		if (not f.wild and s.rules.limited and not Nav.within_home(s,f,p)) or f.search<=0:
			calm(f)
		else:
			f.mode = "search"
	return false

static func prepare(run,f,seen,ram_ready):
	var r = run.state.rules
	if f.last==null or not r.attacks or f.waiting:
		return false
	f.charge = mini(r.charge_time,f.charge+1) if (r.hunt_charge if f.wild else r.charging) else r.charge_time
	if ram_ready or not seen or f.charge<r.charge_time:
		return false
	for d in run.DIRS:
		var cells = attack_area(run,f,d)
		if run.state.player.pos in cells:
			f.mode = "warning"
			f.locked = cells
			f.direction = d
			f.warning = r.hunt_warning if f.wild else r.warning_time
			return true
	return false

static func move(run,f,contacted,ram_ready):
	var s = run.state
	if f.retreat: return
	if f.mode=="return" and f.area.has(f.pos):
		f.mode = "patrol"
		f.wait = s.rules.patrol_period
	var wandering = f.mode=="patrol"
	if not s.rules.movement or (wandering and not s.rules.patrol):
		return
	f.wait -= 1
	if f.wait>0:
		return
	f.wait = s.rules.hunt_period if f.wild else (s.rules.patrol_period if wandering else s.rules.period)
	if contacted:
		return
	if wandering and (f.goal==null or f.goal==f.pos or run.foe_at(f.goal)):
		f.goal = patrol_target(run,f)
	var steps = [s.player.pos] if f.waiting and ram_ready and s.rules.collision else route(run,f)
	if steps.is_empty() or run.foe_at(steps[0]):
		if wandering:
			f.goal = null
		return
	var dest = steps[0]
	# The player has priority on a newly occupied tile. No pursuit arrow or
	# collision for a blocked step. Keep the move ready for the next action.
	if dest==s.player.pos and not ram_ready:
		f.wait = 1
		return
	run.events.append({"type":"pursue","id":f.id,"from":f.pos,"to":dest})
	if dest==s.player.pos:
		Damage.collide(s,f,run.events,f)
	else:
		if run.paths!=null: run.paths.update(f.pos,dest)
		run.occupancy.erase(f.pos)
		run.occupancy[dest] = f
		f.previous = f.pos
		f.pos = dest

static func advance(run,contacted,origin):
	var s = run.state
	if not s.board.is_empty():
		run.paths = preload("res://core/paths.gd").new()
		run.paths.setup(s)
	for foe in s.foes: run.occupancy[foe.pos] = foe
	var struck = {}
	for e in run.events:
		if e.type=="hit" and e.id!=0:
			struck[e.id] = true
	var settled = false
	var permits = Group.allocate(run,struck,contacted)
	for f in s.foes.duplicate():
		if s.player.hp<=0:
			break
		var bumped = contacted==f.id
		var prior_events = run.events.size()
		var seen = false
		if permits.get(f.id,true) or f.last!=null or f.warning:
			seen = observe(run,f,struck.has(f.id) or bumped)
		if f.warning>0:
			f.warning -= 1
			if f.warning:
				f.mode = "warning"
				continue
			run.events.append({"type":"strike","cells":f.locked,"id":f.id})
			if not bumped and s.player.pos in f.locked:
				Damage.hit(s,s.player,s.rules.enemy_power,run.events)
			settled = true
			unlock(f)
			if f.mode=="warning":
				f.mode = "patrol" if f.area.has(f.pos) else "return"
		else:
			# Only a foe already next to a stationary player may ram. A due
			# collision takes priority over starting a new warning, not an old lock.
			var ram_ready = (not bumped and s.rules.movement and f.wait<=1
				and origin==s.player.pos and run.can_cross(f.pos,origin))
			if not prepare(run,f,seen,ram_ready and s.rules.collision):
				move(run,f,bumped,ram_ready)
		if f.mode=="search":
			f.search -= 1
			if f.search<=0:
				calm(f)
		if f.hp<=0:
			run.occupancy.erase(f.pos)
			if run.paths!=null: run.paths.occupied[f.pos.y*run.paths.width+f.pos.x] = 0
		if f.wild:
			for i in range(prior_events,run.events.size()):
				var e = run.events[i]
				if e.type=="collision" or (e.type=="strike" and s.player.pos in e.cells):
					s.contacts[f.id] = true
	if settled: Group.trim(run)
	run.occupancy.clear()
	run.paths = null
