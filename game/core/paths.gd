extends RefCounted

# Dense tile indices. Adjacency was validated with can_cross in Survey.
# Direction order is preserved even when two shortest paths tie.
var width:int
var links:PackedInt32Array
var occupied:PackedByteArray
var marks:PackedInt32Array
var first:PackedInt32Array
var queue:PackedInt32Array
var lower:PackedInt32Array
var player:int
var stamp:int = 0

static func compile(adj,w):
	var data = PackedInt32Array()
	data.resize(adj.size()*4)
	data.fill(-1)
	for p in adj:
		var i = 4*(p.y*w+p.x)
		for q in adj[p]:
			data[i] = q.y*w+q.x
			i += 1
	return data

func setup(s):
	width = s.board.w
	links = s.board.links
	var n:int = width*s.board.h
	occupied.resize(n)
	marks.resize(n)
	first.resize(n)
	queue.resize(n)
	for f in s.foes: occupied[f.pos.y*width+f.pos.x] = 1
	player = s.player.pos.y*width+s.player.pos.x

func update(a:Vector2i,b:Vector2i):
	occupied[a.y*width+a.x] = 0
	occupied[b.y*width+b.x] = 1

func measure():
	lower.resize(occupied.size())
	lower.fill(-1)
	queue[0] = player
	lower[player] = 0
	var last:int = 1
	var index:int = 0
	while index<last:
		var p:int = queue[index]
		index += 1
		for i in range(4*p,4*p+4):
			var q:int = links[i]
			if q<0: break
			if lower[q]<0:
				queue[last] = q
				last += 1
				lower[q] = lower[p]+1

# A bounded breadth-first pass prunes by the unobstructed distance. When
# blocked, widen the bound and finally allow an arbitrary detour.
func search(origin:int,goal:int,limit:int) -> int:
	stamp += 1
	marks[origin] = stamp
	queue[0] = origin
	var depth:int = 0
	var end:int = 1
	var cursor:int = 0
	var last:int = 1
	while cursor<last:
		depth += 1
		while cursor<end:
			var p:int = queue[cursor]
			cursor += 1
			for i in range(p*4,p*4+4):
				var q:int = links[i]
				if q<0: break
				if q==goal: return q if p==origin else first[p]
				if occupied[q] or marks[q]==stamp: continue
				marks[q] = stamp
				if limit>=0 and depth+lower[q]>limit: continue
				first[q] = q if p==origin else first[p]
				queue[last] = q
				last += 1
		end = last
	return -1

# A small occupied ring can isolate the target. Only reject a route after
# exhausting its connected component. An inconclusive check falls back to BFS.
func isolated(origin:int,goal:int) -> bool:
	stamp += 1
	marks[goal] = stamp
	queue[0] = goal
	var cursor:int = 0
	var last:int = 1
	while cursor<last:
		var p:int = queue[cursor]
		cursor += 1
		for i in range(p*4,p*4+4):
			var q:int = links[i]
			if q<0: break
			if q==origin: return false
			if occupied[q] or marks[q]==stamp: continue
			marks[q] = stamp
			queue[last] = q
			last += 1
			if last>32: return false
	return true

# Following the first free descending edge at each step preserves the BFS
# tie-break. If that route hits traffic, leave all alternatives to search().
func direct(origin:int,goal:int) -> int:
	var p:int = origin
	var step:int = -1
	while p!=goal:
		var next_tile:int = -1
		for i in range(p*4,p*4+4):
			var q:int = links[i]
			if q<0: break
			if lower[q]==lower[p]-1 and (q==goal or not occupied[q]):
				next_tile = q
				break
		if next_tile<0: return -1
		if step<0: step = next_tile
		p = next_tile
	return step

func next(a:Vector2i,b:Vector2i):
	var origin:int = a.y*width+a.x
	var goal:int = b.y*width+b.x
	if origin==goal: return []
	var step:int = -1
	if goal==player:
		if lower.is_empty(): measure()
		step = direct(origin,goal)
		if step<0: step = search(origin,goal,lower[origin])
		if step<0: step = search(origin,goal,lower[origin]+6)
		if step<0 and isolated(origin,goal): return []
		if step<0 and lower[origin]>24:
			step = search(origin,goal,lower[origin]+20)
			if step<0: step = search(origin,goal,lower[origin]+40)
	elif isolated(origin,goal): return []
	if step<0: step = search(origin,goal,-1)
	if step<0: return []
	return [Vector2i(step%width,step/width)]
