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
const TIME = ["time_v2","deep_enabled","normal_depth","hunt_depth","deep_depth","deep_max","deep_initial","deep_cost","deep_gain","deep_refund","deep_hold_ms","danger_range","danger_enabled","trails_enabled"]
const ARMS = ["weapon_version","weapons_enabled","supply_group","supply_gap","supply_rate","supply_cap","supply_floor","break_pct","stun_guard","spear_base0","spear_base1","spear_base2","spear_base3","spear_pct","spear_cost","spear_life","spear_pass","axe_base0","axe_base1","axe_base2","axe_base3","axe_pct","axe_cost","axe_life","axe_rows","axe_width","axe_pass","hammer_base0","hammer_base1","hammer_base2","hammer_base3","hammer_pct","hammer_cost","hammer_life","hammer_chain","hammer_cycle","spear_len0","spear_len1","spear_len2","spear_len3","stun_time0","stun_time1","stun_time2","stun_time3","hammer_wall0","hammer_wall1","hammer_wall2","hammer_wall3","axe_hit0","axe_hit1","axe_hit2","axe_hit3","axe_kill0","axe_kill1","axe_kill2","axe_kill3","axe_cap0","axe_cap1","axe_cap2","axe_cap3","axe_start","axe_max","axe_mend","axe_bonus","axe_limit","quality_a0","quality_a1","quality_a2","quality_a3","quality_b0","quality_b1","quality_b2","quality_b3","quality_c0","quality_c1","quality_c2","quality_c3","quality_d0","quality_d1","quality_d2","quality_d3"]
const LIMITS = {
	"supply_group":[1,100],
	"supply_gap":[0,50],
	"supply_rate":[0,100],
	"supply_cap":[0,99],
	"supply_floor":[0,99],
	"break_pct":[0,999],
	"stun_guard":[0,99],
	"spear_base0":[0,999],
	"spear_base1":[0,999],
	"spear_base2":[0,999],
	"spear_base3":[0,999],
	"spear_pct":[0,999],
	"spear_cost":[1,999],
	"spear_life":[1,999],
	"spear_pass":[0,999],
	"axe_base0":[0,999],
	"axe_base1":[0,999],
	"axe_base2":[0,999],
	"axe_base3":[0,999],
	"axe_pct":[0,999],
	"axe_cost":[1,999],
	"axe_life":[1,999],
	"axe_rows":[1,10],
	"axe_width":[1,11],
	"axe_pass":[0,999],
	"hammer_base0":[0,999],
	"hammer_base1":[0,999],
	"hammer_base2":[0,999],
	"hammer_base3":[0,999],
	"hammer_pct":[0,999],
	"hammer_cost":[1,999],
	"hammer_life":[1,999],
	"hammer_chain":[0,10],
	"hammer_cycle":[1,10],
	"spear_len0":[1,50],
	"spear_len1":[1,50],
	"spear_len2":[1,50],
	"spear_len3":[1,50],
	"stun_time0":[1,99],
	"stun_time1":[1,99],
	"stun_time2":[1,99],
	"stun_time3":[1,99],
	"hammer_wall0":[0,999],
	"hammer_wall1":[0,999],
	"hammer_wall2":[0,999],
	"hammer_wall3":[0,999],
	"axe_hit0":[0,999],
	"axe_hit1":[0,999],
	"axe_hit2":[0,999],
	"axe_hit3":[0,999],
	"axe_kill0":[0,999],
	"axe_kill1":[0,999],
	"axe_kill2":[0,999],
	"axe_kill3":[0,999],
	"axe_cap0":[0,999],
	"axe_cap1":[0,999],
	"axe_cap2":[0,999],
	"axe_cap3":[0,999],
	"axe_start":[1,100],
	"axe_max":[100,500],
	"axe_mend":[0,99],
	"axe_bonus":[0,99],
	"axe_limit":[0,99],
	"quality_a0":[0,999],
	"quality_a1":[0,999],
	"quality_a2":[0,999],
	"quality_a3":[0,999],
	"quality_b0":[0,999],
	"quality_b1":[0,999],
	"quality_b2":[0,999],
	"quality_b3":[0,999],
	"quality_c0":[0,999],
	"quality_c1":[0,999],
	"quality_c2":[0,999],
	"quality_c3":[0,999],
	"quality_d0":[0,999],
	"quality_d1":[0,999],
	"quality_d2":[0,999],
	"quality_d3":[0,999],
	"normal_depth":[0,100],"hunt_depth":[0,100],"deep_depth":[1,100],
	"deep_max":[1,999],"deep_initial":[0,999],"deep_cost":[0,999],"deep_gain":[0,999],
	"deep_refund":[0,100],"deep_hold_ms":[150,2000],"danger_range":[1,5],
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
	"hunt_enabled","hunt_charge","hunt_vision","hunt_limit","hunt_bonus","spawn_enabled","anchor_enabled","insight_enabled",
	"time_v2","deep_enabled","danger_enabled","trails_enabled","weapons_enabled","weapon_version"]

static func valid(r):
	return (r.enemy_min<=r.enemy_max and r.spawn_min<=r.spawn_max and r.wild_min<=r.wild_max
		and r.front_min<=r.front_max and r.flank_min<=r.flank_max and r.reserve_min<=r.reserve_max
		and r.kills_1<r.kills_2 and r.kills_2<r.kills_3)

static func bounded(key,value):
	var limits = LIMITS[key]
	var n = clampi(int(value),limits[0],limits[1])
	return n | 1 if key in ["width","enemy_width","axe_width"] else n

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
