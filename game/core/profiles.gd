extends RefCounted

const Settings = preload("res://core/settings.gd")
const World = preload("res://core/world.gd")
const Config = World.Config
const FIRST = 4
const V66 = -7
const V652 = -6
const V651 = -5
const V65 = -4
const V641 = -3
const PREVIOUS = -2
const CLASSIC = -1
const PAGE = 12
const PLANS = ["A 原始对照","B 降低密度","C 行为优化","D 综合优化"]
var folder = "user://presets_062"
var legacy_path = Settings.PROFILE

static func defaults(fixed=false):
	return {"rules":Settings.defaults(),"invincible":false,"world":Config.read_config(),
		"start":World.spec(1),"fixed":fixed,"locked":false,"caps":{},
		"layers":{"warning":true,"charge":true},"atlas":{},"ranges":false,"intents":false}

static func comparison(index,modern=false):
	var p = defaults()
	var cfg = ConfigFile.new()
	cfg.load("res://balance.cfg")
	for k in cfg.get_section_keys("close_combat"): p.rules[k] = cfg.get_value("close_combat",k)
	for k in cfg.get_section_keys("close_map"): p.world[k] = cfg.get_value("close_map",k)
	if not modern:
		p.rules.aggro_max = 3
		p.rules.tactics = false
	p.world.density = 80 if index%2 else 100
	p.rules.aggro_limit = index>=2
	p.rules.attack_limit = index>=2
	return p

func highest():
	var n = FIRST-1
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else []:
		if file.begins_with("slot_") and file.trim_suffix(".bak").ends_with(".cfg"):
			n = maxi(n,int(file.get_slice(".",0).trim_prefix("slot_")))
	return n

# Live rules include upgrades. Only the manually tuned part belongs to a new run.
static func base_rules(s):
	var r = s.rules.duplicate()
	for k in s.growth.taken:
		r[k] = Settings.bounded(k,r[k]-s.growth.taken[k]*r["bonus_"+k])
	return r

static func launch(run,p):
	if not valid(p): return false
	if p.fixed:
		run.legacy = true
		run.reset(p.rules)
	else:
		var spec = p.start.duplicate()
		if not p.locked: spec.seed = World.Dice.fresh()
		if not World.load_zone(run,p.world,spec,false,false,p.rules,p.caps): return false
		run.legacy = false
	run.state.invincible = p.invincible
	return true

static func valid(p):
	if not p is Dictionary: return false
	for k in ["rules","world","start","caps","layers","atlas"]:
		if not p.get(k) is Dictionary: return false
	for k in ["fixed","invincible","locked","ranges","intents"]:
		if not p.get(k) is bool: return false
	for k in Settings.LIMITS:
		var v = p.rules.get(k)
		if not v is int or v!=Settings.bounded(k,v): return false
	for k in Settings.FLAGS:
		if not p.rules.get(k) is bool: return false
	for k in ["bean_xp","rare_xp","kill_xp","heal","drop","first_xp","xp_step","debug_xp","debug_gold","bonus_health","bonus_power","bonus_length","bonus_ram","bonus_pierce"]:
		var v = p.rules.get(k)
		if not v is int or v<0 or v>999 or (k=="first_xp" and v==0): return false
	if not Settings.valid(p.rules) or p.rules.initial_energy>p.rules.max_energy: return false
	for k in Config.BOUNDS:
		var v = p.world.get(k)
		if not v is int or v<Config.BOUNDS[k][0] or v>Config.BOUNDS[k][1]: return false
	for k in ["blue","rare","heart","risk"]:
		if p.world[k]>p.world[k+"_max"]: return false
	if not p.world.get("pools") is Array: return false
	for k in p.caps:
		if k not in ["spawn_cap","wild_cap"] or not p.caps[k] is int or p.caps[k]<1 or p.caps[k]>1500: return false
	for group in [p.layers,p.atlas]:
		for flag in group.values():
			if not flag is bool: return false
	var a = p.start
	for k in ["stage","zone","seed","theme_id"]:
		if not a.get(k) is int: return false
	return a.get("kind")=="field" and a.stage>=1 and a.stage<=p.world.stages and a.zone>=1 and a.zone<=p.world.zones and a.theme_id>=0 and a.theme_id<=6 and a.seed>=1 and a.seed<=2147483646

