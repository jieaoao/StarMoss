extends RefCounted

const Edges = preload("res://core/edges.gd")
const Clock = preload("res://core/clock.gd")
const History = preload("res://core/history.gd")
const Damage = preload("res://core/damage.gd")
const Pursuit = preload("res://core/pursuit.gd")
const Forward = preload("res://core/forward.gd")
const Growth = preload("res://core/growth.gd")
const DIRS = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const Settings = preload("res://core/settings.gd")
const Nav = preload("res://core/navigation.gd")

var state: Dictionary
var history = History.new()
var clock = Clock.new()
var weapon = Forward.new()
var events = []

func _init():
	reset()

func reset(rules = null):
	if rules==null:
		rules = Settings.defaults()
	var rows = FileAccess.get_file_as_string("res://ruins.txt").replace("\r","").strip_edges().split("\n")
	start(rows, rules, Edges.load_board(["res://ruins.walls.txt"],rows[0].length(),rows.size()))

func start(rows, rules, edges = []):
	history.clear()
	events.clear()
	state = {
		"rules":rules.duplicate(true), "turn":0, "rng":rules.seed, "map":[], "edges":edges,
		"growth":Growth.create(rules), "beans":{}, "gold":0, "coins":{},
		"foes":[], "kills":0, "next_id":1, "invincible":false, "ended":false,
		"player":{"id":0, "pos":Vector2i.ZERO, "hp":rules.health, "dir":Vector2i.UP, "cooldown":0},
		"log":["踏入遗迹，寻找追猎兽。"]
	}
	for y in rows.size():
		var row = rows[y]
		state.map.append(row.replace("P",".").replace("E",".").replace("o",".").replace("h",".").replace("v","."))
		for x in row.length():
			if row[x] in ["o","h","v"]:
				state.beans[Vector2i(x,y)] = row[x]
			if row[x] == "P":
				state.player.pos = Vector2i(x,y)
			if row[x] == "E":
				spawn(Vector2i(x,y))

func spawn(pos,test=false):
	state.foes.append(Pursuit.create(self,pos,test))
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
	var origin = hero.pos
	var dest = origin + dir
	var foe = foe_at(dest)
	var contacted = -1
	if foe:
		contacted = foe.id
		Damage.collide(state, foe, events, hero)
	if hero.hp > 0 and not foe_at(dest):
		hero.pos = dest
		hero.dir = dir
		Growth.collect(state,events)
		weapon.on_move(self, dir, origin)
	Pursuit.advance(self, contacted, origin)
	Growth.settle(state,events)
	summarize()

func claim(index: int) -> bool:
	if not Growth.apply_choice(state,index):
		return false
	history.clear()
	events.clear()
	return true

func summarize():
	var dealt = 0
	var received = 0
	var ram_dealt = 0
	var ram_received = 0
	var bumped = false
	var incoming = 0
	var kills = 0
	for event in events:
		if event.type == "kill":
			kills += 1
		elif event.type == "collision":
			if event.attacker == 0:
				bumped = true
			else:
				incoming += 1
		elif event.type == "hit":
			if event.source == "collision":
				if event.id == 0:
					ram_received += event.loss
				else:
					ram_dealt += event.loss
			elif event.id == 0:
				received += event.loss
			else:
				dealt += event.loss
	var parts = []
	if dealt:
		parts.append("普攻%d" % dealt)
	if bumped:
		parts.append("你撞怪")
	if incoming:
		parts.append("怪撞你" if incoming==1 else "%d怪撞你" % incoming)
	if bumped or incoming:
		parts.append("你−%d 怪−%d" % [ram_received,ram_dealt])
	if received:
		parts.append("敌攻−%d" % received)
	if kills:
		parts.append("击杀 %d" % kills)
	for event in events:
		if event.type == "coin":
			parts.append("金币 +%d" % event.amount)
		elif event.type == "heal":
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
	Pursuit.advance(self, -1, state.player.pos)
	var result = events
	state = original
	events = previous
	return result

func debug_edit(key, delta = 0) -> bool:
	if state.ended or state.player.hp<=0:
		return false
	var r = state.rules
	match key:
		"xp":
			Growth.grant(state,r.debug_xp)
			return true
		"gold":
			state.gold += r.debug_gold
			return true
		"spawn":
			var spots = Nav.explore(self,state.player.pos)
			var found = false
			for radius in [3,2,4,1]:
				for p in spots:
					if Nav.distance(p,state.player.pos)==radius and not foe_at(p):
						spawn(p,true)
						found = true
						break
				if found:
					break
			if not found:
				return false
		"clear":
			var kept = state.foes.filter(func(f): return not f.test)
			if kept.size()==state.foes.size():
				return false
			state.foes = kept
		"invincible":
			state.invincible = not state.invincible
		"hp":
			var hp = clampi(state.player.hp+delta,1,r.health)
			if hp==state.player.hp:
				return false
			state.player.hp = hp
		_:
			if key in Settings.FLAGS:
				r[key] = not r[key]
			elif key in Settings.LIMITS:
				var old = r[key]
				var n = Settings.bounded(key,old+delta)
				if n==r[key] or (key=="enemy_min" and n>r.enemy_max) or (key=="enemy_max" and n<r.enemy_min):
					return false
				delta = n-old
				r[key] = n
			else:
				return false
			state.player.hp = mini(state.player.hp,r.health)
			for f in state.foes:
				match key:
					"enemy_health":
						f.hp = clampi(f.hp+delta,1,r.enemy_health)
					"radius":
						f.area = Nav.territory(self,f.home)
						f.goal = null
						if f.mode=="patrol" and not f.area.has(f.pos):
							f.mode = "return"
					"period","patrol_period":
						f.wait = mini(f.wait,r.patrol_period if f.mode=="patrol" else r.period)
					"search_time":
						f.search = mini(f.search,r.search_time)
					"attacks","charging","charge_time","warning_time","enemy_min","enemy_max","enemy_width":
						Pursuit.unlock(f)
						if f.mode=="warning":
							f.mode = "chase" if f.last!=null else "return"
	history.clear()
	events.clear()
	state.log = ["调试已生效，历史已清空。"]
	return true
