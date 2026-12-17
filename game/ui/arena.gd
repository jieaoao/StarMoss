extends Control

const TILE = 42
var run
var first = 0

func box(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),Color(color))

func _draw():
	box(-5,-5,892,640,"080f1d")
	draw_rect(Rect2(-3,-3,888,636),Color("324563"),2)
	for y in run.state.map.size():
		for x in run.state.map[y].length():
			var n = (x*37 + y*71 + x*y*29 + y*y*17) % 103
			floor_tile(x*TILE,y*TILE,n)
	draw_walls(run.state.map.size())

func floor_tile(x,y,n):
	box(x,y,42,42,"111829")
	box(x+1,y+1,41,41,["1c263b","1c263b","1b2438","1a2336"][n%4])
	box(x+2,y+1,39,1,"232e43")
	if n%3 == 1:
		box(x+9+n%15,y+26,5,2,"273248")
		box(x+16+n%15,y+21,3,3,"283346")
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
		draw_line(a,b,Color("071122"),10)
	for seg in segments:
		var a = seg[0]
		var b = a+seg[1]*TILE
		draw_line(a,b,Color("42688e"),6)
		draw_line(a-Vector2i.ONE,b-Vector2i.ONE,Color("91bad6"),3)
	for j in joints:
		box(j.x-3,j.y-3,6,6,"5884a7")
		box(j.x-3,j.y-3,4,4,"a2c9de")
