extends RefCounted

const Deep = preload("res://core/deep.gd")
var pressed_at = -1
var pending = {}
var vision = false

func release_focus():
	pressed_at = -1

func reset():
	release_focus()
	pending = {}

func input(ui,event):
	if event is InputEventKey and event.keycode==KEY_Z:
		if event.echo: return true
		if event.pressed:
			if ui.overlay in ["","dead","report","complete"] and not event.alt_pressed and not event.is_command_or_control_pressed():
				if pressed_at<0: pressed_at = Time.get_ticks_msec()
				ui.queue_redraw()
		elif pressed_at>=0:
			poll(ui)
			if pressed_at>=0:
				release_focus()
				ui.command("undo")
				ui.queue_redraw()
		return true
	if pressed_at>=0 and (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		release_focus()
		ui.queue_redraw()
	if event is InputEventKey and event.pressed and not event.echo and ui.overlay in ["deep_confirm","deep_exit"]:
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER]: ui.command("deep_accept")
		elif event.keycode==KEY_ESCAPE: ui.command("cancel")
		return true
	return false

func poll(ui):
	if pressed_at<0: return
	if Time.get_ticks_msec()-pressed_at>=ui.run.state.rules.deep_hold_ms:
		release_focus()
		if ui.overlay=="": start(ui)
		else: ui.intel.tell(ui,"请在存活且可行动时长按 Z")
	ui.queue_redraw()

func start(ui):
	ui.intel.notice = ""
	var reason = Deep.blocked(ui.run.state)
	if reason:
		ui.intel.tell(ui,reason)
	elif Deep.begin(ui.run):
		ui.lab.target = -1
		ui.picked = ""
		ui.animate("rewind","深度回溯 · 短按 Z 可反复推演")
		ui.refresh()

func prompt(ui,dir,kind):
	var s = ui.run.state
	if not s.deep or not (Deep.full(s) or Deep.last(s)) or not ui.run.can_act(dir,kind): return false
	pending = {"dir":dir,"kind":kind}
	ui.overlay = "deep_confirm"
	ui.zones.clear()
	ui.queue_redraw()
	return true

func command(ui,id):
	var s = ui.run.state
	if ui.overlay in ["deep_exit","deep_confirm"]:
		if id not in ["cancel","deep_accept"]: return true
		var action = pending
		pending = {}
		ui.overlay = ""
		ui.zones.clear()
		if id=="deep_accept":
			if action:
				ui.step(action.dir,action.kind,true)
				return true
			if Deep.stop(ui.run):
				ui.animate("","已保留当前分支 · 推演结束")
		ui.refresh()
		return true
	if id=="deep":
		if ui.overlay=="":
			if s.deep:
				ui.overlay = "deep_exit"
				ui.zones.clear()
				ui.queue_redraw()
			else: start(ui)
		return true
	if id=="scan":
		if ui.overlay!="": return true
		ui.intel.notice = ""
		if s.deep: ui.intel.tell(ui,"推演期间强制开启增强洞察")
		elif not s.rules.insight_enabled: ui.intel.tell(ui,"常驻洞察已在 F2 关闭")
		else:
			vision = not vision
			ui.lab.target = -1
			ui.refresh()
		return true
	if s.deep and ui.overlay=="debug":
		if id in ["cancel","debug","range","intent","tab3","tab5","tab12"] or id.begins_with("view_") or id.begins_with("huntpage") or id.begins_with("brain"): return false
		ui.intel.tell(ui,"推演中只能查看，请先退出推演再修改")
		return true
	if s.deep and id=="debug" and ui.overlay=="":
		ui.lab.tab = 5
		ui.lab.hunt_panel.page = 8
	return false

func controls(ui,s):
	var cost = s.rules.deep_cost
	var live = vision and s.rules.insight_enabled
	ui.button("scan",883,744,149,38,"增强洞察" if s.deep else ("V  洞察 开" if live else "V  洞察 关"),"on" if s.deep or live else "normal")
	var tip = "长按 Z · 耗 %d"%cost if Deep.hunting(s) else "狂猎中长按 Z"
	if not s.rules.deep_enabled: tip = "深度回溯已关闭"
	if s.deep: tip = "保留当前分支"
	ui.center(1146,738,tip,14,ui.MUTED)
	ui.button("deep",1052,745,188,39,"退出推演" if s.deep else "深度回溯  %d 步"%s.rules.deep_depth,"on" if s.deep else "normal",not s.deep and Deep.blocked(s)!="")
	if pressed_at>=0:
		ui.rect(1052,781,188*clampf(float(Time.get_ticks_msec()-pressed_at)/s.rules.deep_hold_ms,0,1),4,ui.GOLD)

