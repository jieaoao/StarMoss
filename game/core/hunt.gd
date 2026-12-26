extends RefCounted

const Orders = preload("res://core/orders.gd")
const Spawn = preload("res://core/spawning.gd")
const AI = preload("res://core/pursuit.gd")
const Nav = preload("res://core/navigation.gd")
const TIMES = {"prep":"hunt_prep","active":"hunt_duration","rest":"hunt_rest","cool":"hunt_cool"}
const LABELS = {"normal":"普通探索","prep":"狂猎即将开始","active":"狂猎进行中","rest":"狂猎结束 · 恢复","cool":"狂猎冷却"}

static func create():
	return {"phase":"normal","left":0,"value":0,"started":0,"completed":0,
		"retry":"","covered":false,"cut_gold":0,"cut_xp":0,"receipt":{},
		"kills":0,"total":0,"bonus":0,"highest":0,"recent":[],"cd":0,"fraction":0,"metrics":[],"bonus_xp":0,"stage":0,"heading":Vector2i.ZERO,"prior":Vector2i.ZERO}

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
	f.wait = AI.Orders.period(s,f)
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
			f.role = 1 if s.rules.dual else 3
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
	if s.rules.staged:
		h.recent.clear()
		h.cd = 0
		h.fraction = 0
		if h.phase=="rest":
			for f in s.foes:
				if f.tired:
					f.tired = false
					f.sent = false
					f.wait = mini(f.wait,s.rules.period)
	if h.phase=="active":
		s.anchor = {}
		for f in s.foes:
			if f.wild:
				release(run,f)
				if phase=="rest" and s.rules.staged and s.rules.fatigue:
					f.tired = true
					f.sent = false
					f.wait *= s.rules.slow
		AI.Group.trim(run,true)
	var carried = h.value if h.phase=="cool" and phase=="normal" and s.rules.staged else 0
	h.phase = phase
	h.left = s.rules[TIMES[phase]] if TIMES.has(phase) else 0
	h.value = s.rules.hunt_max if phase in ["prep","active"] else carried
	if phase=="active":
		h.retry = ""
		h.covered = false
		h.cut_gold = 0
		h.cut_xp = 0
		h.receipt = {}
		h.stage = 0
		h.kills = 0
		h.bonus = 0
		h.bonus_xp = 0
		s.contacts = {}
		h.started += 1
		expand(s)
	if s.rules.staged and phase in ["active","rest","cool"]:
		stage_start(run,0)
	if Spawn.policy(s)!=old_policy:
		Spawn.reset(s)

static func stage_start(run,index):
	var s = run.state
	var h = s.hunt
	var n = 0
	h.stage = index
	var name = h.phase
	if h.phase=="active":
		name = Orders.KEYS[index]
		if not s.deep and s.rules["clear_"+name]: run.history.clear()
		h.left = Orders.param(s,"time")
		for f in s.foes:
			if f.wild:
				n += 1
				f.wait = mini(f.wait,Orders.period(s,f))
				f.decision = 0
		Spawn.reset(s)
	else:
		for f in s.foes:
			if f.tired: n += 1
	h.metrics.append({"round":h.started,"phase":name,"entrants":n,"turns":0,"damage":0,"kills":0,"wild_kills":0,
		"directions":[0,0,0,0,0],"boxed":0,"deaths":0,"early":0,"gold":0,"xp":0})

static func sample(run,kills,damage,wild):
	var s = run.state
	var h = s.hunt
	if not s.rules.staged or h.phase=="normal" or h.metrics.is_empty(): return
	var m = h.metrics.back()
	m.turns += 1
	m.damage += damage
	m.kills += kills
	m.wild_kills += wild
	m.deaths += int(s.player.hp<=0)
	var free = 0
	var blocked = 0
	var p = s.player.pos
	for d in run.DIRS:
		if run.can_cross(p,p+d):
			if run.foe_at(p+d): blocked += 1
			else: free += 1
	m.directions[free] += 1
	m.boxed += int(blocked>=3)

static func alert(r):
	return ceili(r.hunt_max*r.alert_pct/100.0)

# Only count enemies vulnerable to an immediate shot or a collision.
# Upper bound includes kills by retaliation, without forecasting or drawing RNG.
static func possible(s):
	var r = s.rules
	var h = s.hunt
	if not r.stimulus or h.cd: return 0
	var count = 0
	for i in range(maxi(0,h.recent.size()-r.burst_window+1),h.recent.size()): count += h.recent[i]
	var targets = 0
	for f in s.foes:
		var d = Nav.distance(f.pos,s.player.pos)
		if (r.collision and d==1 and f.hp<=r.ram) or (f.hp<=r.power and (r.infinite_energy or s.player.energy>=r.attack_cost) and d<=r.blind+r.length+r.width):
			targets += 1
	if not targets: return 0
	return mini(r.burst_cap,int((count+targets)/float(r.burst_need))*r.burst_gain)

static func pulse(s,kills):
	var h = s.hunt
	var r = s.rules
	h.recent.append(kills)
	while h.recent.size()>r.burst_window: h.recent.pop_front()
	if h.cd>0:
		h.cd -= 1
		return 0
	if not r.stimulus or not kills: return 0
	var count = h.recent.reduce(func(a,b): return a+b,0)
	if count<r.burst_need: return 0
	h.cd = r.burst_cd
	h.recent.clear()
	return mini(r.burst_cap,int(count/float(r.burst_need))*r.burst_gain)

