extends "res://ui/hud.gd"

const RunModel = preload("res://core/run.gd")
const Arena = preload("res://ui/arena.gd")
const Audio = preload("res://ui/audio.gd")
const ORIGIN = Vector2(28,88)
const DIRECTIONS = {
	KEY_UP:Vector2i.UP, KEY_W:Vector2i.UP, KEY_LEFT:Vector2i.LEFT, KEY_A:Vector2i.LEFT,
	KEY_DOWN:Vector2i.DOWN, KEY_S:Vector2i.DOWN, KEY_RIGHT:Vector2i.RIGHT, KEY_D:Vector2i.RIGHT
}
const WorldUI = preload("res://ui/world_ui.gd")
var scenes = preload("res://ui/scenario_panel.gd").new()
var atlas = preload("res://ui/atlas.gd").new()
var cam = preload("res://ui/camera.gd").new()
var profiles = preload("res://ui/presets.gd").new()
var fixed_test = false
var transition = ""
var fade = 0.0
var picked = ""
var drawing_world = false
var arena = Arena.new()
var audio = Audio.new()
var old_positions = {}
var age = 1.0
var effect = ""
var hint = ""
var prediction = []

func _ready():
	get_window().focus_exited.connect(func(): time_ui.release_focus())
	run = RunModel.new()
	if not fixed_test: run.campaign()
	arena.run = run
	arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena.position = ORIGIN
	arena.show_behind_parent = true
	add_child(arena)
	add_child(audio)
	reset_view()
	profiles.setup(self)
	scenes.setup(self)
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
	if time_ui.pressed_at>=0: time_ui.poll(self)
	if intel.notice and Time.get_ticks_msec()>=intel.notice_until:
		intel.notice = ""
		queue_redraw()
	energy_flash = maxf(0,energy_flash-delta*3.5)
	if transition: queue_redraw()
	if age < 1.2:
		age += delta
		queue_redraw()

func zone_at(pos):
	for id in zones:
		if zones[id].has_point(pos):
			return id
	return ""

func reset_view():
	reverse.clear()
	time_ui.reset()
	vision_ui.reset()
	intel.clear()
	intel.notice = ""
	cam.reset(run.state)
	arena.size = cam.extent
	lab.target = -1
	picked = ""
	old_positions.clear()
	animate("","")
	arena.queue_redraw()
	atlas.sync(run.state)
	scenes.start(run.state)

func adjust_camera():
	cam.sync(run.state)
	arena.position = cam.offset
	if arena.scale.x!=cam.scale or arena.small!=(cam.scale<0.65 and not run.state.board.is_empty()):
		arena.scale = Vector2.ONE*cam.scale
		arena.small = cam.scale<0.65 and not run.state.board.is_empty()
		arena.queue_redraw()
	queue_redraw()

