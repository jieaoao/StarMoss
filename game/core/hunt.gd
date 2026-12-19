extends RefCounted

const Spawn = preload("res://core/spawning.gd")
const AI = preload("res://core/pursuit.gd")
const Nav = preload("res://core/navigation.gd")
const TIMES = {"prep":"hunt_prep","active":"hunt_duration","rest":"hunt_rest","cool":"hunt_cool"}
const LABELS = {"normal":"普通探索","prep":"狂猎即将开始","active":"狂猎进行中","rest":"狂猎结束 · 恢复","cool":"狂猎冷却"}

static func create():
	return {"phase":"normal","left":0,"value":0,"started":0,"completed":0,
		"kills":0,"total":0,"bonus":0,"highest":0}

static func eligible(s,pos):
	return not s.rules.hunt_limit or pos.y>=s.hunt.highest

static func enlist(s,f):
	if f.wild or s.hunt.phase!="active" or not eligible(s,f.pos):
		return
	AI.Tactics.reset(f)
	f.wild = true
	f.waiting = false
	f.resting = 0
	f.retreat = 0
	f.guard = 0
	f.slot = false
	f.wait = s.rules.hunt_period
	f.goal = null
	if s.rules.hunt_vision:
		f.last = s.player.pos
		if not f.warning:
			f.mode = "chase"

static func expand(s):
	s.hunt.highest = mini(s.hunt.highest,s.player.pos.y)
	if s.hunt.phase=="active":
		for f in s.foes:
			enlist(s,f)

# A red lock is a promise to strike those exact tiles, even across phases.
static func release(run,f):
	f.wild = false
	AI.calm(f)
	AI.Tactics.reset(f)
	var s = run.state
	f.wait = s.rules.period
	if Nav.visible(run,f,s.player.pos) and (not s.rules.tactics or not s.rules.limited or Nav.distance(f.pos,s.player.pos)<=s.rules.chase_range):
		f.mode = "chase"
		f.last = s.player.pos
		if s.rules.tactics:
			f.sees = true
			f.known = f.last
			f.sent = true
			f.role = 3
		f.search = s.rules.search_time
	elif f.area.has(f.pos):
		f.mode = "patrol"
		f.wait = s.rules.patrol_period
	if f.warning:
		if s.rules.tactics:
			f.role = 1
			f.hunt_lock = true
			f.slot = true
		f.mode = "warning"

static func enter(run,phase):
	var s = run.state
	var h = s.hunt
	var old_policy = Spawn.policy(s)
	if h.phase=="active":
		for f in s.foes:
			if f.wild:
				release(run,f)
		AI.Group.trim(run,true)
	h.phase = phase
	h.left = s.rules[TIMES[phase]] if TIMES.has(phase) else 0
	h.value = s.rules.hunt_max if phase in ["prep","active"] else 0
	if phase=="active":
		h.kills = 0
		h.bonus = 0
		s.contacts = {}
		h.started += 1
		expand(s)
	if Spawn.policy(s)!=old_policy:
		Spawn.reset(s)

static func reward(r,kills):
	if not r.hunt_bonus:
		return 0
	for i in [3,2,1]:
		if kills>=r["kills_"+str(i)]:
			return r["gold_"+str(i)]
	return r.bonus_base

static func finish(run):
	var s = run.state
	var h = s.hunt
	if h.phase!="active" or s.player.hp<=0:
		return
	h.completed += 1
	h.bonus = reward(s.rules,h.kills)
	s.gold += h.bonus
	enter(run,"rest")

static func advance(run,kills):
	var s = run.state
	var h = s.hunt
	var r = s.rules
	if not r.hunt_enabled:
		return
	if h.phase=="normal":
		h.value = mini(r.hunt_max,h.value+r.hunt_step+kills*r.hunt_kill)
		if h.value==r.hunt_max:
			enter(run,"prep")
		return
	h.left -= 1
	if h.left==0:
		match h.phase:
			"prep": enter(run,"active")
			"active": finish(run)
			"rest": enter(run,"cool")
			"cool": enter(run,"normal")

static func debug_action(run,key,delta):
	var s = run.state
	var h = s.hunt
	if not s.rules.hunt_enabled:
		return false
	match key:
		"zero","boost","meter","prepare","begin":
			var value = clampi(h.value+delta,0,s.rules.hunt_max)
			if key=="zero":
				value = 0
			elif key=="boost":
				value = mini(90,s.rules.hunt_max)
			if key=="begin" and h.phase=="active":
				return false
			if key=="meter" and value==h.value:
				return false
			if key=="begin":
				enter(run,"active")
			elif key=="prepare" or value==s.rules.hunt_max:
				enter(run,"prep")
			else:
				enter(run,"normal")
				h.value = value
		"stop":
			if h.phase!="active":
				return false
			finish(run)
		"skip_rest":
			if h.phase!="rest":
				return false
			enter(run,"cool")
		"skip_cool":
			if h.phase!="cool":
				return false
			enter(run,"normal")
		_: return false
	return true

static func changed(run,key):
	var s = run.state
	var h = s.hunt
	var r = s.rules
	if key=="hunt_enabled":
		enter(run,"normal")
		h.kills = 0
		h.bonus = 0
	elif key=="hunt_max":
		if h.phase in ["active","prep"]:
			h.value = r.hunt_max
		elif h.value>=r.hunt_max:
			enter(run,"prep")
	elif TIMES.get(h.phase)==key:
		h.left = r[key]
	elif key in ["spawn_enabled","spawn_interval","wild_interval"]:
		Spawn.reset(s)
	elif h.phase=="active":
		if key=="hunt_limit":
			for f in s.foes:
				if f.wild and not eligible(s,f.pos):
					release(run,f)
			expand(s)
		for f in s.foes:
			if f.wild:
				if key=="hunt_period":
					f.wait = r.hunt_period
				elif key=="hunt_vision":
					release(run,f)
					enlist(s,f)
				elif key=="hunt_charge":
					f.charge = 0
