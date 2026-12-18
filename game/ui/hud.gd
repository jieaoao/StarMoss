extends Control

const Art = preload("res://ui/pixels.gd")
const INK = "10192b"
const PANEL = "152136"
const RIM = "314562"
const WHITE = "ebf3ff"
const MUTED = "9bb0c9"
const TEAL = "60edd3"
const GOLD = "ffd15a"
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
var lab = Lab.new()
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
	label(90,54,"吃豆人",32,WHITE,true)
	rect(212,28,2,28,RIM)
	label(235,50,"星苔遗迹",22,GOLD,true)
	panel(350,26,88,32,"163638","235258")
	center(394,48,"行动制",16,TEAL,true)
	button("stats",466,22,149,40,"Tab   角色属性")
	Art.stamp(self,Art.BEAST,Vector2(665,24),2)
	label(707,49,"剩余敌人",17,MUTED)
	label(789,50,"%02d" % s.foes.size(),23,RED,true)
	button("audio",863,22,115,40,"音效  " + ("开" if sound else "关"))
	button("debug",990,22,121,40,"F2   调试")
	button("reset",1123,22,117,40,"R   重开")
	var focus = lab.focus(s)
	if focus:
		lab.details(self,s,focus)
	else:
		draw_stats(s)
		draw_log(s)
	draw_history(s)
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
	key(886,744,42,"E")
	label(938,766,"敌人意图",17,TEAL if intents else WHITE)
	label(1080,766,"不操作即暂停",16,MUTED)
	if overlay != "":
		zones.clear()
		rect(0,0,1280,800,"050916c9")
		if overlay == "debug":
			lab.panel_ui(self,s)
		elif overlay == "stats":
			draw_attributes(s)
		elif overlay == "reward":
			draw_rewards(s)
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
	var shots = "无限能量" if r.infinite_energy else ("可攻 %d 次" % int(en/float(r.attack_cost)) if run.can_fire() else "能量不足")
	label(1125,190,shots,16,tone if run.can_fire() else GOLD,true)
	rect(966,199,254,14,"344761")
	rect(966,199,254.0*en/r.max_energy,14,tone)
	if r.max_energy<=r.attack_cost*60:
		for tick in range(r.attack_cost,r.max_energy,r.attack_cost):
			rect(965+round(254.0*tick/r.max_energy),199,2,14,INK)
	label(965,239,"经验  %d / %d" % [g.xp,g.needed],16,GOLD)
	rect(966,248,254,7,"324461")
	rect(966,248,254.0*g.xp/g.needed,7,GOLD)
	label(965,287,"攻击 %d   射程 %d–%d   耗能 %d" % [r.power,r.blind+1,value(s,"length"),r.attack_cost],16,WHITE,true)

func draw_history(s):
	var n = run.history.frames.size()
	var cap = s.rules.capacity
	panel(946,325,294,165,"142638","305364")
	Art.stamp(self,Art.TIME,Vector2(966,348),2)
	label(1002,365,"行动回溯",19,WHITE,true)
	label(1140,365,"%d / %d" % [n,cap],18,TEAL,true)
	var bars = cap if cap <= 12 else 1
	for i in bars:
		var w = 258.0/bars
		rect(966+i*w,386,w-5,15,"304559")
		if i < n:
			rect(966+i*w,386,(w-5)*(1.0 if cap<=12 else float(n)/cap),15,TEAL)
	button("undo",966,421,254,48,"Z     回溯一步","green",n==0)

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
	if s.foes.is_empty():
		label(966,696,"已清场！可回溯或重开。",16,TEAL,true)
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
	center(640,321,"本局结束" if ended else ("你倒下了" if dead else "重新开始？"),32,RED if dead else GOLD,true)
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
		center(640,405,"本局进度和回溯记录会清空",17,MUTED)
		button("cancel",440,448,190,54,"Esc    取消")
		button("again",650,448,190,54,"回车    重开","green")

func draw_attributes(s):
	panel(392,116,496,568,INK,RIM)
	label(425,170,"巡光者  ·  等级 %d" % s.growth.level,24,GOLD,true)
	button("stats",749,139,110,41,"Tab  关闭")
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
	label(425,466,"移动回能 %d    攻击耗能 %d    回溯 %d 步" % [s.rules.move_gain,s.rules.attack_cost,s.rules.capacity],17)
	label(425,503,"本局击杀  %d 只          待领奖励  %d 份" % [s.kills,s.growth.pending.size()],17)
	rect(425,527,430,1,RIM)
	label(425,566,"蓝豆 +%d    紫晶 +%d    击杀 +%d 经验    金币 %d" % [s.rules.bean_xp,s.rules.rare_xp,s.rules.kill_xp,s.gold],17,GOLD)
	label(425,604,"红心生命豆   +%d 生命，满血时留在原地" % s.rules.heal,17,RED)
	label(425,643,"升级自动暂存奖励，可随时按 U 查看。",16,MUTED)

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
	center(640,482,"确认后将清空 %d 步回溯历史，上限不变。" % run.history.frames.size(),18,GOLD)
	button("cancel",322,523,279,52,"Esc    稍后再选")
	button("claim",625,523,332,52,"回车    确认强化","green",selected<0)
