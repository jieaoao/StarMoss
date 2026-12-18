extends RefCounted

# Only the clock decides when the world consumes a turn.
func submit(run, kind, direction: Vector2i) -> bool:
	if not run.can_act(direction,kind):
		return false
	run.history.record(run.state)
	run.resolve(direction,kind)
	return true
