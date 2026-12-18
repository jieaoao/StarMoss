extends RefCounted

const ENERGY = {"energy":"当前能量","max_energy":"能量上限","initial_energy":"初始能量","move_gain":"移动回能","attack_cost":"攻击耗能"}
const PLAYER = {"hp":"当前生命","health":"生命上限","power":"普通攻击伤害","ram":"碰撞伤害","near":"攻击最小距离","far":"攻击最大距离","width":"攻击宽度","pierce":"额外穿透","capacity":"回溯上限"}
const ENEMY = {"enemy_health":"生命上限","enemy_power":"主动攻击伤害","enemy_ram":"碰撞伤害","radius":"巡逻半径","sight":"感知距离","leash":"边界外脱战距离","patrol_period":"巡逻间隔","period":"追击间隔","search_time":"搜索步数","enemy_min":"攻击最小距离","enemy_max":"攻击最大距离","enemy_width":"攻击宽度","charge_time":"充能步数","warning_time":"预警步数"}
const SWITCHES = {"patrol":"怪物巡逻","limited":"仇恨范围限制","occlusion":"墙挡视野","attacks":"主动攻击","charging":"攻击需充能","movement":"怪物移动","collision":"碰撞伤害","invincible":"玩家无敌"}
const LAYERS = {"area":"巡逻区域","sight":"感知范围","visible":"实际视野","leash":"脱战边界","route":"移动路线","attack":"攻击范围","warning":"锁定预警","charge":"充能条","mode":"行为状态"}
var layers = {"warning":true,"charge":true}
var profile_path = preload("res://core/settings.gd").PROFILE
var target = -1
var tab = 0

func focus(s):
	for f in s.foes:
		if f.id==target:
			return f
	return null

func details(ui,s,f):
	var r = s.rules
	ui.panel(946,86,294,223)
	ui.label(964,119,"追猎兽 #%02d" % f.id,20,ui.WHITE,true)
	ui.button("unselect",1130,97,95,32,"取消选中")
	var info = [
		"%s   生命 %d / %d" % [ui.run.Pursuit.MODES[f.mode],f.hp,r.enemy_health],
		"充能 %d / %d    锁定剩余 %d 步" % [f.charge,r.charge_time,f.warning],
		"移动剩余 %d    搜索剩余 %d" % [f.wait,f.search if f.mode=="search" else 0],
		"巡逻中心 %s    半径 %d" % [f.home,r.radius],
		"仇恨  "+("玩家  最后在 "+str(f.last) if f.last!=null else "无"),
		"巡逻目标  "+(str(f.goal) if f.goal!=null else "—")]
	for i in info.size():
		ui.label(964,155+i*26,info[i],16,ui.TEAL if i==0 else ui.WHITE)
	ui.panel(946,506,294,213)
	ui.label(965,540,"攻击 %d     碰撞 %d" % [r.enemy_power,r.enemy_ram],18,ui.GOLD,true)
	ui.label(965,572,"射程 %d – %d    宽 %d    预警 %d" % [r.enemy_min,r.enemy_max,r.enemy_width,r.warning_time],16)
	ui.label(965,603,"感知 %d     脱战 +%d     搜索 %d" % [r.sight,r.leash,r.search_time],16)
	ui.label(965,634,"巡逻 %d 步    追击 %d 步" % [r.patrol_period,r.period],16)
	ui.label(965,668,"第 %d 步    生命 %d    金币 %d" % [s.turn,s.player.hp,s.gold],16,ui.TEAL)
	ui.label(965,698,"能量 %d / %d    点空地取消" % [s.player.energy,r.max_energy],16,ui.TEAL)

func number(s,key):
	match key:
		"hp": return s.player.hp
		"energy": return s.player.energy
		"near": return s.rules.blind+1
		"far": return s.rules.blind+s.rules.length
		_: return s.rules[key]

