extends RefCounted

const HUNT = {"meter":"当前狂猎值","hunt_max":"狂猎值上限","hunt_step":"每步增长","hunt_kill":"击杀额外增长","hunt_prep":"准备步数","hunt_duration":"狂猎步数","hunt_goal":"目标完成次数","hunt_rest":"恢复步数","hunt_cool":"冷却步数","hunt_period":"狂猎移动间隔","hunt_warning":"猎怪攻击预警"}
const SPAWN = {"spawn_cap":"普通存活上限","spawn_interval":"普通刷新间隔","spawn_min":"普通每批最少","spawn_max":"普通每批最多","spawn_distance":"最短路径距离"}
const WILD = {"wild_cap":"狂猎存活上限","wild_interval":"狂猎刷新间隔","wild_min":"狂猎每批最少","wild_max":"狂猎每批最多"}
const BONUS = {"bonus_base":"低于一档金币","kills_1":"一档击杀要求","gold_1":"一档金币","kills_2":"二档击杀要求","gold_2":"二档金币","kills_3":"三档击杀要求","gold_3":"三档金币"}
const MODES = ["基础战斗","持续刷新","狂猎测试","完整模式"]
const QUICK = {"zero":"狂猎值清零","boost":"狂猎值设为 90","prepare":"立即预警","begin":"开始狂猎","stop":"结束狂猎","skip_rest":"跳过恢复","skip_cool":"跳过冷却","batch":"刷新一批","remove_dynamic":"清除动态怪"}
const ENERGY = {"energy":"当前能量","max_energy":"能量上限","initial_energy":"初始能量","move_gain":"移动回能","attack_cost":"攻击耗能"}
const PLAYER = {"hp":"当前生命","health":"生命上限","power":"普通攻击伤害","ram":"碰撞伤害","near":"攻击最小距离","far":"攻击最大距离","width":"攻击宽度","pierce":"额外穿透","capacity":"回溯上限"}
const ENEMY = {"enemy_health":"生命上限","enemy_power":"主动攻击伤害","enemy_ram":"碰撞伤害","radius":"巡逻半径","sight":"感知距离","leash":"边界外脱战距离","patrol_period":"巡逻间隔","period":"追击间隔","search_time":"搜索步数","enemy_min":"攻击最小距离","enemy_max":"攻击最大距离","enemy_width":"攻击宽度","charge_time":"充能步数","warning_time":"预警步数"}
const SWITCHES = {"patrol":"怪物巡逻","limited":"仇恨范围限制","occlusion":"墙挡视野","attacks":"主动攻击","charging":"攻击需充能","movement":"怪物移动","collision":"碰撞伤害","invincible":"玩家无敌"}
const LAYERS = {"area":"巡逻区域","sight":"感知范围","visible":"实际视野","leash":"脱战边界","route":"移动路线","attack":"攻击范围","warning":"锁定预警","charge":"充能条","mode":"行为状态","line":"狂猎分界线","spots":"合法刷新区域"}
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
	ui.label(964,119,("狂猎 #%02d" if f.wild else "追猎兽 #%02d") % f.id,20,ui.WHITE,true)
	ui.button("unselect",1130,97,95,32,"取消选中")
	var info = [
		"%s   生命 %d / %d" % [ui.run.Pursuit.MODES[f.mode],f.hp,r.enemy_health],
		("免充能    锁定剩余 %d 步" % f.warning if f.wild and not r.hunt_charge else "充能 %d / %d    锁定剩余 %d 步" % [f.charge,r.charge_time,f.warning]),
		"移动剩余 %d    搜索剩余 %d" % [f.wait,f.search if f.mode=="search" else 0],
		"巡逻中心 %s    半径 %d" % [f.home,r.radius],
		"仇恨  "+("玩家  最后在 "+str(f.last) if f.last!=null else "无"),
		"巡逻目标  "+(str(f.goal) if f.goal!=null else "—")]
	for i in info.size():
		ui.label(964,155+i*26,info[i],16,ui.TEAL if i==0 else ui.WHITE)
	ui.panel(946,506,294,213)
	ui.label(965,540,"攻击 %d     碰撞 %d" % [r.enemy_power,r.enemy_ram],18,ui.GOLD,true)
	ui.label(965,572,"射程 %d – %d    宽 %d    预警 %d" % [r.enemy_min,r.enemy_max,r.enemy_width,r.hunt_warning if f.wild else r.warning_time],16)
	ui.label(965,603,"全图感知  " + ("可隔墙" if r.hunt_vision else "受墙阻挡") if f.wild else "感知 %d     脱战 +%d     搜索 %d" % [r.sight,r.leash,r.search_time],16)
	ui.label(965,634,"巡逻 %d 步    追击 %d 步" % [r.patrol_period,r.hunt_period if f.wild else r.period],16)
	ui.label(965,668,"第 %d 步    生命 %d    金币 %d" % [s.turn,s.player.hp,s.gold],16,ui.TEAL)
	ui.label(965,698,"能量 %d / %d    点空地取消" % [s.player.energy,r.max_energy],16,ui.TEAL)

func number(s,key):
	match key:
		"meter": return s.hunt.value
		"hp": return s.player.hp
		"energy": return s.player.energy
		"near": return s.rules.blind+1
		"far": return s.rules.blind+s.rules.length
		_: return s.rules[key]