func path(slot):
	return folder+"/slot_%02d.cfg"%slot

func read_file(file):
	if not FileAccess.file_exists(file): return {}
	var cfg = ConfigFile.new()
	if cfg.load(file)!=OK: return {}
	var data = cfg.get_value("preset","data",{})
	if data is Dictionary and data.get("rules") is Dictionary and (not data.rules.has("tactics") or not data.rules.has("aggro_limit")):
		var base = Settings.defaults()
		for key in Settings.GROUP+Settings.TACTICS:
			if not data.rules.has(key): data.rules[key] = base[key]
	if data is Dictionary and data.get("rules") is Dictionary and not data.rules.has("staged"):
		var defaults_now = Settings.defaults()
		for k in Settings.NEW:
			if not data.rules.has(k): data.rules[k] = defaults_now[k]
	if data is Dictionary and data.get("rules") is Dictionary and not data.rules.has_all(Settings.ANCHOR+Settings.INSIGHT+Settings.TIME):
		var base = Settings.defaults()
		for k in Settings.ANCHOR+Settings.INSIGHT+Settings.TIME:
			if not data.rules.has(k): data.rules[k] = base[k]
	if data is Dictionary and data.get("rules") is Dictionary and not data.rules.has_all(Settings.ARMS):
		var base = Settings.defaults()
		for k in Settings.ARMS:
			if not data.rules.has(k):
				data.rules[k] = false if k in Settings.FLAGS and not data.rules.get("time_v2",true) else base[k]
	if not valid(data): return {}
	return {"data":data,"title":str(cfg.get_value("preset","title","")),"time":str(cfg.get_value("preset","time",""))}

func read(slot,fixed=false):
	if slot in [V66,V652,V651,V65,V641,PREVIOUS,CLASSIC]:
		var p = defaults(fixed)
		p.rules.weapon_version = false
		p.rules.weapons_enabled = false
		if slot==V66: return {"title":"旧版默认 v0.6.6","data":p,"time":"只读"}
		p.rules.time_v2 = false
		if slot==V652: return {"title":"旧版默认 v0.6.5.2","data":p,"time":"只读"}
		p.rules.insight_enabled = false
		if slot==V651: return {"title":"旧版默认 v0.6.5.1","data":p,"time":"只读"}
		p.rules.anchor_enabled = false
		if slot==V65: return {"title":"旧版默认 v0.6.5","data":p,"time":"只读"}
		p.rules.dual = false
		p.rules.staged = false
		if slot==V641: return {"title":"旧版默认 v0.6.4.1","data":p,"time":"只读"}
		p.rules.tactics = false
		p.rules.aggro_max = 3
		if slot==PREVIOUS: return {"title":"旧版默认 v0.6.3","data":p,"time":"只读"}
		p.rules.aggro_limit = false
		p.rules.attack_limit = false
		return {"title":"旧版默认 v0.6.2","data":p,"time":"只读"}
	if slot==0: return {"title":"默认设置 v0.6.7","data":defaults(fixed),"time":"只读"}
	if slot==3:
		var old = Settings.read_profile(legacy_path)
		if old.is_empty(): return {}
		var p = defaults(fixed)
		p.rules = old.rules
		p.invincible = old.invincible
		for k in ["spawn_cap","wild_cap"]: p.caps[k] = p.rules[k]
		return {"title":"旧战斗预设","data":p,"time":"只读"}
	var entry = read_file(path(slot))
	if entry.is_empty():
		entry = read_file(path(slot)+".bak")
		if not entry.is_empty(): entry.time = "备份恢复"
	return entry

func write(slot,p,title):
	if slot<=0 or slot==3 or not valid(p): return false
	var dir = DirAccess.open("user://")
	if dir.make_dir_recursive(folder)!=OK: return false
	var file = path(slot)
	var cfg = ConfigFile.new()
	cfg.set_value("preset","title",title.strip_edges().left(16))
	cfg.set_value("preset","time",Time.get_datetime_string_from_system(false,true))
	cfg.set_value("preset","data",p)
	if cfg.save(file+".tmp")!=OK or read_file(file+".tmp").get("data")!=p: return false
	if not read_file(file).is_empty() and dir.rename(file,file+".bak")!=OK: return false
	return dir.rename(file+".tmp",file)==OK
