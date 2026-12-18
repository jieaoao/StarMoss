extends Control

const TILE = 30
var run
var first = 0
var tint = Color("91bad6")
var small = false

func box(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),Color(color))

func _draw():
	var b = run.state.board
	tint = Color(run.World.Config.COLORS[b.theme_id-1]) if not b.is_empty() else Color("91bad6")
	var width = run.state.map[0].length()*TILE
	var height = run.state.map.size()*TILE
	box(-5,-5,width+10,height+10,"080f1d")
	draw_rect(Rect2(-3,-3,width+6,height+6),Color("324563"),false,2)
	if small:
		box(0,0,width,height,Color("111829").lerp(tint,0.08))
		var lines = PackedVector2Array()
		for p in b.adj:
			for d in [Vector2i.UP,Vector2i.LEFT]:
				if not b.adj[p].has(p+d):
					var a = Vector2(p)*TILE
					lines.append(a)
					lines.append(a+Vector2(abs(d.y),abs(d.x))*TILE)
		draw_multiline(lines,tint,1.1/scale.x)
		draw_rect(Rect2(0,0,width,height),tint,false,2.0/scale.x)
		return
	for y in run.state.map.size():
		for x in run.state.map[y].length():
			var n = (x*37 + y*71 + x*y*29 + y*y*17) % 103
			floor_tile(x*TILE,y*TILE,n)
	draw_walls(run.state.map.size())

func floor_tile(x,y,n):
	box(x,y,30,30,"111829")
	box(x+1,y+1,29,29,Color(["1c263b","1c263b","1b2438","1a2336"][n%4]).lerp(tint,0.06))
	box(x+2,y+1,27,1,"232e43")
	if n%3 == 1:
		box(x+9+n%15,y+26,5,2,"273248")
		box(x+14+n%12,y+21,3,3,"283346")
	if n%7 == 0:
		box(x+6,y+10,8,2,"121c32")
		box(x+10,y+12,6,2,"121c32")

# Draw each shared border once, after terrain and hazards.
func draw_walls(rows):
	var segments = []
	var joints = {}
	for y in range(first,first+rows):
		for x in run.state.map[y].length():
			var p = Vector2i(x,y)
			var at = Vector2i(x,y-first)*TILE
			if not run.can_cross(p,p+Vector2i.UP):
				segments.append([at,Vector2i.RIGHT])
			if not run.can_cross(p,p+Vector2i.LEFT):
				segments.append([at,Vector2i.DOWN])
			if x==run.state.map[y].length()-1:
				segments.append([at+Vector2i.RIGHT*TILE,Vector2i.DOWN])
			if y==first+rows-1 and not run.can_cross(p,p+Vector2i.DOWN):
				segments.append([at+Vector2i.DOWN*TILE,Vector2i.RIGHT])
	for seg in segments:
		var a = seg[0]
		var b = a+seg[1]*TILE
		joints[a] = true
		joints[b] = true
		draw_line(a,b,Color("071122"),7)
	for seg in segments:
		var a = seg[0]
		var b = a+seg[1]*TILE
		draw_line(a,b,tint.darkened(0.48),4)
		draw_line(a-Vector2i.ONE,b-Vector2i.ONE,tint,2)
	for j in joints:
		box(j.x-2,j.y-2,4,4,"5884a7")
		box(j.x-2,j.y-2,3,3,"a2c9de")
