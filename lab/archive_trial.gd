extends SceneTree
const Archive = preload("res://scenes.gd")
const Probe = preload("res://ai_probe.gd")

func ints(x):
	if x is float: return int(x)
	if x is Dictionary or x is Array:
		for k in (x.keys() if x is Dictionary else range(x.size())): x[k]=ints(x[k])
	return x

func _init():
	build()

func build():
	var row = ints(JSON.parse_string(FileAccess.get_file_as_string("res://row.json")))
	var run = Archive.Run.new()
	var p = Archive.Profiles.defaults()
	p.merge(row.config,true)
	p.locked = true
	if FileAccess.file_exists("res://fixed.stm"):
		var saved = Archive.read("res://fixed.stm")
		if saved.is_empty() or saved.initial.turn!=0: return fail("模板不兼容")
		run = Archive.restore(saved,0)
		if not run: return fail("状态不兼容")
		p.world = row.config.get("tuning_world",p.world)
		Archive.configure(run,p)
	elif not Archive.Profiles.launch(run,p): return fail("原配置无法加载")
	var s = run.state
	var terrain = hash([s.map,s.edges,s.beans,s.player.pos,s.board.exits.keys(),s.foes.map(func(f):return f.pos)])
	if terrain!=row.terrain or s.edges!=row.edges: return fail("原始地形、怪物或豆子不匹配")
	var book = Archive.create(s,row.title,row.note)
	book.version = row.version
	book.source = row.source
	var probe = Probe.new()
	probe.start(run)
	var first = -1
	var low = s.player.hp
	Archive.mark(book,s,"初始状态")
	for i in row.route.length():
		while not s.growth.pending.is_empty():
			var choice = -1
			for k in ["health","power","ram","length","pierce"]:
				choice = s.growth.pending[0].find(k)
				if choice>=0: break
			if choice<0 or not run.claim(choice): return fail("强化不一致")
			if not book.claims.has(i): book.claims[i]=[]
			book.claims[i].append(choice)
		probe.before(run)
		if not Archive.act(run,row.route[i]): return fail("行动失败 %d"%(i+1))
		probe.after(run)
		for k in row.trace[i]:
			if probe.frame.get(k)!=row.trace[i][k]: return fail("第 %d 步 %s 不符"%[i+1,k])
		low = mini(low,s.player.hp)
		if first<0 and s.hunt.started>0: first=s.turn
		if row.builtin and Archive.MARKS.has(s.turn): Archive.mark(book,s,Archive.MARKS[s.turn])
		elif s.turn==row.point or s.turn==row.turns: Archive.mark(book,s,"回放节点")
	if [s.turn,s.kills,s.stats.damage,s.player.hp,first,s.growth.taken]!=[row.turns,row.kills,row.damage,row.hp,row.first_hunt,row.upgrades]: return fail("结算差异")
	book.route = row.route
	book.result = [s.board.w,s.board.h,book.initial.foes.size(),s.board.exits.size(),s.board.shortest.size()-1,first,s.turn,s.kills,s.stats.damage,low,s.player.hp]
	print("MATCH ",book.result," nodes=",book.nodes.keys())
	if row.builtin and (book.result!=[25,60,40,1,69,81,136,10,100,15,30] or not s.board.exits.has(s.player.pos)): return fail("923 指标不符")
	if not Archive.save_as("res://result.stm",book): return fail("写入失败")
	quit()

func fail(reason):
	printerr(reason)
	quit(1)
