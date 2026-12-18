extends RefCounted

var frames: Array[Dictionary] = []

# Immutable for a whole area. Movement replaces patrol areas, never edits them.
static func snapshot(state):
	var copy = state.duplicate()
	for k in copy:
		if k not in ["map","edges","board","foes","records"] and (copy[k] is Dictionary or copy[k] is Array):
			copy[k] = copy[k].duplicate(true)
	copy.foes = []
	for foe in state.foes:
		var f = foe.duplicate()
		f.locked = foe.locked.duplicate()
		copy.foes.append(f)
	return copy

func record(state: Dictionary):
	frames.append(snapshot(state))
	while frames.size() > state.rules.capacity:
		frames.pop_front()

func take() -> Dictionary:
	return frames.pop_back() if not frames.is_empty() else {}

func clear():
	frames.clear()
