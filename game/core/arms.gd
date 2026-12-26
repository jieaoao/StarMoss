extends RefCounted

const Dice = preload("res://core/random.gd")
const KEYS = ["","spear","axe","hammer"]
const NAMES = ["短剑","长枪","战斧","战锤"]
const GRADES = ["白","绿","蓝","紫"]

static func counters():
	var stats = []
	for i in 4:
		stats.append({"picked":0,"used":0,"broken":0,"stun":0,"push":0,"energy":0,"repair":0,"impact":0,"full":0})
	return stats

static func empty():
	return {"hand":0,"slots":[{"kind":0,"grade":0,"id":0,"life":0,"swings":0},{},{},{}],
		"serial":0,"rng":1,"floor":{},"carriers":{},"assigned":0,"stop":{},"guard":{},
		"stats":counters(),"seeded":false}

static func enabled(s):
	return s.rules.weapon_version and s.rules.weapons_enabled

static func current(s):
	return s.arms.slots[s.arms.hand if enabled(s) else 0]

static func cost(s):
	var k = current(s).kind
	return s.rules[KEYS[k]+"_cost"] if k else s.rules.attack_cost

static func damage(s,w):
	if not w.kind: return s.rules.power
	var key = KEYS[w.kind]
	var v = s.rules[key+"_base"+str(w.grade)]+roundi(s.rules.power*s.rules[key+"_pct"]/100.0)
	return roundi(v*s.rules.break_pct/100.0) if w.life<=100 else v

static func title(w):
	return GRADES[w.grade]+NAMES[w.kind] if w.kind else NAMES[0]

static func make(s,k,g):
	s.arms.serial += 1
	return {"kind":k,"grade":g,"id":s.arms.serial,"swings":0,
		"life":s.rules[KEYS[k]+"_life"]*(s.rules.axe_start if k==2 else 100)}

static func roll(s):
	var b = s.board
	var group = ("a" if b.zone==1 else "b") if b.stage==1 else ("c" if b.stage==2 else "d")
	var weights = []
	for i in 4: weights.append(s.rules["quality_"+group+str(i)])
	if group=="a": weights[3] = 0
	var n = Dice.between(s.arms,1,maxi(1,weights.reduce(func(x,y): return x+y)))
	var g = 0
	for i in 4:
		n -= weights[i]
		if n<=0:
			g = i
			break
	return make(s,Dice.between(s.arms,1,3),g)

static func scatter(s,p,w):
	if not s.arms.floor.has(p): s.arms.floor[p] = []
	s.arms.floor[p].append(w)

static func nearby(b,p,gap):
	var seen = {p:true}
	var fringe = [p]
	for i in range(1,gap):
		var next = []
		for pos in fringe:
			for q in b.adj[pos]:
				if seen.has(q): continue
				seen[q] = true
				next.append(q)
		fringe = next
	return seen if gap else {}

static func supply(s):
	var a = s.arms
	var b = s.board
	var r = s.rules
	if a.seeded or not enabled(s) or not b or b.kind!="field": return
	a.seeded = true
	a.rng = 1+posmod(int(b.actual_seed)*7919+67,2147483646)
	var order = []
	var used = {}
	for f in s.foes:
		used[f.pos] = true
		if not f.dynamic and not f.test: order.append(f)
	Dice.shuffle(a,order)
	# Stable tie breaker independent of combat and map random streams.
	var rank = {}
	for i in order.size(): rank[order[i].id] = i
	order.sort_custom(func(x,y):
		if b.dist[x.pos]==b.dist[y.pos]: return rank[x.id]<rank[y.id]
		return b.dist[x.pos]<b.dist[y.pos])
	var avoid = {}
	for i in range(0,order.size(),r.supply_group):
		var group = order.slice(i,i+r.supply_group)
		if group.size()<r.supply_group and Dice.between(a,1,r.supply_group)>group.size(): break
		var spaced = group.filter(func(f): return not avoid.has(f.pos))
		var f = Dice.choose(a,spaced if spaced else group)
		a.carriers[f.id] = roll(s)
		avoid = nearby(b,f.pos,r.supply_gap)
	var tiles = []
	for p in b.dist:
		if p!=b.start and not b.nodes.has(p) and not b.exits.has(p) and not used.has(p) and not s.beans.has(p):
			tiles.append(p)
	for i in mini(tiles.size(),r.supply_floor):
		var j = Dice.between(a,0,tiles.size()-1)
		scatter(s,tiles[j],roll(s))
		tiles[j] = tiles.back()
		tiles.pop_back()

