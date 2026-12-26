extends RefCounted

const Deep = preload("res://core/deep.gd")

var frames: Array[Dictionary] = []
var logs = []
var audit = preload("res://core/arms.gd").counters()

# During resolution extra cues carry the number of combat events already emitted.
# Merge only after the action survived all history barriers. No simulation for V.
func mark(events,e):
	if logs:
		e.offset = events.size()
		note(e)

func seal(events):
	if not logs: return
	var markers = logs.back()
	var journal = []
	var j = 0
	for i in events.size()+1:
		while j<markers.size() and markers[j].offset==i:
			journal.append(markers[j])
			j += 1
		if i==events.size(): break
		var e = events[i]
		if e.type in ["attack","strike","pursue","push","hit","kill","loot","pickup","break","coin","bean","heal","interrupt","xp","hunt_prize","collision","axe_gain"]:
			journal.append(e.duplicate(true))
	logs[-1] = journal

func note(e):
	if logs: logs.back().append(e)

# Immutable for a whole area. Movement replaces patrol areas, never edits them.
static func snapshot(state):
	var copy = state.duplicate()
	for k in copy:
		# Anchors, scans and usage records are immutable and replaced wholesale.
		if k not in ["map","edges","board","foes","records","anchor","insight","insight_spent"] and (copy[k] is Dictionary or copy[k] is Array):
			copy[k] = copy[k].duplicate(true)
	copy.foes = []
	for foe in state.foes:
		var f = foe.duplicate()
		f.locked = foe.locked.duplicate()
		copy.foes.append(f)
	return copy

func record(state: Dictionary):
	var frame = snapshot(state)
	frame.insight = {}
	frames.append(frame)
	logs.append([])

func trim(state):
	var cap = Deep.limit(state)
	while frames.size() > cap:
		frames.pop_front()
		logs.pop_front()

func take() -> Dictionary:
	if logs: logs.pop_back()
	return frames.pop_back() if not frames.is_empty() else {}

func clear():
	frames.clear()
	logs.clear()
