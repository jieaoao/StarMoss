extends RefCounted
const Growth = preload("res://core/growth.gd")
const Damage = preload("res://core/damage.gd")
const HEIGHT = 25
const COUNT = 3
const EFFECT = ["正常探索","侵蚀预警","毒雾蔓延","追猎者出现","毒雾加速"]
const SHARED = "res://../shared/"

static func shared_file(file):
	return ProjectSettings.globalize_path(SHARED+file).simplify_path()

static func rows():
	var result = []
	for i in range(COUNT,0,-1):
		var lines = FileAccess.get_file_as_string(shared_file("zone%d.txt"%i)).replace("\r","").strip_edges().split("\n")
		assert(lines.size()==HEIGHT)
		for line in lines:
			assert(line.length()==21)
			result.append(line)
	return result

static func zone(pos):
	return COUNT-1-floori(float(pos.y)/HEIGHT)

static func top(index):
	return (COUNT-1-index)*HEIGHT

static func load_rules(rules):
	var cfg = ConfigFile.new()
	var status = cfg.load("res://danger.cfg")
	assert(status==OK)
	rules.scaling_hp = cfg.get_value("global","health")
	rules.scaling_damage = cfg.get_value("global","damage")
	rules.fog_damage_percent = clampf(float(cfg.get_value("fog","damage_percent")),0.0,100.0)
	for key in ["interval","fast_interval","warning_steps"]:
		rules["fog_"+key] = maxi(1,int(cfg.get_value("fog",key)))
	for key in ["health_factor","damage_factor","period"]:
		rules["hunter_"+key] = maxi(1,int(cfg.get_value("hunter",key)))
	rules.thresholds = []
	for i in COUNT:
		var steps = cfg.get_value("zone%d"%(i+1),"steps")
		assert(steps.size()==4 and steps[0]>0 and steps[1]>steps[0] and steps[2]>steps[1] and steps[3]>steps[2])
		rules.thresholds.append(steps)

static func create(s):
	s.regions = []
	s.highest = 0
	s.current = 0
	s.won = false
	s.goal = Vector2i(-1,-1)
	for i in COUNT:
		s.regions.append({"active":false, "spawns":[], "steps":0, "level":0, "index":i,
			"thresholds":s.rules.thresholds[i], "fog":0, "elapsed":0, "enabled":true,
			"hunter":"none", "hp":0.0, "ram":0.0})

static func enter(run, index):
	var s = run.state
	var region = s.regions[index]
	s.current = index
	s.highest = maxi(s.highest,index)
	if region.active:
		return
	region.active = true
	region.hp = s.rules.enemy_health * s.rules.scaling_hp[s.highest]
	region.ram = s.rules.enemy_ram * s.rules.scaling_damage[s.highest]
	for pos in region.spawns:
		run.spawn(pos)
	if index>0:
		Growth.offer(s.growth)
		run.events.append({"type":"arrival","zone":index+1})

static func spawn_hunter(run, region):
	if region.hunter!="none":
		return false
	var s = run.state
	var bottom = top(region.index)+HEIGHT-1
	for y in range(bottom,bottom-HEIGHT,-1):
		for x in range(1,s.map[y].length()-1):
			var p = Vector2i(x,y)
			if run.walkable(p) and p!=s.player.pos and not run.foe_at(p):
				run.spawn(p,true)
				region.hunter = "alive"
				run.events.append({"type":"hunter","zone":region.index+1})
				return true
	return false

static func interval(s, region):
	return s.rules.fog_fast_interval if region.level>=4 else s.rules.fog_interval

static func until_fog(s, region):
	if not region.enabled or region.fog>=HEIGHT:
		return -1
	if region.level<2:
		return region.thresholds[1]-region.steps
	return interval(s,region)-region.elapsed

static func advance(run, index):
	var s = run.state
	var region = s.regions[index]
	region.steps += 1
	var old = region.level
	if old<4 and region.steps>=region.thresholds[old]:
		region.level += 1
		run.events.append({"type":"danger","zone":index+1,"level":region.level})
	if region.enabled and region.fog<HEIGHT:
		if region.level==2 and old<2:
			region.fog = mini(HEIGHT,region.fog+1)
			region.elapsed = 0
		elif region.level>=2:
			region.elapsed += 1
			# Finish the current action at its old rate, then switch interval.
			var period = s.rules.fog_interval if old<4 else s.rules.fog_fast_interval
			if region.elapsed>=period or region.elapsed>=interval(s,region):
				region.fog += 1
				region.elapsed = 0
	if region.level>=3 and region.hunter=="none":
		spawn_hunter(run,region)

static func expose(run):
	var s = run.state
	var region = s.regions[s.current]
	if region.enabled and s.player.hp>0 and s.player.pos.y >= top(s.current)+HEIGHT-region.fog:
		# Round up in half-heart units so low-health builds also get the reduction.
		var amount = ceilf(s.rules.health*s.rules.fog_damage_percent/100.0*2.0)/2.0
		Damage.hit(s,s.player,amount,run.events)
		run.events.append({"type":"poison"})
	s.won = s.player.hp>0 and s.player.pos==s.goal

# Debug scrub does not simulate actions, move actors or resurrect a dead hunter.
static func scrub(run, region, steps):
	var s = run.state
	region.steps = maxi(0,steps)
	region.level = 0
	for threshold in region.thresholds:
		if region.steps>=threshold:
			region.level += 1
	region.fog = 0
	region.elapsed = 0
	if region.level>=2:
		var normal = mini(region.steps,region.thresholds[3])-region.thresholds[1]
		region.fog = 1+floori(float(normal)/s.rules.fog_interval)
		region.elapsed = normal%s.rules.fog_interval
		if region.level>=4:
			if region.elapsed>=s.rules.fog_fast_interval:
				region.fog += 1
				region.elapsed = 0
			var fast = region.steps-region.thresholds[3]+region.elapsed
			region.fog += floori(float(fast)/s.rules.fog_fast_interval)
			region.elapsed = fast%s.rules.fog_fast_interval
		region.fog = mini(HEIGHT,region.fog)
	if region.level>=3:
		spawn_hunter(run,region)

static func debug(run, key, value):
	var s = run.state
	var region = s.regions[s.current]
	match key:
		"steps":
			scrub(run,region,region.steps+value)
		"stage":
			scrub(run,region,0 if value==0 else region.thresholds[value-1])
		"height":
			region.fog = clampi(region.fog+value,0,HEIGHT)
			region.elapsed = 0
			region.enabled = true
		"fog":
			region.enabled = not region.enabled
			if region.enabled and region.level>=2 and region.fog==0:
				region.fog = 1
		"hunter":
			return spawn_hunter(run,region)
		"warp":
			var target = s.regions[value]
			for y in range(top(value)+HEIGHT-2,top(value),-1):
				for offset in range(20):
					var p = Vector2i(10+int(ceil(offset/2.0))*(1 if offset%2 else -1),y)
					if run.walkable(p) and not run.foe_at(p) and not target.spawns.has(p):
						s.player.pos = p
						enter(run,value)
						return true
			return false
		_:
			return false
	return true
