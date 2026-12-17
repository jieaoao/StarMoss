extends RefCounted

const Edges = preload("res://core/edges.gd")
const Clock = preload("res://core/clock.gd")
const History = preload("res://core/history.gd")
const Damage = preload("res://core/damage.gd")
const Pursuit = preload("res://core/pursuit.gd")
const Forward = preload("res://core/forward.gd")
const Growth = preload("res://core/growth.gd")
const Regions = preload("res://core/regions.gd")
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
	var status = config.load(Regions.shared_file("balance.cfg"))
	if status != OK:
		push_error("Cannot load balance.cfg")
		return
	var rules = {}
	for key in BOUNDS:
		var bounds = BOUNDS[key]
		rules[key] = clampi(int(config.get_value("combat", key, bounds[0])), bounds[0], bounds[1])
	rules.width |= 1
	Growth.load_rules(config,rules)
	Regions.load_rules(rules)
	var paths = []
	for i in range(Regions.COUNT,0,-1):
		paths.append(Regions.shared_file("zone%d.walls.txt"%i))
	start(Regions.rows(), rules, Edges.load_board(paths,21,Regions.HEIGHT))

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
	Regions.create(state)
	for y in rows.size():
		var row = rows[y]
		state.map.append(row.replace("P",".").replace("E",".").replace("o",".").replace("h",".").replace("G",".").replace("F","."))
		for x in row.length():
			if row[x] in ["o","h","G"]:
				state.beans[Vector2i(x,y)] = row[x]
			if row[x] == "P":
				state.player.pos = Vector2i(x,y)
			if row[x] == "E":
				var pos = Vector2i(x,y)
				state.regions[Regions.zone(pos)].spawns.append(pos)
			if row[x] == "F":
				state.goal = Vector2i(x,y)
	Regions.enter(self,0)

func spawn(pos, hunter=false):
	var r = state.rules
	var home = Regions.zone(pos)
	var region = state.regions[home]
	var hp = region.hp*r.hunter_health_factor if hunter else r.enemy_health*r.scaling_hp[state.highest]
	var ram = region.ram*r.hunter_damage_factor if hunter else r.enemy_ram*r.scaling_damage[state.highest]
	var period = r.hunter_period if hunter else r.period
	state.foes.append({"id":state.next_id,"pos":pos,"hp":hp,"max_hp":hp,"ram":ram,
		"wait":period,"period":period,"home":home,"hunter":hunter})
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
	return not state.ended and not state.won and state.player.hp > 0 and dir in DIRS and can_cross(state.player.pos,state.player.pos + dir)

func act(dir: Vector2i) -> bool:
	return clock.submit(self, dir)

func resolve(dir: Vector2i):
	events.clear()
	state.turn += 1
	var origin = state.current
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
		if Regions.zone(dest)!=origin:
			Regions.enter(self,Regions.zone(dest))
		Growth.collect(state,events)
		weapon.on_move(self, dir)
	if state.current==origin:
		Pursuit.advance(self, contacted)
	Regions.advance(self,origin)
	Regions.expose(self)
	Growth.settle(state,events)
	summarize(contacted != -1)

func claim(index: int) -> bool:
	if state.won or not Growth.apply_choice(state,index):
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
		parts.append("伤害 "+str(snappedf(dealt,0.01)))
	if received:
		parts.append("受伤 "+str(snappedf(received,0.01)))
	if kills:
		parts.append("击杀 %d" % kills)
	for event in events:
		if event.type == "heal":
			parts.append("回血 +"+str(snappedf(event.amount,0.01)))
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
	if state.ended or state.won or state.player.hp <= 0:
		return false
	if key == "xp":
		Growth.grant(state,state.rules.debug_xp)
		return true
	if key == "spawn":
		var found = false
		for radius in [3,2,4,1]:
			for dir in DIRS:
				var pos = state.player.pos + radius * dir
				if walkable(pos) and Regions.zone(pos)==state.current and not foe_at(pos):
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
			value = clampf(state.player.hp + delta, minf(state.player.hp,bounds[0]), upper)
			if value == state.player.hp:
				return false
			state.player.hp = value
			state.rules.health = maxi(ceili(value), state.rules.health)
		else:
			if value == state.rules[key]:
				return false
			state.rules[key] = value
	elif not Regions.debug(self,key,delta):
		return false
	history.clear()
	events.clear()
	state.log = ["调试已生效，历史已清空。"]
	return true
