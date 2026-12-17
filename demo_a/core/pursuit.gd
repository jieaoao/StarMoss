extends RefCounted

const Dice = preload("res://core/random.gd")
const Damage = preload("res://core/damage.gd")

# One breadth-first search per enemy phase. Occupied squares are checked at execution.
static func distances(run) -> Dictionary:
	var origin = run.state.player.pos
	var queue = [origin]
	var distance = {origin:0}
	var cursor = 0
	while cursor < queue.size():
		var cell = queue[cursor]
		cursor += 1
		for dir in run.DIRS:
			var point = cell + dir
			if not distance.has(point) and run.can_cross(cell,point) and run.Regions.zone(point)==run.state.current:
				distance[point] = distance[cell] + 1
				queue.append(point)
	return distance

static func advance(run, contacted: int):
	var s = run.state
	var distance = {}
	for foe in s.foes.duplicate():
		if s.player.hp <= 0:
			break
		if foe.home!=s.current:
			continue
		foe.wait -= 1
		if foe.wait > 0:
			continue
		foe.wait = foe.period
		if foe.id == contacted:
			continue
		if not foe.hunter and distance.is_empty():
			distance = distances(run)
		var options = []
		for dir in run.DIRS:
			var dest = foe.pos + dir
			if not foe.hunter and not run.can_cross(foe.pos,dest):
				continue
			var closer = (s.player.pos-dest).length_squared() < (s.player.pos-foe.pos).length_squared() if foe.hunter else distance.get(dest,9999)<distance.get(foe.pos,9999)
			if closer and not run.foe_at(dest):
				options.append(dest)
		if options.is_empty():
			continue
		var to = Dice.choose(s, options)
		run.events.append({"type":"pursue", "from":foe.pos, "to":to})
		if to == s.player.pos:
			Damage.collide(s, foe, run.events)
		else:
			foe.pos = to
