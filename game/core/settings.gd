extends RefCounted

const LEGACY = "user://combat_04.cfg"
const PROFILE = "user://combat_043.cfg"
const REPLACED = ["blind","length","period","patrol_period"]
const LIMITS = {
	"health":[1,9999], "power":[1,999], "blind":[0,29], "length":[1,30],
	"width":[1,9], "pierce":[0,30], "ram":[1,999],
	"max_energy":[1,999], "initial_energy":[0,999], "move_gain":[0,999], "attack_cost":[1,999],
	"enemy_health":[1,9999], "enemy_ram":[1,999], "enemy_power":[1,999],
	"enemy_min":[1,30], "enemy_max":[1,30], "enemy_width":[1,9],
	"charge_time":[1,100], "warning_time":[1,100],
	"radius":[0,30], "sight":[0,50], "leash":[0,50], "period":[1,50],
	"patrol_period":[1,50], "search_time":[1,50], "capacity":[0,100], "seed":[1,2147483646]
}
const FLAGS = ["patrol","limited","occlusion","attacks","charging","movement","collision","infinite_energy"]

static func bounded(key,value):
	var limits = LIMITS[key]
	var n = clampi(int(value),limits[0],limits[1])
	return n | 1 if key in ["width","enemy_width"] else n

static func defaults():
	var config = ConfigFile.new()
	if config.load("res://balance.cfg") != OK:
		push_error("Cannot load balance.cfg")
		return {}
	var rules = {}
	for key in LIMITS:
		rules[key] = bounded(key,config.get_value("combat",key,LIMITS[key][0]))
	rules.initial_energy = mini(rules.initial_energy,rules.max_energy)
	rules.enemy_max = maxi(rules.enemy_max,rules.enemy_min)
	for key in FLAGS:
		rules[key] = key!="infinite_energy"
	for key in config.get_section_keys("growth"):
		rules[key] = clampi(config.get_value("growth",key),0 if key in ["xp_step","kill_xp","drop"] else 1,999)
	return rules

static func save_profile(s,path=PROFILE):
	if path==LEGACY:
		return false
	var config = ConfigFile.new()
	for key in LIMITS.keys()+FLAGS:
		config.set_value("combat",key,s.rules[key])
	config.set_value("combat","invincible",s.invincible)
	return config.save(path)==OK

static func read_profile(path=PROFILE,legacy_path=LEGACY):
	var legacy = not FileAccess.file_exists(path)
	if legacy:
		path = legacy_path
	var config = ConfigFile.new()
	if config.load(path)!=OK or not config.has_section("combat"):
		return {}
	var rules = defaults()
	for key in LIMITS:
		if legacy and key in REPLACED:
			continue
		var value = config.get_value("combat",key,rules[key])
		if typeof(value)!=TYPE_INT:
			return {}
		rules[key] = bounded(key,value)
	for key in FLAGS:
		var value = config.get_value("combat",key,rules[key])
		if typeof(value)!=TYPE_BOOL:
			return {}
		rules[key] = value
	if rules.enemy_min>rules.enemy_max:
		return {}
	rules.initial_energy = mini(rules.initial_energy,rules.max_energy)
	return {"legacy":legacy,"rules":rules,"invincible":config.get_value("combat","invincible",false)==true}
