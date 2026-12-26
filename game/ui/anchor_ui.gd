extends RefCounted

const Orders = preload("res://core/orders.gd")

static func location(s):
	return "%s · 第 %d 步 · 位置 %s · 生命 %d"%[Orders.NAMES[s.hunt.stage],s.turn,s.player.pos,s.player.hp]

static func amount(q,k):
	var cut = q[k+"_cut"]
	return "%s  原 %d  扣 %d  实得 %d"%["经验" if k=="xp" else "金币",q[k]+cut,cut,q[k]]

static func penalty(h):
	return "%s已用 · 额外经验扣%d%% 金币扣%d%%"%["死亡重试" if h.retry=="death" else "主动返回",h.cut_xp,h.cut_gold]

static func history(ui,s,n,cap):
	var a = s.anchor
	ui.label(958,449,"回溯 %d / %d"%[n,cap],15,ui.TEAL,true)
	if s.hunt.retry!="":
		ui.button("undo",1100,432,127,31,"Z  退一步","green",n==0)
		ui.center(1093,485,penalty(s.hunt),13,ui.GOLD,true)
		return
	ui.label(1074,449,"锚点  %s · 第%d步"%[Orders.NAMES[a.hunt.stage],a.turn],14,ui.GOLD,true)
	ui.button("undo",954,457,84,34,"Z 回溯","green",n==0)
	ui.button("anchor_cover",1044,457,90,34,"B 覆盖 %d"%int(not s.hunt.covered),"normal",not ui.run.Anchor.can_cover(s))
	ui.button("anchor_return",1140,457,92,34,"N 返回 1","on")

static func death(ui,s):
	ui.panel(320,239,640,322,ui.INK,ui.RIM)
	ui.center(640,297,"你倒下了",30,ui.RED,true)
	ui.center(640,337,"第 %d 步    击杀 %d 只    普通回溯剩 %d 步"%[s.turn,s.kills,ui.run.history.frames.size()],18)
	ui.center(640,382,"锚点   "+location(s.anchor),18,ui.GOLD)
	ui.center(640,419,"Z 回溯不扣奖。返回锚点需再次确认，结束本局将放弃重试。",16,ui.MUTED)
	ui.button("undo",346,462,170,54,"Z  回溯行动","green",ui.run.history.frames.is_empty())
	ui.button("anchor_return",528,462,200,54,"N  返回锚点","on")
	ui.button("end",740,462,194,54,"回车  结束本局")

static func confirm(ui,s):
	var cover = ui.overlay=="anchor_cover"
	var title = "覆盖本轮锚点？" if cover else ("死亡重试 · 返回锚点？" if s.player.hp<=0 else "返回本轮锚点？")
	ui.panel(272,183,736,434,ui.INK,ui.VIOLET)
	ui.center(640,248,title,27,ui.WHITE,true)
	ui.center(640,305,("原锚点    " if cover else "返回至    ")+location(s.anchor),19,ui.GOLD,true)
	ui.center(640,347,("新锚点    " if cover else "当前      ")+location(s),18,ui.TEAL)
	if cover:
		ui.center(640,414,"主动覆盖剩 1 次，确认后旧锚点失效。本轮返回仍有 1 次。",18)
		ui.center(640,456,"覆盖不扣奖励，不消耗行动。",17,ui.MUTED)
	else:
		ui.center(640,401,"放弃锚点后的行动、击杀、拾取和升级，清空普通回溯。",18)
		var note = "主动返回和死亡重试共用最后 1 次机会。"
		if s.insight_spent.has(s.hunt.started): note += " 情报失效，洞察次数不返还。"
		ui.center(640,438,note,17,ui.MUTED)
		ui.center(640,480,"本轮狂猎额外经验扣 %d%%，额外金币扣 %d%%。正常收益不扣。"%[s.rules.anchor_xp_pct,s.rules.anchor_gold_pct],18,ui.GOLD,true)
	ui.button("cancel",321,528,291,53,"Esc  取消")
	ui.button("anchor_confirm",633,528,326,53,"回车  确认覆盖" if cover else "回车  确认返回","green")
