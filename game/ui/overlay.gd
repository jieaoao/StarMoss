extends RefCounted

const AI = preload("res://core/pursuit.gd")
const Nav = preload("res://core/navigation.gd")

# Only recompute debug geometry on input, never in animation frames.
static func refresh(ui):
	var run = ui.run
	var s = run.state
	var v = ui.lab.layers
	ui.markings.clear()
	var reach = {}
	var seen = {}
	var home = {}
	var attacks = {}
	var boundary = {}
	var routes = []
	var warnings = {}
	for f in s.foes:
		if v.warning:
			for p in f.locked:
				warnings[p] = true
		if ui.lab.target not in [-1,f.id]:
			continue
		if v.get("area"):
			home.merge(f.area)
		if v.get("route") and s.rules.movement:
			routes.append([f.pos]+AI.route(run,f))
		if v.get("attack") and s.rules.attacks:
			for d in run.DIRS:
				for p in AI.attack_area(run,f,d):
					attacks[p] = true
		if v.get("sight") or v.get("visible") or v.get("leash"):
			var r = s.rules
			var radius = maxi(r.sight,r.radius+r.leash) if r.limited and not f.wild else maxi(s.map.size(),s.map[0].length())
			var origin = f.home if v.get("leash") and not f.wild else f.pos
			if origin!=f.pos: radius += Nav.distance(origin,f.pos)
			for y in range(maxi(0,origin.y-radius),mini(s.map.size(),origin.y+radius+1)):
				for x in range(maxi(0,origin.x-radius),mini(s.map[y].length(),origin.x+radius+1)):
					var p = Vector2i(x,y)
					if v.get("sight") and Nav.in_range(s,f,p):
						reach[p] = true
					if v.get("visible") and Nav.visible(run,f,p) and (f.wild or not r.tactics or not r.limited or Nav.distance(f.pos,p)<=r.chase_range):
						seen[p] = true
					if v.get("leash") and not f.wild and s.rules.limited and Nav.within_home(s,f,p):
						for d in run.DIRS:
							if not Nav.within_home(s,f,p+d):
								boundary[[p,d]] = true
	var player = {}
	if ui.ranges or (run.state.rules.weapon_version and ui.vision_ui.active(ui)):
		for d in run.DIRS:
			for p in run.weapon.cells(run,d):
				player[p] = run.foe_at(p)!=null
	var tint = "60edd368" if run.can_fire() else "92a7c43a"
	ui.markings = [[home,"358fff52"],[reach,"f9cf423a"],[seen,"82ef9e63"],[attacks,"ff8a317a"],[player,tint],[warnings,"ff224dbb"],routes,boundary,run.Spawn.candidates(run) if v.get("spots") else []]

static func draw(ui):
	var data = ui.markings
	if data.is_empty():
		return
	for p in data[8]:
		ui.draw_circle(ui.cell(p)+Vector2(-8,8),3,Color("5fdbff"))
	if ui.lab.layers.get("line"):
		var y = ui.ORIGIN.y+ui.run.state.hunt.highest*30
		ui.draw_dashed_line(Vector2(ui.ORIGIN.x,y),Vector2(ui.ORIGIN.x+ui.run.state.map[0].length()*30,y),Color(ui.VIOLET),3,8)
	for i in 6:
		for p in data[i][0]:
			var box = Rect2(ui.cell(p)-Vector2(13,13),Vector2(26,26))
			ui.draw_rect(box,Color(data[i][1]))
			if i>=4:
				ui.draw_rect(box,Color("ff9aaa" if i==5 else ("60edd3" if ui.run.can_fire() else "92a7c4")),false,2)
	for route in data[6]:
		for i in range(1,route.size()):
			ui.draw_dashed_line(ui.cell(route[i-1]),ui.cell(route[i]),Color(ui.WHITE),2,5)
	for edge in data[7]:
		var d = Vector2(edge[1])
		var start = ui.cell(edge[0])+d*12
		ui.draw_line(start-d.orthogonal()*12,start+d.orthogonal()*12,Color("bec7d9"),2)

static func labels(ui):
	if not ui.markings.is_empty():
		for target in ui.markings[4][0]:
			if ui.markings[4][0][target]:
				var mark = ui.cell(target)+Vector2(-10,6)
				ui.draw_colored_polygon([mark+Vector2.UP*6,mark+Vector2.RIGHT*5,mark+Vector2.DOWN*6,mark+Vector2.LEFT*5],Color(ui.TEAL if ui.run.can_fire() else ui.MUTED))
	var moving = {}
	for e in ui.prediction:
		if e.type=="pursue" and ui.lab.target in [-1,e.id]:
			moving[e.id] = true
			var along = Vector2(e.to-e.from)
			var side = along.orthogonal()
			var pt = ui.cell(e.from)+along*24
			ui.draw_colored_polygon([pt,pt-along*10+side*5,pt-along*10-side*5],Color(ui.GOLD))
	for f in ui.run.state.foes:
		if ui.lab.target not in [-1,f.id]:
			continue
		var p = ui.cell(f.pos)
		if ui.intents and not moving.has(f.id):
			ui.draw_circle(p+Vector2(-10,8),3,Color(ui.GOLD))
		var layers = ui.lab.layers
		if layers.get("known") and f.known!=null:
			var last = ui.cell(f.known)
			ui.draw_line(last-Vector2(8,0),last+Vector2(8,0),Color(ui.TEAL),3)
			ui.draw_line(last-Vector2(0,8),last+Vector2(0,8),Color(ui.TEAL),3)
		var dest = f.target if f.target!=null else (f.goal if f.mode=="patrol" else (f.home if f.mode=="return" else f.last))
		if f.role: dest = f.target
		if layers.get("target") and dest!=null and not f.warning:
			ui.draw_rect(Rect2(ui.cell(dest)-Vector2(11,11),Vector2(22,22)),Color(ui.GOLD),false,2)
		var parts = []
		if layers.get("role") and f.role: parts.append(AI.Tactics.title(f,ui.run.state.rules))
		if layers.get("permits"):
			if f.wild: parts.append("猎攻" if f.slot or f.warning else "猎")
			elif f.tired: parts.append("疲劳")
			elif f.slot or f.warning: parts.append("追攻")
			elif f.last!=null: parts.append("追")
			elif f.sees: parts.append("见")
		if layers.get("memory") and not f.sees and f.known!=null:
			var r = ui.run.state.rules
			parts.append("忆"+str(maxi(0,r.memory_steps+r.sweep_steps-f.lost)))
		if ui.cam.scale>=0.65 and not parts.is_empty():
			var note = " ".join(parts)
			var w = note.length()*13+4
			ui.rect(p.x-w*0.5,p.y+12,w,16,ui.INK)
			ui.center(p.x,p.y+25,note,12,ui.GOLD)
		var marked = ui.lab.layers.get("group") and (f.last!=null or f.warning)
		if (ui.lab.layers.get("mode") or marked) and ui.cam.scale>=0.65:
			ui.rect(p.x-16,p.y-31,32,16,ui.INK)
			ui.center(p.x,p.y-17,AI.label(f,ui.run.state.rules),13,ui.RED if f.warning else (ui.TEAL if f.waiting else ui.WHITE))
