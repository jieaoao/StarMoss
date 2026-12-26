extends RefCounted

const Vision = preload("res://core/vision.gd")
const ROLES = ["待定","追击","围堵"]
const COLORS = ["b0bed4","65efff","ffb960"]
var data = {}
var selected = -1

func active(ui):
	var s = ui.run.state
	return s.rules.time_v2 and not s.ended and (not s.deep.is_empty() or (s.rules.insight_enabled and ui.time_ui.vision))

func reset():
	selected = -1
	data = {}

func refresh(ui):
	if not active(ui):
		reset()
		return
	data = Vision.build(ui.run,selected)
	if not data.selected: selected = -1

func choose(ui,pos):
	var id = data.marks.get(pos,{}).get("id",-1)
	selected = id if selected!=id else -1
	refresh(ui)
	ui.queue_redraw()

func panel(ui,s):
	var d = data
	ui.panel(946,506,294,213,"122438","43789b")
	ui.label(959,534,"增强洞察" if s.deep else "战术洞察",18,ui.TEAL,true)
	ui.label(1053,534,"▲ 追击 %d"%d.counts[1],14,COLORS[1],true)
	ui.label(1141,534,"◆ 围堵 %d"%d.counts[2],14,COLORS[2],true)
	ui.rect(961,546,262,1,"395372")
	if d.race:
		var q = d.race
		ui.label(960,567,"争夺路口 %s   ·   预计抵达"%q.cell,15,ui.WHITE,true)
		ui.label(960,590,"你 %d 步   /   #%d 约 %d 步"%[q.hero,q.id,q.foe],16,ui.GOLD,true)
	else:
		ui.label(960,568,"当前未发现明确的争夺路口",15,ui.MUTED)
		ui.label(960,590,"点选怪物标记查看战略目标",15,ui.WHITE)
	if d.selected:
		var m = d.selected
		var goal = "目标 "+str(m.goal) if m.goal!=null else "目标待定"
		var eta = "约 %d 步"%m.eta if m.eta>=0 else "路线待定"
		ui.label(960,613,"#%d %s  %s  %s"%[m.id,ROLES[m.role],goal,eta],13,COLORS[m.role],true)
	elif s.deep:
		ui.label(960,613,"蓝红线 · 足迹   橙纹 · 潜在   金点 · 掉落" if ui.run.Arms.enabled(s) else "蓝线 · 你    红线 · 怪物    橙纹 · 潜在",13,"9bbffe")
	else:
		ui.label(960,613,"金框为围堵点 · 路线可能改变",14,COLORS[2])
	ui.label(960,638,"黄虚框 · 预计移动     红格 · 已锁定",14,ui.WHITE)
	var n = s.growth.pending.size()
	ui.button("reward",960,657,266,44,"U   查看强化 × %d"%n,"green",n==0)

# History and orange hatching go under live actors, never over their HP or locks.
func under(ui):
	var box = ui.cam.FRAME.grow(35)
	var tile = 30*ui.cam.scale
	for p in data.danger:
		var at = ui.cell(p)
		if not box.has_point(at): continue
		var r = tile*0.39
		ui.draw_rect(Rect2(at-Vector2.ONE*r,Vector2.ONE*r*2),Color("ff922627"))
		for i in [-1,0,1]:
			var a = Vector2(-1+maxi(i,0),1+mini(i,0))*r
			var b = Vector2(1+mini(i,0),-1+maxi(i,0))*r
			ui.draw_line(at+a,at+b,Color("ff943488"),1.5)
	var tracks = data.tracks
	for id in tracks:
		if id!=0: trace(ui,tracks[id],"ff6677",box,tile)
	if tracks.has(0): trace(ui,tracks[0],"4daaff",box,tile)

func trace(ui,segments,color,box,tile):
	var w = clampf(tile*0.14,1.6,5)
	for pair in segments:
		var a = ui.cell(pair[0])
		var b = ui.cell(pair[1])
		if not box.has_point(a) and not box.has_point(b): continue
		ui.draw_line(a,b,Color("10182ac9"),w+2)
		ui.draw_line(a,b,Color(color),w)
		ui.draw_circle(a,w*0.65,Color(color))
		ui.draw_circle(b,w*0.65,Color(color))

func over(ui):
	var d = data
	var tile = 30*ui.cam.scale
	var box = ui.cam.FRAME.grow(12)
	var small = tile<19
	var r = tile*0.39
	for p in d.next:
		var center = ui.cell(p)
		if not box.has_point(center): continue
		for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var mid = center+dir*r
			var offset = dir.orthogonal()*r
			ui.draw_dashed_line(mid-offset,mid+offset,Color("ffe258"),1.3 if small else 2.2,maxf(1.5,r*0.39))
	for p in d.goals:
		if d.locked.has(p) or not box.has_point(ui.cell(p)): continue
		ui.draw_rect(Rect2(ui.cell(p)-Vector2.ONE*r*0.72,Vector2.ONE*r*1.44),Color(COLORS[2]),false,2)
	for i in range(1,d.route.size()):
		var a = ui.cell(d.route[i-1])
		var b = ui.cell(d.route[i])
		if not box.has_point(a) and not box.has_point(b): continue
		if d.locked.has(d.route[i]): continue
		# Blue-white dots describe a strategic route, never a yellow prediction line.
		for u in [0.27,0.5,0.73] if not small else [0.5]:
			var dot = a.lerp(b,u)
			ui.draw_circle(dot,1.6 if small else 3,Color(ui.INK))
			ui.draw_circle(dot,1 if small else 2,Color("d5f3ff"))
	for p in d.marks:
		var m = d.marks[p]
		var pt = ui.cell(p)
		if not box.has_point(pt): continue
		if m.id==selected: ui.draw_circle(pt,r*1.16,Color.WHITE,false,2,true)
		var shift = Vector2(-1,1)*tile*(0.23 if not small else 0.12)
		ui.intel.symbol(ui,pt+shift,m.role,clampf(tile*0.19,2.8,8))
	if d.race and not d.locked.has(d.race.cell):
		var pt = ui.cell(d.race.cell)
		ui.draw_circle(pt,r,Color("fff6c2"),false,2,true)
		# Keep the numbers in the sidebar. A floating caption hides nearby actors.
		if not small:
			for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				var tip = pt+dir*r*0.60
				var end = pt+dir*r*0.97
				ui.draw_colored_polygon([tip,end+dir.orthogonal()*3,end-dir.orthogonal()*3],Color("fff6c2"))
	if ui.run.state.deep:
		var pt = ui.cell(ui.run.state.deep.origin)
		ui.draw_circle(pt,r*1.15,Color("62b7ff"),false,2,true)
