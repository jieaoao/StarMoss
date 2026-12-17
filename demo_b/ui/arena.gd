extends Control

const Art = preload("res://ui/pixels.gd")
const TILE = 42
var run
var first = 60
var boundaries = true
var pulse = 0.0
var flashing = false
var since_draw = 0.0

func _process(delta):
	if flashing:
		pulse = fmod(pulse+delta*4.2,TAU)
		since_draw += delta
		if since_draw>=1.0/24.0:
			since_draw = 0.0
			queue_redraw()

func box(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),Color(color))

func _draw():
	flashing = false
	box(-4,-4,890,554,"080f1d")
	draw_rect(Rect2(-3,-3,888,552),Color("324563"),2)
	for y in range(first,first+13):
		var screen_y = (y-first)*TILE
		for x in run.state.map[y].length():
			var p = Vector2i(x,y)
			var n = (x*37+y*71+x*y*29+y*y*17)%103
			if run.walkable(p):
				floor_tile(x*TILE,screen_y,n,p)
			else:
				stone(x*TILE,screen_y,n,p)
		var s = run.state
		var region = s.regions[run.Regions.zone(Vector2i(0,y))]
		var depth = run.Regions.HEIGHT-y%run.Regions.HEIGHT
		if region.index>0:
			box(0,screen_y,882,42,["","1ec7ad15","9b66ff1e"][region.index])
		var tide = region.tide
		if depth<=tide.water:
			box(0,screen_y,882,42,"008bec66")
			if depth==tide.water:
				box(0,screen_y,882,3,"68dbff")
			for i in 21:
				box(i*42+5,screen_y+33,13,2,"7ddcf199")
				box(i*42+18,screen_y+31,7,2,"7ddcf199")
		elif run.Regions.Tide.forecast(tide,depth):
			var warning = tide.phase==run.Regions.Tide.WARNING
			if warning:
				flashing = true
				box(0,screen_y,882,42,Color(1.0,0.56,0.1,0.25+0.10*sin(pulse)))
			else:
				box(0,screen_y,882,42,"17bce827")
			if depth==tide.target:
				for i in 42:
					box(i*21,screen_y,14,4,"ffbf58" if warning else "76caff")
		if boundaries and y%25==0 and y>0:
			box(0,screen_y+38,882,4,"69e2d2")
			for i in 21:
				if run.walkable(Vector2i(i,y)):
					for j in 4:
						box(i*42+19-j*3,screen_y+24+j*3,5+j*6,3,"a1ffed")
	if first==0:
		var x = run.state.goal.x*TILE
		box(x,0,42,42,"987323")
		box(x+3,3,36,36,"402f12")

func floor_tile(x,y,n,p):
	box(x,y,42,42,"111829")
	box(x+1,y+1,41,41,["1c263b","1c263b","1b2438","1a2336"][n%4])
	box(x+2,y+1,39,1,"232e43")
	if n%3 == 1:
		box(x+9+n%15,y+26,5,2,"273248")
		box(x+16+n%15,y+21,3,3,"283346")
	if n%7 == 0:
		box(x+6,y+10,8,2,"121c32")
		box(x+10,y+12,6,2,"121c32")
	if not run.walkable(p+Vector2i.UP):
		box(x,y,42,8,"070e2080")
		box(x,y,42,4,"070e2055")
	if not run.walkable(p+Vector2i.LEFT):
		box(x,y,5,42,"070e203e")

func stone(x,y,n,p):
	var edge = run.walkable(p+Vector2i.DOWN)
	var top = run.walkable(p+Vector2i.UP)
	var base = ["384d70","3c5276","415777","384e70"][n%4]
	box(x,y,42,42,"0d162a")
	box(x+2,y+2,38,38,"233453")
	var h = 27 if edge else 33
	box(x+2,y+2,38,h,base)
	box(x+2,y+2,38,3,"6887a2" if top else "526e92")
	box(x+2,y+5,3,h-3,"486285")
	box(x+5,y+5,11,2,"557093")
	box(x+37,y+6,3,h-4,"314566")
	box(x+3,y+h,36,2,"2e4061")
	if edge:
		box(x+3,y+32,36,5,"273958")
		box(x+6,y+33,3,4,"324564")
	if n%3 == 0:
		box(x+22,y+12,9,3,"344968")
		box(x+18,y+15,6,3,"344968")
	elif n%4 == 1:
		box(x+14,y+18,4,4,"4b6384")
		box(x+21,y+15,4,3,"4b6384")
	if n%5 == 1 or n%9 == 0:
		for i in 3:
			var u = x+4+i*10
			var end = (n*(i+2))%5+1
			box(u,y+2,10,5,"297674")
			for a in end:
				var v = y+5+a*6
				box(u+3,v,3,7,"184457")
				box(u+5*(a%2),v,6,5,"226465")
				box(u+5*(a%2),v,4,3,"51ae8b" if a%2 == 0 else "378e7c")