func _input(event):
	if transition:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_V:
			intel.tell(self,"切换区域时无法发动洞察")
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE and not event.pressed: cam.dragging = false
	for field in [scenes.title,scenes.note]:
		if field.has_focus() and event is InputEventKey:
			if event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_F2]:
				field.release_focus()
				get_viewport().set_input_as_handled()
			return
	if profiles.field.has_focus() and event is InputEventKey:
		if event.pressed and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
			profiles.field.release_focus()
			get_viewport().set_input_as_handled()
		return
	if overlay=="debug" and lab.tab==10 and profiles.wheel(event): return
	if overlay=="debug" and lab.tab==9 and atlas.key_input(self,event): return
	if run.state.rules.time_v2 and time_ui.input(self,event): return
	if overlay=="" and cam.input(event,run.state):
		adjust_camera()
		return
	if event is InputEventMouseMotion:
		var id = zone_at(event.position)
		if hover != id:
			hover = id
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id = zone_at(event.position)
		if event.double_click and (id=="scan" or overlay=="scan" or intel.visible(run.state)): return
		if scenes.title.visible:
			for field in [scenes.title,scenes.note]:
				if field.get_rect().has_point(event.position): return
				field.release_focus()
		if overlay=="debug" and lab.tab==10 and profiles.field.visible and profiles.field.get_rect().has_point(event.position): return
		if overlay=="" and id=="":
			if not cam.FRAME.has_point(event.position): return
			var pos = cam.tile(event.position)
			if vision_ui.active(self):
				vision_ui.choose(self,pos)
				return
			if intel.visible(run.state):
				intel.select_mark(self,pos)
				return
			picked = WorldUI.describe(run,pos)
			var f = run.foe_at(pos)
			lab.target = f.id if f and f.id!=lab.target else -1
			refresh()
		else:
			command(id)
	elif event is InputEventKey and event.pressed and not event.echo and not event.is_command_or_control_pressed() and not event.alt_pressed:
		var code = event.keycode
		if armory.key(self,code): return
		if code==KEY_V:
			command("scan")
		elif overlay=="scan" and code in [KEY_ENTER,KEY_KP_ENTER]:
			command("scan_confirm")
		elif overlay=="" and code==KEY_ESCAPE and intel.visible(run.state):
			command("scan")
		elif overlay == "" and code in DIRECTIONS:
			step(DIRECTIONS[code],"attack" if code in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT] else "move")
		elif overlay=="" and code==KEY_SPACE:
			step(Vector2i.ZERO,"wait")
		elif code==KEY_F and overlay=="":
			interact()
		elif code == KEY_C:
			command("stats")
		elif code == KEY_U:
			command("reward")
		elif overlay == "reward" and code in [KEY_1,KEY_2,KEY_3]:
			command("pick"+str(code-KEY_1))
		elif code == KEY_Z:
			command("undo")
		elif code in [KEY_B,KEY_N]:
			if not run.state.rules.time_v2: command("anchor_cover" if code==KEY_B else "anchor_return")
		elif code==KEY_T and overlay=="dead" and run.state.rules.time_v2:
			command("anchor_return")
		elif code == KEY_R:
			command("again" if overlay in ["ended","reset","final"] else "reset")
		elif code == KEY_F2:
			command("debug")
		elif code == KEY_Q:
			command("range")
		elif code == KEY_E:
			if overlay=="debug" or not run.state.rules.time_v2: command("intent")
		elif code == KEY_ESCAPE:
			command("cancel")
		elif code in [KEY_ENTER,KEY_KP_ENTER]:
			if overlay in ["anchor_cover","anchor_return"]: command("anchor_confirm")
			else: command("claim" if overlay=="reward" else ("end" if overlay == "dead" else "again"))

func anchor_command(id):
	var s = run.state
	if overlay in ["anchor_cover","anchor_return"]:
		if id=="cancel":
			overlay = "dead" if s.player.hp<=0 else ""
		elif id=="anchor_confirm":
			if overlay=="anchor_cover":
				if run.Anchor.cover(s):
					scenes.mark_anchor(s,"主动覆盖")
					animate("","已覆盖锚点 · 奖励不变")
			elif run.Anchor.restore(run):
				reverse.build(self,s,[],true)
				if run.state.rules.time_v2:
					scenes.retry_round(run.state)
				else:
					scenes.record(run.state,"undo")
					scenes.mark_anchor(run.state,"返回锚点")
				cam.follow = true
				old_positions.clear()
				picked = ""
				selected = -1
				lab.target = -1
				arena.queue_redraw()
				animate("rewind","已重试本轮 · 额外奖励折减" if run.state.rules.time_v2 else "已返回锚点 · 本轮额外奖励折减")
			overlay = "dead" if run.state.player.hp<=0 else ""
		else: return
	elif overlay=="" and id=="anchor_cover" and run.Anchor.can_cover(s):
		overlay = id
	elif overlay in ["","dead"] and id=="anchor_return" and run.Anchor.available(s):
		overlay = id
	else: return
	refresh()

func interact():
	var s = run.state
	if s.board.is_empty() or s.player.hp<=0: return
	if scenes.active:
		animate("","测试场景 · 不跨区，F2 可保存分支")
		return
	if s.board.exits.has(s.player.pos):
		if s.board.kind=="boss" and not s.defeated:
			animate("","先到首领图标按 F 模拟击败")
		else:
			overlay = "exit"
	elif s.board.nodes.has(s.player.pos):
		overlay = "facility"
	queue_redraw()

func travel():
	var s = run.state
	transition = run.World.title(s.board.exits[s.player.pos])
	overlay = ""
	var tween = create_tween()
	tween.tween_property(self,"fade",1.0,0.16)
	await tween.finished
	if run.World.travel(run):
		var draft = atlas.draft
		reset_view()
		if profiles.dirty:
			atlas.pending = profiles.config.duplicate(true)
			atlas.draft = draft
		refresh()
	else:
		transition = ""
		fade = 0
		animate("","生成失败，已保留原区域")
		return
	await get_tree().create_timer(0.24).timeout
	tween = create_tween()
	tween.tween_property(self,"fade",0.0,0.18)
	await tween.finished
	transition = ""
	if run.state.ended: overlay = "final"
	queue_redraw()

