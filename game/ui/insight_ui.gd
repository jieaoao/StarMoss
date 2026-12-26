extends RefCounted

const Scan = preload("res://core/insight.gd")
const Orders = preload("res://core/orders.gd")
const COLORS = ["c3ccdf","52ecff","ffc45c"]
const ROLES = ["待定","追击","围堵"]

var shown = false
var selected = null
var path = []
var notice = ""
var notice_until = 0

func clear():
	shown = false
	selected = null
	path = []

func visible(s):
	return shown and s.rules.insight_enabled and s.player.hp>0 and Scan.remaining(s)>0

func tell(ui,text):
	notice = text
	notice_until = Time.get_ticks_msec()+1550
	ui.queue_redraw()

func message(ui):
	if notice=="" or Time.get_ticks_msec()>=notice_until: return
	ui.panel(277,99,402,43,ui.INK,ui.GOLD)
	ui.center(478,127,notice,16,ui.GOLD,true)

func handle(ui,id):
	var s = ui.run.state
	if ui.overlay=="scan":
		if id=="cancel":
			ui.overlay = ""
			ui.zones.clear()
			ui.queue_redraw()
			return
		if id!="scan_confirm": return
		ui.overlay = ""
		ui.zones.clear()
	elif id!="scan": return
	elif ui.overlay!="":
		tell(ui,"倒下后无法发动洞察" if s.player.hp<=0 else "请先关闭当前面板")
		return
	var reason = Scan.blocked(s)
	if reason:
		tell(ui,reason)
		return
	notice = ""
	if Scan.remaining(s)>0:
		shown = not shown
	elif id!="scan_confirm" and (s.insight_spent.is_empty() or not assigned(s)):
		ui.overlay = "scan"
		ui.zones.clear()
	elif Scan.capture(ui.run):
		clear()
		shown = true
		ui.picked = ""
	ui.queue_redraw()

func assigned(s):
	return s.foes.any(func(f): return f.wild and ((s.rules.dual and f.role!=0) or f.target!=null))

func select_mark(ui,pos):
	var view = ui.run.state.insight
	selected = pos if view.marks.has(pos) and pos!=selected else null
	path = Scan.route(ui.run,pos) if selected!=null else []
	ui.queue_redraw()

func confirm(ui,s):
	ui.panel(316,222,648,356,ui.INK,"4dabbf")
	ui.center(640,282,Orders.NAMES[s.hunt.stage]+" · 发动战术洞察？",26,ui.WHITE,true)
	ui.center(640,329,"本阶段仅一次，回溯不返还次数。",19,ui.GOLD,true)
	ui.center(640,370,"记录当前全图情报，最多保留 %d 次有效行动，切换阶段失效。"%mini(s.rules.insight_turns,s.hunt.left),17)
	ui.center(640,404,"发动不耗行动。按 V 隐藏或重看，点击快照标记查看参考路线。",16,ui.MUTED)
	if not assigned(s):
		ui.center(640,448,"参猎怪暂未分配职责，建议稍后再看。",17,ui.GOLD,true)
	else:
		ui.center(640,448,"怪物之后可能改道，红色预警以当前局面为准。",16,ui.TEAL)
	ui.button("cancel",354,480,260,52,"Esc   稍后再看")
	ui.button("scan_confirm",638,480,288,52,"回车   获取情报","green")

func control(ui,s):
	if not Scan.active(s):
		ui.label(1080,766,"不操作即暂停",16,ui.MUTED)
		return
	var left = Scan.remaining(s)
	var phase = Orders.NAMES[s.hunt.stage]
	var title = "V  战术洞察"
	var status = phase+" · 可用 1 次"
	var ready = true
	if not s.rules.insight_enabled:
		status = "洞察已关闭"
		ready = false
	elif left:
		title = "V  隐藏快照" if shown else "V  重看快照"
		status = "快照剩 %d 步"%left
	elif Scan.used(s,s.hunt.stage):
		status = phase+" · 已用"
		ready = false
	elif not s.foes.any(func(f): return f.wild):
		status = phase+" · 暂无参猎怪"
		ready = false
	ui.center(1146,738,status,14,ui.TEAL if ready else ui.MUTED,true)
	ui.button("scan",1052,745,188,39,title,"green" if ready and not left else ("on" if ready else "normal"),not ready)

