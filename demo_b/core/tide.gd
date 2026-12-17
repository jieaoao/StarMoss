extends RefCounted

# A single action-driven staircase. Never reads frame time.
const PHASES = ["平静期","预警期","涨潮期","全区淹没"]
const SETTINGS = ["calm","warning","rise","interval"]
enum { CALM, WARNING, RISING, FULL }

static func create(cfg, zone, height):
	var table = []
	var section = "zone%d"%(zone+1)
	for i in 4:
		var row = {}
		for key in SETTINGS:
			var values = cfg.get_value(section,key)
			assert(values is Array and values.size()==4,section+" / "+key)
			row[key] = clampi(int(values[i]),1,height if key=="rise" else 999)
		table.append(row)
	var t = {"limit":height,"table":table,"water":0,"completed":0,"round":1,
		"phase":CALM,"remaining":0,"next_row":0,"target":0}
	begin(t,CALM)
	return t

static func params(t):
	return t.table[mini(3,t.round-1)]

static func danger(t):
	return mini(4,t.completed)

static func begin(t, phase):
	var p = params(t)
	t.phase = FULL if t.water>=t.limit else phase
	t.next_row = 0
	match t.phase:
		CALM,WARNING:
			t.target = mini(t.limit,t.water+p.rise)
			t.remaining = p.calm if phase==CALM else p.warning
		RISING:
			t.next_row = p.interval
			t.remaining = (t.target-t.water)*p.interval
		FULL:
			t.target = t.limit
			t.remaining = 0

static func finish(t):
	t.completed += 1
	if t.water<t.limit:
		t.round += 1
	begin(t,CALM)

static func tick(t):
	if t.phase==FULL:
		return
	t.remaining -= 1
	match t.phase:
		CALM:
			if t.remaining==0:
				begin(t,WARNING)
		WARNING:
			if t.remaining==0:
				begin(t,RISING)
		RISING:
			t.next_row -= 1
			if t.next_row==0:
				t.water += 1
				if t.water==t.target:
					finish(t)
				else:
					t.next_row = params(t).interval

# Depth 1 is the bottom row. Prediction and rendering use the same target.
static func forecast(t, depth):
	return t.phase in [WARNING,RISING] and depth>t.water and depth<=t.target

static func edit(t,key,value):
	if key=="water":
		var level = clampi(t.water+value,0,t.limit)
		if level==t.water:
			return false
		if t.phase==FULL:
			t.round = t.completed+1
		t.water = level
		begin(t,CALM)
	elif key=="round":
		var number = clampi(t.round+value,1,999)
		if number==t.round:
			return false
		t.round = number
		t.completed = number if t.phase==FULL else number-1
		begin(t,CALM)
	elif t.phase==FULL:
		return false
	elif key=="phase" and value in [CALM,WARNING,RISING]:
		begin(t,value)
	elif key=="skip":
		# Jump to the start of the next rising phase, without simulating combat.
		if t.phase==RISING:
			t.water = t.target
			finish(t)
		begin(t,RISING)
	elif key in SETTINGS:
		var p = params(t)
		var setting = clampi(p[key]+value,1,t.limit if key=="rise" else 999)
		if setting==p[key]:
			return false
		p[key] = setting
		if key=="rise" or (key=="calm" and t.phase==CALM) or (key=="warning" and t.phase==WARNING) or (key=="interval" and t.phase==RISING):
			if key=="rise":
				t.target = mini(t.limit,t.water+p.rise)
			begin(t,t.phase)
	else:
		return false
	return true
