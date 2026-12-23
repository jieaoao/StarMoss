extends RefCounted

const LEGACY = "user://combat_04.cfg"
const PREVIOUS = "user://combat_043.cfg"
const PROFILE = "user://combat_050.cfg"
const REPLACED = ["blind","length","period","patrol_period"]
const GROUP = ["aggro_limit","attack_limit","aggro_max","attack_max","protect_steps","hold_distance","stall_steps","dry_steps"]
const TACTICS = ["tactics","broadcast","yield_lane","signal_range","chase_range","memory_steps","sweep_steps","attack_rest","seat_guard","front_count","flank_count","reserve_count","front_min","front_max","flank_min","flank_max","reserve_min","reserve_max","plan_radius","wait_bonus","yield_rest"]
const NEW = ["dual", "staged", "stimulus", "reinforce", "fatigue", "clear_gather", "clear_pack", "clear_rage", "clear_reward", "predict", "intercept", "junction", "local_count", "local_cycle", "local_ratio", "alert_pct", "notice", "burst_window", "burst_need", "burst_gain", "burst_cap", "burst_cd", "slow", "cool_pct", "base_gold", "base_xp", "xp_1", "xp_2", "xp_3", "gather_time", "gather_move", "gather_seats", "gather_cycle", "gather_count", "gather_ratio", "gather_spawn", "gather_weight", "pack_time", "pack_move", "pack_seats", "pack_cycle", "pack_count", "pack_ratio", "pack_spawn", "pack_weight", "rage_time", "rage_move", "rage_seats", "rage_cycle", "rage_count", "rage_ratio", "rage_spawn", "rage_weight"]
const ANCHOR = ["anchor_enabled","anchor_gold_pct","anchor_xp_pct"]
const INSIGHT = ["insight_enabled","insight_turns"]
const LIMITS = {
	"insight_turns":[1,99],
	"anchor_gold_pct":[0,100],"anchor_xp_pct":[0,100],
	"predict":[1, 10],"intercept":[2, 20],"junction":[1, 5],"local_count":[0, 20],
	"local_cycle":[1, 20],"local_ratio":[0, 100],"alert_pct":[1, 100],"notice":[1, 15],
	"burst_window":[1, 50],"burst_need":[2, 100],"burst_gain":[0, 100],"burst_cap":[0, 999],
	"burst_cd":[0, 100],"slow":[1, 10],"cool_pct":[0, 100],"base_gold":[0, 999],
	"base_xp":[0, 999],"xp_1":[0, 999],"xp_2":[0, 999],"xp_3":[0, 999],
	"gather_time":[1, 999],"gather_move":[1, 50],"gather_seats":[0, 1500],"gather_cycle":[1, 50],
	"gather_count":[0, 50],"gather_ratio":[0, 100],"gather_spawn":[1, 999],"gather_weight":[1, 100],
	"pack_time":[1, 999],"pack_move":[1, 50],"pack_seats":[0, 1500],"pack_cycle":[1, 50],
	"pack_count":[0, 50],"pack_ratio":[0, 100],"pack_spawn":[1, 999],"pack_weight":[1, 100],
	"rage_time":[1, 999],"rage_move":[1, 50],"rage_seats":[0, 1500],"rage_cycle":[1, 50],
	"rage_count":[0, 50],"rage_ratio":[0, 100],"rage_spawn":[1, 999],"rage_weight":[1, 100],
	"signal_range":[1,20],"chase_range":[1,100],"memory_steps":[0,50],"sweep_steps":[0,50],
	"attack_rest":[0,50],"seat_guard":[0,50],"wait_bonus":[1,100],"yield_rest":[0,50],"plan_radius":[1,10],
	"front_count":[0,1500],"flank_count":[0,1500],"reserve_count":[0,1500],
	"front_min":[1,30],"front_max":[1,30],"flank_min":[1,30],"flank_max":[1,30],
	"reserve_min":[1,30],"reserve_max":[1,30],
	"aggro_max":[1,1500],"attack_max":[1,1500],"protect_steps":[0,100],"hold_distance":[2,20],
	"stall_steps":[1,100],"dry_steps":[1,100],
	"health":[1,9999], "power":[1,999], "blind":[0,29], "length":[1,30],
	"width":[1,9], "pierce":[0,30], "ram":[1,999],
	"max_energy":[1,999], "initial_energy":[0,999], "move_gain":[0,999], "attack_cost":[1,999],
	"enemy_health":[1,9999], "enemy_ram":[1,999], "enemy_power":[1,999],
	"enemy_min":[1,30], "enemy_max":[1,30], "enemy_width":[1,9],
	"charge_time":[1,100], "warning_time":[1,100],
	"radius":[0,30], "sight":[0,50], "leash":[0,50], "period":[1,50],
	"patrol_period":[1,50], "search_time":[1,50], "capacity":[0,100], "seed":[1,2147483646],
	"hunt_max":[1,9999],"hunt_step":[0,999],"hunt_kill":[0,999],"hunt_goal":[1,999],
	"hunt_prep":[1,999],"hunt_duration":[1,999],"hunt_rest":[1,999],"hunt_cool":[1,999],
	"hunt_period":[1,50],"hunt_warning":[1,100],"bonus_base":[0,999],
	"kills_1":[1,999],"kills_2":[2,999],"kills_3":[3,999],
	"gold_1":[0,999],"gold_2":[0,999],"gold_3":[0,999],
	"spawn_distance":[1,999],"spawn_cap":[1,1500],"wild_cap":[1,1500],
	"spawn_interval":[1,999],"wild_interval":[1,999],
	"spawn_min":[1,100],"spawn_max":[1,100],"wild_min":[1,100],"wild_max":[1,100]
}
const FLAGS = ["dual", "staged", "stimulus", "reinforce", "fatigue", "clear_gather", "clear_pack", "clear_rage", "clear_reward","tactics","broadcast","yield_lane","aggro_limit","attack_limit","patrol","limited","occlusion","attacks","charging","movement","collision","infinite_energy",
	"hunt_enabled","hunt_charge","hunt_vision","hunt_limit","hunt_bonus","spawn_enabled","anchor_enabled","insight_enabled"]