func command(id):
	if transition: return
	if armory.action(self,id): return
	if run.state.rules.time_v2 and time_ui.command(self,id):
		reverse.clear()
		return
	if overlay=="scan" or id in ["scan","scan_confirm"]:
		if transition: intel.tell(self,"切换区域时无法发动洞察")
		else: intel.handle(self,id)
		return
	if overlay in ["anchor_cover","anchor_return"] or id in ["anchor_cover","anchor_return","anchor_confirm"]:
		anchor_command(id)
		return
	if id=="open_slots": id="tab10"
	if id=="sc_back": id="tab13"
	if scenes.active and id in ["reset","restart_current","again"] and overlay in ["","debug","ended","dead","reset"]:
		scenes.reset(self)
		return
	if scenes.active and overlay in ["dead","ended"] and id=="debug":
		overlay="debug"
		lab.tab=13
		scenes.scan()
		refresh()
		return
	if overlay=="debug" and id.begins_with("sc_"):
		scenes.action(self,id.substr(3))
		refresh()
		return
	if scenes.active and overlay=="debug":
		if id in ["tab8","tab9","tab10","tab11"] or id.begins_with("slot") or id.begins_with("map_") or id.begins_with("plan") or id.begins_with("preset"): return
		if scenes.anchor.mode!=2 and not (id.begins_with("tab") or id.begins_with("view_") or id in ["debug","cancel","range","intent"]): return
	if overlay=="debug" and id.begins_with("arms_") and lab.tab==14:
		armory.tune(self,id)
		return
	if overlay=="final":
		if id=="again":
			if not profiles.restart(self): return
			overlay = ""
			refresh()
		elif id in ["next_record","prev_record"]:
			atlas.page += 1 if id=="next_record" else -1
			queue_redraw()
		return
	if overlay in ["exit","facility"]:
		if id=="again":
			if overlay=="exit":
				travel()
				return
			if run.state.board.nodes.get(run.state.player.pos)=="首领":
				run.state.defeated = true
				animate("","模拟击败首领 · 顶部出口已开放")
		elif id!="cancel": return
		overlay = ""
		refresh()
		return
	if overlay=="report" and id in ["next_record","prev_record"]:
		atlas.page += 1 if id=="next_record" else -1
		queue_redraw()
		return
	if id == "":
		return
	if overlay == "" and id not in ["unselect","stats","debug","reward","audio","undo","reset","range","intent","cancel"]:
		return
	if overlay in ["report","complete"] and id not in ["undo","cancel","again","stats"]:
		return
	if overlay == "stats" and id not in ["stats","cancel","report"]:
		return
	if overlay == "reward" and id not in ["cancel","reward","pick0","pick1","pick2","claim"]:
		return
	if overlay == "dead" and id not in ["undo","end"]:
		return
	if overlay == "ended" and id != "again":
		return
	if overlay == "reset" and id not in ["cancel","again"]:
		return
	if overlay=="debug" and id=="cancel" and profiles.plan>=0:
		profiles.plan = -1
		queue_redraw()
		return
	if overlay=="debug" and id=="cancel" and profiles.pending!="":
		profiles.pending = ""
		queue_redraw()
		return
	if overlay=="debug" and id in ["cancel","debug","reset","restart_current"]: profiles.close()
	if overlay == "debug" and id in ["undo","again","audio","reward","stats"]:
		return
	match id:
		"unselect":
			lab.target = -1
		"report":
			overlay = "report"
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
				scenes.record(run.state,selected)
				if not run.state.rules.time_v2 and not run.state.anchor.is_empty(): scenes.mark_anchor(run.state,"强化后锚点")
				overlay = ""
				selected = -1
				animate("kill","强化生效 · 回溯历史已清空")
		"cancel":
			overlay = ""
		"debug":
			intel.notice = ""
			overlay = "" if overlay=="debug" else "debug"
			if overlay=="debug" and lab.tab==10: profiles.open(self)
			animate("","")
		"undo":
			var old = run.state
			var log_events = run.history.logs.back() if run.history.logs else []
			if run.rewind():
				intel.notice = ""
				reverse.build(self,old,log_events)
				vision_ui.reset()
				scenes.record(run.state,"undo")
				picked = ""
				overlay = ""
				arena.queue_redraw()
				animate("rewind","" if reverse.active else "已回溯 1 步")
			elif run.state.rules.time_v2 and overlay=="":
				intel.tell(self,"已回到推演起点" if run.state.deep else "没有可回退的历史")
		"reset","restart_current":
			overlay = "reset"
		"again":
			if overlay in ["complete","report"]:
				overlay = ""
			elif overlay in ["ended","reset"]:
				if not profiles.restart(self):
					overlay = ""
					animate("","重开失败，已保留当前局")
					refresh()
					return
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
			animate("","四向射程 · 菱形标出目标" if ranges else "")
		"intent":
			intents = not intents
			animate("","假设原地不动 · 圆点表示不移动" if intents else "")
		_:
			if overlay == "debug":
				var before = run.state
				var msg = ""
				if id.begins_with("plan"):
					msg = profiles.compare(self,id)
				elif id.begins_with("slot"):
					msg = profiles.action(self,id)
				elif id.begins_with("preset"):
					var mode = int(id.right(1))
					msg = lab.MODES[mode]+" · 已重开" if profiles.restart(self,mode) else "重开失败"
				else:
					msg = atlas.edit(self,id) if id.begins_with("map_") else lab.edit(run,id,Input.is_key_pressed(KEY_SHIFT))
					if not id.begins_with("map_"): atlas.entering = false
					if id.begins_with("tab"):
						profiles.close()
						if lab.tab==10: profiles.open(self)
					else:
						if not is_same(before,run.state):
							var prior = atlas.pending
							reset_view()
							if run.legacy: atlas.pending = prior
						if not msg.begins_with("生成失败") and not msg.begins_with("没有可用") and not msg.begins_with("最终阶段"):
							if not scenes.active:
								profiles.changed(self,id)
								if msg=="已生效" and not scenes.trail.is_empty(): scenes.A.mark(scenes.trail,run.state,"参数修改")
							elif msg=="已生效": scenes.capture_edit(run)
				animate("",msg)
				arena.queue_redraw()
	if overlay=="debug" and id in ["range","intent"] and not scenes.active: profiles.autosave(self)
	refresh()

