extends RefCounted

# Only the clock decides when the world consumes a turn.
func submit(run, kind, direction: Vector2i,confirmed=false) -> bool:
	if not run.can_act(direction,kind):
		return false
	var s = run.state
	if run.Deep.full(s):
		if not confirmed: return false
		run.Deep.stop(run)
	var charge = s.rules.time_v2 and run.Deep.hunting(s) and not s.deep
	run.history.record(run.state)
	run.resolve(direction,kind)
	if charge: s.focus = mini(s.rules.deep_max,s.focus+s.rules.deep_gain)
	run.history.trim(s)
	if s.rules.weapon_version and run.history.logs:
		run.history.seal(run.events)
	return true