static func valid(r):
	return (r.enemy_min<=r.enemy_max and r.spawn_min<=r.spawn_max and r.wild_min<=r.wild_max
		and r.front_min<=r.front_max and r.flank_min<=r.flank_max and r.reserve_min<=r.reserve_max
		and r.kills_1<r.kills_2 and r.kills_2<r.kills_3)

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
		rules[key] = config.get_value("combat",key,key not in ["infinite_energy","hunt_charge"])
	for key in config.get_section_keys("growth"):
		rules[key] = clampi(config.get_value("growth",key),0 if key in ["xp_step","kill_xp","drop"] else 1,999)
	rules.spawn_max = maxi(rules.spawn_min,rules.spawn_max)
	rules.wild_max = maxi(rules.wild_min,rules.wild_max)
	rules.kills_2 = mini(998,mini(rules.kills_2,rules.kills_3-1))
	rules.kills_1 = mini(rules.kills_1,rules.kills_2-1)
	return rules

static func save_profile(s,path=PROFILE):
	if path in [LEGACY,PREVIOUS]:
		return false
	var config = ConfigFile.new()
	for key in LIMITS.keys()+FLAGS:
		config.set_value("combat",key,s.rules[key])
	config.set_value("combat","invincible",s.invincible)
	return config.save(path)==OK

static func read_profile(path=PROFILE,legacy_path=LEGACY,previous_path=PREVIOUS):
	var legacy = not FileAccess.file_exists(path)
	if legacy:
		path = previous_path if path==PROFILE and FileAccess.file_exists(previous_path) else legacy_path
	var config = ConfigFile.new()
	if config.load(path)!=OK or not config.has_section("combat"):
		return {}
	var rules = defaults()
	for key in LIMITS:
		if path==legacy_path and key in REPLACED:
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
	if not valid(rules):
		return {}
	rules.initial_energy = mini(rules.initial_energy,rules.max_energy)
	return {"legacy":legacy,"rules":rules,"invincible":config.get_value("combat","invincible",false)==true}
