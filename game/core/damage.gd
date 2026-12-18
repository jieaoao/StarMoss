extends RefCounted

static func hit(s, target, amount, events):
	var loss: int = 0 if target.id == 0 and s.invincible else mini(amount, target.hp)
	target.hp -= loss
	events.append({"type":"hit", "pos":target.pos, "loss":loss, "id":target.id})
	if target.id != 0 and target.hp == 0:
		s.foes.erase(target)
		s.kills += 1
		if s.rules.drop:
			s.coins[target.pos] = s.coins.get(target.pos,0) + s.rules.drop
		events.append({"type":"kill", "pos":target.pos})

static func collide(s, foe, events):
	if not s.rules.collision:
		return
	# Capture both values before applying either hit, including lethal trades.
	var to_player = s.rules.enemy_ram
	var to_monster = s.rules.ram
	hit(s, s.player, to_player, events)
	hit(s, foe, to_monster, events)
