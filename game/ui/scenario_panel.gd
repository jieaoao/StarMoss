extends RefCounted
const A = preload("res://scenes.gd")
const Modes = ["历史复现","当前版本","自定义实验"]
var paths = []
var index = 0
var book = {}
var mode = 0
var msg = ""
var normal = {}
var active = false
var anchor = {}
var trail = {}
var title = LineEdit.new()
var note = LineEdit.new()
var direction = 0
var page = 0

func setup(ui):
	for field in [title,note]:
		ui.add_child(field)
		field.hide()
		field.add_theme_font_override("font",ui.regular)
		field.add_theme_font_size_override("font_size",17)
		field.position = Vector2(186 if field==title else 512,471)
		field.size = Vector2(312 if field==title else 580,38)
	title.placeholder_text = "副本名称（可留空）"
	title.max_length = 22
	note.placeholder_text = "备注（可留空）"
	note.max_length = 48

func start(s):
	if active: return
	trail = {} if s.board.is_empty() else A.create(s,"","")
	if not trail.is_empty(): A.mark(trail,s,"初始状态")

func record(s,key):
	if trail.is_empty(): return
	var n = s.turn-trail.initial.turn
	if key is String and key=="undo":
		trail.route = trail.route.left(n)
		for t in trail.claims.keys():
			if t>s.turn: trail.claims.erase(t)
		for t in trail.nodes.keys():
			if t>s.turn: trail.nodes.erase(t)
	elif key is int:
		if not trail.claims.has(s.turn): trail.claims[s.turn]=[]
		trail.claims[s.turn].append(key)
	else: trail.route+=key

func mark_anchor(s,label):
	if not trail.is_empty(): A.mark(trail,s,label)

func retry_round(s):
	if trail.is_empty(): return
	record(s,"undo")
	# Even choices made on the search entry turn belong to the failed branch.
	trail.claims.erase(s.turn)
	mark_anchor(s,"整轮重试")

func fields(visible):
	title.visible = visible
	note.visible = visible

func scan():
	var prev = paths[index] if paths.size() else ""
	paths = [A.BUILTIN]
	if DirAccess.dir_exists_absolute(A.DIR):
		for file in DirAccess.get_files_at(A.DIR):
			if file.ends_with(".stm"): paths.append(A.DIR+file)
	select(maxi(paths.find(prev),0))

func select(i):
	index = posmod(i,paths.size())
	page = 0
	book = A.read(paths[index])
	msg = "" if not book.is_empty() else "模板损坏或格式不兼容，未加载"

func swap(ui,run):
	ui.run = run
	ui.arena.run = run
	ui.overlay = ""
	ui.selected = -1
	ui.reset_view()
	ui.refresh()
	fields(false)

func load_node(ui,n):
	if book.is_empty(): return
	if mode==0 and book.core not in [A.fingerprint(),A.OLD_CORE,A.CORE_65,A.CORE_651,A.CORE_652,A.CORE_66]:
		msg="历史核心不同，请使用 v"+book.version
		return
	var run = A.restore(book,n)
	if not run or run.state.player.hp<=0 or run.state.ended:
		msg="快照不兼容或已阵亡，换一个节点"
		return
	if not active:
		ui.run.Anchor.leave_scene(ui.run)
		normal = {"run":ui.run,"trail":trail,"profile":ui.profiles.capture(ui),"atlas":ui.atlas,
			"layers":ui.lab.layers.duplicate(),"ranges":ui.ranges,"intents":ui.intents}
		ui.atlas = preload("res://ui/atlas.gd").new()
	active = true
	if mode==1: A.configure(run,normal.profile)
	if mode==2 and not run.state.rules.time_v2:
		run.state.rules.time_v2 = true
		run.state.anchor = {}
		run.state.rules.anchor_enabled = true
	if mode==2 and book.core in [A.OLD_CORE,A.CORE_65,A.CORE_651]:
		run.state.rules.insight_enabled = true
	if mode==2 and book.core==A.OLD_CORE:
		run.state.rules.dual = true
		run.state.rules.staged = true
		run.state.rules.anchor_enabled = true
		A.migrate(run)
	if mode==2 and not run.state.rules.weapon_version:
		run.state.rules.weapon_version = true
		run.state.rules.weapons_enabled = true
		run.state.anchor = {}
		run.Arms.supply(run.state)
	anchor = {"state":run.state.duplicate(true),"source":book,"mode":mode}
	reset(ui)

