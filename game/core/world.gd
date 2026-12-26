extends RefCounted

const Config = preload("res://core/world_config.gd")
const Dice = preload("res://core/random.gd")
const Terrain = preload("res://core/terrain.gd")
const Survey = preload("res://core/survey.gd")
const Population = preload("res://core/population.gd")

static func title(b):
	var prefix = "阶段 %d" % b.stage
	match b.kind:
		"boss": return prefix+" · 首领殿"
		"rest": return prefix+" · 休整庭院"
		"end": return "遗迹探索完成"
	return "%d-%d · %s遗迹" % [b.stage,b.zone,Config.THEMES[b.theme_id-1]]

static func destination(b,rng,kind,options):
	var theme_id = Dice.choose(rng,options)
	return {"kind":kind,"stage":b.stage+int(b.kind=="rest"),"zone":1 if b.kind=="rest" else b.zone+int(kind=="field"),
		"theme_id":theme_id,"seed":Dice.between(rng,1,2147483646)}

static func landmarks(b,rng):
	var c = b.config
	var mid = int(b.w/2.0)
	b.start = Vector2i(mid,b.h-2)
	var kind = "field"
	if b.kind=="boss":
		b.nodes[Vector2i(mid,int(b.h/2.0))] = "首领"
		kind = "end" if b.stage==c.stages else "rest"
	elif b.kind=="rest":
		for i in 5:
			b.nodes[Vector2i(int((i+1)*b.w/6.0),int(b.h/2.0)+i%2)] = ["商店","生命恢复","装备强化","属性重铸","特殊事件"][i]
	elif b.zone>=c.zones:
		kind = "boss"
	var pool = Config.pool(c,b.stage+int(b.kind=="rest")) if kind=="field" else [b.theme_id]
	var count = c.gates if c.gates else (2 if Dice.between(rng,1,100)<=c.double else 1)
	count = mini(count,pool.size()) if b.kind=="field" and kind=="field" else 1
	if pool.size()>count: pool.erase(b.theme_id)
	for i in count:
		var x = mid if b.kind!="field" else int((i+1)*b.w/float(count+1))+Dice.between(rng,-2,2)
		var dest = destination(b,rng,kind,pool)
		b.exits[Vector2i(x,0)] = dest
		pool.erase(dest.theme_id)
	if b.kind!="field": return
	for y in range(b.h-1-c.shop,0,-c.shop):
		b.nodes[Vector2i(Dice.between(rng,2,b.w-3),y)] = "商店"
	var slots = []
	for i in range(2,b.h-3):
		var p = Vector2i(Dice.between(rng,1,b.w-2),i)
		if not b.nodes.has(p): slots.append(p)
	Dice.shuffle(rng,slots)
	for i in mini(c.nodes,slots.size()):
		b.nodes[slots[i]] = ["祭坛","生命恢复","宝箱","神秘事件"][i%4]

static func generate(run,c,spec):
	var start_time = Time.get_ticks_usec()
	var s = run.state
	var errors = []
	var attempt_seed = spec.seed
	for attempt in c.retries+2:
		var fallback = attempt>c.retries
		var rng = {"rng":attempt_seed}
		var b = spec.duplicate(true)
		b.merge({"config":c.duplicate(true),"w":c.w,"h":c.h,"nodes":{},"exits":{},"shortest":[],
			"ends":{},"safety":{},"risks":[],"hot":{},"errors":errors,"fallback":fallback,"actual_seed":attempt_seed})
		if b.kind!="field":
			b.w = c.hall_w
			b.h = c.hall_h
		var options = Config.pool(c,b.stage)
		var drawn = Dice.choose(rng,options)
		if b.theme_id==0:
			b.theme_id = drawn
		landmarks(b,rng)
		var terrain = Terrain.new()
		var size_cfg = c.duplicate()
		size_cfg.w = b.w
		size_cfg.h = b.h
		terrain.build(size_cfg,rng,b.start,b.exits.keys(),fallback or b.kind!="field")
		if b.kind=="boss":
			for x in [2,b.w-3]:
				for y in [2,b.h-3]:
					terrain.wall(Vector2i(x,y),Vector2i.RIGHT,true)
					terrain.wall(Vector2i(x,y),Vector2i.DOWN,true)
		s.map = []
		for y in b.h: s.map.append(".".repeat(b.w))
		s.edges = terrain.edges
		s.player.pos = b.start
		s.beans = {}
		terrain.bridge(run,b.start)
		b.main = terrain.main
		b.rooms = terrain.rooms
		b.rings = terrain.rings
		var error = Survey.inspect_board(run,b)
		var positions = []
		if error=="":
			if b.kind=="field":
				positions = Population.spread(run,b,rng)
			error = Survey.occupants(run,b,positions)
		if error!="":
			errors.append([attempt_seed,error])
			push_warning("地图 %d  %s"%[attempt_seed,error])
			attempt_seed = (attempt_seed%2147483646)+1
			continue
		b.links = preload("res://core/paths.gd").compile(b.adj,b.w)
		s.board = b
		for p in positions: run.spawn(p)
		run.Arms.supply(s)
		run.generation_ms = (Time.get_ticks_usec()-start_time)/1000.0
		return true
	return false

