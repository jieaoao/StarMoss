extends "res://ui/hud.gd"

const RunModel = preload("res://core/run.gd")
const Arena = preload("res://ui/arena.gd")
const Audio = preload("res://ui/audio.gd")
const ORIGIN = Vector2(40,172)
const HUNTER = [".....tttt......","....twwwwt.....","...ttkkkktt....","..ttkkkkkktt...","..tkkkwwkkkt...","..tkkwyywkkt...","..tkkkwwkkkt...","..ttkkkkkktt...",".tcttkkkkttct..","tcccttttttccct.",".tctctcctctct..","..t.ctcctc.t...","....t.tt.t.....","......tt......."]
const DIRECTIONS = {
	KEY_UP:Vector2i.UP, KEY_W:Vector2i.UP, KEY_LEFT:Vector2i.LEFT, KEY_A:Vector2i.LEFT,
	KEY_DOWN:Vector2i.DOWN, KEY_S:Vector2i.DOWN, KEY_RIGHT:Vector2i.RIGHT, KEY_D:Vector2i.RIGHT
}
var arena = Arena.new()
var audio = Audio.new()
var old_positions = {}
var age = 1.0
var effect = ""
var hint = ""
var prediction = []

func _ready():
	run = RunModel.new()
	arena.run = run
	arena.name = "Arena"
	arena.position = ORIGIN
	arena.show_behind_parent = true
	add_child(arena)
	add_child(audio)
	refresh()
	get_window().min_size = Vector2i(800,500)
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	# Fit small laptop displays without hiding the bottom controls.
	if DisplayServer.get_name() != "headless":
		var area = DisplayServer.screen_get_usable_rect(get_window().current_screen)
		var ratio = minf(1.0,minf((area.size.y-70)/800.0,(area.size.x-32)/1280.0))
		if ratio < 1:
			get_window().size = Vector2i(Vector2(1280,800)*ratio)
			get_window().move_to_center()

func _process(delta):
	if age < 1.2:
		age += delta
		queue_redraw()

func zone_at(pos):
	for id in zones:
		if zones[id].has_point(pos):
			return id
	return ""

func _input(event):
	if event is InputEventMouseMotion:
		var id = zone_at(event.position)
		if hover != id:
			hover = id
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		command(zone_at(event.position))
	elif event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed() and not event.alt_pressed:
		var code = event.keycode
		if overlay == "" and code in DIRECTIONS:
			step(DIRECTIONS[code])
		elif code == KEY_TAB:
			command("stats")
		elif code == KEY_U:
			command("reward")
		elif overlay == "reward" and code in [KEY_1,KEY_2,KEY_3]:
			command("pick"+str(code-KEY_1))
		elif code == KEY_Z:
			command("undo")
		elif code == KEY_R:
			command("again" if overlay in ["ended","reset","won"] else "reset")
		elif code == KEY_F2:
			command("debug")
		elif code == KEY_Q:
			command("range")
		elif code == KEY_E:
			command("intent")
		elif code == KEY_ESCAPE:
			command("cancel")
		elif code in [KEY_ENTER,KEY_KP_ENTER]:
			command("claim" if overlay=="reward" else ("end" if overlay == "dead" else "again"))