func panel(ui,s):
	var v = s.insight
	ui.panel(946,506,294,213,"102637","408295")
	ui.label(961,535,"情报快照",19,COLORS[1],true)
	ui.label(1071,534,"采集于第 %d 步"%v.turn,14,ui.WHITE,true)
	for i in 3:
		var role = [1,2,0][i]
		var x = 969+i*91
		symbol(ui,Vector2(x,559),role,6)
		ui.label(x+11,565,"%s %d"%[ROLES[role],v.counts[role]],14,COLORS[role],true)
	ui.rect(961,578,262,1,"305364")
	if selected==null:
		ui.label(961,601,"点标记查看单只怪的参考路线",16,ui.WHITE,true)
		ui.label(961,624,"金色方框是围堵点，数字为数量",15,COLORS[2])
		ui.label(961,647,"Tab 全图   滚轮缩放   中键拖动",14,ui.MUTED)
	else:
		var m = v.marks[selected]
		ui.label(961,601,"#%d  %s    采集位置 %s"%[m.id,ROLES[m.role],selected],15,COLORS[m.role],true)
		var detail = "暂无确定目标"
		if m.goal!=null:
			var info = "已在目标格" if m.goal==selected else "无可用路线"
			if path.size()>1: info = "参考路线 %d 格"%(path.size()-1)
			detail = "目标 %s · %s"%[m.goal,info]
		ui.label(961,624,detail,14,ui.WHITE)
		var count = v.goals.get(m.goal,0) if m.role==2 else 0
		ui.label(961,647,("%d 只围堵同一点 · 可能改道"%count) if count>1 else "怪物可能改道，红色预警为实时",14,ui.MUTED)
	var n = s.growth.pending.size()
	ui.button("reward",961,664,263,40,"U   领取强化 × %d"%n,"green",n==0)

func symbol(ui,p,role,r):
	var c = Color(COLORS[role])
	ui.draw_circle(p,r+1.2,Color(ui.INK))
	if role==1:
		ui.draw_colored_polygon([p+Vector2(0,-r),p+Vector2(r,r*0.8),p+Vector2(-r,r*0.8)],c)
	elif role==2:
		ui.draw_colored_polygon([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r],c)
	else:
		ui.draw_circle(p,r*0.64,c,false,maxf(1.2,r*0.34),true)

# Draw in screen pixels, so symbols and paths remain legible in overview.
func draw(ui,s):
	var v = s.insight
	var tile = 30*ui.cam.scale
	var small = tile<19
	var r = clampf(tile*0.25,3.8 if tile>=8 else 2.7,9)
	var box = ui.cam.FRAME.grow(18)
	if selected!=null and path.size()>1:
		var tint = Color(COLORS[v.marks[selected].role])
		for i in range(1,path.size()):
			var a = ui.cell(path[i-1])
			var b = ui.cell(path[i])
			if i==path.size()-1: b = b.lerp(a,0.38)
			if not box.has_point(a) and not box.has_point(b): continue
			ui.draw_line(a,b,Color(ui.INK),4 if small else 6)
			ui.draw_line(a.lerp(b,0.09),a.lerp(b,0.91),tint,2 if small else 3)
			if not small and i!=path.size()-1:
				var mid = a.lerp(b,0.55)
				var d = (b-a).normalized()
				var side = d.orthogonal()
				ui.draw_colored_polygon([mid+d*5,mid-d*3+side*4,mid-d*3-side*4],Color.WHITE)
	for pos in v.goals:
		var pt = ui.cell(pos)
		if not box.has_point(pt): continue
		var square = Rect2(pt-Vector2.ONE*tile*0.35,Vector2.ONE*tile*0.7)
		ui.draw_rect(square,Color(ui.INK),false,3 if small else 5)
		ui.draw_rect(square,Color(COLORS[2]),false,1.6 if small else 2.5)
		if v.goals[pos]>1 and not small:
			ui.rect(pt.x-9,pt.y-9,18,18,ui.INK)
			ui.center(pt.x,pt.y+5,str(v.goals[pos]),13,COLORS[2],true)
	for pos in v.marks:
		var pt = ui.cell(pos)
		if not box.has_point(pt): continue
		var m = v.marks[pos]
		if pos==selected:
			ui.draw_circle(pt,tile*0.46,Color.WHITE,false,2,true)
			if m.goal!=null:
				ui.draw_circle(ui.cell(m.goal),tile*0.42,Color(COLORS[m.role]),false,2,true)
		var shift = Vector2(-1,1)*tile*(0.19 if not small else 0.12)
		symbol(ui,pt+shift,m.role,r)
	# On the overview a badge can cover the entire sprite. Keep a live location dot.
	if small:
		for f in s.foes:
			if not v.marks.has(f.pos): continue
			var pt = ui.cell(f.pos)+Vector2(1,-1)*tile*0.29
			ui.draw_circle(pt,2,Color(ui.INK))
			ui.draw_circle(pt,1.4,Color(ui.VIOLET if f.wild else ui.RED))

func warnings(ui,s):
	# After landmark labels, including on the mini map.
	var tile = 30*ui.cam.scale
	var small = tile<19
	var alarms = {}
	for f in s.foes:
		for p in f.locked: alarms[p] = true
	for p in alarms:
		var pt = ui.cell(p)
		if not ui.cam.FRAME.has_point(pt): continue
		var danger = Rect2(pt-Vector2.ONE*tile*0.43,Vector2.ONE*tile*0.86)
		ui.draw_rect(danger,Color("ff154947"))
		ui.draw_rect(danger,Color("ff3457"),false,2 if small else 3)
		if not small:
			ui.rect(pt.x+tile*0.43-9,pt.y-tile*0.43,10,14,"b01036")
			ui.center(pt.x+tile*0.43-4,pt.y-tile*0.43+12,"!",13,ui.WHITE,true)
