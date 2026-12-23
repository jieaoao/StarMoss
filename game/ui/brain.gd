extends RefCounted

const PAGES = ["感知与记忆","资格与冷却","职责与让位","观察图层"]
const NUMBERS = [
	{"sight":"感知范围","chase_range":"最大追击距离","leash":"巡逻区外追击距离","signal_range":"通知半径","memory_steps":"追向旧位置步数","sweep_steps":"附近搜索步数"},
	{"aggro_max":"追击资格上限","protect_steps":"追击保护步数","stall_steps":"追击无进展释放","attack_max":"攻击资格上限","seat_guard":"攻击保护步数","dry_steps":"失去射击机会释放","attack_rest":"出手后冷却步数","wait_bonus":"等待几步抵一格"},
	{"front_count":"主攻人数","front_min":"主攻最近","front_max":"主攻最远","flank_count":"牵制人数","flank_min":"牵制最近","flank_max":"牵制最远","reserve_count":"候补人数","reserve_min":"候补最近","reserve_max":"候补最远","yield_rest":"让位间隔","plan_radius":"局部寻路步数"}]
const SWITCHES = [{"broadcast":"局部通知","occlusion":"墙挡视野","limited":"追击范围限制"},{"aggro_limit":"追击限制","attack_limit":"攻击限制"},{"yield_lane":"低优先级让位"}]
const VIEWS = {"sight":"感知范围","visible":"可见范围","attack":"攻击范围","mode":"行为状态","role":"战斗职责","permits":"追击与攻击资格","target":"移动目标","route":"计划路径","known":"最后发现位置","memory":"记忆剩余步数","warning":"预警地格","charge":"充能条"}
const NOTES = ["仅首次发现或受击时通知邻近怪物。丢失视野后先追向旧位置，再在附近搜索。","预警中的攻击保留。攻击资格释放时清空充能，冷却按怪物独立计算。","三种人数与牵制、候补距离仅旧站位使用。双职责参数在「狂猎」。","金框为移动目标，青色十字为最后发现位置。单击怪物单独观察，滚轮放大查看文字。"]
var page = 0

func panel(ui,s):
	var lab = ui.lab
	for i in PAGES.size():
		ui.button("brain"+str(i),186+i*229,190,218,39,PAGES[i],"on" if page==i else "normal")
	var i = 0
	if page==3:
		for k in VIEWS:
			var on = lab.layers.get(k,false)
			ui.button("view_"+k,186+i%3*307,246+int(i/3.0)*52,292,42,VIEWS[k]+("    开" if on else "    关"),"on" if on else "normal")
			i += 1
	else:
		for k in NUMBERS[page]:
			var x = 188+i%2*463
			var y = 241+int(i/2.0)*39
			ui.label(x,y+24,NUMBERS[page][k],16)
			ui.button(k+"-",x+245,y,52,33,"−")
			ui.center(x+338,y+24,str(s.rules[k]),17,ui.TEAL,true)
			ui.button(k+"+",x+379,y,52,33,"＋")
			i += 1
		i = 0
		for k in SWITCHES[page]:
			lab.toggle(ui,s,k,SWITCHES[page][k],186+i*306,476,292)
			i += 1
	ui.label(186,543,NOTES[page],15,ui.MUTED)
	lab.toggle(ui,s,"tactics","战术系统",186,552,204)
	var c = ui.run.Pursuit.Group.counts(ui.run)
	ui.label(414,578,"感知 %d   追击 %d   攻击 %d   等候 %d   狂猎 %d"%[c.sensed,c.pursuing,c.occupied,c.waiting,c.wild],16,ui.TEAL)
	if ui.scenes.active: return
	if ui.profiles.plan==4:
		ui.button("plan_cancel",850,552,86,38,"取消")
		ui.button("plan_apply",944,552,148,38,"确认载入重开","green")
	else:
		ui.button("plan4",852,552,240,38,"03 基准 · 新战术重开","green")
