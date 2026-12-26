extends RefCounted

static func hunting(s):
	return s.rules.hunt_enabled and s.rules.staged and s.hunt.phase=="active"

static func limit(s):
	if not s.rules.time_v2: return s.rules.capacity
	if s.deep: return s.deep.limit
	return s.rules.hunt_depth if hunting(s) else s.rules.normal_depth

static func depth(s):
	return s.turn-s.deep.turn if s.deep else 0

static func blocked(s):
	if not s.rules.time_v2 or not s.rules.deep_enabled: return "深度回溯已关闭"
	if s.ended or s.player.hp<=0: return "倒下后只能短按 Z 回退或选择重试"
	if s.deep: return "已在推演中，短按 Z 逐步回退"
	if not hunting(s): return "仅在搜捕、围猎、暴走中可发动"
	if s.focus<s.rules.deep_cost: return "推演能量不足 · 需要 %d，当前 %d"%[s.rules.deep_cost,s.focus]
	return ""

static func begin(run):
	var s = run.state
	if blocked(s)!="": return false
	s.focus -= s.rules.deep_cost
	# First pre-action frame is the paid starting point, without another snapshot.
	s.deep = {"turn":s.turn,"limit":s.rules.deep_depth,"cost":s.rules.deep_cost,"origin":s.player.pos}
	run.history.clear()
	run.events.clear()
	return true

static func full(s):
	return not s.deep.is_empty() and depth(s)>=s.deep.limit

static func last(s):
	return hunting(s) and s.hunt.stage==2 and s.hunt.left==1

static func stop(run):
	var s = run.state
	if not s.deep or s.player.hp<=0: return false
	s.deep = {}
	run.history.clear()
	run.events.clear()
	return true

static func refund(s,steps):
	if not s.deep: return 0
	var left = maxi(0,s.deep.limit-steps)
	var amount = floori(s.deep.cost*left*s.rules.deep_refund/(100.0*s.deep.limit))
	return clampi(amount,0,maxi(0,s.rules.deep_max-s.focus))

static func settled(run):
	var s = run.state
	if not s.deep: return
	var amount = refund(s,depth(s))
	s.focus += amount
	s.deep = {}
	run.history.clear()
	run.events.append({"type":"deep_end","amount":amount})

# Only abandoned trial actions and failed rounds go here. Committed gameplay
# counters, loot, enemy decisions and RNG are restored by the normal snapshot.
static func discard(s,old,retry=false):
	s.discarded = old.discarded.duplicate()
	if retry or old.deep:
		# Weapon audit lives beside history and never affects replay.
		var d = s.discarded
		d.turns += old.turn-s.turn
		d.kills += old.kills-s.kills
		d.damage += old.stats.damage-s.stats.damage
		d.retries += int(retry)

# Rebuild segments from adjacent frames, never from a pathfinder or a set of cells.
static func tracks(run):
	var paths = {}
	if not run.state.deep: return paths
	var prev = {}
	var index = -1
	for frame in run.history.frames+[run.state]:
		var current = {0:frame.player.pos}
		for f in frame.foes: current[f.id] = f.pos
		if index>=0:
			# A lethal push has an endpoint even though the actor no longer exists.
			for e in run.history.logs[index]:
				if e.type=="push" and not current.has(e.id): current[e.id] = e.to
		index += 1
		for id in current:
			var p = current[id]
			if prev.has(id) and prev[id]!=p and preload("res://core/arms.gd").diagonal(run,prev[id],p-prev[id]):
				if not paths.has(id): paths[id] = []
				paths[id].append([prev[id],p])
		prev = current
	return paths
