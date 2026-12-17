extends RefCounted

static func hit(s, target, amount, events):
	var loss = 0.0 if target.id == 0 and s.invincible else minf(amount, target.hp)
	target.hp = snappedf(target.hp-loss,0.0001)
	events.append({"type":"hit", "pos":target.pos, "loss":loss, "id":target.id})
	if target.id != 0 and target.hp == 0:
		s.foes.erase(target)
		s.kills += 1
		if target.hunter:
			s.regions[target.home].hunter = "dead"
		events.append({"type":"kill", "pos":target.pos, "hunter":target.hunter})

static func collide(s, foe, events):
	# Capture both values before applying either hit, including lethal trades.
	var to_player = foe.ram
	var to_monster = s.rules.ram
	hit(s, s.player, to_player, events)
	hit(s, foe, to_monster, events)