static func tally(s):
	var result = s.stats.duplicate()
	result.merge({"steps":s.turn,"kills":s.kills,"started":s.hunt.started,"completed":s.hunt.completed,"wild":s.hunt.total})
	return result

static func summary(s,audit=[]):
	var local = tally(s)
	for k in s.baseline:
		local[k] -= s.baseline[k]
	local.hunt_phases = s.hunt.metrics.duplicate(true)
	local.discarded = s.discarded.duplicate()
	local.weapons = s.arms.stats.duplicate(true)
	local.withdrawn = audit.duplicate(true)
	local.peaks = s.peaks.duplicate(true)
	local.merge({"name":title(s.board),"hp":s.player.hp,"energy":s.player.energy,"level":s.growth.level,
		"short":s.board.shortest.size()-1,"seed":s.board.seed,"debug":s.debugged})
	if s.board.exits.has(s.player.pos):
		local.short = s.board.dist[s.player.pos]
	return local

static func load_zone(run,c,spec,keep,advance=false,rules=null,caps=null):
	if c.is_empty(): return false
	var prev = run.state
	var history = run.history
	var events = run.events
	run.history = run.History.new()
	run.events = []
	if rules==null: rules = prev.rules if keep else run.Settings.defaults()
	run.start(["P"],rules)
	var s = run.state
	s.cap_overrides = (prev.cap_overrides if keep else {}).duplicate() if caps==null else caps.duplicate()
	if keep:
		s.focus = mini(prev.focus,s.rules.deep_max)
		for key in ["slots","hand","serial"]: s.arms[key] = prev.arms[key]
		for key in ["growth","turn","stats","gold","invincible","kills","rng","records","cleared","stages_done","debugged","next_id"]:
			s[key] = prev[key]
		for k in ["hp","energy"]: s.player[k] = prev.player[k]
		for k in ["started","completed","total"]:
			s.past[k] = prev.past[k]+prev.hunt[k]
	if not generate(run,c,spec):
		run.state = prev
		run.history = history
		run.events = events
		return false
	if advance:
		prev.deep = {}
		# Generation succeeded. The old and new zone share growth and cumulative stats.
		if prev.rules.staged and prev.hunt.phase=="active":
			run.Hunt.pay(prev,true)
			prev.stats.earned += prev.hunt.bonus
			s.gold = prev.gold
			s.log = ["提前撤离 · +%d 金 +%d 经验"%[prev.hunt.bonus,prev.hunt.bonus_xp]]
			var q = prev.hunt.receipt
			if not q.is_empty():
				s.log = ["提前撤离 · 狂猎结算","经验  原 %d  扣 %d  实得 %d"%[q.xp+q.xp_cut,q.xp_cut,q.xp],
					"金币  原 %d  扣 %d  实得 %d"%[q.gold+q.gold_cut,q.gold_cut,q.gold]]
		s.records = prev.records.duplicate()
		s.records.append(summary(prev,history.audit))
		s.cleared += int(prev.board.kind=="field")
		s.stages_done += int(prev.board.kind=="boss")
	s.hunt.highest = s.player.pos.y
	s.baseline = tally(s)
	run.Spawn.reset(s)
	return true

static func travel(run):
	var s = run.state
	if s.board.is_empty() or s.player.hp<=0 or s.ended or not s.board.exits.has(s.player.pos): return false
	if s.board.kind=="boss" and not s.defeated: return false
	var dest = s.board.exits[s.player.pos]
	if dest.kind=="end":
		s.anchor = {}
		s.insight = {}
		s.deep = {}
		s.records = s.records.duplicate()
		s.records.append(summary(s,run.history.audit))
		s.stages_done += 1
		s.complete = true
		s.ended = true
		run.history.clear()
		run.events.clear()
		return true
	return load_zone(run,s.board.config,dest,true,true)

static func spec(map_seed,stage=1,zone=1,theme_id=0,kind="field"):
	return {"seed":clampi(map_seed,1,2147483646),"stage":stage,"zone":zone,"theme_id":theme_id,"kind":kind}
