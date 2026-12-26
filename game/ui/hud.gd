extends Control

const Art = preload("res://ui/pixels.gd")
const INK = "10192b"
const PANEL = "152136"
const RIM = "314562"
const WHITE = "ebf3ff"
const MUTED = "9bb0c9"
const TEAL = "60edd3"
const GOLD = "ffd15a"
const VIOLET = "ce9bff"
const RED = "ff7181"

var energy_flash = 0.0
var regular = SystemFont.new()
var bold = SystemFont.new()
var zones = {}
var hover = ""
var run
var overlay = ""
var ranges = false
var intents = false
var sound = true
var selected = -1
const Lab = preload("res://ui/lab.gd")
const AnchorUI = preload("res://ui/anchor_ui.gd")
var lab = Lab.new()
var intel = preload("res://ui/insight_ui.gd").new()
var time_ui = preload("res://ui/deep_ui.gd").new()
var vision_ui = preload("res://ui/vision_ui.gd").new()
var armory = preload("res://ui/armory.gd").new()
var reverse = preload("res://ui/reverse.gd").new()
const NAMES = {"power":"直线伤害","length":"最远射程","ram":"碰撞伤害","health":"生命上限","pierce":"额外穿透"}

func value(s,k):
	return s.rules.length+s.rules.blind if k=="length" else s.rules[k]

func _init():
	for font in [regular,bold]:
		font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
		font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	bold.font_weight = 700

func rect(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),Color(c))

func panel(x,y,w,h,fill = PANEL,edge = RIM):
	rect(x+3,y,w-6,h,edge)
	rect(x,y+3,w,h-6,edge)
	rect(x+2,y+4,w-4,h-8,fill)
	rect(x+4,y+2,w-8,h-4,fill)

func label(x,y,txt,size=18,c=WHITE,strong=false):
	var font = bold if strong else regular
	draw_string(font, Vector2(x,y),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(c))

func center(x,y,txt,size=18,c=WHITE,strong=false):
	var font = bold if strong else regular
	label(round(x-font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x/2),y,txt,size,c,strong)

func button(id,x,y,w,h,txt,style="normal",disabled=false):
	var bg = "20324a"
	var fg = WHITE
	var edge = "3a5270"
	if style == "green":
		bg = TEAL
		fg = "0c2e33"
		edge = "97f9da"
	if style == "on":
		bg = "1a474a"
		fg = TEAL
		edge = "318a88"
	if disabled:
		bg = "1e2a3e"
		fg = "8195af"
		edge = "304058"
	else:
		zones[id] = Rect2(x,y,w,h)
		if hover == id:
			bg = Color(bg).lightened(0.12)
			edge = TEAL
	panel(x,y,w,h,bg,edge)
	center(x+w/2.0,y+h/2.0+6,txt,17,fg,true)

func key(x,y,w,txt):
	panel(x,y,w,31,"1b2a43","3f536e")
	center(x+w/2.0,y+22,txt,16,WHITE,true)