func refresh():
	if run.state.insight.is_empty(): intel.clear()
	vision_ui.refresh(self)
	var showing = overlay=="debug" and lab.tab==13
	if showing and not scenes.title.visible: scenes.scan()
	scenes.fields(showing)
	if scenes.active and run.state.player.hp<=0 and overlay=="": overlay="dead"
	adjust_camera()
	if not lab.focus(run.state):
		lab.target = -1
	prediction = run.forecast() if intents else []
	Overlay.refresh(self)
	queue_redraw()

func step(dir,kind,confirmed=false):
	if overlay!="" or transition: return
	reverse.clear()
	if not confirmed and time_ui.prompt(self,dir,kind): return
	picked = ""
	old_positions.clear()
	var s = run.state
	old_positions[0] = s.player.pos
	for foe in s.foes:
		old_positions[foe.id] = foe.pos
	var energy_before = s.player.energy
	if not run.act(dir,kind,confirmed):
		animate("wall","能量不足 · 移动回能" if kind=="attack" else "墙体阻挡 · 未消耗行动")
	else:
		var key = "." if kind=="wait" else "URDL"[run.DIRS.find(dir)]
		scenes.record(s,key.to_lower() if kind=="attack" else key)
		var cue = "move"
		for e in run.events:
			if e.type == "hit":
				if e.id == 0 and e.loss:
					cue = "hurt"
				elif cue == "move":
					cue = "hit"
			if e.type == "kill" and cue != "hurt":
				cue = "kill"
		var message = "空挥" if s.log.has("空挥") else ""
		for event in run.events:
			if event.type=="hunt_prize":
				message = "狂猎完成 · 金币 +%d   经验 +%d"%[event.gold,event.xp]
			if event.type == "xp" and event.levels > 0:
				message = "升至 %d 级 · 按 U 领取强化" % s.growth.level
		for event in run.events:
			if event.type=="deep_end":
				message = "狂猎完成 · 推演能量返还 %d"%event.amount
		var notes = []
		for e in run.events:
			if e.type in ["loot","pickup","break","full"]:
				notes.append({"loot":"掉落 ","pickup":"拾取 ","break":"损坏 ","full":"满槽 · F 交换 "}[e.type]+e.item)
		if notes: message = "   ".join(notes.slice(0,3))
		animate(cue,message)
		if s.player.energy>energy_before:
			energy_flash = 1.0
		if not s.player.hp:
			overlay = "dead"
		elif not s.board.is_empty() and s.player.pos!=old_positions[0] and s.board.exits.has(s.player.pos):
			interact()
		elif run.events.any(func(e): return e.type=="complete"):
			overlay = "complete"
	refresh()

