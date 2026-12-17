extends Control

const Art = preload("res://ui/pixels.gd")
const TILE = 42
var run

func box(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),Color(color))

func _draw():
	box(-5,-5,892,640,"080f1d")
	draw_rect(Rect2(-3,-3,888,636),Color("324563"),2)
	for y in run.state.map.size():
		for x in run.state.map[y].length():
			var p = Vector2i(x,y)
			var n = (x*37 + y*71 + x*y*29 + y*y*17) % 103
			if run.walkable(p):
				floor_tile(x*TILE,y*TILE,n,p)
			else:
				stone(x*TILE,y*TILE,n,p)
	for p in [Vector2i(5,1),Vector2i(15,1),Vector2i(1,7),Vector2i(19,7),Vector2i(6,11),Vector2i(14,11)]:
		if not run.walkable(p):
			lamp(p.x*TILE,p.y*TILE)
	Art.glow(self,Vector2(441,21),62,"ffba372d")
	Art.stamp(self,Art.GEM,Vector2(429,9),2)
	for i in [-1,1]:
		for j in 3:
			box(439+i*(18+6*j),18+j,4,6-2*j,"e29d49")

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

func lamp(x,y):
	var center = Vector2(x+21,y+16)
	Art.glow(self,center,78,"ff92352e")
	box(x+15,y+16,12,22,"15182b")
	box(x+18,y+17,6,19,"975133")
	box(x+11,y+22,20,6,"502f2e")
	box(x+11,y+22,20,3,"f7a63c")
	Art.glow(self,center,34,"ff8c2290")
	Art.stamp(self,Art.FIRE,Vector2(x+14,y+4),2)
	box(x+9,y+8,2,3,"ffdb69")
	box(x+25,y+1,3,3,"fff0a0")
