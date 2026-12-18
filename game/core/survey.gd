extends RefCounted

static func distances(tree):
	var result = {}
	for p in tree:
		result[p] = 0 if tree[p]==p else result[tree[p]]+1
	return result

static func path(tree,p):
	if not tree.has(p):
		return []
	var route = [p]
	while tree[p]!=p:
		p = tree[p]
		route.push_front(p)
	return route

static func valid_edges(s,w,h):
	if s.map.size()!=h or s.edges.size()!=2*h+1:
		return false
	for row in s.map:
		if row.length()!=w:
			return false
	for y in s.edges.size():
		var line = s.edges[y]
		if line.length()!=2*w+1:
			return false
		for x in line.length():
			var v = line[x]
			if y%2==0:
				if x%2==0:
					if v!="+": return false
				elif v!="-" and (y==0 or y==h*2 or v!=" "):
					return false
			elif x%2==1:
				if v!=".": return false
			elif v!="|" and (x==0 or x==2*w or v!=" "):
				return false
	return true

static func inspect_board(run,b):
	var s = run.state
	var w = b.w
	var h = b.h
	if not valid_edges(s,w,h) or not run.walkable(b.start) or s.player.pos!=b.start:
		return "尺寸、外墙或起点异常"
	var tree = run.Nav.explore(run,b.start)
	if tree.size()!=w*h or b.exits.is_empty():
		return "存在孤岛或缺少出口"
	var dist = distances(tree)
	var paths = []
	for p in b.exits:
		if not tree.has(p) or p.y!=0:
			return "出口不可达"
		var route = path(tree,p)
		paths.append(route.size()-1)
		if b.shortest.is_empty() or route.size()<b.shortest.size():
			b.shortest = route
	var facility_dist = []
	var points = b.nodes.keys()
	for i in points.size():
		if not tree.has(points[i]):
			return "设施不可达"
		if i+1<points.size():
			var lengths = distances(run.Nav.explore(run,points[i]))
			for j in range(i+1,points.size()):
				facility_dist.append(lengths[points[j]])
	var links = 0
	var open_count = 0
	var adj = {}
	for p in tree:
		var ns = []
		for d in run.DIRS:
			if run.can_cross(p,p+d):
				ns.append(p+d)
		adj[p] = ns
		links += ns.size()
		if ns.size()==1:
			b.ends[p] = true
		if ns.size()==4:
			open_count += 1
		if dist[p]<b.config.safe:
			b.safety[p] = true
	if adj[b.start].size()<3:
		return "起点空间不足"
	var longest = 0
	var corridor = 0
	var visited = {}
	for p in tree:
		if adj[p].size()==2:
			continue
		for n in adj[p]:
			if visited.has(n):
				continue
			var prev = p
			var cur = n
			var length = 0
			while adj[cur].size()==2 and not visited.has(cur):
				visited[cur] = true
				length += 1
				var next = adj[cur][1] if adj[cur][0]==prev else adj[cur][0]
				prev = cur
				cur = next
			corridor = maxi(corridor,length)
			if b.ends.has(p) or b.ends.has(cur):
				longest = maxi(longest,length+1)
	b.adj = adj
	b.dist = dist
	b.report = {"routes":paths,"tiles":tree.size(),"connected":100.0*tree.size()/(w*h),
		"cycles":int(links/2.0)-tree.size()+1,"dead":b.ends.size(),"depth":longest,
		"corridor":corridor,"open":100.0*open_count/tree.size(),
		"walls":100.0*(1.0-links*0.5/(2*w*h-w-h)),"facilities":facility_dist}
	return ""

static func occupants(run,b,positions):
	var s = run.state
	var taken = {b.start:true}
	var nearby = 0
	for p in positions:
		if taken.has(p) or not b.dist.has(p) or b.dist[p]<b.config.safe:
			return "怪物重叠或距离异常"
		taken[p] = true
		if b.dist[p]<=12:
			nearby += 1
	for p in s.beans:
		if not b.dist.has(p):
			return "资源不可达"
	var counts = s.beans.values()
	var q = b.report
	q.merge({"nearby":nearby,"foes":positions.size(),"blue":counts.count("o"),
		"heart":counts.count("h"),"rare":counts.count("v"),"risk":b.risks.size()})
	for k in ["foes","blue","rare","heart"]:
		q[k+"_pct"] = q[k]*100.0/q.tiles
	var notes = []
	if q.walls>42 or q.corridor>10: notes.append("通道偏窄")
	if q.walls<12: notes.append("掩体偏少")
	if q.foes_pct>5: notes.append("敌群密集")
	if q.cycles<q.tiles*0.1: notes.append("绕路较少")
	q.notes = "  ".join(notes) if notes.size() else "未触发软提示"
	return ""
