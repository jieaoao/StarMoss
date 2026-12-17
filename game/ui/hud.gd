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

var regular = SystemFont.new()
var bold = SystemFont.new()
var zones = {}
var hover = ""
var run
var overlay = ""
var ranges = false
var intents = false
var sound = true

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
	Art.stamp(self,Art.BEAST,Vector2(665,24),2)
	label(707,49,"剩余敌人",17,MUTED)
	label(789,50,"%02d" % s.foes.size(),23,RED,true)
	button("audio",863,22,115,40,"音效  " + ("开" if sound else "关"))
	button("debug",990,22,121,40,"F2   调试")
	button("reset",1123,22,117,40,"R   重开")
	draw_stats(s)
	draw_history(s)
	draw_log(s)
	key(40,744,100,"W A S D")
	label(149,766,"或",16,MUTED)
	key(175,744,100,"↑ ↓ ← →")
	label(288,766,"移动并攻击",17)
	key(424,744,42,"Z")
	label(479,766,"回溯",17)
	key(554,744,42,"Q")
	label(608,766,"射程",17,TEAL if ranges else WHITE)
	key(686,744,42,"E")
	label(740,766,"敌人意图",17,TEAL if intents else WHITE)
	label(956,766,"停下思考时，世界也会暂停",16,MUTED)
	if overlay != "":
		zones.clear()
		rect(0,0,1280,800,"050916c9")
		if overlay == "debug":
			draw_debug(s)
		else:
			draw_dialog(s)

func draw_stats(s):
	panel(946,86,294,223)
	panel(965,105,64,64,"27364a","465b70")
	Art.stamp(self,Art.HERO,Vector2(973,113),3)
	label(1045,131,"巡光者",22,WHITE,true)
	label(1045,159,"生命",16,MUTED)
	label(1093,159,"%d / %d" % [s.player.hp,s.rules.health],18,RED,true)
	if s.invincible:
		label(1173,130,"无敌",16,GOLD)
	if s.rules.health <= 8:
		for i in s.rules.health:
			Art.stamp(self,Art.HEART,Vector2(966+i*32,186),3 if s.rules.health<=8 else 2,null if i<s.player.hp else Color("364762"))
	else:
		rect(966,188,252,18,"344761")
		rect(966,188,252*s.player.hp/float(s.rules.health),18,RED)
	rect(966,228,254,1,RIM)
	Art.stamp(self,Art.BLADE,Vector2(966,256),2)
	label(999,275,"攻击",17,MUTED)
	label(1046,276,str(s.rules.power),22,GOLD,true)
	rect(1089,249,1,34,RIM)
	Art.stamp(self,Art.BOW,Vector2(1105,259),2)
	label(1137,275,"射程",17,MUTED)
	label(1185,276,str(s.rules.reach),22,TEAL,true)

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
	label(966,543,"行动记录",19,WHITE,true)
	label(1112,543,"第 %03d 步" % s.turn,17,GOLD,true)
	rect(966,560,254,1,RIM)
	for i in s.log.size():
		label(966,590+i*31,s.log[i],15,WHITE if i==0 else MUTED)
	if s.foes.is_empty():
		label(966,696,"已清场！可回溯或重开。",16,TEAL,true)
	else:
		var eta = s.rules.period
		for foe in s.foes:
			eta = mini(eta,foe.wait)
		label(966,696,"敌人下次行动",16,MUTED)
		label(1090,696,"%d 步后" % eta,16,RED if eta==1 else GOLD,true)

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

func draw_debug(s):
	panel(374,108,532,584,INK,"455d7c")
	label(410,164,"战斗调试",26,GOLD,true)
	button("debug",765,132,110,42,"F2  关闭")
	label(410,206,"改数值、切换无敌或生成敌人会清空历史。",16,MUTED)
	var keys = ["power","reach","health","capacity"]
	for i in keys.size():
		var attr = keys[i]
		var y = 235+i*64
		label(411,y+27,["直线攻击伤害","攻击距离","当前生命","回溯上限"][i],18)
		button(attr+"-",654,y,52,41,"－")
		center(762,y+28,str(s.player.hp if attr=="health" else s.rules[attr]),20,TEAL,true)
		button(attr+"+",819,y,52,41,"＋")
	button("invincible",410,503,221,48,"无敌   "+("开" if s.invincible else "关"),"on" if s.invincible else "normal")
	button("spawn",650,503,221,48,"生成追猎兽")
	button("range",410,567,221,48,"Q    显示射程","on" if ranges else "normal")
	button("intent",650,567,221,48,"E    敌人意图","on" if intents else "normal")
	center(640,655,"射程按当前朝向显示，意图按原地不动预测。",16,MUTED)
