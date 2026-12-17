extends RefCounted

# Hand-placed 16px sprites. Dots are transparent.
const HERO = [
	"......kkk.......",
	"....kkwwykk.....",
	"...kwyyyyyyk....",
	"..kwyyyyyyook...",
	"..kyyoooooook...",
	".kyookkkkkkook..",
	".kyokbbbbbkbok..",
	".kookbwbbwbkok..",
	"..kokbwbbwbkk...",
	".ttkkbbbbbbk....",
	"tccktttttttck...",
	"..kykcctcckyk...",
	"..kokyyoyykok...",
	"...kkookookk....",
	"...kbbkkbbk.....",
	"...kkk..kkk....."]
const BEAST = [
	"................",
	".kk..........kk.",
	".kwk........kwk.",
	".kwwkkrrrrkkwwk.",
	".kyoorrpprooyyk.",
	"..krrppppprrrk..",
	".krrrprrrrrrrrk.",
	".krrkkrrrrkkrrk.",
	"kdrkbwkkkkwbkrdk",
	"kdrkbwwbbwwbkrdk",
	".kdkbbbbbbbbkdk.",
	"..krkwbbbbwkrk..",
	"..kdrkkkkkkrdk..",
	"..kdddk..kdddk..",
	"...kkk....kkk...",
	"................"]
const HEART = ["..rr..rr..",".rpprrrrr.","rprrrrrrrr","rrrrrrrrrr",".rrrrrrrd.","..rrrrrd..","...rrrd...","....dd...."]
const BLADE = [".........ww","........wtw",".......wtw.","......wtw..",".....wtw...","..y.wtw....","..oytw.....","...oyo.....","..o..yy....",".y.........","o.........."]
const BOW = ["......t....",".......t...","........t..",".........t.","tt.tttttttt",".........t.","........t..",".......t...","......t...."]
const TIME = ["....ttttt...","..tt.....t..",".t........t.","t....t.....t","t....t.....t","t....ttt...t","t..........t","tt........t.","t.t......t..","tttt.tttt..."]
const GEM = [".....yy.....","....ywwy....","...yw..wy...","..yw.yy.wy..",".yw.ywwy.wy.","yw.ywwwwy.wy","oy.ywwwwy.yo",".oy.ywwy.yo.","..oy.yy.yo..","...oy..yo...","....oyyo....",".....oo....."]
const FIRE = ["...y...","..yy...","..yy.y.",".oyooy.",".oywyo.","oywwyyo","oywwyyo",".oyyyo.","..ooo.."]
const COLORS = {"k":"0b1020","b":"212439","w":"fff5cf","y":"ffcf49","o":"db792b",
	"t":"65f6d4","c":"159891","r":"f25567","p":"ff9390","d":"af304b"}

static func stamp(canvas, sprite, at: Vector2, scale: int, tint = null, mirror = false):
	for y in sprite.size():
		var row = sprite[y]
		for x in row.length():
			var code = row[x]
			if code != ".":
				var dx = row.length()-1-x if mirror else x
				canvas.draw_rect(Rect2(at + Vector2(dx,y)*scale,Vector2.ONE*scale), Color(COLORS[code]) if tint == null else tint)

static func glow(canvas, center, size, color):
	for i in range(1,9):
		var c = Color(color)
		c.a *= 0.125
		canvas.draw_circle(center, size*i/8.0, c)