func command(id):
	if id == "":
		return
	if overlay == "" and id not in ["stats","debug","reward","audio","undo","reset","range","intent","cancel"]:
		return
	if overlay == "stats" and id not in ["stats","cancel"]:
		return
	if overlay == "reward" and id not in ["cancel","reward","pick0","pick1","pick2","claim"]:
		return
	if overlay == "dead" and id not in ["undo","end"]:
		return
	if overlay == "won" and id not in ["undo","again"]:
		return
	if overlay == "ended" and id != "again":
		return
	if overlay == "reset" and id not in ["cancel","again"]:
		return
	if overlay == "debug" and id in ["undo","again","audio","reward","stats"]:
		return
	match id:
		"stats":
			overlay = "" if overlay=="stats" else "stats"
		"reward":
			if not run.state.growth.pending.is_empty():
				selected = -1
				overlay = "" if overlay=="reward" else "reward"
		"pick0","pick1","pick2":
			selected = int(id.right(1))
		"claim":
			if selected >= 0 and run.claim(selected):
				overlay = ""
				selected = -1
				animate("kill","强化生效 · 回溯历史已清空")
		"cancel":
			overlay = ""
		"debug":
			overlay = "" if overlay=="debug" else "debug"
		"undo":
			if run.rewind():
				overlay = ""
				arena.queue_redraw()
				animate("rewind","已回溯 1 步")
		"reset":
			overlay = "reset"
		"again":
			if overlay in ["ended","reset","won"]:
				run.reset()
				arena.queue_redraw()
				overlay = ""
				animate("","")
		"end":
			if overlay == "dead":
				run.finish()
				overlay = "ended"
		"audio":
			sound = not sound
			if sound:
				audio.play("move")
		"range":
			ranges = not ranges
			animate("","当前朝向射程" if ranges else "")
		"intent":
			intents = not intents
			animate("","假设原地不动 · 圆点表示等待" if intents else "")
		"bounds":
			arena.boundaries = not arena.boundaries
		_:
			if overlay == "debug":
				var changed = false
				if id.contains(":"):
					var pair = id.split(":")
					changed = run.debug_edit(pair[0],int(pair[1]))
				elif id in ["spawn","invincible","xp","hunter","fog"]:
					changed = run.debug_edit(id)
				elif id.ends_with("+") or id.ends_with("-"):
					changed = run.debug_edit(id.left(-1),1 if id.ends_with("+") else -1)
				animate("","调试已生效" if changed else "已达到限制或没有空位")
	refresh()

func refresh():
	prediction = run.forecast() if intents else []
	arena.first = clampi(run.state.player.pos.y-6,0,run.state.map.size()-13)
	arena.queue_redraw()
	queue_redraw()

func step(dir):
	old_positions.clear()
	var s = run.state
	old_positions[0] = s.player.pos
	for foe in s.foes:
		old_positions[foe.id] = foe.pos
	if not run.act(dir):
		animate("wall","墙体阻挡 · 未消耗行动")
	else:
		var cue = "move"
		for e in run.events:
			if e.type == "hit":
				if e.id == 0 and e.loss:
					cue = "hurt"
				elif cue == "move":
					cue = "hit"
			if e.type == "kill" and cue != "hurt":
				cue = "kill"
		var message = ""
		for event in run.events:
			if event.type == "xp" and event.levels > 0:
				message = "升至 %d 级 · 按 U 领取强化" % s.growth.level
		for event in run.events:
			if event.type=="arrival":
				message = "初入第 %d 区 · 强化奖励 +1" % event.zone
			elif event.type=="danger":
				message = "第 %d 区危险 %d · %s" % [event.zone,event.level,run.Regions.EFFECT[event.level]]
			elif event.type=="hunter":
				message = "第 %d 区 · 穿墙追猎者已出现！" % event.zone
			elif event.type=="poison" and not message:
				message = "身处毒雾 · 请尽快离开"
			elif event.type=="bean" and event.rich and not message:
				message = "高价值豆 · 经验 +%d" % (s.rules.bean_xp*s.rules.rich_factor)
		animate(cue,message)
		if not s.player.hp:
			overlay = "dead"
		elif s.won:
			overlay = "won"
	refresh()

func animate(cue, message):
	effect = cue
	hint = message
	age = 0
	if sound and cue:
		audio.play(cue)
	queue_redraw()

func cell(pos):
	return ORIGIN + Vector2(pos.x,pos.y-arena.first)*42 + Vector2(21,21)

func visible_row(pos):
	return pos.y>=arena.first and pos.y<arena.first+13

func location(actor):
	if effect in ["move","hit","kill","hurt"] and age < 0.1 and old_positions.has(actor.id):
		return cell(old_positions[actor.id]).lerp(cell(actor.pos),1.0-pow(1.0-age*10,3)).round()
	return cell(actor.pos)