func animate(cue, message):
	if cue!="rewind": reverse.clear()
	energy_flash = 0.0
	effect = cue
	hint = message
	age = 0
	if sound and cue:
		audio.play(cue)
	queue_redraw()

func cell(pos):
	var local = Vector2(pos)*Arena.TILE + Vector2(15,15)
	return ORIGIN+local if drawing_world else cam.offset+local*cam.scale

func location(actor):
	if reverse.active: return reverse.position(self,actor)
	if effect in ["move","hit","kill","hurt"]:
		if age < 0.1 and old_positions.has(actor.id):
			return cell(old_positions[actor.id]).lerp(cell(actor.pos),1.0-pow(1.0-age*10,3)).round()
		if actor.id!=0 and age>=0.1 and age<0.34:
			for e in run.events:
				if e.type=="collision" and e.attacker==actor.id:
					return cell(actor.pos)+Vector2(e.dir)*round(10*sin(PI*(age-0.1)/0.24))
	return cell(actor.pos)

func _draw():
	if not run:
		return
	var s = run.state
	var hero = s.player
	var seeing = vision_ui.active(self) and not vision_ui.data.is_empty()
	if arena.small and (intel.visible(s) or seeing):
		draw_rect(cam.FRAME,Color("060d1c88"))
	if seeing: vision_ui.under(self)
	drawing_world = true
	var shift = cam.offset-ORIGIN*cam.scale
	draw_set_transform(shift,0,Vector2.ONE*cam.scale)
	atlas.draw_layers(self)
	Overlay.draw(self)
	WorldUI.landmarks(self)
	if arena.small:
		WorldUI.mini(self)
	else:
		draw_actors(s,hero)
	drawing_world = false
	draw_set_transform(Vector2.ZERO)
	if intel.visible(s): intel.draw(self,s)
	if seeing: vision_ui.over(self)
	if run.Arms.enabled(s): armory.draw_map(self,s)
	if reverse.active: reverse.draw(self)
	WorldUI.frame(self)
	if intel.visible(s) or seeing or run.Arms.enabled(s) and lab.layers.warning: intel.warnings(self,s)
	draw_hud()
	if hint and not reverse.active and age < 1.1 and overlay in ["","debug"]:
		var x = 640 if overlay else 481
		var y = 698 if overlay else (88 if run.Arms.enabled(s) else 734)
		panel(x-205,y,410,40,INK,RIM)
		center(x,y+26,hint,16,TEAL)
	if transition:
		rect(0,0,1280,800,Color(INK,fade))
		center(640,408,transition,32,Color(GOLD,fade),true)
	intel.message(self)

