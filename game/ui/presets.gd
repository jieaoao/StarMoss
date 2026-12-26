extends RefCounted
const Store = preload("res://core/profiles.gd")
const W = Store.World
var bank = Store.new()
var entries = {}
var scroll = VScrollBar.new()
var order = []
var plan = -1
const ROWS = 14
var selected = 4
var previous = {}
var pending = ""
var field = LineEdit.new()
var locked = false
var start = W.spec(1)
var config = {}
var fixed = false
var caps = {}
var status = ""
var failed = false
var dirty = false

func setup(ui):
	scroll.position = Vector2(568,222)
	scroll.size = Vector2(20,425)
	scroll.page = ROWS
	scroll.step = 1
	scroll.hide()
	ui.add_child(scroll)
	scroll.value_changed.connect(func(_n): ui.queue_redraw())
	field.position = Vector2(611,462)
	field.size = Vector2(449,42)
	field.max_length = 16
	field.placeholder_text = "点击命名，可输入中文"
	field.add_theme_font_override("font",ui.regular)
	field.add_theme_font_size_override("font_size",18)
	field.hide()
	ui.add_child(field)
	config = ui.atlas.pending.duplicate(true)
	fixed = ui.run.legacy
	var auto = bank.read(1)
	if not auto.is_empty() and not ui.fixed_test:
		if apply(ui,auto.data,true): status = "已恢复上次调参"
		else: status = "自动暂存读取失败"
	elif FileAccess.file_exists(bank.path(1)) and auto.is_empty():
		status = "自动暂存损坏，请检查预设"
		failed = true

func capture(ui):
	var s = ui.run.state
	return {"rules":Store.base_rules(s),"invincible":s.invincible,
		"world":config.duplicate(true),"start":start.duplicate(),"fixed":fixed,"locked":locked,
		"caps":caps.duplicate(),"layers":ui.lab.layers.duplicate(),"atlas":ui.atlas.layers.duplicate(),
		"ranges":ui.ranges,"intents":ui.intents}

func apply(ui,p,debugged):
	if not Store.launch(ui.run,p): return false
	ui.run.state.debugged = debugged
	ui.lab.layers = p.layers.duplicate()
	ui.atlas.layers = p.atlas.duplicate()
	ui.ranges = p.ranges
	ui.intents = p.intents
	locked = p.locked
	fixed = p.fixed
	caps = p.caps.duplicate()
	start = p.start.duplicate()
	config = p.world.duplicate(true)
	ui.reset_view()
	if fixed: ui.atlas.pending = config.duplicate(true)
	dirty = false
	return true

func restart(ui,mode=-1):
	var p = capture(ui)
	if mode>=0:
		p.rules.hunt_enabled = mode>=2
		p.rules.spawn_enabled = mode%2==1
	if not apply(ui,p,ui.run.state.debugged or mode>=0 or dirty): return false
	if mode>=0: autosave(ui)
	return true

func autosave(ui):
	failed = not bank.write(1,capture(ui),"自动暂存")
	status = "暂存失败，请另存" if failed else "已自动暂存"

func changed(ui,id):
	var key = id.trim_prefix("map_").trim_suffix("+").trim_suffix("-")
	if id.begins_with("map_"):
		if id in ["map_copy","map_seed","map_shop","map_exit"] or key.begins_with("tab"): return
		if not key.begins_with("view_") and key!="save":
			var a = ui.atlas
			config = a.pending.duplicate(true)
			if key in ["auto","defaults","load"]: caps.clear()
			if key=="normal": caps.erase("spawn_cap")
			if key=="wild": caps.erase("wild_cap")
			if key in ["fixed","new","apply","random","rest","boss","load","defaults","stage","zone","theme","entered"] or (fixed and key.begins_with("size")):
				fixed = key=="fixed"
				start = a.draft.duplicate()
				start.kind = "field"
				if key in ["fixed","defaults"]: start = W.spec(1)
				locked = key not in ["fixed","defaults","random"] and not key.begins_with("size")
			start.stage = mini(config.stages,start.stage)
			start.zone = mini(config.zones,start.zone)
			dirty = key not in ["fixed","new","apply","random","rest","boss"]
	elif key in ["spawn_cap","wild_cap"]:
		caps[key] = ui.run.state.rules[key]
	elif not (key in Store.Settings.LIMITS or key in Store.Settings.FLAGS or key in ["near","far","invincible","range","intent"] or key.begins_with("view_")): return
	autosave(ui)

