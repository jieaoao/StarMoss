extends RefCounted

var frames: Array[Dictionary] = []

func record(state: Dictionary):
	frames.append(state.duplicate(true))
	while frames.size() > state.rules.capacity:
		frames.pop_front()

func take() -> Dictionary:
	return frames.pop_back() if not frames.is_empty() else {}

func clear():
	frames.clear()
