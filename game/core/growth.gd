extends RefCounted

const Dice = preload("res://core/random.gd")
const ATTRS = ["power", "reach", "ram", "health"]
const DEFAULTS = {
	"bean_xp":1, "kill_xp":3, "heal":2, "first_xp":5, "xp_step":2,
	"bonus_power":1, "bonus_reach":1, "bonus_ram":1, "bonus_health":2, "debug_xp":20
}

static func load_rules(config, rules):
	for key in DEFAULTS:
		rules[key] = clampi(int(config.get_value("growth",key,DEFAULTS[key])),0 if key=="xp_step" else 1,999)

static func create(rules):
	# Separate reward rolls from pursuit, both captured by the same snapshot.
	return {"level":1, "xp":0, "needed":rules.first_xp, "pending":[],
		"rolls":{"rng":rules.seed}, "taken":{"power":0,"reach":0,"ram":0,"health":0}}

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
	var item = s.beans.get(pos)
	if item == "h":
		var amount = mini(s.rules.heal, s.rules.health - s.player.hp)
		if amount <= 0:
			return
		s.player.hp += amount
		events.append({"type":"heal","amount":amount})
	elif item == "o":
		events.append({"type":"bean"})
	else:
		return
	s.beans.erase(pos)

static func settle(s, events):
	var amount = 0
	for event in events:
		match event.type:
			"bean":
				amount += s.rules.bean_xp
			"kill":
				amount += s.rules.kill_xp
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