func draw_hud():
	zones.clear()
	var s = run.state
	Art.stamp(self,Art.GEM,Vector2(40,24),3)
	label(90,52,"星苔遗迹",26,WHITE,true)
	rect(212,28,2,28,RIM)
	var heading = {"prep":"准备狂猎","active":"狂猎开始" if s.hunt.left==s.rules.hunt_duration else "狂猎中","rest":"狂猎结束"}.get(s.hunt.phase,"狂猎降临")
	if s.board.is_empty():
		label(226,50,heading,22,VIOLET if s.hunt.phase=="active" else GOLD,true)
	else:
		label(222,49,run.World.title(s.board),15,run.World.Config.COLORS[s.board.theme_id-1],true)
	panel(350,19,88,46,"163638","235258")
	center(394,37,"v0.6.7",14,TEAL,true)
	center(394,56,"测试中" if get("scenes") and get("scenes").active else "武器系统",15,WHITE,true)
	button("stats",466,22,149,40,"C   角色属性")
	Art.stamp(self,Art.BEAST,Vector2(665,24),2)
	label(707,49,"存活敌人",17,MUTED)
	label(789,50,"%02d" % s.foes.size(),23,RED,true)
	button("audio",863,22,115,40,"音效  " + ("开" if sound else "关"))
	button("debug",990,22,121,40,"F2   调试")
	button("reset",1123,22,117,40,"R   重开")
	var focus = lab.focus(s)
	if vision_ui.active(self) and vision_ui.data:
		draw_stats(s)
		vision_ui.panel(self,s)
	elif intel.visible(s):
		draw_stats(s)
		intel.panel(self,s)
	elif focus:
		lab.details(self,s,focus)
	else:
		draw_stats(s)
		draw_log(s)
	draw_hunt(s)
	draw_history(s)
	if run.Arms.enabled(s):
		armory.bar(self,s)
	else:
		key(30,744,96,"W A S D")
		label(136,766,"移动回能",17)
		key(233,744,106,"↑ ↓ ← →")
		label(350,766,"原地攻击",17)
		key(452,744,82,"Space")
		label(544,766,"等待",17)
		key(625,744,42,"Z")
		label(678,766,"回溯",17)
		key(754,744,42,"Q")
		label(807,766,"射程",17,TEAL if ranges else WHITE)
	if s.rules.time_v2:
		time_ui.controls(self,s)
	else:
		key(886,744,42,"E")
		label(938,766,"敌人意图",17,TEAL if intents else WHITE)
		intel.control(self,s)
	if overlay != "":
		zones.clear()
		rect(0,0,1280,800,"050916c9")
		if overlay=="ground":
			armory.ground_panel(self,s)
		elif overlay in ["deep_confirm","deep_exit"]:
			time_ui.confirm(self,s)
		elif s.rules.time_v2 and overlay=="anchor_return":
			time_ui.retry(self,s)
		elif s.rules.time_v2 and overlay=="dead":
			time_ui.death(self,s)
		elif overlay=="scan":
			intel.confirm(self,s)
		elif overlay == "debug":
			lab.panel_ui(self,s)
		elif overlay in ["exit","facility"]:
			preload("res://ui/world_ui.gd").dialog(self,s)
		elif overlay in ["report","final"] and not s.board.is_empty():
			preload("res://ui/world_ui.gd").report(self,s)
		elif overlay=="complete" or overlay=="report":
			draw_report(s)
		elif overlay == "stats":
			draw_attributes(s)
		elif overlay == "reward":
			draw_rewards(s)
		elif overlay in ["anchor_cover","anchor_return"]:
			AnchorUI.confirm(self,s)
		elif overlay=="dead" and run.Anchor.available(s):
			AnchorUI.death(self,s)
		else:
			draw_dialog(s)

func draw_stats(s):
	panel(946,86,294,223)
	var r = s.rules
	var g = s.growth
	label(965,115,"巡光者",19,WHITE,true)
	if s.invincible:
		label(1038,115,"无敌",15,GOLD)
	label(1125,115,"金币 %d" % s.gold,16,GOLD,true)
	label(965,145,"生命  %d / %d" % [s.player.hp,r.health],16,RED,true)
	label(1125,145,"等级 %d" % g.level,16,WHITE)
	rect(966,154,254,10,"344761")
	rect(966,154,254.0*s.player.hp/r.health,10,RED)
	var en = s.player.energy
	var tone = Color(TEAL if run.can_fire() else "92a7c4").lerp(Color.WHITE,energy_flash)
	label(965,190,"能量  %d / %d" % [en,r.max_energy],16,tone,true)
	var cost = run.Arms.cost(s)
	var shots = "无限能量" if r.infinite_energy else ("可攻 %d 次" % int(en/float(cost)) if run.can_fire() else "能量不足")
	label(1125,190,shots,16,tone if run.can_fire() else GOLD,true)
	rect(966,199,254,14,"344761")
	rect(966,199,254.0*en/r.max_energy,14,tone)
	if r.max_energy<=cost*60:
		for tick in range(cost,r.max_energy,cost):
			rect(965+round(254.0*tick/r.max_energy),199,2,14,INK)
	label(965,239,"经验  %d / %d" % [g.xp,g.needed],16,GOLD)
	rect(966,248,254,7,"324461")
	rect(966,248,254.0*g.xp/g.needed,7,GOLD)
	var w = run.Arms.current(s)
	if w.kind:
		label(965,287,"%s   伤害 %d   耗能 %d"%[run.Arms.title(w),run.Arms.damage(s,w),cost],16,armory.COLORS[w.grade],true)
	else:
		label(965,287,"攻击 %d   射程 %d–%d   耗能 %d" % [r.power,r.blind+1,value(s,"length"),cost],16,WHITE,true)

