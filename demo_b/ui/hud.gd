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
var selected = -1
const NAMES = {"power":"直线伤害","reach":"攻击距离","ram":"碰撞伤害","health":"生命上限"}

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
	label(235,50,"Demo B",22,GOLD,true)
	panel(350,26,88,32,"163638","235258")
	center(394,48,"行动制",16,TEAL,true)
	button("stats",466,22,149,40,"Tab   角色属性")
	Art.stamp(self,Art.BEAST,Vector2(665,24),2)
	label(707,49,"本区敌人",17,MUTED)
	label(789,50,"%02d" % s.foes.filter(func(f):return f.home==s.current).size(),23,RED,true)
	draw_danger(s)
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
	label(936,766,"金菱  ×%d 经验     向上抵达终点" % s.rules.rich_factor,16,GOLD)
	if overlay != "":
		zones.clear()
		rect(0,0,1280,800,"050916c9")
		if overlay == "debug":
			draw_debug(s)
			draw_tools(s)
		elif overlay == "stats":
			draw_attributes(s)
		elif overlay == "reward":
			draw_rewards(s)
		else:
			draw_dialog(s)

func draw_danger(s):
	var r = s.regions[s.current]
	var t = r.tide
	var tide = run.Regions.Tide
	var gap = run.Regions.top(s.current)+run.Regions.HEIGHT-t.water-s.player.pos.y
	var tone = [TEAL,GOLD,"73caff",RED][t.phase]
	panel(38,86,887,70,INK,RIM)
	label(54,113,"第 %d 区  /  3" % (s.current+1),18,TEAL,true)
	label(54,141,"全局危险  %d" % (s.highest+1),16,WHITE)
	label(194,113,"区域危险  %d" % tide.danger(t),17,WHITE,true)
	label(194,141,"第 %d 轮潮汐" % t.round,16,MUTED)
	rect(321,98,1,45,RIM)
	label(344,113,tide.PHASES[t.phase]+(" · 暂停" if s.paused_tides else ""),18,tone,true)
	var eta = ["剩余 %d 步","%d 步后涨潮","剩余 %d 步",""][t.phase]
	label(344,141,eta%t.remaining if t.phase!=tide.FULL else "水下持续扣血",16,tone)
	rect(503,98,1,45,RIM)
	label(528,113,"水位  %d 行" % t.water,17,"7ddfff",true)
	label(528,141,"本轮最高  %d 行" % t.target,16,WHITE)
	var distance = "距水面  %d 行" % gap
	if gap<=0:
		distance = "水下 · 无敌" if s.invincible else "水下 · 每步 −%d" % ceili(s.rules.health*s.rules.water_percent/100.0)
	label(699,113,distance,17,RED if gap<=0 else WHITE,true)
	var detail = "本区累计  %d 步" % r.steps
	if t.phase==tide.RISING:
		detail = "%d 步后再涨 1 行" % t.next_row
	elif t.phase==tide.WARNING:
		detail = "橙色范围将被淹没"
	label(699,141,detail,16,tone if t.phase in [1,2] else MUTED)
	if s.player.pos.y<=6 and not s.won:
		center(61+s.goal.x*42,198,"终点",14,WHITE,true)

