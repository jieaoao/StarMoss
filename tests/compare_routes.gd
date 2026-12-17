extends SceneTree
# Run the same script with either project selected via --path.
const Run = preload("res://core/run.gd")
const Route = preload("res://tests/route.gd")
const VIA = [
	[],
	[Vector2i(19,53),Vector2i(1,26),Vector2i(3,3)],
	[Vector2i(15,24),Vector2i(1,23),Vector2i(19,23)],
	[Vector2i(15,24),Vector2i(1,23),Vector2i(19,23),Vector2i(15,25)]
]

func route_to(run, dest):
	# Compute paths on a disposable copy. No changes to the live board or goal.
	var copy = Run.new()
	copy.state = run.state.duplicate(true)
	copy.state.goal = dest
	return Route.path(copy)

func simulate(via):
	var run = Run.new()
	var s = run.state
	var exposed = []
	var actions = ""
	for dest in via+[s.goal]:
		var path = route_to(run,dest)
		for d in path:
			var old = s.player.pos
			for i in 12:
				var accepted = run.act(d)
				assert(accepted)
				actions += "URDL"[run.DIRS.find(d)]
				for e in run.events:
					if e.type in ["water","poison"]:
						exposed.append(s.turn)
				if s.player.hp<=0 or s.won:
					break
				while not s.growth.pending.is_empty():
					var k = Route.choose(run)
					var ok = run.claim(k)
					assert(ok)
					actions += str(k+1)
				if s.player.pos!=old:
					break
			if s.player.hp<=0 or s.won:
				break
		if s.player.hp<=0 or s.won:
			break
		assert(s.player.pos==dest)
	print("via ",via," won ",s.won," hp ",s.player.hp," turn ",s.turn," level ",s.growth.level,
		" exposure ",exposed," zones ",s.regions.map(func(r):return r.steps)," where ",s.player.pos)
	print("inputs ",actions)

func _init():
	for via in VIA:
		simulate(via)
	quit()