func draw_hunt(s):
	var h = s.hunt
	var r = s.rules
	var tone = {"normal":"959acc","prep":GOLD,"active":VIOLET,"rest":TEAL,"cool":MUTED}[h.phase]
	panel(946,317,294,100,PANEL,tone if h.phase in ["prep","active"] else RIM)
	if run.peaceful():
		label(965,346,"安全区域 · 暂停狂猎与刷新",17,TEAL,true)
		label(965,387,"前往首领图标按 F" if s.board.kind=="boss" and not s.defeated else "走到顶部出口继续",16,GOLD)
		return
	var name_text = run.Hunt.LABELS[h.phase]
	var meter = "%d / %d" % [h.value,r.hunt_max]
	var detail = "每步 +%d   击杀 +%d" % [r.hunt_step,r.hunt_kill]
	name_text = "探索 · 狂猎值" if h.phase=="normal" else name_text
	if h.phase!="normal":
		meter = "剩 %d 步" % h.left
		detail = "准备走位，积攒能量"
		if h.phase=="active":
			if h.left==r.hunt_duration:
				name_text = "狂猎开始"
			detail = "本轮击杀 %d" % h.kills
		elif h.phase=="rest":
			detail = "击杀 %d   金币 +%d" % [h.kills,h.bonus]
		elif h.phase=="cool":
			detail = "暂停积累狂猎值"
	if r.staged and r.hunt_enabled:
		draw_stages(s)
		return
	if not r.hunt_enabled:
		name_text = "持续刷新" if r.spawn_enabled else "基础战斗"
		meter = "狂猎关闭"
		detail = lab.spawn_info(self,s) if r.spawn_enabled else "清空全部敌人"
	label(964,344,name_text,17,tone,true)
	label(1120,344,meter,16,WHITE,true)
	rect(965,356,256,7,"344761")
	rect(965,356,256.0*h.value/r.hunt_max,7,tone)
	var detail_size = 15
	var space = 172 if r.hunt_enabled else 256
	while detail_size>11 and regular.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,detail_size).x>space:
		detail_size -= 1
	label(964,390,detail,detail_size,WHITE)
	if r.hunt_enabled:
		center(1182,390,("完成 %d 轮"%h.completed if not s.board.is_empty() else "%d/%d 轮" % [h.completed,r.hunt_goal]),13 if h.completed>=100 or r.hunt_goal>=100 else 15,TEAL if s.complete else tone,true)

func draw_stages(s):
	var h = s.hunt
	var r = s.rules
	var orders = run.Hunt.Orders
	var title = "探索"
	var status = "%d / %d"%[h.value,r.hunt_max]
	var hint = "搜捕 → 围猎 → 暴走"
	var detail = "每步 +%d   连杀刺激冷却 %d"%[r.hunt_step,h.cd]
	var ratio = float(h.value)/r.hunt_max
	var urgent = false
	var clear_next = ""
	if h.phase=="active":
		title = orders.NAMES[h.stage]
		status = "剩 %d 步 · 击杀 %d"%[h.left,h.kills]
		ratio = float(h.left)/orders.param(s,"time")
		var sides = [0,0,0,0]
		for f in s.foes:
			if not f.wild: continue
			var d = f.pos-s.player.pos
			var side = (1 if d.x>0 else 3) if absi(d.x)>absi(d.y) else (2 if d.y>0 else 0)
			sides[side] += maxi(1,12-absi(d.x)-absi(d.y))
		detail = "主袭 "+(["上","右","下","左"][sides.find(sides.max())] if sides.max() else "暂无")
		hint = "下阶段 · 疲劳，暂停增援"
		clear_next = "reward"
		if h.stage<2:
			var k = orders.KEYS[h.stage+1]
			hint = "下阶段 %s · 每%d步移动 · %d攻位"%[orders.NAMES[h.stage+1],r[k+"_move"],r[k+"_seats"]]
			clear_next = k
		if s.deep and h.left<=r.notice:
			detail += "   "+("末步将结算" if h.stage==2 else "推演可跨阶段")
		elif r["clear_"+clear_next] and h.left<=r.notice:
			detail += "   %d 步后清空回溯"%h.left
			urgent = h.left==1
	elif h.phase=="normal":
		if h.value>=run.Hunt.alert(r): title = "狂猎预警"
		var extra = run.Hunt.possible(s)
		if h.value+r.hunt_step*r.notice+extra>=r.hunt_max or (r.stimulus and h.value+r.hunt_step*r.notice+r.burst_cap>=r.hunt_max):
			urgent = h.value+r.hunt_step+extra>=r.hunt_max
			detail = ("本步可能" if urgent else "近期可能")+"进入搜捕"+("并清空回溯" if r.clear_gather else "")
	else:
		title = ("疲劳" if h.phase=="rest" else "冷却")+" · %d 步"%h.left
		detail = "存活奖励 +%d 金 +%d 经验"%[h.bonus,h.bonus_xp] if h.phase=="rest" else "积累速度 %d%% · 保留进度"%r.cool_pct
		hint = "随后进入冷却" if h.phase=="rest" else "随后恢复正常积累"
		if h.phase=="rest" and not h.receipt.is_empty():
			detail = AnchorUI.amount(h.receipt,"xp")
			hint = AnchorUI.amount(h.receipt,"gold")
	var color = RED if urgent else (GOLD if title=="狂猎预警" else (VIOLET if h.phase=="active" else TEAL))
	label(964,342,title,17,color,true)
	label(1080,342,status,15,WHITE,true)
	rect(965,351,256,5,"344761")
	rect(965,351,256*ratio,5,color)
	if urgent: rect(956,361,274,26,"682535")
	label(964,381,detail,15,WHITE if urgent else color,true)
	label(964,405,hint,14,MUTED)

