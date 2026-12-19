extends RefCounted

const C = preload("res://core/world_config.gd")
const W = preload("res://core/world.gd")
const TERRAIN = {"roads":"主路数量","branches":"分支数","walls":"初始墙率 %","loops":"环路倾向 %","dead":"死路倾向 %","narrow":"窄道倾向 %","cover":"掩体数","rooms":"开阔区数量","side":"开阔区边长","shop":"商店间隔","nodes":"设施数","gates":"出口数（0 自动）","double":"双出口率 %","retries":"最多重试"}
const AMOUNTS = {"enemies":"起始怪物","normal":"普通上限","wild":"狂猎上限","density":"自动密度 %","safe":"安全距离","cluster":"资源聚集 %","blue":"蓝豆下限","blue_max":"蓝豆上限","rare":"紫晶下限","rare_max":"紫晶上限","heart":"红心下限","heart_max":"红心上限","risk":"风险区下限","risk_max":"风险区上限"}
const SIZE = {"w":"地图宽","h":"地图高","stages":"阶段总数","zones":"每阶段普通区","stage":"前往阶段","zone":"前往普通区"}
const VIEWS = {"main":"主路","shortest":"最短通路","dist":"可达区","ends":"死路端点","rings":"环路模块","rooms":"开阔边界","hot":"风险区","safety":"出生安全区","shops":"商店高度","beans":"资源密度","foes":"怪物密度","sight":"感知范围","area":"巡逻范围","attack":"攻击范围","line":"狂猎分界"}
var page = 0
var tab = 0
var pending = {}
var draft = {}
var layers = {}
var entering = false
var digits = ""
var profile = C.PROFILE

func sync(s):
	page = 0
	entering = false
	if s.board.is_empty():
		pending = C.read_config()
		draft = W.spec(W.Dice.fresh())
	else:
		var b = s.board
		pending = b.config.duplicate(true)
		draft = W.spec(b.seed,b.stage,b.zone,b.theme_id,b.kind)

func key_input(ui,event):
	if not entering or not event is InputEventKey or not event.pressed: return false
	var code = event.keycode
	if code==KEY_ESCAPE:
		entering = false
	elif code in [KEY_ENTER,KEY_KP_ENTER]:
		if digits.to_int()>=1 and digits.to_int()<=2147483646:
			draft.seed = digits.to_int()
			entering = false
			ui.profiles.changed(ui,"map_entered")
		else: ui.animate("","请输入 1 至 2147483646")
	elif code==KEY_BACKSPACE: digits = digits.left(-1)
	elif code==KEY_V and event.is_command_or_control_pressed():
		var text = DisplayServer.clipboard_get().strip_edges()
		if text.is_valid_int() and text.length()<=10: digits = text
	elif code>=KEY_0 and code<=KEY_9 and digits.length()<10: digits += str(code-KEY_0)
	elif code>=KEY_KP_0 and code<=KEY_KP_9 and digits.length()<10: digits += str(code-KEY_KP_0)
	ui.queue_redraw()
	return true

func fields(ui,attrs,top,rows):
	var i = 0
	for k in attrs:
		var x = 190+int(i/float(rows))*460
		var y = top+40*(i%rows)
		ui.label(x,y+23,attrs[k],16)
		ui.button("map_"+k+"-",x+214,y,45,32,"−")
		ui.center(x+304,y+23,str(pending.get(k,draft.get(k))),17,ui.TEAL,true)
		ui.button("map_"+k+"+",x+349,y,45,32,"＋")
		i += 1