func draw_stats(s):
	panel(946,86,294,223)
	panel(965,105,64,64,"27364a","465b70")
	Art.stamp(self,Art.HERO,Vector2(973,113),3)
	label(1045,131,"巡光者",22,WHITE,true)
	label(1045,159,"生命",16,MUTED)
	label(1093,159,"%s / %d" % [str(snappedf(s.player.hp,0.01)),s.rules.health],18,RED,true)
	if s.invincible:
		label(1173,130,"无敌",16,GOLD)
	if s.rules.health <= 8 and s.player.hp==floor(s.player.hp):
		for i in s.rules.health:
			Art.stamp(self,Art.HEART,Vector2(966+i*32,186),3 if s.rules.health<=8 else 2,null if i<s.player.hp else Color("364762"))
	else:
		rect(966,188,252,18,"344761")
		rect(966,188,252*s.player.hp/float(s.rules.health),18,RED)
	var g = s.growth
	label(966,237,"等级 %d" % g.level,17,GOLD,true)
	label(1068,237,"经验  %d / %d" % [g.xp,g.needed],16,WHITE)
	rect(966,248,254,8,"324461")
	rect(966,248,254.0*g.xp/g.needed,8,GOLD)
	label(966,288,"直线攻击  %d  ·  射程 %d" % [s.rules.power,s.rules.reach],17,TEAL,true)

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
	for i in mini(2,s.log.size()):
		var size_px = 15
		while size_px > 10 and regular.get_string_size(s.log[i],HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x > 254:
			size_px -= 1
		label(966,622+i*26,s.log[i],size_px,WHITE if i==0 else MUTED)
	var local = s.foes.filter(func(f):return f.home==s.current)
	if local.is_empty():
		label(966,696,"本区已清场 · 可继续向上",16,TEAL,true)
	else:
		var eta = local[0].period
		for foe in local:
			eta = mini(eta,foe.wait)
		label(966,696,"敌人下次行动",16,MUTED)
		label(1090,696,"%d 步后" % eta,16,RED if eta==1 else GOLD,true)

func draw_dialog(s):
	panel(412,255,456,290,INK,"47617e")
	if overlay=="won":
		center(640,321,"抵达终点",32,TEAL,true)
		center(640,366,"行动 %d 步    击杀 %d 只    等级 %d" % [s.turn,s.kills,s.growth.level],19,WHITE)
		center(640,405,"三区用步    %d  /  %d  /  %d" % [s.regions[0].steps,s.regions[1].steps,s.regions[2].steps],17,MUTED)
		button("undo",440,448,190,54,"Z    回溯行动","normal",run.history.frames.is_empty())
		button("again",650,448,190,54,"R    再来一局","green")
		return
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

func draw_tools(s):
	var r = s.regions[s.current]
	var t = r.tide
	var p = run.Regions.Tide.params(t)
	var full = t.phase==run.Regions.Tide.FULL
	panel(620,71,611,651,INK,"455d7c")
	label(645,112,"第 %d 区  ·  阶梯式潮汐" % (s.current+1),22,GOLD,true)
	label(978,110,"本区 %d 步   ·   %s" % [r.steps,run.Regions.Tide.PHASES[t.phase]],16,TEAL)
	label(645,144,"调整当前区本轮参数，第 4 轮及以后共用一组。重开恢复默认。",15,MUTED)
	var keys = ["water","round","calm","warning","rise","interval"]
	var names = ["水位（行）","当前轮次","平静期（步）","预警期（步）","每轮涨幅（行）","上涨间隔（步 / 行）"]
	for i in keys.size():
		var y = 161+i*46
		var k = keys[i]
		label(646,y+25,names[i],17)
		var val = t[k] if i<2 else p[k]
		center(1012,y+25,str(val),19,TEAL,true)
		var amount = 10 if i==2 else 5
		for j in 4:
			var delta = [-amount,-1,1,amount][j]
			button(k+":"+str(delta),[837,900,1060,1123][j],y,59,36,"%+d"%delta,"normal",full and i>1)
	for i in 3:
		button("phase:"+str(i),645+i*188,447,177,40,run.Regions.Tide.PHASES[i],"on" if t.phase==i else "normal",full)
	button("skip",645,498,271,41,"立即触发下一次涨潮","green",full)
	button("pause",929,498,270,41,"恢复潮汐" if s.paused_tides else "暂停潮汐","on" if s.paused_tides else "normal")
	for i in 3:
		button("warp:"+str(i),645+i*188,550,177,40,"传送 · 第 %d 区"%(i+1))
	button("bounds",645,601,271,40,"显示区域边界","on" if get_node("Arena").boundaries else "normal")
	button("reset",929,601,270,40,"R    重新开始")
	label(646,672,"三区水位   %d  /  %d  /  %d 行" % [s.regions[0].tide.water,s.regions[1].tide.water,s.regions[2].tide.water],16,WHITE)
	label(646,700,"暂停仅冻结涨水和倒计时。水下仍扣血，带斜线的豆子不可拾取。",15,MUTED)

func draw_debug(s):
	draw_set_transform(Vector2(-321,0))
	panel(374,108,532,584,INK,"455d7c")
	label(410,164,"战斗调试",26,GOLD,true)
	button("debug",765,132,110,42,"F2  关闭")
	label(410,206,"修改局面会清空历史，加经验和显示开关除外。",16,MUTED)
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
	button("xp",410,632,221,42,"经验  +%d" % s.rules.debug_xp,"on")
	label(652,660,"等级 %d   待领 %d 份" % [s.growth.level,s.growth.pending.size()],17,GOLD)
	draw_set_transform(Vector2.ZERO)
	for id in zones:
		zones[id].position.x -= 321

func draw_attributes(s):
	panel(392,116,496,568,INK,RIM)
	label(425,170,"巡光者  ·  等级 %d" % s.growth.level,24,GOLD,true)
	button("stats",749,139,110,41,"Tab  关闭")
	label(425,213,"当前属性",17,MUTED)
	label(706,213,"已选强化次数",17,MUTED)
	var y = 250
	for key_name in NAMES:
		label(425,y,NAMES[key_name],18)
		label(589,y,str(s.rules[key_name]),19,TEAL,true)
		label(748,y,"× %d" % s.growth.taken[key_name],18)
		y += 39
	rect(425,393,430,1,RIM)
	label(425,429,"攻击宽度  %d 格       额外穿透  %d 个" % [s.rules.width,s.rules.pierce],17)
	label(425,466,"每移动 %d 格攻击一次     回溯上限  %d 步" % [s.rules.interval,s.rules.capacity],17)
	label(425,503,"本局击杀  %d 只          待领奖励  %d 份" % [s.kills,s.growth.pending.size()],17)
	rect(425,527,430,1,RIM)
	label(425,566,"金色普通豆   +%d 经验       击杀   +%d 经验" % [s.rules.bean_xp,s.rules.kill_xp],17,GOLD)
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
		center(x+101,383,"%d   →   %d" % [s.rules[attr],s.rules[attr]+amount],24,TEAL,true)
		if attr=="health":
			center(x+101,413,"同时恢复 %d 点生命" % amount,14,MUTED)
	center(640,482,"确认后将清空 %d 步回溯历史，上限不变。" % run.history.frames.size(),18,GOLD)
	button("cancel",322,523,279,52,"Esc    稍后再选")
	button("claim",625,523,332,52,"回车    确认强化","green",selected<0)
