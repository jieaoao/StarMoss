extends RefCounted

const Dice = preload("res://core/random.gd")
const R = Vector2i.RIGHT
const D = Vector2i.DOWN
var c
var stream
var edges = []
var main = {}
var rooms = []
var risks = []
var rings = {}
var w:int
var h:int

func roll(lo,hi):
	return Dice.between(stream,lo,hi)

func inside(p):
	return p.x>=0 and p.y>=0 and p.x<w and p.y<h

func wall(p,d,closed):
	if not inside(p) or not inside(p+d):
		return
	var i = p*2+Vector2i.ONE+d
	edges[i.y][i.x] = ("|" if d.x else "-") if closed else " "

func plaza(center,size):
	var a = center-Vector2i.ONE*int(size/2.0)
	var box = Rect2i(a,Vector2i.ONE*size).intersection(Rect2i(0,0,w,h))
	rooms.append(box)
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var p = Vector2i(x,y)
			for d in [R,D]:
				if box.has_point(p+d):
					wall(p,d,false)

func line(a,b,marked=false):
	while a!=b:
		var d = R*signi(b.x-a.x) if a.x!=b.x else D*signi(b.y-a.y)
		wall(a,d,false)
		if marked:
			main[a] = true
			main[a+d] = true
		a += d

func module_at(p):
	var dx = R*roll(2,5)
	var dy = D*roll(2,5)
	if roll(1,100)<=c.loops:
		for a in [p,p+dy]:
			line(a,a+dx)
		for a in [p,p+dx]:
			line(a,a+dy)
		for i in dx.x+1:
			rings[p+R*i] = true
			rings[p+dy+R*i] = true
		for i in dy.y+1:
			rings[p+D*i] = true
			rings[p+dx+D*i] = true
	if roll(1,100)<=c.narrow:
		for i in range(1,dy.y):
			for d in [R,-R]:
				wall(p+D*i,d,true)
		line(p,p+dy)
	if roll(1,100)<=c.dead:
		for d in [R,D,-R]:
			wall(p,d,true)
		wall(p,-D,false)

func build(config,rng,start,exits,fallback):
	c = config
	stream = rng
	w = c.w
	h = c.h
	var border = "+-".repeat(w)+"+"
	edges.append(border)
	for y in h:
		edges.append("|"+". ".repeat(w-1)+".|")
		edges.append(border if y==h-1 else "+ ".repeat(w)+"+")
	if fallback:
		return
	for y in h:
		for x in w:
			var p = Vector2i(x,y)
			for d in [R,D]:
				if roll(1,100)<=c.walls:
					wall(p,d,true)
	for i in c.cover:
		var p = Vector2i(roll(1,w-4),roll(1,h-4))
		var d = Dice.choose(stream,[R,D])
		for j in roll(1,3):
			wall(p+Vector2i(d.y,d.x)*j,d,true)
	for i in maxi(4,int(w*h/75.0)):
		module_at(Vector2i(roll(1,w-6),roll(1,h-6)))
	for i in c.rooms:
		plaza(Vector2i(roll(2,w-3),roll(2,h-3)),c.side)
	for i in c.branches:
		var a = Vector2i(roll(0,w-1),roll(0,h-1))
		line(a,Vector2i(roll(0,w-1),clampi(a.y+roll(-7,7),0,h-1)))
	for i in maxi(c.roads,exits.size()):
		var a = start
		var lane = int((i+1)*w/float(maxi(c.roads,exits.size())+1))
		while a.y>6:
			var b = Vector2i(clampi(lane+roll(-4,4),1,w-2),maxi(2,a.y-roll(5,12)))
			line(a,b,true)
			a = b
		line(a,exits[i%exits.size()],true)
	plaza(start,3)

# Open one bridge per disconnected component. Every flood visits each tile once.
func bridge(run,start):
	var seen = run.Nav.explore(run,start)
	var queue = seen.keys()
	var idx = 0
	while queue.size()<w*h and idx<queue.size():
		var p = queue[idx]
		idx += 1
		for d in run.DIRS:
			var q = p+d
			if not inside(q) or seen.has(q):
				continue
			var component = run.Nav.explore(run,q)
			wall(p,d,false)
			queue.append_array(component.keys())
			seen.merge(component)
