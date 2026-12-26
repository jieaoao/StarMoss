extends RefCounted

const C = preload("res://core/world_config.gd")
const ICONS = {"商店":"商","首领":"王","装备强化":"锤","属性重铸":"铸","生命恢复":"+","特殊事件":"?","神秘事件":"?","祭坛":"祭","宝箱":"宝"}

static func describe(run,p):
	var s = run.state
	var info = []
	if s.beans.has(p):
		info.append({"o":"普通豆 +%d 经验"%s.rules.bean_xp,"v":"紫晶 +%d 经验"%s.rules.rare_xp,"h":"生命豆 +%d"%s.rules.heal}[s.beans[p]])
	if s.coins.has(p): info.append("金币 ×%d"%s.coins[p])
	if s.board.is_empty(): return "   ".join(info)
	var b = s.board
	if b.nodes.has(p): info.append(b.nodes[p])
	if b.exits.has(p): info.append("通往 "+run.World.title(b.exits[p]))
	return "   ".join(info)

static func landmarks(ui):
	var b = ui.run.state.board
	if b.is_empty(): return
	for p in b.exits:
		var pt = ui.cell(p)
		var color = C.COLORS[b.exits[p].theme_id-1]
		ui.rect(pt.x-13,pt.y-13,26,26,ui.INK)
		ui.draw_rect(Rect2(pt-Vector2(12,12),Vector2(24,24)),Color(color),false,3)
		ui.draw_colored_polygon([pt+Vector2(0,-9),pt+Vector2(9,3),pt+Vector2(-9,3)],Color(color))
	for p in b.nodes:
		var pt = ui.cell(p)
		var name = b.nodes[p]
		var color = {"商店":ui.GOLD,"首领":"ff788f","生命恢复":"82ffa9"}.get(name,ui.TEAL)
		ui.panel(pt.x-12,pt.y-12,24,24,ui.INK,color)
		if name=="商店":
			for i in 5: ui.rect(pt.x-10+4*i,pt.y-9,4,7 if i%2 else 9,color if i%2==0 else "db8530")
			ui.rect(pt.x-6,pt.y+3,12,5,color)
		elif name=="首领":
			for i in 3: ui.rect(pt.x-10+i*8,pt.y-8,5,11,color)
			ui.rect(pt.x-10,pt.y,21,7,color)
		else:
			ui.center(pt.x,pt.y+6,ICONS[name],16,color,true)

static func mini(ui):
	var s = ui.run.state
	for pos in s.beans:
		var p = ui.cell(pos)
		var size = 11 if s.beans[pos]=="o" else 17
		ui.rect(p.x-size/2.0,p.y-size/2.0,size,size,{"o":"88cfff","v":"db86ff","h":"7eff93"}[s.beans[pos]])
	for pos in s.coins:
		ui.draw_circle(ui.cell(pos)+Vector2(6,4),8,Color(ui.GOLD))
	for f in s.foes:
		var p = ui.cell(f.pos)
		ui.rect(p.x-11,p.y-11,22,22,ui.VIOLET if f.wild else ui.RED)
		if f.warning or f.last!=null: ui.rect(p.x-6,p.y-6,12,12,ui.WHITE if f.warning else ui.INK)
		if ui.lab.target==f.id: ui.draw_circle(p,16,Color.WHITE,false,4)
	var hero = ui.cell(s.player.pos)
	ui.draw_circle(hero,10/ui.cam.scale,Color(ui.INK),false,4/ui.cam.scale)
	ui.draw_circle(hero,10/ui.cam.scale,Color(ui.GOLD),false,2/ui.cam.scale)
	ui.draw_circle(hero,4/ui.cam.scale,Color.WHITE)
	ui.Overlay.labels(ui)

static func frame(ui):
	var bg = "090e1a"
	ui.rect(0,0,1280,88,bg)
	ui.rect(0,718,1280,82,bg)
	ui.rect(0,88,28,630,bg)
	ui.rect(928,88,352,630,bg)
	var s = ui.run.state
	var b = s.board
	ui.draw_rect(ui.cam.FRAME,Color(ui.RIM),false,2)
	if b.is_empty(): return
	var index = 0
	for p in b.exits:
		var dest = b.exits[p]
		var pt = ui.cell(p)
		var color = C.COLORS[dest.theme_id-1]
		var x = 45+index*222
		ui.label(x,739,"▲  "+ui.run.World.title(dest)+"   第 %d 列"%(p.x+1),15,color,true)
		if ui.cam.FRAME.has_point(pt):
			ui.draw_circle(pt,10,Color(color),false,2)
		index += 1
	var info = ui.picked
	var pos = s.player.pos
	if b.nodes.has(pos): info = "F  交互 · "+b.nodes[pos]
	if b.exits.has(pos): info = "F  查看出口"
	if not info:
		info = "Tab 全图   滚轮缩放   中键拖动" if ui.cam.follow else "自由视角   X 恢复跟随   Tab 全图"
		info += "   %d%%"%roundi(ui.cam.scale*100)
	ui.label(509,739,info,15,ui.GOLD if info.begins_with("F") or not ui.cam.follow else ui.MUTED)
	if ui.arena.small:
		for p in b.nodes:
			var pt = ui.cell(p)
			if ui.cam.FRAME.has_point(pt) and p!=pos:
				ui.draw_rect(Rect2(pt-Vector2(6,6),Vector2(12,12)),Color(ui.INK))
				ui.center(pt.x,pt.y+5,ICONS[b.nodes[p]],13,ui.GOLD if b.nodes[p]=="商店" else ui.TEAL,true)

