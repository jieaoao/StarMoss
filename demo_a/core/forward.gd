extends RefCounted

const Damage = preload("res://core/damage.gd")

func cells(run, dir: Vector2i) -> Array:
	var s = run.state
	var result = []
	var side = Vector2i(-dir.y, dir.x)
	var half = int(s.rules.width / 2.0)
	for offset in range(-half, half + 1):
		var remaining = s.rules.pierce + 1
		var origin = s.player.pos + side * offset
		if not run.walkable(origin):
			continue
		for step in range(1, s.rules.reach + 1):
			var point = origin + dir * step
			if not run.walkable(point):
				var inside = run.foe_at(point)
				if inside and inside.hunter:
					result.append(point)
				break
			result.append(point)
			if run.foe_at(point):
				remaining -= 1
				if remaining <= 0:
					break
	return result

func on_move(run, dir: Vector2i):
	var s = run.state
	if s.player.cooldown > 0:
		s.player.cooldown -= 1
		return
	s.player.cooldown = s.rules.interval - 1
	var line = cells(run, dir)
	run.events.append({"type":"attack", "cells":line})
	for point in line:
		var foe = run.foe_at(point)
		if foe:
			Damage.hit(s, foe, s.rules.power, run.events)
