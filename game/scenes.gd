extends RefCounted

const Run = preload("res://core/run.gd")
const Profiles = preload("res://core/profiles.gd")
const BUILTIN = "res://scenarios/923.stm"
const DIR = "user://scenes/"
const VERSION = "0.6.7"
const CORE_66 = "b179cb35b3c4952e5b4fa1cd4c35d974dab08cfb252d82c327556074b129e858"
const CORE_652 = "baa2b11987f58983513f2f23f47f6abaa5430f82f4d2637b8a948571c20bd8a3"
const CORE_651 = "123efb108aec47481888fd7bbce7b4471d4ce8e78961496f8d2475c135472266"
const CORE_65 = "b98a5cb15070d7e6e22016ff3450e247ceece7909be957df5b291a4aceb5f225"
const OLD_CORE = "2ef235216e49997663369934f4d446b36257b13b538940f0d329fef4f43711b7"
const FORMAT = 1
const STATIC = ["board","map","edges"]
const MARKS = {0:"初始状态",76:"狂猎前夕",81:"狂猎开始",83:"命运分歧",88:"出口危机",93:"初步包围",94:"四面楚歌",99:"绝境",101:"狂猎余波"}

static func fingerprint():
	var files = DirAccess.get_files_at("res://core")
	files.sort()
	var hashes = ""
	for f in files:
		if f.ends_with(".gd"):
			hashes += f+FileAccess.get_file_as_string("res://core/"+f).replace("\r","").sha256_text()
	return hashes.sha256_text()

static func create(s,title,note):
	return {"format":FORMAT,"version":VERSION,"core":fingerprint(),"title":title,"note":note,
		"initial":Run.History.snapshot(s),"nodes":{},"route":"","claims":{}}

static func mark(book,s,title):
	var frame = Run.History.snapshot(s)
	frame.insight = {}
	for k in STATIC:
		if not is_same(s[k],book.initial[k]): frame[k] = s[k]
		else: frame.erase(k)
	book.nodes[s.turn] = {"label":title,"state":frame}

