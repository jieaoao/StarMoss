extends RefCounted

const World = preload("res://core/world.gd")
var generation_ms = 0.0
var legacy = true

func campaign(map_seed=0,rules=null):
	if not World.load_zone(self,World.Config.read_config(),World.spec(map_seed if map_seed else World.Dice.fresh()),false,false,rules):
		push_warning("地图生成失败，已保留原场地。请检查 balance.cfg 的 world 段。")
		return false
	legacy = false
	return true

const Hunt = preload("res://core/hunt.gd")
const Spawn = preload("res://core/spawning.gd")
const Edges = preload("res://core/edges.gd")
const Clock = preload("res://core/clock.gd")
const History = preload("res://core/history.gd")
const Anchor = preload("res://core/anchor.gd")
const Deep = preload("res://core/deep.gd")
const Insight = preload("res://core/insight.gd")
const Damage = preload("res://core/damage.gd")
const Pursuit = preload("res://core/pursuit.gd")
const Forward = preload("res://core/forward.gd")
const Growth = preload("res://core/growth.gd")
const DIRS = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const Settings = preload("res://core/settings.gd")
const Nav = preload("res://core/navigation.gd")

var occupancy = {}
var paths
var state: Dictionary
var history = History.new()
var clock = Clock.new()
const Arms = preload("res://core/arms.gd")
var weapon = Forward.new()
var events = []

func _init():
	reset()

func reset(rules = null):
	if not legacy:
		campaign(0,rules)
		return
	if rules==null:
		rules = Settings.defaults()
	var rows = FileAccess.get_file_as_string("res://ruins.txt").replace("\r","").strip_edges().split("\n")
	start(rows, rules, Edges.load_board(["res://ruins.walls.txt"],rows[0].length(),rows.size()))

