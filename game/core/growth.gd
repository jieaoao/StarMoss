extends RefCounted

const Dice = preload("res://core/random.gd")
const ATTRS = ["power","length","ram","health","pierce"]

static func create(rules):
	# Separate reward rolls from pursuit, both captured by the same snapshot.
	return {"level":1, "xp":0, "needed":rules.first_xp, "pending":[],
		"rolls":{"rng":rules.seed}, "taken":{"power":0,"length":0,"pierce":0,"ram":0,"health":0}}

static func grant(s, amount):
	var g = s.growth
	g.xp += amount
	while g.xp >= g.needed:
		g.xp -= g.needed
		g.level += 1
		g.needed += s.rules.xp_step
		var pool = ATTRS.duplicate()
		var offer = []
		for i in 3:
			var choice = Dice.choose(g.rolls, pool)
			pool.erase(choice)
			offer.append(choice)
		g.pending.append(offer)

static func collect(s, events):
	var pos = s.player.pos
	if s.coins.has(pos):
		s.stats.earned += s.coins[pos]
		s.gold += s.coins[pos]
		events.append({"type":"coin","amount":s.coins[pos]})
		s.coins.erase(pos)
	var item = s.beans.get(pos)
	if item == "h":
		var amount = mini(s.rules.heal, s.rules.health - s.player.hp)
		if amount <= 0:
			return
		s.stats.healed += amount
		s.player.hp += amount
		events.append({"type":"heal","amount":amount})
	elif item in ["o","v"]:
		s.stats["rare" if item=="v" else "blue"] += s.rules.rare_xp if item=="v" else s.rules.bean_xp
		events.append({"type":"bean","xp":s.rules.rare_xp if item=="v" else s.rules.bean_xp})
	else:
		return
	s.beans.erase(pos)

static func settle(s, events):
	var amount = 0
	for event in events:
		match event.type:
			"bean":
				amount += event.xp
			"kill":
				amount += s.rules.kill_xp
				s.stats.combat += s.rules.kill_xp
	if amount:
		var before = s.growth.level
		grant(s, amount)
		events.append({"type":"xp","amount":amount,"levels":s.growth.level-before})

static func apply_choice(s, index: int) -> bool:
	var g = s.growth
	if s.ended or s.player.hp <= 0 or g.pending.is_empty() or index < 0 or index >= 3:
		return false
	var key = g.pending.pop_front()[index]
	var amount = s.rules["bonus_"+key]
	s.rules[key] += amount
	g.taken[key] += 1
	if key == "health":
		s.player.hp += amount
	return true