static func tick(run,kills):
	var s = run.state
	var r = s.rules
	var h = s.hunt
	if s.player.hp<=0: return
	if h.phase in ["normal","cool"]:
		var gain = r.hunt_step+pulse(s,kills)
		if h.phase=="cool":
			h.fraction += gain*r.cool_pct
			h.value = mini(r.hunt_max-1,h.value+int(h.fraction/100.0))
			h.fraction %= 100
		else:
			h.value = mini(r.hunt_max,h.value+gain)
			if h.value>=r.hunt_max: enter(run,"active")
			return
	h.left -= 1
	if h.left>0: return
	match h.phase:
		"active":
			if h.stage<2: stage_start(run,h.stage+1)
			else: finish(run)
		"rest": enter(run,"cool")
		"cool": enter(run,"normal")

static func reward(r,kills):
	if not r.hunt_bonus:
		return 0
	for i in [3,2,1]:
		if kills>=r["kills_"+str(i)]:
			return r["gold_"+str(i)]
	return r.bonus_base

# Only completed phases count. Floor once, after adding their weights.
static func gross(s,early=false):
	var r = s.rules
	var h = s.hunt
	if not r.hunt_bonus or s.player.hp<=0: return [0,0]
	if not r.staged: return [0,0] if early else [reward(r,h.kills),0]
	if early:
		var done = 0
		var total = 0
		for i in 3:
			var weight = r[Orders.KEYS[i]+"_weight"]
			total += weight
			if i<h.stage: done += weight
		return [int(r.base_gold*done/float(total)),int(r.base_xp*done/float(total))]
	for i in ["3","2","1"]:
		if h.kills>=r["kills_"+i]: return [r.base_gold+r["gold_"+i],r.base_xp+r["xp_"+i]]
	return [r.base_gold,r.base_xp]

static func quote(s,early=false):
	var h = s.hunt
	var amounts = gross(s,early)
	var gold_cut = clampi(roundi(amounts[0]*h.cut_gold/100.0),0,amounts[0])
	var xp_cut = clampi(roundi(amounts[1]*h.cut_xp/100.0),0,amounts[1])
	return {"gold":amounts[0]-gold_cut,"xp":amounts[1]-xp_cut,"gold_cut":gold_cut,"xp_cut":xp_cut,"retry":h.retry}

static func prize(s,early=false):
	var q = quote(s,early)
	return [q.gold,q.xp]

static func pay(s,early):
	var h = s.hunt
	if h.phase!="active" or s.player.hp<=0 or not h.receipt.is_empty(): return
	var q = quote(s,early)
	if s.rules.staged: h.receipt = q
	h.bonus = q.gold
	h.bonus_xp = q.xp
	s.anchor = {}
	s.gold += h.bonus
	if h.bonus_xp: preload("res://core/growth.gd").grant(s,h.bonus_xp)
	if s.rules.staged and not h.metrics.is_empty():
		var m = h.metrics.back()
		m.early = int(early)
		m.merge(h.receipt,true)

static func finish(run):
	var s = run.state
	var h = s.hunt
	if h.phase!="active" or s.player.hp<=0:
		return
	h.completed += 1
	pay(s,false)
	run.Deep.settled(run)
	if s.rules.staged:
		if s.rules.clear_reward: run.history.clear()
		run.events.append({"type":"hunt_prize","xp":h.bonus_xp,"gold":h.bonus})
	enter(run,"rest")

static func advance(run,kills):
	var s = run.state
	var h = s.hunt
	var r = s.rules
	if not r.hunt_enabled:
		return
	if r.staged:
		tick(run,kills)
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
			elif s.rules.staged and key=="prepare":
				enter(run,"normal")
				h.value = mini(s.rules.hunt_max-1,alert(s.rules))
			elif s.rules.staged and value==s.rules.hunt_max:
				enter(run,"active")
			elif key=="prepare" or value==s.rules.hunt_max:
				enter(run,"prep")
			else:
				enter(run,"normal")
				h.value = value
		"stop":
			if h.phase!="active":
				return false
			var before = s.gold
			finish(run)
			s.stats.earned += s.gold-before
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
	if key in ["staged","hunt_enabled"]:
		enter(run,"normal")
		h.value = 0
		for f in s.foes: f.tired = false
		h.kills = 0
		h.bonus = 0
	elif key=="hunt_max":
		if h.phase in ["active","prep"]:
			h.value = r.hunt_max
		elif h.value>=r.hunt_max:
			if r.staged and h.phase=="cool": h.value = r.hunt_max-1
			else: enter(run,"active" if r.staged else "prep")
	elif r.staged and h.phase=="active" and key==Orders.KEYS[h.stage]+"_time":
		h.left = r[key]
	elif r.staged and h.phase=="active" and key==Orders.KEYS[h.stage]+"_spawn":
		Spawn.reset(s)
	elif r.staged and key in ["hunt_duration","hunt_period","wild_interval"]: return
	elif key=="fatigue" and not r.fatigue:
		for f in s.foes: f.tired = false
	elif TIMES.get(h.phase)==key:
		h.left = r[key]
	elif key in ["spawn_enabled","spawn_interval","wild_interval"]:
		Spawn.reset(s)
	elif h.phase=="active":
		if key==Orders.KEYS[h.stage]+"_move" and r.staged:
			for f in s.foes:
				if f.wild: f.wait = r[key]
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