func reset(ui):
	var run = A.Run.new()
	run.legacy = false
	run.state = anchor.state.duplicate(true)
	var s = run.state
	var b = anchor.source
	trail = A.create(s,b.title,b.note)
	trail.parent = {"title":b.title,"version":b.version,"turn":s.turn}
	if anchor.mode!=1 or s.turn!=b.initial.turn:
		trail.initial = b.initial
		trail.route = b.route.left(s.turn-b.initial.turn)
		for t in b.claims:
			if t<s.turn: trail.claims[t] = b.claims[t].duplicate()
		for t in b.nodes:
			if t<s.turn: trail.nodes[t] = b.nodes[t]
	A.mark(trail,s,"接管起点")
	swap(ui,run)
	ui.animate("","测试场景 · %s · 第 %d 步"%[b.title,s.turn])

func leave(ui):
	ui.atlas = normal.atlas
	var draft = [ui.atlas.pending,ui.atlas.draft]
	ui.lab.layers = normal.layers
	ui.ranges = normal.ranges
	ui.intents = normal.intents
	swap(ui,normal.run)
	ui.atlas.pending = draft[0]
	ui.atlas.draft = draft[1]
	trail = normal.trail
	normal = {}
	anchor = {}
	active = false

func save(ui,copy):
	var s = ui.run.state
	if not copy and (trail.is_empty() or s.board.kind!="field"):
		msg = "仅支持普通区域"
		return
	var b = book.duplicate(true) if copy else trail.duplicate()
	if copy and b.is_empty(): return
	if not copy:
		b.nodes = trail.nodes.duplicate()
		if s.turn==b.initial.turn: b.initial = A.Run.History.snapshot(s)
		A.mark(b,s,"自定义快照")
	b.title = title.text.strip_edges()
	if b.title=="": b.title = ("副本 · "+book.title if copy else "分支 %d · 第 %d 步"%[s.board.seed,s.turn]).left(22)
	b.note = note.text if note.text else b.note
	DirAccess.make_dir_recursive_absolute(A.DIR)
	var path = A.DIR+"S%d-%d-%s.stm"%[int(Time.get_unix_time_from_system()*1000),s.board.seed,b.title.validate_filename()]
	if A.save_as(path,b):
		scan()
		select(paths.find(path))
		title.clear()
		note.clear()
		msg="已独立保存 · 上方选择节点加载"
	else: msg="保存失败，原模板未更改"

func capture_edit(run):
	run.history.clear()
	A.mark(trail,run.state,"参数修改")

func edit_cell(run,id):
	var s = run.state
	var d = run.DIRS[direction]
	var p = s.player.pos+d
	if not run.walkable(p): return "不可编辑地图外侧"
	if id=="wall":
		var old = s.edges
		var prior = s.board
		var b = s.board.duplicate(true)
		s.edges = old.duplicate()
		var slot = s.player.pos+p+Vector2i.ONE
		s.edges[slot.y][slot.x] = ("|" if d.x else "-") if run.can_cross(s.player.pos,p) else " "
		var origin = s.player.pos
		s.player.pos = b.start
		b.adj = {}
		b.ends = {}
		b.shortest = []
		s.board = b
		var error = run.World.Survey.inspect_board(run,b)
		s.player.pos = origin
		if error:
			s.edges = old
			s.board = prior
			return error
		var report = prior.report.duplicate()
		report.merge(b.report,true)
		b.report = report
		b.links = preload("res://core/paths.gd").compile(b.adj,b.w)
		s.insight = {}
		for f in s.foes: f.area = run.Nav.territory(run,f.home)
	elif id=="foe":
		var f = run.foe_at(p)
		if f: s.foes.erase(f)
		else: run.spawn(p,true)
	elif id=="erase":
		s.beans.erase(p)
		s.coins.erase(p)
	else: s.beans[p] = id
	run.history.clear()
	s.debugged = true
	return "已修改相邻格 · 回溯已清空"

