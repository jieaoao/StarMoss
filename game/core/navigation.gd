extends RefCounted

static func distance(a,b):
	return absi(a.x-b.x)+absi(a.y-b.y)

static func within_home(s,f,p):
	return distance(p,f.home) <= s.rules.radius+s.rules.leash

# Traverse grid crossings between centers with integer comparisons. At an exact
# corner the ray must have at least one open two-edge path through that corner.
static func clear_line(run,a,b):
	var delta = b-a
	var dx = Vector2i(signi(delta.x),0)
	var dy = Vector2i(0,signi(delta.y))
	var x = 1
	var y = 1
	while a!=b:
		var tx = x*absi(delta.y)
		var ty = y*absi(delta.x)
		if tx==ty:
			var c = a+dx+dy
			if not ((run.can_cross(a,a+dx) and run.can_cross(a+dx,c)) or (run.can_cross(a,a+dy) and run.can_cross(a+dy,c))):
				return false
			a = c
		else:
			var next = a+(dx if tx<ty else dy)
			if not run.can_cross(a,next):
				return false
			a = next
		if tx<=ty:
			x += 2
		if ty<=tx:
			y += 2
	return true

static func in_range(s,f,p):
	return f.wild or not s.rules.limited or (distance(f.pos,p)<=s.rules.sight and within_home(s,f,p))

static func visible(run,f,p):
	if f.wild:
		return run.state.rules.hunt_vision or clear_line(run,f.pos,p)
	return in_range(run.state,f,p) and (not run.state.rules.occlusion or clear_line(run,f.pos,p))

# BFS from a cell. Empty target explores a whole connected area.
static func explore(run,origin,target=null,allowed=null,occupied=null):
	var queue = [origin]
	var parent = {origin:origin}
	var cursor = 0
	var adj = run.state.board.get("adj",{})
	while cursor < queue.size():
		var cell = queue[cursor]
		cursor += 1
		if cell==target:
			break
		for d in (run.DIRS if adj.is_empty() else adj[cell]):
			var p = cell+d if adj.is_empty() else d
			if parent.has(p) or (allowed!=null and not allowed.has(p)):
				continue
			if occupied!=null and occupied.has(p) and p!=target:
				continue
			if not adj.is_empty() or run.can_cross(cell,p):
				parent[p] = cell
				queue.append(p)
	return parent

static func territory(run,home):
	var area = {}
	var radius = run.state.rules.radius
	for x in range(-radius,radius+1):
		var dy = radius-absi(x)
		for y in range(-dy,dy+1):
			area[home+Vector2i(x,y)] = true
	return explore(run,home,null,area)

static func path(run,f,target,allowed=null):
	if target==null or target==f.pos:
		return []
	var occupied = run.occupancy
	if occupied.is_empty():
		occupied = {}
		for other in run.state.foes:
			occupied[other.pos] = true
	elif allowed==null and run.paths!=null:
		return run.paths.next(f.pos,target)
	var tree = explore(run,f.pos,target,allowed,occupied)
	if not tree.has(target):
		return []
	var result = []
	while target!=f.pos:
		result.push_front(target)
		target = tree[target]
	return result
