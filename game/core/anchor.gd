extends RefCounted

const History = preload("res://core/history.gd")

static func active(s):
	return s.rules.staged and s.rules.hunt_enabled and s.hunt.phase=="active" and not s.ended

static func available(s):
	return active(s) and s.rules.anchor_enabled and s.hunt.retry=="" and not s.anchor.is_empty()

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
	if active(s) and not s.anchor.is_empty() and s.hunt.retry=="": store(s)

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
	for k in ["board","map","edges","records"]: s[k] = old[k]
	# Current F2 parameters survive. A confirmed upgrade always moved the frame.
	s.rules = old.rules.duplicate()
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
