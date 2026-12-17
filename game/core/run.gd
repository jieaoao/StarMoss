extends RefCounted

const Edges = preload("res://core/edges.gd")
const Clock = preload("res://core/clock.gd")
const History = preload("res://core/history.gd")
const Damage = preload("res://core/damage.gd")
const Pursuit = preload("res://core/pursuit.gd")
const Forward = preload("res://core/forward.gd")
const Growth = preload("res://core/growth.gd")
const DIRS = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const BOUNDS = {
	"health":[1,99], "power":[1,99], "reach":[1,30], "width":[1,9],
	"interval":[1,20], "pierce":[0,30], "ram":[1,99], "enemy_health":[1,99],
	"enemy_ram":[1,99], "period":[1,20], "capacity":[0,100], "seed":[1,2147483646]
}

var state: Dictionary
var history = History.new()
var clock = Clock.new()
var weapon = Forward.new()
var events = []

func _init():
	reset()

func reset():
	var config = ConfigFile.new()
	var status = config.load("res://balance.cfg")
	if status != OK:
		push_error("Cannot load balance.cfg")
		return
	var rules = {}
	for key in BOUNDS:
		var bounds = BOUNDS[key]
		rules[key] = clampi(int(config.get_value("combat", key, bounds[0])), bounds[0], bounds[1])
	rules.width |= 1
	Growth.load_rules(config,rules)
	var rows = FileAccess.get_file_as_string("res://ruins.txt").replace("\r","").strip_edges().split("\n")
	start(rows, rules, Edges.load_board(["res://ruins.walls.txt"],21,15))

func start(rows, rules, edges = []):
	history.clear()
	events.clear()
	state = {
		"rules":rules.duplicate(true), "turn":0, "rng":rules.seed, "map":[], "edges":edges,
		"growth":Growth.create(rules), "beans":{},
		"foes":[], "kills":0, "next_id":1, "invincible":false, "ended":false,
		"player":{"id":0, "pos":Vector2i.ZERO, "hp":rules.health, "dir":Vector2i.UP, "cooldown":0},
		"log":["踏入遗迹，寻找追猎兽。"]
	}
	for y in rows.size():
		var row = rows[y]
		state.map.append(row.replace("P",".").replace("E",".").replace("o",".").replace("h","."))
		for x in row.length():
			if row[x] in ["o","h"]:
				state.beans[Vector2i(x,y)] = row[x]
			if row[x] == "P":
				state.player.pos = Vector2i(x,y)
			if row[x] == "E":
				spawn(Vector2i(x,y))

func spawn(pos):
	state.foes.append({"id":state.next_id, "pos":pos, "hp":state.rules.enemy_health, "wait":state.rules.period})
	state.next_id += 1

func walkable(p: Vector2i) -> bool:
	return p.y >= 0 and p.y < state.map.size() and p.x >= 0 and p.x < state.map[p.y].length()

func can_cross(a: Vector2i,b: Vector2i) -> bool:
	return walkable(a) and walkable(b) and Edges.open_between(state.edges,a,b)

func foe_at(pos):
	for foe in state.foes:
		if foe.pos == pos:
			return foe
	return null

func can_act(dir: Vector2i) -> bool:
	return not state.ended and state.player.hp > 0 and dir in DIRS and can_cross(state.player.pos,state.player.pos + dir)

func act(dir: Vector2i) -> bool:
	return clock.submit(self, dir)

func resolve(dir: Vector2i):
	events.clear()
	state.turn += 1
	var hero = state.player
	var dest = hero.pos + dir
	var foe = foe_at(dest)
	var contacted = -1
	if foe:
		contacted = foe.id
		Damage.collide(state, foe, events)
	if hero.hp > 0 and not foe_at(dest):
		hero.pos = dest
		hero.dir = dir
		Growth.collect(state,events)
		weapon.on_move(self, dir)
	Pursuit.advance(self, contacted)
	Growth.settle(state,events)
	summarize(contacted != -1)

func claim(index: int) -> bool:
	if not Growth.apply_choice(state,index):
		return false
	history.clear()
	events.clear()
	return true

func summarize(bumped):
	var dealt = 0
	var received = 0
	var kills = 0
	for event in events:
		if event.type == "kill":
			kills += 1
		elif event.type == "hit":
			if event.id == 0:
				received += event.loss
			else:
				dealt += event.loss
	var parts = []
	if bumped:
		parts.append("撞击")
	if dealt:
		parts.append("伤害 %d" % dealt)
	if received:
		parts.append("受伤 %d" % received)
	if kills:
		parts.append("击杀 %d" % kills)
	for event in events:
		if event.type == "heal":
			parts.append("回血 +%d" % event.amount)
		elif event.type == "xp":
			parts.append("经验 +%d" % event.amount)
	if parts.is_empty():
		parts.append(["向上","向右","向下","向左"][DIRS.find(state.player.dir)] + "移动")
	state.log.push_front("%03d   %s" % [state.turn, "  ".join(parts)])
	state.log.resize(mini(3,state.log.size()))

func rewind() -> bool:
	if state.ended or history.frames.is_empty():
		return false
	state = history.take()
	events.clear()
	return true

func finish():
	if state.player.hp == 0:
		state.ended = true
		history.clear()
		events.clear()

# Hypothetical chase with the hero stationary, using a disposable copy.
func forecast():
	var original = state
	var previous = events
	state = original.duplicate(true)
	events = []
	Pursuit.advance(self, -1)
	var result = events
	state = original
	events = previous
	return result

func debug_edit(key, delta = 0) -> bool:
	if state.ended or state.player.hp <= 0:
		return false
	if key == "xp":
		Growth.grant(state,state.rules.debug_xp)
		return true
	if key == "spawn":
		var found = false
		for radius in [3,2,4,1]:
			for dir in DIRS:
				var pos = state.player.pos + radius * dir
				if walkable(pos) and not foe_at(pos):
					spawn(pos)
					found = true
					break
			if found:
				break
		if not found:
			return false
	elif key == "invincible":
		state.invincible = not state.invincible
	elif key in ["health","power","reach","capacity"]:
		var bounds = BOUNDS[key]
		var upper = maxi(state.rules[key],bounds[1])
		var value = clampi(state.rules[key] + delta, bounds[0], upper)
		if key == "health":
			value = clampi(state.player.hp + delta, bounds[0], upper)
			if value == state.player.hp:
				return false
			state.player.hp = value
			state.rules.health = maxi(value, state.rules.health)
		else:
			if value == state.rules[key]:
				return false
			state.rules[key] = value
	else:
		return false
	history.clear()
	events.clear()
	state.log = ["调试已生效，历史已清空。"]
	return true