func panel_ui(ui,s):
	ui.panel(148,48,984,695,ui.INK,ui.RIM)
	ui.label(186,101,"战斗调试",26,ui.GOLD,true)
	ui.label(343,99,"修改参数或增删怪物会清空回溯。地图设置在生成时生效。",16,ui.MUTED)
	ui.button("debug",986,69,108,43,"F2  关闭")
	var tabs = ["玩家","怪物","行为","显示","能量","狂猎","刷新","奖励","快测","地图"]
	for i in tabs.size():
		ui.button("tab"+str(i),186+i*91,130,85,46,tabs[i],"on" if tab==i else "normal")
	if tab==9:
		ui.atlas.panel(ui,s)
		return
	if tab==8:
		quick_panel(ui,s)
	elif tab not in [2,3]:
		var attrs = [PLAYER,ENEMY,{}, {},ENERGY,HUNT,SPAWN,BONUS][tab].duplicate()
		if tab==6:
			attrs.merge(WILD)
		var i = 0
		for k in attrs:
			if k=="wild_cap":
				i = 7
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
		if tab==5:
			toggle(ui,s,"hunt_enabled","狂猎系统",654,400,392)
			toggle(ui,s,"hunt_charge","攻击需充能",654,451,190)
			toggle(ui,s,"hunt_vision","隔墙感知",856,451,190)
			toggle(ui,s,"hunt_limit","限制参与范围",654,502,392)
			ui.label(190,577,"调整当前阶段时长会重新计时。手改狂猎值将切回积累或预警。Shift ± 调整 10 点。",16,ui.MUTED)
		elif tab==6:
			toggle(ui,s,"spawn_enabled","无限刷新",654,400,392)
			ui.label(190,493,spawn_info(ui,s),18,ui.TEAL,true)
			ui.label(190,535,"此页上限只改当前区域，跨区数值在「地图 → 分布」设置。恢复期暂停刷新。",16,ui.MUTED)
			ui.label(190,573,"按住 Shift 调整 10 点。刷新区域可在「显示」页查看。",16,ui.MUTED)
		elif tab==7:
			toggle(ui,s,"hunt_bonus","狂猎生存奖励",654,196,392)
			ui.label(654,289,"只计算本轮带紫色标记的怪物。",17,ui.MUTED)
			ui.label(654,330,"存活到结束，按达到的最高档直接入账。",17,ui.MUTED)
			ui.label(654,371,"档位要求必须逐档递增。",17,ui.MUTED)
			ui.label(654,437,"本轮击杀 %d    预计 +%d 金币" % [s.hunt.kills,ui.run.Hunt.reward(s.rules,s.hunt.kills)],18,ui.GOLD)
		elif tab==4:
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
			ui.button(k if tab==2 else "view_"+k,186+i%3*309,191+int(i/3.0)*62,287,50,attrs[k]+"    "+("开" if enabled else "关"),"on" if enabled else "normal")
			i += 1
		if tab==3:
			ui.button("range",186,445,287,50,"Q   玩家射程","on" if ui.ranges else "normal")
			ui.button("intent",495,445,287,50,"E   下一步行动","on" if ui.intents else "normal")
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
	if id.begins_with("preset"):
		var mode = int(id.right(1))
		var rules = run.Settings.defaults()
		rules.hunt_enabled = mode>=2
		rules.spawn_enabled = mode%2==1
		run.reset(rules)
		run.state.debugged = true
		target = -1
		return MODES[mode]+" · 已按默认参数重开"
	if id=="save":
		return "已保存至本机" if run.Settings.save_profile(run.state,profile_path) else "保存失败"
	if id in ["defaults","load"]:
		var profile = run.Settings.read_profile(profile_path) if id=="load" else {"rules":null,"invincible":false}
		if profile.is_empty():
			return "没有可用的参数存档"
		run.reset(profile.rules)
		run.state.invincible = profile.invincible
		run.state.debugged = id=="load"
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

func toggle(ui,s,k,text,x,y,w):
	var on = s.rules[k]
	ui.button(k,x,y,w,40,text+"    "+("开" if on else "关"),"on" if on else "normal")

func spawn_info(ui,s):
	var key = ui.run.Spawn.policy(s)
	if not key:
		return "当前暂停刷新"
	var cap = s.rules[key+"_cap"]
	return "存活 %d / %d    " % [s.foes.size(),cap]+("已满，暂停计时" if s.foes.size()>=cap else "下批还剩 %d 步" % s.spawn_left)

func quick_panel(ui,s):
	ui.label(186,214,"点击以下预设会按新版默认数值立即重开，清空本局进度和调试改动。",17,ui.GOLD,true)
	var mode = int(s.rules.hunt_enabled)*2+int(s.rules.spawn_enabled)
	for i in 4:
		ui.button("preset"+str(i),186+i*230,232,218,46,MODES[i]+" · 重开","on" if mode==i else "normal")
	var h = s.hunt
	var phase = ui.run.Hunt.LABELS[h.phase] if s.rules.hunt_enabled else "狂猎关闭"
	var timer = "    剩余 %d 步" % h.left if h.phase!="normal" else ""
	ui.label(186,324,"%s    狂猎值 %d / %d" % [phase,h.value,s.rules.hunt_max]+timer,17,ui.TEAL,true)
	ui.label(680,324,spawn_info(ui,s),17,ui.TEAL)
	var i = 0
	for k in QUICK:
		var disabled = not s.rules.hunt_enabled if i<7 else false
		if k=="begin": disabled = disabled or h.phase=="active"
		if k=="stop": disabled = h.phase!="active"
		if k=="skip_rest": disabled = h.phase!="rest"
		if k=="skip_cool": disabled = h.phase!="cool"
		if k=="batch": disabled = not ui.run.Spawn.policy(s)
		ui.button(k,186+i%3*309,348+int(i/3.0)*61,287,48,QUICK[k],"normal",disabled)
		i += 1
	ui.label(186,564,"快测按钮修改当前局面并清空历史。结束狂猎会结算本轮。按 Esc 返回地图。",16,ui.MUTED)