func panel_ui(ui,s):
	ui.panel(148,48,984,695,ui.INK,ui.RIM)
	ui.label(186,101,"战斗调试",26,ui.GOLD,true)
	ui.label(343,99,"调整参数或增删怪物会清空回溯。查看范围、加经验和金币不清空。",16,ui.MUTED)
	ui.button("debug",986,69,108,43,"F2  关闭")
	for i in 5:
		ui.button("tab"+str(i),186+i*184,130,172,46,["玩家与资源","怪物参数","行为开关","范围显示","能量"][i],"on" if tab==i else "normal")
	if tab<2 or tab==4:
		var attrs = [PLAYER,ENEMY,{}, {},ENERGY][tab]
		var i = 0
		for k in attrs:
			var x = 190+int(i/7.0)*464
			var y = 196+(i%7)*51
			ui.label(x,y+27,attrs[k],18)
			ui.button(k+"-",x+208,y,57,39,"−")
			ui.center(x+300,y+27,str(number(s,k)),19,ui.TEAL,true)
			ui.button(k+"+",x+335,y,57,39,"＋")
			i += 1
		if tab==0:
			ui.button("xp",654,314,184,44,"经验  +%d" % s.rules.debug_xp)
			ui.button("gold",856,314,190,44,"金币  +%d" % s.rules.debug_gold)
			ui.button("invincible",654,374,392,44,"玩家无敌    "+("开" if s.invincible else "关"),"on" if s.invincible else "normal")
			ui.label(654,454,"等级 %d     待领 %d     金币 %d" % [s.growth.level,s.growth.pending.size(),s.gold],18,ui.GOLD)
			ui.label(654,498,"最小距离只改盲区，最大距离保持不变。",16,ui.MUTED)
		if tab==4:
			ui.button("fill",654,196,188,46,"补满能量")
			ui.button("empty",856,196,188,46,"清空能量")
			ui.button("infinite_energy",654,260,390,46,"无限能量    "+("开" if s.rules.infinite_energy else "关"),"on" if s.rules.infinite_energy else "normal")
			ui.label(654,351,"无限能量下，攻击仍消耗一次行动。",17,ui.TEAL)
			ui.label(654,389,"初始能量在保存并载入新局后生效。",17,ui.MUTED)
			ui.label(654,426,"当前能量只影响本局。",17,ui.MUTED)
			ui.label(190,577,"按住 Shift 点击可调 10 点。等待、碰撞和击杀都不额外回能。",16,ui.MUTED)
		else:
			ui.label(190,577,"按住 Shift 点击加减可调 10 点。宽度取奇数。更改怪物攻击范围或时序会解除当前锁定。",16,ui.MUTED)
	else:
		var attrs = SWITCHES if tab==2 else LAYERS
		var i = 0
		for k in attrs:
			var enabled = (s.invincible if k=="invincible" else s.rules[k]) if tab==2 else layers.get(k,false)
			ui.button(k if tab==2 else "view_"+k,186+i%3*309,210+int(i/3.0)*77,287,55,attrs[k]+"    "+("开" if enabled else "关"),"on" if enabled else "normal")
			i += 1
		if tab==3:
			ui.button("range",186,449,287,50,"Q   玩家射程","on" if ui.ranges else "normal")
			ui.button("intent",495,449,287,50,"E   下一步行动","on" if ui.intents else "normal")
			ui.label(186,544,"蓝色巡逻，黄色感知，绿色视野，灰线脱战，橙色射程，红格预警。选中单怪仍保留所有红格。",16,ui.MUTED)
		else:
			ui.label(186,500,"关闭充能后可直接锁定。关闭仇恨范围限制后忽略感知和脱战距离，墙挡视野仍可单独切换。",16,ui.MUTED)
	ui.rect(186,594,908,1,ui.RIM)
	for i in 5:
		ui.button(["spawn","clear","save","load","defaults"][i],186+i*184,610,172,47,["生成测试怪","清除测试怪","保存参数","载入并重开","默认并重开"][i])
	ui.label(186,690,"保存当前战斗属性和行为开关，含强化后的数值。重开时满血，金币、经验、地图进度不保存。",16,ui.MUTED)

func edit(run,id,fast):
	if id.begins_with("tab"):
		tab = int(id.right(1))
		return ""
	if id.begins_with("view_"):
		var key = id.trim_prefix("view_")
		layers[key] = not layers.get(key,false)
		return ""
	if id=="save":
		return "已保存至本机" if run.Settings.save_profile(run.state,profile_path) else "保存失败"
	if id in ["defaults","load"]:
		var profile = run.Settings.read_profile(profile_path) if id=="load" else {"rules":null,"invincible":false}
		if profile.is_empty():
			return "没有可用的参数存档"
		run.reset(profile.rules)
		run.state.invincible = profile.invincible
		target = -1
		if profile.get("legacy",false):
			return "已导入旧参数 · 原文件保留"
		return "已载入并重开" if id=="load" else "已按默认值重开"
	var ok
	if id.ends_with("+") or id.ends_with("-"):
		var k = id.left(-1)
		var delta = (10 if fast else (2 if k in ["width","enemy_width"] else 1))*(1 if id.ends_with("+") else -1)
		if k=="near":
			var r = run.state.rules
			var new_near = clampi(r.blind+delta,0,mini(29,r.blind+r.length-1))
			var length = r.blind+r.length-new_near
			if length>30:
				return "有效长度上限 30"
			ok = run.debug_edit("blind",new_near-r.blind)
			if ok:
				r.length = length
		else:
			ok = run.debug_edit("length" if k=="far" else k,delta)
	else:
		ok = run.debug_edit(id)
	return ("已生效" if ok else "已到限制或无可用目标")