func open(ui):
	entries.clear()
	order = [0,Store.V66,Store.V652,Store.V651,Store.V65,Store.V641,Store.PREVIOUS,Store.CLASSIC,1,2,3]
	var last = bank.highest()
	var end = Store.FIRST+Store.PAGE*(1+int((last-Store.FIRST+1)/float(Store.PAGE)))
	order.append_array(range(Store.FIRST,end))
	scroll.max_value = order.size()
	scroll.show()
	if not selected in order: selected = Store.FIRST
	for i in order:
		if i<Store.FIRST or i<=last: entries[i] = bank.read(i,ui.fixed_test)
		else: entries[i] = {}
	var row = order.find(selected)
	if row<scroll.value or row>=scroll.value+ROWS: scroll.value = maxi(0,row-ROWS+1)
	choose(selected)

func choose(i):
	selected = i
	previous = bank.read_file(bank.path(i)+".bak") if i>=Store.FIRST else {}
	pending = ""
	field.release_focus()
	field.visible = i>=Store.FIRST
	field.text = entries[i].get("title","") if field.visible else ""

func wheel(event):
	if event is InputEventMouseButton and event.pressed and event.position.x<568:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			scroll.value += -3 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 3
			return true
	return false

func close():
	scroll.hide()
	plan = -1
	field.release_focus()
	field.hide()
	pending = ""

func panel(ui):
	ui.label(188,210,"预设存档    ·    滚轮浏览",19,ui.GOLD,true)
	ui.label(610,210,"选中预设",19,ui.GOLD,true)
	if not previous.is_empty(): ui.button("slot_previous",841,183,219,35,"读覆盖前的版本","normal",pending!="")
	var entry = entries[selected]
	for row in ROWS:
		var i = order[int(scroll.value)+row]
		var title = entries[i].get("title","空存档" if i>=4 or i<0 else ["默认设置","自动暂存","切换前备份","旧战斗预设"][i])
		var prefix = "%02d   "%(i-3) if i>=4 else "只读    "
		if i<4 and entries[i].is_empty(): title += "   ·   无"
		ui.button("slot"+str(i),186,222+row*31,374,29,prefix+title,"on" if i==selected else "normal")
	if entry.is_empty():
		ui.label(611,270,"此位置还没有可用参数",19,ui.MUTED)
		ui.label(611,310,"选一个编号存档，输入名称后保存。",17)
	else:
		var p = entry.data
		var r = p.rules
		var a = p.start
		var region = "手工图" if p.fixed else "%d × %d    %d-%d    %s"%[p.world.w,p.world.h,a.stage,a.zone,"种子 "+str(a.seed) if p.locked else "随机种子"]
		ui.label(611,246,entry.title+"    "+entry.time,15,ui.MUTED)
		ui.label(611,283,region,18,ui.TEAL,true)
		ui.label(611,319,"生命 %d     攻击 %d     射程 %d～%d     回溯 %d"%[r.health,r.power,r.blind+1,r.blind+r.length,r.normal_depth if r.time_v2 else r.capacity],16)
		ui.label(611,352,"初始能量 %d / %d     攻击耗能 %d"%[r.initial_energy,r.max_energy,r.attack_cost],16)
		ui.label(611,385,"狂猎 %s     刷新 %s     无敌 %s"%[on(r.hunt_enabled),on(r.spawn_enabled),on(p.invincible)],16)
		ui.label(611,419,"怪物生命 %d     追击间隔 %d     感知 %d"%[r.enemy_health,r.period,r.sight],16)
		ui.label(611,449,"战术%s    追击 %s    攻击 %s    密度 %d%%"%[on(r.tactics),str(r.aggro_max) if r.aggro_limit else "不限",str(r.attack_max) if r.attack_limit else "不限",p.world.density],15,ui.MUTED)
	if selected<4: ui.label(611,490,"只读预设，请选择编号存档另存。",16,ui.MUTED)
	if pending:
		var prompt = "覆盖选中的手动存档？" if pending=="write" else "切换预设会清空本局，原参数将自动备份。"
		if pending=="previous": prompt = "读取覆盖前的「"+previous.title+"」并重开？"
		ui.label(611,545,prompt,16,ui.GOLD)
		ui.button("slot_cancel",610,564,205,48,"取消")
		ui.button("slot_confirm",830,564,230,48,"确认覆盖" if pending=="write" else "确认载入并重开","green")
	else:
		ui.label(611,545,"存入当前参数与显示设置，排除局内成长。",16,ui.MUTED)
		ui.button("slot_write",610,564,205,48,"保存当前参数","green",selected<4)
		ui.button("slot_read",830,564,230,48,"载入并重开","normal",entry.is_empty())
	ui.button("slot_seed",610,623,450,37,"当前重开   "+("手工图" if fixed else (("固定种子 "+str(start.seed) if locked else "每局随机")+"   ·   点击切换")),"on" if locked else "normal",fixed or pending!="")
	ui.button("slot_more",186,660,374,42,"＋   跳到下一个新存档")
	ui.label(611,693,"自动暂存随调参更新，R 重开保留当前参数。",16,ui.MUTED)