func action(ui,id):
	var s = ui.run.state
	match id:
		"prev","next": select(index+(-1 if id=="prev" else 1))
		"page": page = (page+1)%ceili(book.nodes.size()/10.0)
		"reload": reset(ui)
		"leave": leave(ui)
		"save","copy": save(ui,id=="copy")
		"dir": direction = (direction+1)%4
		_:
			if id.begins_with("mode"): mode = int(id.right(1))
			elif id.begins_with("at"): load_node(ui,int(id.substr(2)))
			elif active and anchor.mode==2:
				msg = edit_cell(ui.run,id)
				ui.arena.queue_redraw()
				A.mark(trail,s,"现场编辑")

func panel(ui,s):
	var custom = active and anchor.mode==2
	ui.button("sc_prev",186,190,84,38,"上一份")
	ui.button("sc_next",1010,190,84,38,"下一份")
	if not book.is_empty():
		ui.center(640,216,"%d / %d   %s    v%s"%[index+1,paths.size(),book.title,book.version],19,ui.GOLD,true)
		ui.center(640,251,book.note.left(48),16,ui.MUTED)
		for i in 3: ui.button("sc_mode"+str(i),186+i*216,266,206,39,Modes[i],"on" if mode==i else "normal")
		ui.button("sc_copy",834,266,260,39,"只读模板 · 另存副本")
		ui.label(186,331,["原配置与原快照，点击回合接管，之后由你操作。","第 0 步用当前配置重跑。其他节点仅做局部接管，不复现前序。","加载独立副本后可调 F2 战斗、狂猎和相邻格。"][mode],16,ui.TEAL)
		if book.nodes.size()>10: ui.button("sc_page",995,309,96,29,"换页")
		var turns = book.nodes.keys()
		turns.sort()
		for i in mini(10,turns.size()-10*page):
			var t = turns[page*10+i]
			ui.button("sc_at"+str(t),186+i%5*183,345+int(i/5)*48,175,41,"%d  %s"%[t,book.nodes[t].label.left(6)])
	ui.label(186,456,("测试中 · "+Modes[anchor.mode]+" · "+anchor.source.title if active else "普通对局")+"   /   第 %d 步"%s.turn,17,ui.GOLD)
	ui.button("sc_save",186,520,322,41,"保存本局为新模板及快照","green")
	ui.button("sc_reload",520,520,275,41,"R  重置接管节点","normal",not active)
	ui.button("sc_leave",806,520,287,41,"返回原普通对局","normal",not active)
	if custom:
		var items = {"dir":"方向  "+["上","右","下","左"][direction],"wall":"切换墙","foe":"增删怪","o":"经验豆","v":"紫晶","h":"红心","erase":"清资源"}
		var i = 0
		for k in items:
			ui.button("sc_"+k,186+i*131,577,122,40,items[k])
			i+=1
	else: ui.label(186,605,"保存包含区域起点、行动与当前快照。测试中禁用换区与预设写入，R 直接回到接管点。",16,ui.MUTED)
	ui.label(186,654,msg,17,ui.GOLD)
	ui.label(186,701,"Lab 回放导出后重新打开本页。历史核心不匹配时请切换当前版本，快照结构不兼容将拒绝加载。",15,ui.MUTED)