func history(ui,s,n,cap):
	var color = "75baff" if s.deep else ui.TEAL
	ui.label(959,450,("推演 %d / %d" if s.deep else "回溯 %d / %d")%[n,cap],16,color,true)
	ui.button("undo",1093,432,133,32,"Z  退一步","green",n==0)
	ui.label(959,479,"推演能量 %d / %d"%[s.focus,s.rules.deep_max],14,ui.WHITE,true)
	var note = ""
	if s.hunt.retry!="" and Deep.hunting(s): note = "重试已用 · 扣奖"
	elif Deep.hunting(s): note = "死亡可重试" if s.anchor and s.rules.anchor_enabled else "无整轮重试"
	elif s.rules.deep_enabled: note = "发动需 %d"%s.rules.deep_cost
	ui.label(1110,479,note,13,ui.GOLD if s.hunt.retry else ui.MUTED)
	ui.rect(959,486,266,5,"304559")
	ui.rect(959,486,266.0*s.focus/s.rules.deep_max,5,color)

func confirm(ui,s):
	var exiting = ui.overlay=="deep_exit"
	var title = "保留当前分支并退出推演？"
	var action = "原地退出，不消耗行动，不退还推演能量。"
	var body = "确认后清空推演历史，随后重新积累普通回溯。"
	if not exiting:
		var kind = pending.kind
		var dir = ["上","右","下","左"][ui.run.DIRS.find(pending.dir)] if kind!="wait" else ""
		action = "将执行一次 · "+("原地等待" if kind=="wait" else "向"+dir+("移动" if kind=="move" else "攻击"))
		if Deep.full(s):
			title = "深度已满 · 退出后继续？"
			body = "保留当前分支，不退款。这次行动按普通规则结算。"
		else:
			title = "狂猎末步 · 确认继续？"
			body = "存活将结算并清空推演，返还 %d 点能量。若倒下仍可回退。"%Deep.refund(s,Deep.depth(s)+1)
	ui.panel(281,213,718,374,ui.INK,ui.TEAL)
	ui.center(640,277,title,26,ui.WHITE,true)
	ui.center(640,328,"推演 %d / %d 步    ·    推演能量 %d"%[Deep.depth(s),s.deep.limit,s.focus],17,ui.TEAL)
	ui.center(640,377,action,19,ui.GOLD,true)
	ui.center(640,421,body,17)
	if not exiting and Deep.full(s) and Deep.last(s):
		ui.center(640,454,"该行动也是狂猎末步，存活即结算。",16,ui.GOLD)
	ui.button("cancel",331,492,287,53,"Esc   继续推演")
	ui.button("deep_accept",652,492,297,53,"回车   确认退出" if exiting else "回车   确认执行","green")

func death(ui,s):
	var available = ui.run.Anchor.available(s)
	var n = ui.run.history.frames.size()
	ui.panel(305,229,670,342,ui.INK,ui.RIM)
	ui.center(640,293,"你倒下了",30,ui.RED,true)
	ui.center(640,342,"第 %d 步    击杀 %d 只    %s可退 %d 步"%[s.turn,s.kills,"推演" if s.deep else "普通回溯",n],18)
	ui.center(640,390,"整轮重试回到搜捕起点，将折减本轮额外奖励。" if available else "本轮没有可用的整轮重试。",17,ui.GOLD)
	ui.center(640,426,"短按 Z 回退不消耗重试，不扣奖励。结束本局将放弃回退。",16,ui.MUTED)
	ui.button("undo",330,466,180,54,"Z   退一步","green",n==0)
	ui.button("anchor_return",523,466,217,54,"T   整轮重试","on",not available)
	ui.button("end",753,466,196,54,"回车   结束本局")

func retry(ui,s):
	var a = s.anchor
	ui.panel(272,183,736,434,ui.INK,ui.VIOLET)
	ui.center(640,245,"整轮重试 · 返回搜捕起点？",26,ui.WHITE,true)
	ui.center(640,299,"第 %d 步    位置 %s    生命 %d    推演能量 %d"%[a.turn,a.player.pos,a.player.hp,mini(a.focus,s.rules.deep_max)],18,ui.TEAL,true)
	ui.center(640,350,"撤销搜捕后的行动、所得、消耗和已选强化，恢复原待选项。",18)
	ui.center(640,390,"将退出推演并清空历史和轨迹。本轮仅此一次。",17,ui.MUTED)
	ui.center(640,456,"本轮额外经验扣 %d%%，额外金币扣 %d%%。正常击杀与拾取不扣。"%[s.rules.anchor_xp_pct,s.rules.anchor_gold_pct],18,ui.GOLD,true)
	ui.button("cancel",321,528,291,53,"Esc  取消")
	ui.button("anchor_confirm",633,528,326,53,"回车  确认重试","green")
