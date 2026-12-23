extends RefCounted

const Orders = preload("res://core/orders.gd")
const TABS = ["规则","普通协作","刺激","搜捕","围猎","暴走","结算","现场","锚点"]
const SWITCHES = {"staged":"三阶段节奏","dual":"双职责战术","stimulus":"连续击杀刺激","reinforce":"动态增援选点","fatigue":"参猎者疲劳","clear_gather":"搜捕清历史","clear_pack":"围猎清历史","clear_rage":"暴走清历史","clear_reward":"发奖清历史"}
const LOCAL = {"local_count":"普通围堵上限","local_ratio":"普通围堵 %","local_cycle":"普通决策间隔","predict":"狂猎预测距离","intercept":"拦截距离上限","junction":"同一路口上限","plan_radius":"局部绕路范围","wait_bonus":"等待几步抵一格"}
const BURST = {"alert_pct":"预警比例 %","notice":"提前提醒步数","burst_window":"统计窗口","burst_need":"每档击杀数","burst_gain":"每档刺激值","burst_cap":"单次上限","burst_cd":"刺激冷却","cool_pct":"冷却积累 %","slow":"疲劳间隔倍数"}
const PHASE = {"time":"持续步数","move":"移动间隔","seats":"攻击名额","cycle":"决策间隔","count":"围堵人数上限","ratio":"围堵比例 %","spawn":"刷新间隔","weight":"撤离奖励权重"}
const PRIZE = {"base_gold":"基础金币","base_xp":"基础经验","xp_1":"一档额外经验","xp_2":"二档额外经验","xp_3":"三档额外经验","kills_1":"一档击杀","kills_2":"二档击杀","kills_3":"三档击杀","gold_1":"一档额外金币","gold_2":"二档额外金币","gold_3":"三档额外金币"}

var page = -1

func draw(ui,s):
	var h = s.hunt
	for i in TABS.size():
		ui.button("huntpage"+str(i),186+i*101,190,95,38,TABS[i],"on" if page==i else "normal")
	var i = 0
	if page==0:
		for k in SWITCHES:
			ui.lab.toggle(ui,s,k,SWITCHES[k],186+i%3*306,245+int(i/3.0)*56,292)
			i += 1
		ui.label(190,459,"双职责关闭时沿用旧站位。普通怪感知与通知还需开启「战术」页的战术系统。",16,ui.MUTED)
		ui.label(190,494,"关闭三阶段节奏使用旧准备制。完整复现请选择历史复现或只读旧版默认。",16,ui.MUTED)
	elif page==8:
		ui.lab.toggle(ui,s,"anchor_enabled","狂猎锚点",188,252,260)
		for k in ["anchor_xp_pct","anchor_gold_pct"]:
			var x = 480+i*311
			ui.label(x,279,"经验扣 %" if i==0 else "金币扣 %",16)
			ui.button(k+"-",x+94,252,49,40,"−")
			ui.center(x+177,279,str(s.rules[k]),17,ui.TEAL,true)
			ui.button(k+"+",x+211,252,49,40,"＋")
			i += 1
		var status = "本轮无锚点" if h.phase=="active" else "存活进入搜捕时自动设锚"
		if not s.anchor.is_empty():
			status = ui.AnchorUI.location(s.anchor)+"    覆盖 %d    返回 1"%int(not h.covered)
			if not s.rules.anchor_enabled: status += "（已暂停）"
		elif h.retry!="": status = ui.AnchorUI.penalty(h)
		ui.label(190,344,status,18,ui.GOLD,true)
		if not h.receipt.is_empty():
			ui.label(190,386,"上次结算    "+ui.AnchorUI.amount(h.receipt,"xp")+"      "+ui.AnchorUI.amount(h.receipt,"gold"),17,ui.TEAL)
		ui.label(190,438,"B 覆盖一次，N 返回一次。死亡重试共用返回机会。关闭再开启不会补发机会。",17)
		ui.label(190,478,"成功返回时锁定扣减比例，仅影响本轮狂猎额外奖励。扣减额分别四舍五入。",16,ui.MUTED)
	elif page==7:
		ui.label(190,262,"窗口击杀 %d    刺激冷却 %d    本轮击杀 %d    狂猎值 %d / %d"%[h.recent.reduce(func(a,b): return a+b,0),h.cd,h.kills,h.value,s.rules.hunt_max],17,ui.GOLD)
		ui.label(190,300,"阶段          进入    步数    受伤    击杀    三面包围    可走方向 0 / 1 / 2 / 3 / 4",16,ui.MUTED)
		for j in range(maxi(0,h.metrics.size()-5),h.metrics.size()):
			var m = h.metrics[j]
			var name = {"gather":"搜捕","pack":"围猎","rage":"暴走","rest":"疲劳","cool":"冷却"}[m.phase]
			ui.label(190,337+i*37,"%s #%d      %d       %d       %d       %d           %d              %s"%[name,m.round,m.entrants,m.turns,m.damage,m.kills,m.boxed,str(m.directions)],16)
			i += 1
	else:
		var nums = LOCAL if page==1 else (BURST if page==2 else (PRIZE if page==6 else PHASE))
		for k in nums:
			var key = Orders.KEYS[page-3]+"_"+k if nums==PHASE else k
			var x = 188+i%2*463
			var y = 240+int(i/2.0)*46
			ui.label(x,y+25,nums[k],16)
			ui.button(key+"-",x+230,y,52,36,"−")
			ui.center(x+320,y+25,str(s.rules[key]),17,ui.TEAL,true)
			ui.button(key+"+",x+363,y,52,36,"＋")
			i += 1
	ui.button("huntpage9",186,545,190,39,"返回狂猎")
	var phase = Orders.NAMES[h.stage] if h.phase=="active" and s.rules.staged else ui.run.Hunt.LABELS[h.phase]
	ui.label(403,571,"%s · 剩 %d 步    临时测试值    Shift ±10    观察路径请到「战术」"%[phase,h.left],16,ui.TEAL)
