extends Control

const TILE = 42
var run
var first = 60
var boundaries = true

func box(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),Color(color))

func _draw():
	box(-4,-4,890,554,"080f1d")
	draw_rect(Rect2(-3,-3,888,552),Color("324563"),2)
	for y in range(first,first+13):
		var screen_y = (y-first)*TILE
		for x in run.state.map[y].length():
			var n = (x*37+y*71+x*y*29+y*y*17)%103
			floor_tile(x*TILE,screen_y,n)
		var s = run.state
		var region = s.regions[run.Regions.zone(Vector2i(0,y))]
		var depth = run.Regions.HEIGHT-y%run.Regions.HEIGHT
		if region.index>0:
			box(0,screen_y,882,42,["","1ec7ad15","9b66ff1e"][region.index])
		if region.enabled and depth<=region.fog:
			box(0,screen_y,882,42,"ab3cd064")
			if depth==region.fog:
				box(0,screen_y+6,882,3,"ea84ff")
			for i in 21:
				box(i*42+7,screen_y+33,12,2,"e4aaf188")
		var remaining = run.Regions.until_fog(s,region)
		if depth==region.fog+1 and remaining>0 and remaining<=s.rules.fog_warning_steps:
			for i in 42:
				box(i*21,screen_y+36,12,4,"ff78cf")
			box(0,screen_y,882,42,"f7539620")
		if boundaries and y%25==0 and y>0:
			box(0,screen_y+5,882,2,"69e2d2")
			for i in 21:
				if run.can_cross(Vector2i(i,y),Vector2i(i,y-1)):
					for j in 4:
						box(i*42+19-j*3,screen_y+2+j*3,5+j*6,3,"a1ffed")
	if first==0:
		var x = run.state.goal.x*TILE
		box(x,0,42,42,"987323")
		box(x+3,3,36,36,"402f12")
	draw_walls(13)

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