func _draw():
	if not run:
		return
	var s = run.state
	var hero = s.player
	for pos in s.beans:
		if not visible_row(pos):
			continue
		var point = cell(pos)
		if s.beans[pos] == "h":
			Art.stamp(self,Art.HEART,point-Vector2(10,8),2)
		elif s.beans[pos]=="G":
			draw_colored_polygon([point+Vector2(0,-13),point+Vector2(12,0),point+Vector2(0,13),point+Vector2(-12,0)],Color("eba539"))
			rect(point.x-5,point.y-5,10,10,"fff5a8")
		else:
			rect(point.x-4,point.y-4,8,8,GOLD)
			rect(point.x-3,point.y-3,3,3,"fff5cd")
	if ranges and hero.cooldown == 0:
		for pos in run.weapon.cells(run,hero.dir):
			if not visible_row(pos):
				continue
			draw_rect(Rect2(cell(pos)-Vector2(19,19),Vector2(38,38)),Color("64ead438"))
			draw_rect(Rect2(cell(pos)-Vector2(19,19),Vector2(38,38)),Color("4eb5b0"),1)
	if age < 0.23 and effect in ["move","hit","kill","hurt"]:
		for e in run.events:
			if e.type == "attack":
				for p in e.cells:
					if not visible_row(p):
						continue
					var v = Vector2(hero.dir)*21
					var c = Color(TEAL,1.0-age/0.23)
					draw_line(cell(p)-v,cell(p)+v,Color(TEAL,c.a*0.25),16)
					draw_line(cell(p)-v,cell(p)+v,c,5)
	for foe in s.foes:
		if not visible_row(foe.pos):
			continue
		var pt = location(foe)
		Art.glow(self,pt,35,"f850611e")
		draw_rect(Rect2(pt+Vector2(-14,12),Vector2(28,5)),Color("0c1322"))
		if foe.hunter:
			Art.glow(self,pt,32,"00ffc96a")
			Art.stamp(self,HUNTER,pt-Vector2(15,14),2)
		else:
			Art.stamp(self,Art.BEAST,pt-Vector2(16,16),2)
		rect(pt.x-14,pt.y-20,28,6,"0b1120")
		rect(pt.x-13,pt.y-19,ceil(26*foe.hp/foe.max_hp),4,TEAL if foe.hunter else RED)
		if foe.max_hp == 2:
			rect(pt.x,pt.y-19,1,4,INK)
		if intents and foe.home==s.current and foe.wait > 1:
			draw_circle(pt+Vector2(0,17),3,Color(GOLD))
	if intents:
		for e in prediction:
			if e.type == "pursue" and visible_row(e.from):
				var along = Vector2(e.to-e.from)
				var side = along.orthogonal()
				var pt = cell(e.from)+along*30
				draw_colored_polygon([pt,pt-along*11+side*7,pt-along*11-side*7],Color(RED))
	var at = location(hero)
	Art.glow(self,at,58,"ffbe3f34")
	draw_rect(Rect2(at-Vector2(19,19),Vector2(38,38)),Color("ffc43528"))
	draw_rect(Rect2(at-Vector2(19,19),Vector2(38,38)),Color("edbd4877"),2)
	Art.stamp(self,Art.HERO,at-Vector2(16,16),2,null,hero.dir==Vector2i.LEFT)
	for i in 4:
		rect(at.x-7+i*2,at.y-30+i*2,14-i*4,2,GOLD)
	draw_effects()
	rect(36,163,890,5,"090e1a")
	draw_hud()
	if hint and (age < 1.1 or hint.begins_with("第 ") or hint.begins_with("初入")) and overlay in ["","debug"]:
		var x = 640 if overlay else 481
		var y = 707 if overlay else 737
		if not overlay:
			x = 1082
		var important = hint.begins_with("第 ")
		panel(x-163,y,326,40,"502340" if important else INK,RED if important else RIM)
		center(x,y+26,hint,16,GOLD if important else TEAL,true)

func draw_effects():
	if age > 0.46:
		return
	var alpha = 1.0 - age/0.46
	if effect in ["hurt","rewind"]:
		draw_rect(Rect2(ORIGIN,Vector2(882,546)),Color(RED if effect=="hurt" else TEAL,alpha*0.18))
	if effect not in ["move","hit","kill","hurt"]:
		return
	for e in run.events:
		if e.has("pos") and not visible_row(e.pos):
			continue
		if e.type == "hit":
			var pos = cell(e.pos)
			center(pos.x,maxf(188,pos.y-14-age*47),"-"+str(snappedf(e.loss,0.01)) if e.loss else "无敌",21,Color(RED if e.id==0 else GOLD,alpha),true)
		elif e.type == "kill":
			for i in 8:
				var spot = cell(e.pos)+Vector2.from_angle(i*PI/4)*(7+age*54)
				rect(spot.x,spot.y,5,5,Color(GOLD,alpha))