func start(rows, rules, edges = []):
	history.audit = Arms.counters()
	history.clear()
	events.clear()
	state = {
		"rules":rules.duplicate(true), "turn":0, "rng":rules.seed, "map":[], "edges":edges,
		"hunt":Hunt.create(), "anchor":{}, "spawn_left":0, "complete":false,
		"insight":{}, "insight_spent":{},
		"deep":{}, "focus":mini(rules.deep_initial,rules.deep_max),
		"discarded":{"turns":0,"damage":0,"kills":0,"retries":0},
		"peaks":{"normal":Pursuit.Group.counters(),"hunt":Pursuit.Group.counters()},
		"stats":{"pursuing":0,"charging":0,"warning":0,"surrounded":0,"ram_taken":0,"strike_taken":0,"moves":0,"shots":0,"misses":0,"waits":0,"damage":0,"blue":0,"rare":0,"combat":0,"healed":0,"earned":0},
		"board":{},"cap_overrides":{},"past":{"started":0,"completed":0,"total":0},"baseline":{},"records":[],
		"cleared":0,"stages_done":0,"defeated":false,"debugged":false,"contacts":{},
		"growth":Growth.create(rules), "beans":{}, "gold":0, "coins":{}, "arms":Arms.empty(),
		"foes":[], "kills":0, "next_id":1, "invincible":false, "ended":false,
		"player":{"id":0, "pos":Vector2i.ZERO, "hp":rules.health, "dir":Vector2i.UP, "move_dir":Vector2i.UP, "attack_dir":Vector2i.ZERO,
			"energy":mini(rules.initial_energy,rules.max_energy)},
		"log":["WASD 移动回能","方向键攻击 · 空格等待"], "previous_log":[]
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

	state.hunt.highest = state.player.pos.y
	Spawn.reset(state)

func spawn(pos,test=false,dynamic=false):
	var f = Pursuit.create(self,pos,test)
	f.dynamic = dynamic
	Hunt.enlist(state,f)
	state.foes.append(f)
	state.next_id += 1
	if dynamic:
		Arms.reinforce(state,f)
		if state.rules.weapon_version: history.mark(events,{"type":"spawn","pos":pos,"id":f.id})

func walkable(p: Vector2i) -> bool:
	return p.y >= 0 and p.y < state.map.size() and p.x >= 0 and p.x < state.map[p.y].length()

func can_cross(a: Vector2i,b: Vector2i) -> bool:
	return walkable(a) and walkable(b) and Edges.open_between(state.edges,a,b)

func foe_at(pos):
	if not occupancy.is_empty(): return occupancy.get(pos)
	for foe in state.foes:
		if foe.pos == pos:
			return foe
	return null

func can_fire():
	return state.rules.infinite_energy or state.player.energy>=Arms.cost(state)

func can_act(dir: Vector2i,kind="move") -> bool:
	if state.ended or state.player.hp<=0:
		return false
	match kind:
		"wait": return dir==Vector2i.ZERO
		"attack": return dir in DIRS and can_fire()
		"move": return dir in DIRS and can_cross(state.player.pos,state.player.pos+dir)
	return false

func act(dir: Vector2i,kind="move",confirmed=false) -> bool:
	return clock.submit(self,kind,dir,confirmed)

func attack(dir: Vector2i) -> bool:
	return act(dir,"attack")

func wait_turn() -> bool:
	return act(Vector2i.ZERO,"wait")

func resolve(dir: Vector2i,kind):
	var previous_round = state.hunt.started
	events.clear()
	state.turn += 1
	var hero = state.player
	var origin = hero.pos
	var previous_energy = hero.energy
	var kills_before = state.kills
	var wild_before = state.hunt.total
	var damage_before = state.stats.damage
	var contacted = -1
	match kind:
		"move":
			var dest = origin + dir
			var foe = foe_at(dest)
			if foe:
				contacted = foe.id
				Damage.collide(state,foe,events,hero)
			if hero.hp>0 and not foe_at(dest):
				state.stats.moves += 1
				hero.pos = dest
				if state.rules.weapon_version: history.mark(events,{"type":"walk","from":origin,"to":dest})
				hero.dir = dir
				hero.move_dir = dir
				hero.energy = mini(state.rules.max_energy,hero.energy+state.rules.move_gain)
				Growth.collect(state,events)
				if Arms.here(state):
					var w = Arms.here(state)[0]
					var got = Arms.take(state,0,true)
					events.append({"type":"pickup" if got else "full","item":Arms.title(w),"pos":hero.pos,"uid":w.id})
		"attack":
			hero.dir = dir
			hero.attack_dir = dir
			state.stats.shots += 1
			if not state.rules.infinite_energy:
				hero.energy -= Arms.cost(state)
			weapon.fire(self,dir)
		"wait":
			state.stats.waits += 1
	if state.rules.dual:
		state.hunt.prior = state.hunt.heading
		state.hunt.heading = hero.pos-origin
	Hunt.expand(state)
	if state.hunt.phase=="active":
		for e in events:
			if e.type=="collision" and contacted>0 and e.get("wild",false): state.contacts[contacted] = true
	if state.rules.weapon_version: history.mark(events,{"type":"enemy_start"})
	Pursuit.advance(self,contacted,origin)
	if state.rules.weapon_version: history.mark(events,{"type":"enemy_end"})
	Arms.tick(state)
	Pursuit.Group.record(self)
	Growth.settle(state,events)
	Hunt.expand(state)
	if hero.hp>0:
		Spawn.advance(self)
	var prior_gold = state.gold
	if not peaceful():
		Hunt.sample(self,state.kills-kills_before,state.stats.damage-damage_before,state.hunt.total-wild_before)
		Hunt.advance(self,state.kills-kills_before)
	state.stats.earned += state.gold-prior_gold
	check_goal()
	summarize(kind,dir,hero.energy-previous_energy,hero.pos!=origin)
	Insight.expire(state)
	Anchor.after_action(state,previous_round)

func peaceful():
	return not state.board.is_empty() and state.board.kind!="field"

func check_goal():
	if not state.board.is_empty(): return
	var s = state
	if s.complete or s.player.hp<=0:
		return
	if s.rules.hunt_enabled:
		s.complete = s.hunt.completed>=s.rules.hunt_goal
	else:
		s.complete = not s.rules.spawn_enabled and s.foes.is_empty()
	if s.complete:
		events.append({"type":"complete"})

func claim(index: int) -> bool:
	if state.deep: return false
	if not Growth.apply_choice(state,index):
		return false
	Anchor.commit(self)
	return true

func summarize(kind,dir,energy_delta,moved):
	var hits = 0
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
				if event.source!="impact": hits += 1
	state.stats.ram_taken += ram_received
	state.stats.strike_taken += received
	var parts = []
	var facing = ["上","右","下","左"][DIRS.find(dir)] if dir in DIRS else ""
	if kind=="attack":
		if not hits:
			state.stats.misses += 1
		var refund = 0
		for e in events:
			if e.type=="axe_gain": refund = e.amount
		parts.append("向%s攻击  耗能%d" % [facing,refund-energy_delta]+(" 回%d"%refund if refund else ""))
		parts.append("命中%d只  伤害%d" % [hits,dealt] if hits else "空挥")
	elif kind=="wait":
		parts.append("原地等待")
	elif moved:
		parts.append("向%s移动  能量+%d" % [facing,energy_delta])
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
		if event.type=="hunt_prize":
			parts.append("狂猎 +%d 金 +%d 经验"%[event.gold,event.xp])
		elif event.type == "coin":
			parts.append("金币 +%d" % event.amount)
		elif event.type == "heal":
			parts.append("回血 +%d" % event.amount)
		elif event.type == "xp":
			parts.append("经验 +%d" % event.amount)
	state.previous_log = state.log if state.turn>1 else []
	state.log = parts

func rewind() -> bool:
	if state.ended or history.frames.is_empty():
		return false
	var previous = state
	state = history.take()
	Deep.discard(state,previous)
	Arms.reversal(state,previous,history.audit)
	history.trim(state)
	Insight.rollback(state,previous)
	events.clear()
	return true

func finish():
	if state.player.hp == 0:
		state.anchor = {}
		state.insight = {}
		state.deep = {}
		state.ended = true
		history.clear()
		events.clear()

# Hypothetical chase with the hero stationary, using a disposable copy.
func forecast():
	var original = state
	var previous = events
	state = History.snapshot(original)
	if state.rules.dual:
		state.hunt.prior = state.hunt.heading
		state.hunt.heading = Vector2i.ZERO
	events = []
	Pursuit.advance(self, -1, state.player.pos)
	var result = events
	state = original
	events = previous
	return result

func debug_edit(key, delta = 0) -> bool:
	if state.deep: return false
	var previous_round = state.hunt.started
	if state.ended or state.player.hp<=0:
		return false
	if peaceful() and key in ["spawn","begin","meter","boost","prepare","batch"]: return false
	var r = state.rules
	match key:
		"give_weapon":
			if not Arms.enabled(state) or delta<0 or delta>=12: return false
			var w = Arms.make(state,1+floori(delta/4.0),delta%4)
			Arms.scatter(state,state.player.pos,w)
			if state.arms.slots.has({}): Arms.take(state,Arms.here(state).size()-1)
		"focus":
			var n = clampi(state.focus+delta,0,r.deep_max)
			if n==state.focus: return false
			state.focus = n
		"zero","boost","meter","prepare","begin","stop","skip_rest","skip_cool":
			if not Hunt.debug_action(self,key,delta):
				return false
		"batch":
			var rng_before = state.rng
			if Spawn.batch(self)==0:
				state.rng = rng_before
				return false
		"remove_dynamic":
			var kept = state.foes.filter(func(f): return not f.dynamic)
			if kept.size()==state.foes.size():
				return false
			state.foes = kept
		"xp":
			state.debugged = true
			Growth.grant(state,r.debug_xp)
			return true
		"gold":
			state.debugged = true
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
		"energy","fill","empty":
			var energy = clampi(state.player.energy+delta,0,r.max_energy)
			if key!="energy":
				energy = r.max_energy if key=="fill" else 0
			if energy==state.player.energy:
				return false
			state.player.energy = energy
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
				if key=="initial_energy":
					n = mini(n,r.max_energy)
				if n==r[key] or (key=="enemy_min" and n>r.enemy_max) or (key=="enemy_max" and n<r.enemy_min):
					return false
				delta = n-old
				r[key] = n
				if not Settings.valid(r):
					r[key] = old
					return false
			else:
				return false
			if key in ["spawn_cap","wild_cap"]: state.cap_overrides[key] = r[key]
			Hunt.changed(self,key)
			if key=="weapons_enabled":
				state.arms.hand = 0
				Arms.supply(state)
			if key=="deep_max": state.focus = mini(state.focus,r.deep_max)
			state.player.hp = mini(state.player.hp,r.health)
			state.player.energy = mini(state.player.energy,r.max_energy)
			r.initial_energy = mini(r.initial_energy,r.max_energy)
			for f in state.foes:
				match key:
					"dual":
						f.decision = 0
						f.aim = null
						f.target = null
						if f.wild and not f.warning:
							f.slot = false
							f.role = 0
							f.charge = 0
					"tactics":
						if not f.wild and (f.last!=null or f.known!=null or f.role or f.warning or f.cool or f.yielded):
							var exhausted = f.tired
							Pursuit.Tactics.reset(f)
							f.tired = exhausted
							Pursuit.calm(f)
							if f.warning: f.mode = "warning"
					"enemy_health":
						f.hp = clampi(f.hp+delta,1,r.enemy_health)
					"radius":
						f.area = Nav.territory(self,f.home)
						f.goal = null
						if f.mode=="patrol" and not f.area.has(f.pos):
							f.mode = "return"
					"period","patrol_period":
						if not f.wild:
							f.wait = mini(f.wait,r.patrol_period if f.mode=="patrol" else r.period)
					"search_time":
						f.search = mini(f.search,r.search_time)
					"attacks","charging","charge_time","warning_time","enemy_min","enemy_max","enemy_width":
						if (r.dual or r.staged or (r.tactics and not f.wild)) and f.warning: continue
						Pursuit.unlock(f)
						if f.mode=="warning":
							f.mode = "chase" if f.last!=null else "return"
	if state.rules.tactics and key=="tactics":
		for f in state.foes:
			if f.warning and not f.wild: f.slot = true
	if key in ["stop","hunt_goal","spawn_enabled","hunt_enabled","clear","remove_dynamic","spawn"]:
		state.complete = false
		check_goal()
	history.clear()
	events.clear()
	state.previous_log = []
	state.debugged = true
	state.log = ["调试已生效，历史已清空。"]
	Insight.expire(state)
	Anchor.after_action(state,previous_round)
	return true
