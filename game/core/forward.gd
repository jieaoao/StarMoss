extends RefCounted

const Damage = preload("res://core/damage.gd")
const Arms = preload("res://core/arms.gd")

func cells(run, dir: Vector2i) -> Array:
	if dir not in run.DIRS:
		return []
	var origin = run.state.player.pos
	var r = run.state.rules
	var s = run.state
	var w = Arms.current(s)
	match w.kind:
		1:
			var length = r["spear_len"+str(w.grade)]+s.growth.taken.length*r.bonus_length
			return rays(run,origin,dir,1,length,1,r.spear_pass+s.growth.taken.pierce*r.bonus_pierce)
		2: return rays(run,origin,dir,1,r.axe_rows,r.axe_width,r.axe_pass)
		3:
			var area = []
			for y in range(-1,2):
				for x in range(-1,2):
					var d = Vector2i(x,y)
					if d!=Vector2i.ZERO and Arms.diagonal(run,origin,d): area.append(origin+d)
			return area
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
	var w = Arms.current(s)
	var k = w.kind
	var g = str(w.grade)
	var r = s.rules
	var stats = s.arms.stats[k]
	if r.weapon_version: stats.used += 1
	if k==3:
		run.history.mark(run.events,{"type":"swing","value":w.swings})
		w.swings += 1
	var targets = []
	for point in line:
		var f = run.foe_at(point)
		if f: targets.append(f)
	if not targets: return
	var amount = Arms.damage(s,w)
	var breaking = k!=0 and w.life<=100
	var impacts = {}
	var before = s.kills
	if k==3 and (w.grade or w.swings%r.hammer_cycle==0):
		var at = {}
		for f in s.foes: at[f.pos] = f
		for f in targets:
			push(run,at,f,f.pos-s.player.pos,r.hammer_chain if w.grade==3 else 0,impacts,r["hammer_wall"+g])
	for f in targets:
		if r.tactics and r.broadcast and not f.tired and not f.wild and not f.sent and f.hp<=amount+impacts.get(f.id,{}).get("loss",0):
			run.events.append({"type":"signal_origin","pos":f.pos})
		Damage.hit(s,f,amount,run.events)
		if k==1 and f.hp>0 and Arms.interrupt(run,f,r["stun_time"+g]): stats.stun += 1
	for e in impacts.values():
		if e.foe.hp>0:
			stats.impact += 1
			Damage.hit(s,e.foe,e.loss,run.events,"impact")
	if not k: return
	run.history.mark(run.events,{"type":"wear","value":w.life})
	w.life -= 100
	if k==2:
		var n = targets.size()
		var kills = s.kills-before
		var gain = mini(r["axe_cap"+g],n*r["axe_hit"+g]+kills*r["axe_kill"+g])
		gain = mini(gain,r.max_energy-s.player.energy)
		s.player.energy += gain
		stats.energy += gain
		run.events.append({"type":"axe_gain","amount":gain})
		if not breaking:
			var repair = mini(r.axe_limit,n*r.axe_mend+kills*r.axe_bonus)
			repair = clampi(repair,0,maxi(0,r.axe_life*r.axe_max-w.life))
			stats.repair += repair
			w.life += repair
	if breaking:
		stats.broken += 1
		run.events.append({"type":"break","item":Arms.title(w),"pos":s.player.pos})
		s.arms.slots[s.arms.hand] = {}
		s.arms.hand = 0

# Each radial chain is disjoint. Resolve from the outer end using original occupancy.
func push(run,at,f,d,left,impacts,wall):
	var s = run.state
	var dest = f.pos+d
	if not Arms.diagonal(run,f.pos,d):
		impacts[f.id] = {"foe":f,"loss":wall}
		return
	var other = at.get(dest)
	if other:
		impacts[f.id] = {"foe":f,"loss":s.rules.ram}
		impacts[other.id] = {"foe":other,"loss":s.rules.ram}
		if left: push(run,at,other,d,left-1,impacts,wall)
		if other.pos==dest: return
	run.events.append({"type":"push","id":f.id,"from":f.pos,"to":dest})
	s.arms.stats[3].push += 1
	f.pos = dest