func draw_history(s):
	var n = run.history.frames.size()
	var cap = run.Deep.limit(s)
	panel(946,425,294,73,"142638","305364")
	if s.rules.time_v2:
		time_ui.history(self,s,n,cap)
		return
	if run.Anchor.active(s) and (run.Anchor.available(s) or s.hunt.retry!=""):
		AnchorUI.history(self,s,n,cap)
		return
	label(963,455,"回溯  %d / %d" % [n,cap],16,TEAL,true)
	var bars = cap if cap <= 12 else 1
	for i in bars:
		var w = 123.0/bars
		rect(964+i*w,469,w-3,9,"304559")
		if i < n:
			rect(964+i*w,469,(w-3)*(1.0 if cap<=12 else float(n)/cap),9,TEAL)
	button("undo",1094,439,129,45,"Z   退一步","green",n==0)

func draw_log(s):
	panel(946,506,294,213)
	var n = s.growth.pending.size()
	button("reward",966,522,254,44,"U    领取升级奖励  × %d" % n,"green",n==0)
	label(966,595,"行动记录",17,WHITE,true)
	label(1112,595,"第 %03d 步" % s.turn,16,GOLD,true)
	var lines = [""]
	for part in s.log:
		var next = (lines.back()+"  "+part).strip_edges()
		if regular.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x>253 and lines.size()<3:
			lines.append(part)
		else:
			lines[-1] = next
	for i in lines.size():
		var size_px = 15
		while size_px>10 and regular.get_string_size(lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x>254:
			size_px -= 1
		label(966,620+i*21,lines[i],size_px,WHITE if i==0 else MUTED)
	if lines.size()<3 and not s.previous_log.is_empty():
		var previous = "上步  "+"  ".join(s.previous_log)
		if regular.get_string_size(previous,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x<=254:
			label(966,663,previous,13,MUTED)
	if s.complete and not s.foes.any(func(f): return f.warning):
		label(966,696,"测试完成 · C 查看战绩",16,TEAL,true)
	else:
		var eta = 999
		for foe in s.foes:
			if foe.warning:
				eta = mini(eta,foe.warning)
		if eta<999 and lab.layers.warning:
			label(966,696,"最近的攻击还剩 %d 步" % eta,17,RED,true)
		else:
			label(966,696,"点击怪物查看状态和范围",16,MUTED)

func draw_dialog(s):
	panel(412,255,456,290,INK,"47617e")
	var dead = overlay == "dead"
	var ended = overlay == "ended"
	center(640,321,"本局结束" if ended else ("你倒下了" if dead else "按当前参数重开？"),32,RED if dead else GOLD,true)
	center(640,366,"行动  %d  步      击杀  %d  只" % [s.turn,s.kills],20,WHITE)
	if ended:
		center(640,405,"本次试炼已结束",17,MUTED)
		button("again",495,448,290,54,"R    再来一局","green")
	elif dead:
		var n = run.history.frames.size()
		center(640,405,"还可以回溯 %d 步" % n if n else "没有可用的历史记录",17,MUTED)
		button("undo",440,448,190,54,"Z    回溯行动","green",n==0)
		button("end",650,448,190,54,"回车    结束本局")
	else:
		center(640,405,"保留调试参数，清空本局成长与回溯",17,MUTED)
		button("cancel",440,448,190,54,"Esc    取消")
		button("again",650,448,190,54,"回车    重开","green")

func draw_attributes(s):
	panel(392,116,496,568,INK,RIM)
	label(425,170,"巡光者  ·  等级 %d" % s.growth.level,24,GOLD,true)
	button("stats",749,139,110,41,"C  关闭")
	label(425,213,"当前属性",17,MUTED)
	label(706,213,"已选强化次数",17,MUTED)
	var y = 250
	for key_name in NAMES:
		label(425,y,NAMES[key_name],18)
		label(589,y,str(value(s,key_name)),19,TEAL,true)
		label(748,y,"× %d" % s.growth.taken[key_name],18)
		y += 31
	rect(425,391,430,1,RIM)
	label(425,429,"攻击宽度  %d 格       近身盲区  %d 格" % [s.rules.width,s.rules.blind],17)
	label(425,466,"移动回能 %d    攻击耗能 %d    回溯 %d 步" % [s.rules.move_gain,run.Arms.cost(s),run.Deep.limit(s)],17)
	label(425,503,"本局击杀  %d 只          待领奖励  %d 份" % [s.kills,s.growth.pending.size()],17)
	rect(425,527,430,1,RIM)
	label(425,566,"蓝豆 +%d    紫晶 +%d    击杀 +%d 经验    金币 %d" % [s.rules.bean_xp,s.rules.rare_xp,s.rules.kill_xp,s.gold],17,GOLD)
	label(425,604,"红心生命豆   +%d 生命，满血时留在原地" % s.rules.heal,17,RED)
	button("report",425,624,430,42,"查看本局战绩")

func draw_report(s):
	var h = s.hunt
	var t = s.stats
	panel(330,120,620,560,INK,VIOLET)
	center(640,181,"测试完成" if s.complete else "本局战绩",30,GOLD,true)
	var subtitle = "狂猎结束 · 本轮击杀 %d    额外金币 +%d" % [h.kills,h.bonus] if h.phase=="rest" else ("清场成功" if s.complete and not s.rules.hunt_enabled else "星苔遗迹 · 狂猎降临")
	center(640,223,subtitle,18,VIOLET)
	var rows = [["有效行动",s.turn,"成功移动",t.moves],["主动攻击",t.shots,"其中空挥",t.misses],["原地等待",t.waits,"总击杀",s.kills],["触发狂猎",h.started,"完成狂猎",h.completed],["猎怪击杀",h.total,"累计金币",s.gold],["累计受伤",t.damage,"当前等级",s.growth.level],["当前生命","%d / %d"%[s.player.hp,s.rules.health],"当前能量",s.player.energy]]
	for i in rows.size():
		for col in 2:
			var x = 389+col*273
			label(x,274+i*43,rows[i][col*2],18,MUTED)
			label(x+130,274+i*43,str(rows[i][col*2+1]),19,WHITE,true)
	button("cancel",392,588,496,54,"Esc    继续游戏","green")

func draw_rewards(s):
	var pending = s.growth.pending
	panel(284,183,712,434,INK,RIM)
	label(322,241,"选择一项强化",26,WHITE,true)
	label(798,239,"待领  %d  份" % pending.size(),18,GOLD,true)
	label(322,282,"按 1 / 2 / 3 或点击选项，每次领取一份。",17,MUTED)
	for i in 3:
		var attr = pending[0][i]
		var x = 322+i*216
		var amount = s.rules["bonus_"+attr]
		button("pick"+str(i),x,308,202,123,"","on" if selected==i else "normal")
		center(x+101,345,"%d    %s" % [i+1,NAMES[attr]],18,WHITE,true)
		center(x+101,383,"%d   →   %d" % [value(s,attr),value(s,attr)+amount],24,TEAL,true)
		if attr=="health":
			center(x+101,413,"同时恢复 %d 点生命" % amount,14,MUTED)
	center(640,482,"推演中仅可查看，退出后可确认强化。" if s.deep else "确认后将清空 %d 步回溯历史，上限不变。" % run.history.frames.size(),18,GOLD)
	if s.rules.time_v2 and not s.anchor.is_empty():
		center(640,508,"整轮重试会撤销进入搜捕后选择的强化。",16,TEAL)
	elif not s.anchor.is_empty():
		center(640,508,"确认后，锚点将移到强化完成后。主动覆盖次数不变。",16,TEAL)
	button("cancel",322,523,279,52,"Esc    稍后再选")
	button("claim",625,523,332,52,"推演中暂不可确认" if s.deep else "回车    确认强化","green",selected<0 or not s.deep.is_empty())
