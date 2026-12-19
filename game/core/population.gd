extends RefCounted

const Dice = preload("res://core/random.gd")

static func amount(b,rng,k):
	var c = b.config
	return roundi(Dice.between(rng,c[k],c[k+"_max"])*float(b.dist.size())/c.base)

static func spread(run,b,rng):
	var s = run.state
	var c = b.config
	var spots = []
	for p in b.dist:
		if p!=b.start and not b.nodes.has(p) and not b.exits.has(p):
			spots.append(p)
	Dice.shuffle(rng,spots)
	var n = amount(b,rng,"risk")
	for p in spots:
		if b.risks.size()>=n: break
		if b.main.has(p) or b.safety.has(p) or b.hot.has(p) or p.y<3: continue
		b.risks.append(p)
		for y in range(-3,4):
			for x in range(-3,4):
				var q = p+Vector2i(x,y)
				if b.dist.has(q): b.hot[q] = true
	var rich = []
	var rare = []
	var ordinary = []
	var fast = []
	var guards = []
	var enemies = []
	var bottom = []
	var around = []
	for p in b.nodes:
		if b.nodes[p]=="商店":
			around.append_array(b.adj[p])
	for p in b.exits:
		for q in b.adj[p]:
			if q in spots:
				rare.append(q)
				break
	for p in spots:
		var cluster = Dice.between(rng,1,100)<=c.cluster
		if p in around or b.ends.has(p) or (b.hot.has(p) and cluster):
			rare.append(p)
		if p in around or (cluster and (b.hot.has(p) or p.y%11==3)):
			rich.append(p)
		elif b.main.has(p) and cluster:
			fast.append(p)
		else:
			ordinary.append(p)
		if b.safety.has(p): continue
		if b.hot.has(p) and cluster:
			guards.append(p)
		elif b.dist[p]<c.safe+5:
			bottom.append(p)
		else:
			enemies.append(p)
	var ratio = float(b.dist.size())/c.base if c.auto_count else 1.0
	if c.auto_count: ratio *= c.density/100.0
	s.rules.spawn_cap = clampi(s.cap_overrides.get("spawn_cap",roundi(c.normal*ratio)),1,spots.size())
	s.rules.wild_cap = clampi(s.cap_overrides.get("wild_cap",roundi(c.wild*ratio)),1,spots.size())
	var count = mini(s.rules.spawn_cap,roundi(c.enemies*ratio))
	var group = mini(guards.size(),roundi(count*0.28))
	var positions = (guards.slice(0,group)+enemies+guards.slice(group)+bottom).slice(0,count)
	put(s,rare+spots,"v",amount(b,rng,"rare"))
	var bands = []
	var heals = mini(spots.size(),amount(b,rng,"heart"))
	for i in heals:
		bands.append([])
	if heals:
		for p in spots:
			bands[int(p.y*heals/float(b.h))].append(p)
		var placed = 0
		for band in bands:
			placed += put(s,band,"h",1)
		put(s,spots,"h",heals-placed)
	var blue = amount(b,rng,"blue")
	var added = put(s,rich,"o",roundi(blue*c.cluster/180.0))
	put(s,ordinary+rich+fast,"o",blue-added)
	return positions

static func put(s,cells,kind,n):
	var placed = 0
	for p in cells:
		if placed>=n: break
		if not s.beans.has(p):
			s.beans[p] = kind
			placed += 1
	return placed