func draw_actors(s,hero):
	draw_items(s)
	if age < 0.23 and effect in ["move","hit","kill","hurt"]:
		for e in run.events:
			if e.type == "attack":
				var v = Vector2(e.dir)*15
				draw_line(cell(hero.pos)+v*0.45,cell(hero.pos)+v,Color(TEAL),7)
				for p in e.cells:
					var c = Color(TEAL,1.0-age/0.23)
					draw_line(cell(p)-v,cell(p)+v,Color(TEAL,c.a*0.25),12)
					draw_line(cell(p)-v,cell(p)+v,c,4)
			elif e.type == "strike":
				for p in e.cells:
					draw_rect(Rect2(cell(p)-Vector2(12,12),Vector2(24,24)),Color(RED,0.7-age*3))
	for foe in s.foes:
		if reverse.hidden(self,foe.id): continue
		var pt = location(foe)
		if foe.wild:
			draw_rect(Rect2(pt-Vector2(12,12),Vector2(24,24)),Color("8435cc88"))
			for side_x in [-1,1]:
				rect(pt.x+side_x*12-1,pt.y-7,3,17,VIOLET)
				rect(pt.x+side_x*10-2,pt.y-10,5,5,VIOLET)
				rect(pt.x+side_x*9-2,pt.y+9,5,3,VIOLET)
		sprite(Art.BEAST,pt)
		if foe.wild:
			rect(pt.x-6,pt.y+10,12,3,VIOLET)
		rect(pt.x-11,pt.y-14,22,4,INK)
		rect(pt.x-10,pt.y-13,round(20*foe.hp/float(s.rules.enemy_health)),2,RED)
		if lab.layers.charge and s.rules.attacks and foe.last!=null and (not foe.wild or s.rules.hunt_charge):
			rect(pt.x-11,pt.y-11,22,4,INK)
			rect(pt.x-10,pt.y-10,round(20*foe.charge/float(s.rules.charge_time)),2,GOLD)
		if foe.mode=="alert" or (foe.warning and lab.layers.warning):
			rect(pt.x+6,pt.y-15,10,16,"ac2946" if foe.warning else "c97321")
			center(pt.x+11,pt.y-2,str(foe.warning) if foe.warning else "!",14,WHITE,true)
		if lab.target==foe.id:
			draw_rect(Rect2(pt-Vector2(14,14),Vector2(28,28)),Color(TEAL),false,2)
	var at = location(hero)
	Art.glow(self,at,32,"ffbe3f34")
	var threatened = lab.layers.warning and s.foes.any(func(f): return hero.pos in f.locked)
	draw_rect(Rect2(at-Vector2(13,13),Vector2(26,26)),Color("ff274f" if threatened else GOLD),false,3 if threatened else 2)
	sprite(Art.HERO,at,hero.dir==Vector2i.LEFT)
	var d = Vector2(hero.dir)
	var side = d.orthogonal()
	draw_colored_polygon([at+d*19,at+d*12+side*5,at+d*12-side*5],Color(GOLD))
	Overlay.labels(self)
	draw_effects()
	if age<0.23 and effect in ["move","hit","kill","hurt"]:
		for e in run.events:
			if e.type=="attack":
				var tip = at+Vector2(e.dir)*14
				draw_circle(tip,5,Color(TEAL,1.0-age/0.23))

func draw_effects():
	if age > 0.46:
		return
	var alpha = 1.0 - age/0.46
	if effect in ["hurt","rewind"]:
		draw_rect(Rect2(ORIGIN,Vector2(900,630)),Color(RED if effect=="hurt" else TEAL,alpha*0.18))
	if effect not in ["move","hit","kill","hurt"]:
		return
	var hits = {}
	for e in run.events:
		if e.type == "hit":
			var pos = cell(e.pos)
			var offset = hits.get(e.id,0)
			hits[e.id] = offset+1
			var amount = "-%d" % e.loss if e.loss else "无敌"
			if e.source=="collision":
				amount = "撞"+amount
			center(pos.x,pos.y-14-age*47-offset*21,amount,18,Color(RED if e.id==0 else GOLD,alpha),true)
		elif e.type == "kill":
			for i in 8:
				var spot = cell(e.pos)+Vector2.from_angle(i*PI/4)*(7+age*54)
				rect(spot.x,spot.y,5,5,Color(GOLD,alpha))

const Overlay = preload("res://ui/overlay.gd")
var markings = []

func sprite(art,pt,flip=false):
	draw_set_transform(cam.offset+(pt-ORIGIN)*cam.scale,0,Vector2.ONE*0.75*cam.scale)
	Art.stamp(self,art,Vector2(-16,-16),2,null,flip)
	draw_set_transform(cam.offset-ORIGIN*cam.scale,0,Vector2.ONE*cam.scale)

func draw_items(s):
	for pos in s.beans:
		var p = cell(pos)
		if s.coins.has(pos):
			p.x -= 5
		match s.beans[pos]:
			"h":
				Art.stamp(self,Art.HEART,p-Vector2(5,4),1)
			"v":
				draw_colored_polygon([p+Vector2.UP*9,p+Vector2.RIGHT*6,p+Vector2.DOWN*9,p+Vector2.LEFT*6],Color("b978ff"))
				rect(p.x-2,p.y-4,3,6,"efdfff")
			"o":
				rect(p.x-3,p.y-3,6,6,"75d9ff")
				rect(p.x-2,p.y-2,2,2,"e5fcff")
	for pos in s.coins:
		var p = cell(pos)
		if s.beans.has(pos):
			p.x += 6
		draw_circle(p,6,Color("b77919"))
		draw_circle(p,5,Color(GOLD))
		rect(p.x-1,p.y-3,2,6,"ba7813")
		if s.coins[pos]>1:
			center(p.x,p.y+12,str(s.coins[pos]),13,WHITE,true)
