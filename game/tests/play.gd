extends SceneTree

const Run = preload("res://core/run.gd")
# Fixed unassisted replay. Only normal movement and FIFO reward selections.
const ROUTE = "UUUUUULLDLLLDLLLULLDLLLULULUURRRDRRRURUUULUUURURRLLLLDULLUUDLLLRURRRRRRRDUDURRRRRDDURURRLDDDRRRDDDRDRDRRRURRRRDDUUURRUUUUURRUULDULLDLDDLLDDLLDDLLDRDDDDRRDDDRDDDRRRRRRUDLLLLLLUUULDDLLLLLLLLLLLLLLURRUURRUURRUURUUUULLLLRUUURUURRRRURRURRRRLLDLLDLULLLUUUDRRRDRRRDRDRRDDRDRRDDRRRRR"
const PRIORITY = ["health","power","ram","length","pierce"]

func _init():
	var run = Run.new()
	var s = run.state
	for code in ROUTE:
		while not s.growth.pending.is_empty():
			for key in PRIORITY:
				var idx = s.growth.pending[0].find(key)
				if idx>=0:
					run.claim(idx)
					break
		if not run.act(run.DIRS["URDL".find(code)]):
			printerr("Route blocked after ",s.turn)
			quit(1)
			return
	print("Turns ",s.turn," kills ",s.kills," level ",s.growth.level," HP ",s.player.hp," gold ",s.gold)
	var cleared = s.foes.is_empty() and s.player.hp>0
	var snapshot = s.duplicate(true)
	var replay = run.rewind() and run.state.foes.size()==1 and run.act(run.DIRS["URDL".find(ROUTE.right(1))]) and run.state==snapshot
	print("Clear and rewind final kill: ",cleared and replay)
	quit(0 if cleared and replay else 1)
