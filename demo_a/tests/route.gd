extends RefCounted

# Walkable paths only. This driver uses public actions, with no debug edits.
static func path(run):
	var s = run.state
	var queue = [s.player.pos]
	var prev = {s.player.pos:Vector2i.ZERO}
	var head = 0
	while head < queue.size():
		var here = queue[head]
		head += 1
		if here==s.goal:
			break
		for dir in run.DIRS:
			var dest = here+dir
			if run.can_cross(here,dest) and not prev.has(dest):
				prev[dest] = dir
				queue.append(dest)
	var cursor = s.goal
	var result = []
	if not prev.has(cursor):
		return result
	while cursor!=s.player.pos:
		var d = prev[cursor]
		result.push_front(d)
		cursor -= d
	return result

static func choose(run):
	var s = run.state
	var priority = ["health","ram","power","reach"]
	if s.rules.power<3:
		priority = ["power","health","ram","reach"]
	for key in priority:
		var i = s.growth.pending[0].find(key)
		if i>=0:
			return i
	return -1
