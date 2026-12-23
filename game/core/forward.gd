extends RefCounted

const Damage = preload("res://core/damage.gd")

func cells(run, dir: Vector2i) -> Array:
	if dir not in run.DIRS:
		return []
	var origin = run.state.player.pos
	var r = run.state.rules
	return rays(run,origin,dir,r.blind+1,r.blind+r.length,r.width,r.pierce)

# Both weapon previews and actual attacks trace the same wall edges.
static func rays(run, start, dir, near_dist, far_dist, width, pierce = -1):
	var result = []
	var side = Vector2i(-dir.y, dir.x)
	var half = int(width / 2.0)
	for offset in range(-half, half + 1):
		var remaining = pierce + 1
		var origin = start
		var lateral = side * signi(offset)
		var blocked = false
		for i in absi(offset):
			if not run.can_cross(origin,origin+lateral):
				blocked = true
				break
			origin += lateral
		if blocked:
			continue
		for step in range(1, far_dist + 1):
			var point = origin + dir * step
			if not run.can_cross(point-dir,point):
				break
			if step < near_dist:
				continue
			result.append(point)
			if pierce >= 0 and run.foe_at(point):
				remaining -= 1
				if remaining <= 0:
					break
	return result

func fire(run, dir: Vector2i):
	var s = run.state
	var line = cells(run,dir)
	run.events.append({"type":"attack", "cells":line, "dir":dir})
	for point in line:
		var foe = run.foe_at(point)
		if foe:
			if s.rules.tactics and s.rules.broadcast and not foe.tired and not foe.wild and not foe.sent and foe.hp<=s.rules.power:
				run.events.append({"type":"signal_origin","pos":foe.pos})
			Damage.hit(s, foe, s.rules.power, run.events)