static func reinforce(s,f):
	if not enabled(s) or not s.arms.seeded or f.test or s.arms.assigned>=s.rules.supply_cap: return
	if Dice.between(s.arms,1,100)<=s.rules.supply_rate:
		s.arms.carriers[f.id] = roll(s)
		s.arms.assigned += 1

static func death(s,f,events):
	var a = s.arms
	a.stop.erase(f.id)
	a.guard.erase(f.id)
	if not a.carriers.has(f.id): return
	var w = a.carriers[f.id]
	a.carriers.erase(f.id)
	if enabled(s):
		scatter(s,f.pos,w)
		events.append({"type":"loot","pos":f.pos,"item":title(w),"uid":w.id})

static func here(s):
	return s.arms.floor.get(s.player.pos,[]) if enabled(s) else []

static func take(s,index=0,automatic=false):
	var a = s.arms
	var stack = here(s)
	if index<0 or index>=stack.size() or s.player.hp<=0 or s.ended: return false
	var slot = a.slots.find({})
	if slot<0:
		if automatic:
			a.stats[stack[index].kind].full += 1
			return false
		if not a.hand: return false
		slot = a.hand
		stack.append(current(s))
	var w = stack.pop_at(index)
	a.slots[slot] = w
	a.stats[w.kind].picked += 1
	if not stack: a.floor.erase(s.player.pos)
	return true

static func discard(s):
	if not current(s).kind or s.player.hp<=0 or s.ended: return false
	scatter(s,s.player.pos,current(s))
	s.arms.slots[s.arms.hand] = {}
	s.arms.hand = 0
	return true

static func select(s,slot,cycle=0):
	if not enabled(s) or s.player.hp<=0 or s.ended: return false
	if cycle:
		slot = posmod(s.arms.hand+cycle,4)
		while not s.arms.slots[slot]: slot = posmod(slot+cycle,4)
	if slot<0 or slot>3 or not s.arms.slots[slot]: return false
	s.arms.hand = slot
	return true

static func reversal(s,old,audit):
	if not s.rules.weapon_version: return
	for i in 4:
		for key in audit[i]:
			audit[i][key] += old.arms.stats[i][key]-s.arms.stats[i][key]

static func diagonal(run,p,d):
	if absi(d.x)>1 or absi(d.y)>1: return false
	if not d.x or not d.y: return run.can_cross(p,p+d)
	for via in [p+Vector2i(d.x,0),p+Vector2i(0,d.y)]:
		if run.can_cross(p,via) and run.can_cross(via,p+d): return true
	return false

static func interrupt(run,f,duration):
	var s = run.state
	var a = s.arms
	if a.stop.has(f.id) or a.guard.has(f.id): return false
	a.stop[f.id] = duration
	run.Pursuit.unlock(f)
	f.hunt_lock = false
	f.hold = 0
	f.role = 0
	f.target = null
	f.aim = null
	f.waiting = false
	f.mode = "chase" if f.last!=null else "patrol"
	run.events.append({"type":"interrupt","pos":f.pos,"id":f.id})
	return true

static func tick(s):
	var a = s.arms
	for id in a.guard.keys():
		a.guard[id] -= 1
		if a.guard[id]<=0: a.guard.erase(id)
	for id in a.stop.keys():
		a.stop[id] -= 1
		if a.stop[id]<=0:
			a.stop.erase(id)
			if s.rules.stun_guard: a.guard[id] = s.rules.stun_guard