func on(flag):
	return "开" if flag else "关"

func compare(ui,id):
	if id=="plan_cancel":
		plan = -1
		return ""
	if id!="plan_apply":
		plan = int(id.right(1))
		return ""
	if plan<0: return ""
	var p = Store.comparison(2 if plan==4 else plan,plan==4)
	if locked and not fixed:
		p.locked = true
		p.start.seed = start.seed
	var title = "新版战术" if plan==4 else Store.PLANS[plan]
	plan = -1
	# Keep the developer's visual overlays when changing combat parameters.
	p.layers = ui.lab.layers.duplicate()
	return load_and_start(ui,p,title,true)

func load_and_start(ui,p,title,debugged):
	if not bank.write(2,capture(ui),"切换前备份"): return "备份失败，已取消切换"
	if not apply(ui,p,debugged): return "读取失败，当前局已保留"
	autosave(ui)
	return status if failed else "已载入 · "+title

func action(ui,id):
	if id=="slot_more":
		choose(bank.highest()+1)
		scroll.value = order.find(selected)
		return ""
	if id=="slot_seed":
		locked = not locked
		if locked:
			start = ui.atlas.draft.duplicate()
			start.kind = "field"
		else:
			start.theme_id = 0
		autosave(ui)
		entries[1] = bank.read(1)
		return status
	if id=="slot_cancel":
		pending = ""
		return ""
	if id=="slot_previous":
		pending = "previous"
		return ""
	if id=="slot_read":
		if not entries[selected].is_empty(): pending = "read"
		return ""
	if id=="slot_write":
		if selected<4: return "只读预设"
		pending = "write"
		if not entries[selected].is_empty() or FileAccess.file_exists(bank.path(selected)): return ""
	elif id!="slot_confirm":
		choose(int(id.trim_prefix("slot")))
		return ""
	var op = pending
	pending = ""
	if op=="write":
		var title = field.text.strip_edges()
		if title=="": title = "我的预设 %02d"%(selected-3)
		if not bank.write(selected,capture(ui),title): return "写入失败，请检查存档目录"
		open(ui)
		return "已保存 · "+title
	if op in ["read","previous"]:
		var source = previous if op=="previous" else entries[selected]
		var msg = load_and_start(ui,source.data,source.title,selected!=0)
		open(ui)
		return msg
	return ""