func panel(ui,s):
	if pending.is_empty():
		ui.label(190,290,"地图设置不完整，请恢复 balance.cfg 的 world 段后重新启动。",18,ui.GOLD)
		return
	var tabs = ["生成与跳转","地形","分布","检测图层","质量报告"]
	for i in tabs.size():
		ui.button("map_tab"+str(i),186+183*i,187,174,37,tabs[i],"on" if i==tab else "normal")
	match tab:
		0:
			for i in C.SIZES.size():
				var size = C.SIZES[i]
				ui.button("map_size"+str(i),186+i*126,235,118,36,"%d × %d"%[size.x,size.y],"on" if Vector2i(pending.w,pending.h)==size else "normal")
			ui.button("map_fixed",947,235,145,36,"手工图重开")
			fields(ui,SIZE,285,3)
			ui.button("map_seed",186,411,270,40,"输入种子  "+(digits+"_" if entering else str(draft.seed)),"on" if entering else "normal")
			ui.button("map_copy",466,411,179,40,"复制当前种子")
			ui.button("map_random",655,411,190,40,"换种子保留成长")
			ui.button("map_theme",855,411,235,40,"主题   "+(C.THEMES[draft.theme_id-1] if draft.theme_id else "随机"))
			ui.label(187,477,"数字键或 Ctrl+V 输入，回车确定。再点「生成普通区」。阶段、区域和主题按上方选择。",15,ui.MUTED)
			for i in 4:
				ui.button(["map_boss","map_rest","map_exit","map_shop"][i],186+229*i,495,218,40,["进入首领殿","进入休整庭院","传送至出口","传送至商店"][i])
		1: fields(ui,TERRAIN,241,7)
		2:
			fields(ui,AMOUNTS,235,7)
			ui.button("map_auto",190,518,230,34,"怪数  "+("自动密度" if pending.auto_count else "手动指定"),"on" if pending.auto_count else "normal")
			ui.label(440,541,"资源按面积缩放。上下限相等可固定基准数量。",15,ui.MUTED)
		3:
			var i = 0
			for k in VIEWS:
				var on = ui.lab.layers.get(k,false) if k in ui.lab.LAYERS else layers.get(k,false)
				ui.button("map_view_"+k,186+i%3*305,245+int(i/3.0)*54,292,43,VIEWS[k]+("  ✓" if on else ""),"on" if on else "normal")
				i += 1
			ui.label(186,545,"推荐一次只看一项。范围图层支持点击怪物单独查看。蓝绿为资源，橙红为敌群。",16,ui.MUTED)
		4: report(ui,s)
	ui.rect(186,559,908,1,ui.RIM)
	for i in 3:
		ui.button(["map_save","map_load","map_defaults"][i],186+i*305,570,293,39,["保存地图单档","读取地图单档","恢复地图默认参数"][i])
	ui.button("map_apply",186,620,446,44,"生成普通区 · 保留成长","on")
	ui.button("map_new",644,620,446,44,"按设置开启新局 · 清空成长")
	ui.label(186,689,"Shift ± 调 10 点。生成、跳转和传送会清历史。完整参数请在「存档」页保存。",15,ui.MUTED)

func report(ui,s):
	var b = s.board
	if b.is_empty():
		ui.label(190,287,"旧版手工图 · 请选择生成普通区查看检测报告",19,ui.GOLD)
		return
	var q = b.report
	var chasing = 0
	var wild = 0
	var warning = 0
	var threat = 0
	for f in s.foes:
		wild += int(f.wild)
		chasing += int(f.mode in ["chase","alert"])
		warning += int(f.warning>0)
		var p = s.player.pos
		var danger = p in f.locked or (s.rules.collision and s.rules.movement and f.wait<=1 and ui.run.can_cross(f.pos,p))
		if not danger and s.rules.attacks and f.last!=null and f.warning==0 and ui.run.Nav.distance(f.pos,p)<=s.rules.enemy_max+s.rules.enemy_width:
			for d in ui.run.DIRS:
				if p in ui.run.Pursuit.attack_area(ui.run,f,d): danger = true
		threat += int(danger)
	var span = "—" if q.facilities.is_empty() else "%d～%d 格"%[q.facilities.min(),q.facilities.max()]
	var rows = [
		"种子 %d   ·   %s   ·   %d × %d   ·   %.1f ms   ·   重试 %d  %s"%[b.seed,W.title(b),b.w,b.h,ui.run.generation_ms,b.errors.size(),"备用" if b.fallback else "通过"],
		"可达 %d 格  %.1f%%     出口路径 %s     独立环路 %d     设施间距 %s"%[q.tiles,q.connected,str(q.routes),q.cycles,span],
		"死路 %d    最长 %d 格    最长窄道 %d 格    四面开放 %.1f%%    墙率 %.1f%%"%[q.dead,q.depth,q.corridor,q.open,q.walls],
		"初始怪 %d (%.2f%%)     出生 12 格内 %d     风险区 %d     %s"%[q.foes,q.foes_pct,q.nearby,q.risk,q.notes],
		"蓝豆 %d (%.2f%%)     紫晶 %d (%.2f%%)     红心 %d (%.2f%%)"%[q.blue,q.blue_pct,q.rare,q.rare_pct,q.heart,q.heart_pct],
		"存活 %d    参与狂猎 %d    追击 %d    可威胁 %d    预警 %d    本轮接敌 %d"%[s.foes.size(),wild,chasing,threat,warning,s.contacts.size()],
		"本区 %d 步    累计 %d 步    本区完成 %d 轮狂猎    整局完成 %d 轮"%[s.turn-s.baseline.steps,s.turn,s.hunt.completed,s.past.completed+s.hunt.completed]]
	for i in rows.size(): ui.label(188,261+i*44,rows[i],17,ui.TEAL if i in [0,5] else ui.WHITE)

