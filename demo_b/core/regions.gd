extends RefCounted
const Growth = preload("res://core/growth.gd")
const Damage = preload("res://core/damage.gd")
const HEIGHT = 25
const COUNT = 3
const Tide = preload("res://core/tide.gd")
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
	var status = cfg.load("res://tide.cfg")
	assert(status==OK)
	rules.scaling_hp = cfg.get_value("global","health")
	rules.scaling_damage = cfg.get_value("global","damage")
	rules.water_percent = clampi(int(cfg.get_value("global","water_percent")),1,100)
	rules.tides = []
	for i in COUNT:
		rules.tides.append(Tide.create(cfg,i,HEIGHT))

static func create(s):
	s.regions = []
	s.highest = 0
	s.current = 0
	s.paused_tides = false
	s.won = false
	s.goal = Vector2i(-1,-1)
	for i in COUNT:
		s.regions.append({"active":false,"spawns":[],"steps":0,"index":i,
			"tide":s.rules.tides[i].duplicate(true),"hp":0.0,"ram":0.0})
	s.rules.erase("tides")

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

static func submerged(s,pos):
	return HEIGHT-pos.y%HEIGHT<=s.regions[zone(pos)].tide.water

static func advance(run,index):
	var s = run.state
	var r = s.regions[index]
	r.steps += 1
	if s.paused_tides:
		return
	var t = r.tide
	var before = t.phase
	Tide.tick(t)
	if before!=t.phase:
		run.events.append({"type":"phase","zone":index+1,"phase":t.phase})

static func expose(run):
	var s = run.state
	if s.player.hp>0 and submerged(s,s.player.pos):
		var amount = ceili(s.rules.health*s.rules.water_percent/100.0)
		Damage.hit(s,s.player,amount,run.events)
		run.events.append({"type":"water"})
	s.won = s.player.hp>0 and s.player.pos==s.goal

static func debug(run,key,value):
	var s = run.state
	if key=="pause":
		s.paused_tides = not s.paused_tides
		return true
	if key!="warp":
		return Tide.edit(s.regions[s.current].tide,key,value)
	var target = s.regions[value]
	for y in range(top(value)+HEIGHT-2,top(value),-1):
		for offset in range(20):
			var p = Vector2i(10+int(ceil(offset/2.0))*(1 if offset%2 else -1),y)
			if run.walkable(p) and not run.foe_at(p) and not target.spawns.has(p):
				s.player.pos = p
				enter(run,value)
				return true
	return false