static func save_as(path,book):
	if FileAccess.file_exists(path): return false
	var file = FileAccess.open_compressed(path+".part",FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	if not file: return false
	file.store_var(book,false)
	file.close()
	if read(path+".part").is_empty() or FileAccess.file_exists(path): return false
	return DirAccess.rename_absolute(path+".part",path)==OK

static func read(path):
	if not FileAccess.file_exists(path): return {}
	var file = FileAccess.open_compressed(path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if not file: return {}
	var book = file.get_var(false)
	if not book is Dictionary or book.get("format")!=FORMAT: return {}
	for key in ["title","note","version","route","core"]:
		if not book.get(key) is String: return {}
	if not book.get("claims") is Dictionary: return {}
	if not book.get("nodes") is Dictionary or not book.get("initial") is Dictionary: return {}
	if not book.initial.has_all(["board","edges","map","player","rules","turn","foes","growth","hunt","rng"]): return {}
	if book.initial.board.is_empty() or not book.nodes.has(book.initial.turn): return {}
	for n in book.nodes:
		if not n is int or not book.nodes[n] is Dictionary or not book.nodes[n].get("label") is String or not book.nodes[n].get("state") is Dictionary or book.nodes[n].state.get("turn")!=n: return {}
	return book

static func restore(book,n):
	if not book.nodes.has(n): return null
	var run = Run.new()
	run.legacy = false
	var state = book.nodes[n].state.duplicate(true)
	for k in STATIC:
		if not state.has(k): state[k] = book.initial[k]
	state.insight = {}
	if not state.has("arms"):
		state.arms = Run.Arms.empty()
		for k in Run.Settings.ARMS: state.rules[k] = run.state.rules[k]
		state.rules.weapon_version = false
		state.rules.weapons_enabled = false
		if state.get("anchor"): state.anchor.arms = Run.Arms.empty()
	if not state.rules.has("time_v2"):
		for k in Run.Settings.TIME: state.rules[k] = run.state.rules[k]
		state.rules.time_v2 = false
		state.focus = run.state.focus
		state.discarded = run.state.discarded.duplicate()
	# Scene nodes never contain the history needed to rewind a live trial.
	state.deep = {}
	if not state.has("insight_spent"): state.insight_spent = {}
	if not state.rules.has("insight_enabled"):
		state.rules.insight_enabled = false
		state.rules.insight_turns = run.state.rules.insight_turns
	if not state.rules.has("anchor_enabled"):
		for k in Run.Settings.ANCHOR: state.rules[k] = run.state.rules[k]
		state.rules.anchor_enabled = false
		state.anchor = {}
		state.hunt.merge(Run.Hunt.create())
	# A takeover cannot return to an action before its own starting point.
	if not state.has("anchor") or not state.anchor is Dictionary or state.anchor.get("turn",-1)!=n:
		state.anchor = {}
	if not state.rules.has("staged"):
		if book.core!=OLD_CORE and book.version not in ["0.6.5","0.6.5.1","0.6.5.2","0.6.6",VERSION]: return null
		for k in Run.Settings.NEW: state.rules[k] = run.state.rules[k]
		state.rules.staged = false
		state.rules.dual = false
		state.hunt.merge(Run.Hunt.create())
		for f in state.foes:
			f.merge({"decision":0,"aim":null,"tired":false})
	for key in run.state:
		if not state.has(key) or typeof(state[key])!=typeof(run.state[key]): return null
		if key in ["rules","player","hunt","growth","stats","peaks","past"] and not state[key].has_all(run.state[key].keys()): return null
	if not state.board.has_all(["w","h","start","config","adj","exits","links","theme_id","stage","zone","seed","kind","nodes"]): return null
	if not run.World.Survey.valid_edges(state,state.board.w,state.board.h): return null
	var keys = run.Pursuit.create(run,run.state.player.pos,false).keys()
	for f in state.foes:
		if not f is Dictionary or not f.has_all(keys): return null
	run.state = state
	return run

# Map, spawn positions and RNG stay fixed even if the selected preset uses another seed.
static func migrate(run):
	var s = run.state
	var h = s.hunt
	if not s.rules.staged: return
	if h.phase=="prep":
		h.phase = "normal"
		h.value = maxi(0,s.rules.hunt_max-1)
		h.left = 0
	elif h.phase=="active":
		var elapsed = maxi(0,s.rules.hunt_duration-h.left)
		var i = 0
		while i<2 and elapsed>=s.rules[run.Hunt.Orders.KEYS[i]+"_time"]:
			elapsed -= s.rules[run.Hunt.Orders.KEYS[i]+"_time"]
			i += 1
		run.Hunt.stage_start(run,i)
		h.left = maxi(1,h.left-elapsed)
	elif h.phase in ["rest","cool"]:
		run.Hunt.stage_start(run,0)
	if h.phase=="normal": h.value = mini(h.value,s.rules.hunt_max-1)

static func configure(run,p):
	var s = run.state
	var r = p.rules.duplicate()
	r.seed = s.rules.seed
	var b = s.board
	var c = p.world
	var ratio = float(b.w*b.h)/c.base*c.density/100.0 if c.auto_count else 1.0
	for key in ["spawn_cap","wild_cap"]:
		var base = c.normal if key=="spawn_cap" else c.wild
		r[key] = clampi(p.caps.get(key,roundi(base*ratio)),1,b.w*b.h-1-b.nodes.size()-b.exits.size())
	s.cap_overrides = p.caps.duplicate()
	var old = s.rules
	if old.time_v2!=r.time_v2:
		s.anchor = {}
		s.focus = mini(r.deep_initial,r.deep_max)
	s.focus = mini(s.focus,r.deep_max)
	s.rules = r
	Run.Arms.supply(s)
	s.invincible = p.invincible
	for key in s.growth.taken:
		r[key] = run.Settings.bounded(key,r[key]+s.growth.taken[key]*r["bonus_"+key])
	s.player.hp = clampi(s.player.hp+r.health-old.health,1,r.health)
	s.player.energy = mini(r.initial_energy if s.turn==0 else s.player.energy,r.max_energy)
	for f in s.foes:
		f.hp = clampi(f.hp+r.enemy_health-old.enemy_health,1,r.enemy_health)
		if s.turn==0 and f.mode=="patrol" and r.patrol_period!=old.patrol_period:
			f.wait = 1+(f.id-1)%r.patrol_period
		if r.radius!=old.radius: f.area = run.Nav.territory(run,f.home)
	if r.staged and not old.staged: migrate(run)
	if r.hunt_enabled!=old.hunt_enabled: run.Hunt.changed(run,"hunt_enabled")
	if s.turn==0:
		s.growth.needed = r.first_xp
		run.Spawn.reset(s)

static func act(run,key):
	if key==".": return run.wait_turn()
	var i = "URDL".find(key.to_upper())
	if i<0: return false
	return run.act(run.DIRS[i],"move" if key==key.to_upper() else "attack")
