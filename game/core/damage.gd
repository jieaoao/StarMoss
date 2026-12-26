extends RefCounted

static func hit(s, target, amount, events, source="attack"):
	var loss: int = 0 if target.id == 0 and s.invincible else mini(amount, target.hp)
	target.hp -= loss
	if target.id==0:
		s.stats.damage += loss
	events.append({"type":"hit", "pos":target.pos, "loss":loss, "id":target.id, "source":source})
	if target.id != 0 and target.hp == 0:
		s.foes.erase(target)
		s.kills += 1
		if target.wild:
			s.hunt.kills += 1
			s.hunt.total += 1
		if s.rules.drop:
			s.coins[target.pos] = s.coins.get(target.pos,0) + s.rules.drop
		events.append({"type":"kill", "pos":target.pos,"id":target.id})
		preload("res://core/arms.gd").death(s,target,events)

static func collide(s, foe, events, attacker):
	if not s.rules.collision:
		return
	# Capture both values before applying either hit, including lethal trades.
	var to_player = s.rules.enemy_ram
	var to_monster = s.rules.ram
	events.append({"type":"collision","wild":foe.wild,"attacker":attacker.id,
		"dir":(foe.pos-s.player.pos) if attacker.id==0 else (s.player.pos-foe.pos)})
	hit(s, s.player, to_player, events, "collision")
	hit(s, foe, to_monster, events, "collision")
