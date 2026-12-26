extends SceneTree
const A = preload("res://scenes.gd")
func _init():
	var b = A.read(A.BUILTIN)
	for start in [0,76,83,99]:
		var run = A.restore(b,start)
		var profile = A.Profiles.defaults()
		# Retain the template baseline, replacing only the newly introduced rules.
		profile.rules = A.Profiles.base_rules(run.state)
		profile.rules.staged = true
		profile.rules.dual = true
		profile.rules.time_v2 = true
		profile.rules.weapon_version = true
		profile.rules.weapons_enabled = true
		profile.rules.anchor_enabled = true
		profile.rules.insight_enabled = true
		profile.caps = {"spawn_cap":run.state.rules.spawn_cap,"wild_cap":run.state.rules.wild_cap}
		A.configure(run,profile)
		var s = run.state
		var reason = "end"
		var first = -1
		for i in range(start,b.route.length()):
			for idx in b.claims.get(i,[]):
				if not run.claim(idx): reason = "unavailable upgrade"
			if reason!="end": break
			if not A.act(run,b.route[i]):
				reason = "invalid action"
				break
			if first<0 and s.hunt.phase=="active": first=s.turn
			if s.player.hp<=0:
				reason = "death"
				break
			if s.board.exits.has(s.player.pos):
				reason = "exit"
				break
		print("923 start ",start," stop ",s.turn," ",reason," first active ",first," hp ",s.player.hp," phase ",s.hunt.phase)
	quit()
