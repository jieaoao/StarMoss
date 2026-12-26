extends RefCounted

const History = preload("res://core/history.gd")

static func active(s):
	return s.rules.staged and s.rules.hunt_enabled and s.hunt.phase=="active" and not s.ended

static func available(s):
	return active(s) and s.rules.anchor_enabled and s.hunt.retry=="" and not s.anchor.is_empty() and (not s.rules.time_v2 or s.player.hp<=0)

static func can_cover(s):
	return available(s) and s.player.hp>0 and not s.hunt.covered

# Only after the action log, rewards, spawning and all stage changes are final.
static func after_action(s,previous_round):
	if active(s) and s.hunt.started!=previous_round and s.player.hp>0 and s.rules.anchor_enabled:
		store(s)

static func store(s):
	var frame = History.snapshot(s)
	frame.insight = {}
	for k in ["anchor","board","map","edges","records"]: frame.erase(k)
	s.anchor = frame

static func cover(s):
	if not can_cover(s): return false
	s.hunt.covered = true
	store(s)
	return true

# Commit the choice even when the debug switch temporarily hides the anchor.
static func commit(run):
	run.history.clear()
	run.events.clear()
	var s = run.state
	if not s.rules.time_v2 and active(s) and not s.anchor.is_empty() and s.hunt.retry=="": store(s)

static func leave_scene(run):
	run.state.insight = {}
	# The ordinary run can be resumed later. Z must not revive its expired anchor.
	run.state.anchor = {}
	for frame in run.history.frames:
		frame.anchor = {}

static func restore(run):
	var old = run.state
	if not available(old): return false
	var frame = old.anchor
	if frame.turn>old.turn or frame.hunt.started!=old.hunt.started or frame.player.hp<=0: return false
	var s = History.snapshot(frame)
	if not s.has("deep"):
		s.deep = {}
		s.focus = old.focus
		s.discarded = old.discarded.duplicate()
	for k in ["board","map","edges","records"]: s[k] = old[k]
	# Keep manual F2 tuning, strip only upgrades taken after the search began.
	s.rules = old.rules.duplicate()
	if old.rules.time_v2:
		for key in old.growth.taken:
			var gained = old.growth.taken[key]-s.growth.taken[key]
			s.rules[key] -= gained*old.rules["bonus_"+key]
		run.Deep.discard(s,old,true)
		run.Arms.reversal(s,old,run.history.audit)
		s.focus = mini(s.focus,s.rules.deep_max)
		s.deep = {}
	s.cap_overrides = old.cap_overrides.duplicate()
	s.invincible = old.invincible
	s.debugged = old.debugged
	s.player.hp = mini(s.player.hp,s.rules.health)
	s.player.energy = mini(s.player.energy,s.rules.max_energy)
	s.anchor = {}
	run.Insight.rollback(s,old)
	var h = s.hunt
	h.retry = "death" if old.player.hp<=0 else "manual"
	h.cut_gold = s.rules.anchor_gold_pct
	h.cut_xp = s.rules.anchor_xp_pct
	if not h.metrics.is_empty(): h.metrics.back().return_used = h.retry
	run.state = s
	run.history.clear()
	run.events.clear()
	return true