static func dialog(ui,s):
	var b = s.board
	var pos = s.player.pos
	var gate = ui.overlay=="exit"
	var title = ui.run.World.title(b.exits[pos]) if gate else b.nodes[pos]
	var boss = title=="首领" and not s.defeated
	ui.panel(355,248,570,304,ui.INK,ui.RIM)
	ui.center(640,307,"进入 "+title+"？" if gate else title+" · 占位",28,ui.GOLD,true)
	var note = "确认将清空回溯历史，无法返回本区域。" if gate else "此处仅供查看，暂不提供实际功能。"
	if gate and s.deep: note = "确认离区将结束推演，清空历史，不退还推演能量。"
	if boss: note = "模拟击败首领后，顶部出口将开放。"
	if title=="首领" and s.defeated: note = "已模拟击败首领，顶部出口已开放。"
	ui.center(640,364,note,18,ui.WHITE)
	var hint = "本次交互不消耗行动"
	if gate and s.hunt.phase=="active":
		hint = "未结束的狂猎不会发放生存奖励。"
		if s.rules.staged:
			hint = "提前撤离只结已完成阶段，放弃整轮重试，不含击杀档。" if s.rules.time_v2 else "提前撤离只结已完成阶段，锚点失效，不含击杀档。"
			var q = ui.run.Hunt.quote(s,true)
			ui.center(640,434,ui.AnchorUI.amount(q,"xp")+"     "+ui.AnchorUI.amount(q,"gold"),15,ui.GOLD)
	elif gate and s.hunt.phase=="rest" and not s.hunt.receipt.is_empty():
		hint = "狂猎已结算，离区不再发奖。"
		var q = s.hunt.receipt
		ui.center(640,434,ui.AnchorUI.amount(q,"xp")+"     "+ui.AnchorUI.amount(q,"gold"),15,ui.GOLD)
	ui.center(640,401,hint,16,ui.MUTED)
	ui.button("cancel",398,456,217,51,"Esc   返回地图")
	ui.button("again",633,456,250,51,"回车   "+("确认进入" if gate else ("模拟击败首领" if boss else "关闭")),"green")

static func report(ui,s):
	var page = clampi(ui.atlas.page,0,s.records.size())
	ui.atlas.page = page
	var local = ui.run.World.summary(s) if page==0 else s.records[page-1]
	var total = ui.run.World.tally(s)
	for k in ["started","completed"]: total[k] += s.past[k]
	total.wild += s.past.total
	ui.panel(221,50,838,700,ui.INK,ui.RIM)
	ui.label(268,105,"遗迹探索完成" if s.ended else "探索战绩",28,ui.GOLD,true)
	ui.label(583,102,"完成 %d 区 · %d 阶段    等级 %d   %s"%[s.cleared,s.stages_done,s.growth.level,"含调试" if s.debugged else ""],18,ui.TEAL)
	ui.label(268,152,"%s     最短 %d 步     实际 %d 步     生命 %d   能量 %d"%[local.name,local.short,local.steps,local.hp,local.energy],18)
	var names = {"steps":"有效行动","moves":"成功移动","shots":"主动攻击","misses":"空挥","waits":"等待","kills":"总击杀","started":"触发狂猎","completed":"完成狂猎","wild":"猎怪击杀","blue":"蓝豆经验","rare":"紫晶经验","combat":"击杀经验","earned":"金币入账","healed":"生命豆恢复","damage":"受到伤害"}
	var i = 0
	for x in [268,661]:
		ui.label(x,207,"统计项",17,ui.MUTED)
		ui.label(x+151,207,"区域",17,ui.MUTED)
		ui.label(x+252,207,"全局",17,ui.MUTED)
	for k in names:
		var x = 268+int(i/8.0)*393
		var y = 248+i%8*39
		ui.label(x,y,names[k],17)
		ui.label(x+151,y,str(local[k]),18,ui.TEAL)
		ui.label(x+252,y,str(total[k]),18,ui.GOLD)
		i += 1
	ui.center(640,580,"当前地图" if not page else "区域记录  %d / %d"%[page,s.records.size()],16,ui.MUTED)
	ui.button("prev_record",268,614,209,48,"上一张","normal",page==0)
	ui.button("next_record",493,614,209,48,"下一张","normal",page>=s.records.size())
	ui.button("again" if s.ended else "cancel",718,614,284,48,"回车   新的一局" if s.ended else "Esc   继续游戏","green")
	if s.rules.time_v2 and local.has("discarded"):
		var d = local.discarded
		ui.center(640,709,"种子 %d   ·   已撤销推演和重试 %d 步 / %d 杀 / 受伤 %d   ·   整轮重试 %d 次"%[local.seed,d.turns,d.kills,d.damage,d.retries],16,ui.MUTED)
	else: ui.center(640,709,"种子 %d   ·   左右按钮浏览已走过的区域"%local.seed,16,ui.MUTED)