func edit(ui,id):
	var run = ui.run
	var s = run.state
	var key = id.trim_prefix("map_")
	entering = false
	if key.begins_with("tab"):
		tab = int(key.right(1))
	elif key.begins_with("size"):
		var size = C.SIZES[int(key.right(1))]
		pending.w = size.x
		pending.h = size.y
	elif key.begins_with("view_"):
		key = key.trim_prefix("view_")
		var target = ui.lab.layers if key in ui.lab.LAYERS else layers
		target[key] = not target.get(key,false)
	elif key.ends_with("+") or key.ends_with("-"):
		var delta = (1 if key.ends_with("+") else -1)*(10 if Input.is_key_pressed(KEY_SHIFT) else 1)
		key = key.left(-1)
		if key in ["stage","zone"]: draft[key] += delta
		else:
			var limits = C.BOUNDS[key]
			pending[key] = clampi(pending[key]+delta,limits[0],limits[1])
			for k in ["blue","rare","heart","risk"]:
				if pending[k]>pending[k+"_max"]:
					if key==k: pending[k+"_max"] = pending[k]
					else: pending[k] = pending[k+"_max"]
		clamp_spec()
	elif key=="seed":
		digits = ""
		entering = true
	elif key=="copy":
		if s.board.is_empty(): return "手工图没有种子"
		DisplayServer.clipboard_set(str(s.board.seed))
		return "已复制当前种子 %d"%s.board.seed
	elif key=="theme": draft.theme_id = (draft.theme_id+1)%7
	elif key=="auto": pending.auto_count = 1-pending.auto_count
	elif key=="save":
		var config = pending.duplicate(true)
		config.merge({"map_seed":draft.seed,"map_stage":draft.stage,"map_zone":draft.zone,"map_theme":draft.theme_id},true)
		return "地图预设已保存" if C.save_config(config,profile) else "保存失败"
	elif key=="load" or key=="defaults":
		var cfg = C.read_config(profile) if key=="load" else C.read_config()
		if cfg.is_empty(): return "没有可用的地图预设"
		pending = cfg
		draft = W.spec(cfg.get("map_seed",draft.seed),cfg.get("map_stage",1),cfg.get("map_zone",1),cfg.get("map_theme",0))
		clamp_spec()
		return "参数已就绪，点击生成应用"
	elif key=="fixed":
		run.legacy = true
		var god = s.invincible
		run.reset(ui.profiles.Store.base_rules(s))
		run.state.invincible = god
		run.state.debugged = true
		return "已载入旧手工图"
	elif key in ["exit","shop"]:
		return teleport(ui,key)
	elif key in ["apply","random","new","rest","boss"]:
		if key=="rest" and draft.stage==pending.stages: return "最终阶段没有休整节点"
		var kind = key if key in ["boss","rest"] else "field"
		var map_seed = W.Dice.fresh() if key=="random" else draft.seed
		var spec = W.spec(map_seed,draft.stage,draft.zone,draft.theme_id,kind)
		if not W.load_zone(run,pending,spec,key!="new",false,ui.profiles.Store.base_rules(s) if key=="new" else null,ui.profiles.caps): return "生成失败，保留原图"
		run.state.invincible = s.invincible
		run.legacy = false
		run.state.debugged = true
		return "已生成 · "+W.title(run.state.board)
	return ""

func clamp_spec():
	draft.stage = clampi(draft.stage,1,pending.stages)
	draft.zone = clampi(draft.zone,1,pending.zones)
	draft.theme_id = clampi(draft.theme_id,0,6)

func teleport(ui,key):
	var run = ui.run
	var s = run.state
	var b = s.board
	if b.is_empty(): return "手工图不支持传送"
	for p in (b.exits if key=="exit" else b.nodes):
		if key=="shop" and b.nodes[p]!="商店": continue
		if run.foe_at(p): continue
		s.player.pos = p
		s.debugged = true
		run.Hunt.expand(s)
		run.events.clear()
		run.history.clear()
		ui.cam.reset(s)
		ui.picked = ""
		ui.lab.target = -1
		return "已传送，Esc 返回后按 F"
	return "没有空闲的目标地格"

func draw_layers(ui):
	var s = ui.run.state
	var b = s.board
	if b.is_empty(): return
	var palette = {"main":"36baff71","shortest":"ffee62aa","dist":"65eac232","ends":"ff4769aa","rings":"cc7fff84","hot":"fa764558","safety":"70ff8c55"}
	for k in palette:
		if not layers.get(k,false): continue
		for p in b[k]:
			var pt = ui.cell(p)
			ui.rect(pt.x-13,pt.y-13,26,26,palette[k])
	if layers.get("rooms"):
		for box in b.rooms:
			ui.draw_rect(Rect2(ui.cell(box.position)-Vector2(14,14),Vector2(box.size)*30),Color(ui.TEAL),false,3)
	if layers.get("shops"):
		for p in b.nodes:
			if b.nodes[p]=="商店": ui.draw_dashed_line(ui.cell(Vector2i(0,p.y)),ui.cell(Vector2i(b.w-1,p.y)),Color(ui.GOLD),3)
	for key in ["beans","foes"]:
		if not layers.get(key,false): continue
		var grid = {}
		for obj in s[key]:
			var p = (obj.pos if key=="foes" else obj)/5
			grid[p] = grid.get(p,0)+1
		for p in grid:
			var a = ui.cell(p*5)-Vector2(15,15)
			ui.rect(a.x,a.y,min(5,b.w-p.x*5)*30,min(5,b.h-p.y*5)*30,Color(ui.RED if key=="foes" else ui.TEAL,minf(0.8,grid[p]*(0.19 if key=="foes" else 0.06))))
