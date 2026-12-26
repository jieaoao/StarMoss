extends RefCounted

const A = preload("res://core/arms.gd")
const COLORS = ["e4eefa","79ed9a","65baff","dc9bff"]
const PAGES = [["供给",{"supply_group":"分组只数","supply_gap":"携带间距","supply_rate":"增援概率 %","supply_cap":"增援额度","supply_floor":"地面数量","break_pct":"破损倍率 %","stun_guard":"免疫步数"}],["长枪",{"spear_base0":"基础 · 白","spear_base1":"基础 · 绿","spear_base2":"基础 · 蓝","spear_base3":"基础 · 紫","spear_pct":"继承 %","spear_cost":"耗能","spear_life":"耐久","spear_pass":"额外穿透"}],["战斧",{"axe_base0":"基础 · 白","axe_base1":"基础 · 绿","axe_base2":"基础 · 蓝","axe_base3":"基础 · 紫","axe_pct":"继承 %","axe_cost":"耗能","axe_life":"耐久","axe_rows":"排数","axe_width":"宽度","axe_pass":"额外穿透"}],["战锤",{"hammer_base0":"基础 · 白","hammer_base1":"基础 · 绿","hammer_base2":"基础 · 蓝","hammer_base3":"基础 · 紫","hammer_pct":"继承 %","hammer_cost":"耗能","hammer_life":"耐久","hammer_chain":"紫锤连锁","hammer_cycle":"白锤周期"}],["枪锤",{"spear_len0":"枪长 · 白","spear_len1":"枪长 · 绿","spear_len2":"枪长 · 蓝","spear_len3":"枪长 · 紫","stun_time0":"打断 · 白","stun_time1":"打断 · 绿","stun_time2":"打断 · 蓝","stun_time3":"打断 · 紫","hammer_wall0":"撞墙 · 白","hammer_wall1":"撞墙 · 绿","hammer_wall2":"撞墙 · 蓝","hammer_wall3":"撞墙 · 紫"}],["斧能",{"axe_hit0":"命中 · 白","axe_hit1":"命中 · 绿","axe_hit2":"命中 · 蓝","axe_hit3":"命中 · 紫","axe_kill0":"击杀 · 白","axe_kill1":"击杀 · 绿","axe_kill2":"击杀 · 蓝","axe_kill3":"击杀 · 紫","axe_cap0":"上限 · 白","axe_cap1":"上限 · 绿","axe_cap2":"上限 · 蓝","axe_cap3":"上限 · 紫"}],["斧耐久",{"axe_start":"初始 %","axe_max":"容量 %","axe_mend":"命中 ×0.01","axe_bonus":"击杀 ×0.01","axe_limit":"单击上限 ×0.01"}],["首阶段",{"quality_a0":"首图 · 白","quality_a1":"首图 · 绿","quality_a2":"首图 · 蓝","quality_a3":"首图 · 紫","quality_b0":"其余 · 白","quality_b1":"其余 · 绿","quality_b2":"其余 · 蓝","quality_b3":"其余 · 紫"}],["后阶段",{"quality_c0":"二阶 · 白","quality_c1":"二阶 · 绿","quality_c2":"二阶 · 蓝","quality_c3":"二阶 · 紫","quality_d0":"三阶 · 白","quality_d1":"三阶 · 绿","quality_d2":"三阶 · 蓝","quality_d3":"三阶 · 紫"}]]
var page = 0
var pick = 0
var kind = 1
var grade = 0

func health(w):
	if not w.kind: return "无限"
	return "%.2f"%(w.life/100.0) if w.life%100 else str(int(w.life/100.0))

func next_push(s,w):
	return w.kind==3 and (w.grade>0 or (w.swings+1)%s.rules.hammer_cycle==0)

func detail(s,w):
	var r = s.rules
	var g = str(w.grade)
	match w.kind:
		1: return "直线 %d 格   穿透 +%d   打断 %d 步"%[r["spear_len"+g]+s.growth.taken.length*r.bonus_length,r.spear_pass+s.growth.taken.pierce*r.bonus_pierce,r["stun_time"+g]]
		2: return "%d 排 × %d 格   命中回 %d 能   击杀另回 %d"%[r.axe_rows,r.axe_width,r["axe_hit"+g],r["axe_kill"+g]]
		3: return "周围八格   已挥 %d 次   "%w.swings+("下击击退" if next_push(s,w) else "下击不推")
	return "射程 %d–%d   穿透 +%d   永久保留"%[r.blind+1,r.blind+r.length,r.pierce]

func bar(ui,s):
	var a = s.arms
	var ground = A.here(s)
	ui.label(31,759,"Q / E 换武器",15,ui.TEAL,true)
	ui.label(31,786,"G 丢弃手持",14,ui.MUTED)
	for i in 4:
		var w = a.slots[i]
		var x = 149+i*145
		var id = "equip"+str(i)
		var on = i==a.hand
		ui.panel(x,745,139,51,"153b42" if on else ui.INK,ui.TEAL if on or ui.hover==id else ui.RIM)
		ui.label(x+9,763,str(i+1),14,ui.TEAL if on else ui.MUTED,true)
		if not w:
			ui.center(x+76,775,"空槽",15,ui.MUTED)
			continue
		ui.zones[id] = Rect2(x,745,139,51)
		ui.label(x+28,764,A.title(w),16,COLORS[w.grade],true)
		if w.kind and w.life<=100: ui.label(x+86,763,"碎·推" if next_push(s,w) else "必碎",14,ui.RED,true)
		elif next_push(s,w): ui.label(x+86,763,"击退",14,ui.GOLD,true)
		var cost = s.rules[A.KEYS[w.kind]+"_cost"] if w.kind else s.rules.attack_cost
		ui.label(x+10,788,"耗 %d  耐久 %s"%[cost,health(w)],14,ui.WHITE)
		if ui.hover==id and not ui.overlay:
			ui.panel(x-32,643,376,80,ui.INK,COLORS[w.grade])
			ui.label(x-16,673,"%s   #%d   伤害 %d   耗能 %d"%[A.title(w),w.id,A.damage(s,w),cost],17,COLORS[w.grade],true)
			ui.label(x-16,704,detail(s,w),16)
	if ground:
		ui.button("ground",735,746,136,43,"F 地面 ×%d"%ground.size(),"green")
	else:
		ui.center(801,761,"方向键攻击",15,ui.WHITE)
		ui.center(801,785,"空格等待",14,ui.MUTED)

func draw_map(ui,s):
	var tile = 30*ui.cam.scale
	var box = ui.cam.FRAME.grow(5)
	for p in s.arms.floor:
		var pt = ui.cell(p)
		if not box.has_point(pt): continue
		var size = maxf(3,tile*0.29)
		if p==s.player.pos or ui.run.foe_at(p):
			pt += Vector2(0.32,0.32)*tile
			size *= 0.67
		var c = Color(COLORS[s.arms.floor[p][0].grade])
		ui.draw_circle(pt,size+2,Color(ui.INK))
		ui.draw_line(pt+Vector2(-1,1)*size,pt+Vector2(1,-1)*size,c,maxf(2,size*0.49))
		ui.draw_line(pt+Vector2(-1,-0.25)*size,pt+Vector2(0.25,1)*size,Color(ui.GOLD),maxf(1.5,size*0.34))
	if s.deep and ui.vision_ui.data:
		for p in ui.vision_ui.data.carriers:
			var pt = ui.cell(p)+Vector2(-0.31,-0.31)*tile
			if not box.has_point(pt): continue
			if ui.reverse.active and ui.reverse.hidden(ui,ui.run.foe_at(p).id): continue
			ui.draw_circle(pt,maxf(3,tile*0.23),Color("172039"))
			ui.draw_circle(pt,maxf(1.6,tile*0.14),Color(ui.GOLD))
	for f in s.foes:
		var stopped = s.arms.stop.has(f.id)
		if not stopped and not s.arms.guard.has(f.id): continue
		var pt = ui.cell(f.pos)
		if not box.has_point(pt): continue
		var color = ui.TEAL if stopped else "a2b3d8"
		ui.draw_circle(pt,tile*0.46,Color(color),false,2)
		if tile>20:
			ui.center(pt.x,pt.y+6,("停" if stopped else "免")+str(s.arms.stop.get(f.id,s.arms.guard.get(f.id))),13,color,true)

func ground_panel(ui,s):
	var stack = A.here(s)
	var w = stack[pick]
	var held = A.current(s)
	var free = s.arms.slots.has({})
	ui.panel(305,196,670,405,ui.INK,COLORS[w.grade])
	ui.center(640,241,"地面武器   %d / %d"%[pick+1,stack.size()],23,ui.WHITE,true)
	ui.button("prev_item",345,267,88,43,"←", "normal",stack.size()<2)
	ui.button("next_item",847,267,88,43,"→", "normal",stack.size()<2)
	ui.center(640,298,"%s  #%d    耐久 %s"%[A.title(w),w.id,health(w)],23,COLORS[w.grade],true)
	ui.center(640,343,"伤害 %d    耗能 %d    "%[A.damage(s,w),s.rules[A.KEYS[w.kind]+"_cost"]]+detail(s,w),16)
	var note = "放入空槽，保留当前手持" if free else ("换出 "+A.title(held)+" #%d，留在原格"%held.id if held.kind else "短剑永久保留，请先按 Q / E 切换")
	ui.center(640,397,note,18,ui.GOLD)
	ui.button("cancel",344,430,275,53,"Esc  留在地面")
	ui.button("take_item",651,430,284,53,"F  拾取" if free else "F  交换手持","green",not free and not held.kind)
	if facility(s): ui.button("use_site",344,510,591,48,"与此处出口或设施交互")
	else: ui.center(640,545,"← → 选择地面武器     ·     1–4 选择手持",16,ui.MUTED)

func facility(s):
	return s.board and (s.board.exits.has(s.player.pos) or s.board.nodes.has(s.player.pos))

func key(ui,code):
	if ui.overlay not in ["","ground"] or not A.enabled(ui.run.state): return false
	if code in [KEY_Q,KEY_E]: return action(ui,"prev_weapon" if code==KEY_Q else "next_weapon")
	if code>=KEY_1 and code<=KEY_4: return action(ui,"equip"+str(code-KEY_1))
	if ui.overlay=="ground":
		var keys = {KEY_LEFT:"prev_item",KEY_RIGHT:"next_item",KEY_F:"take_item",KEY_ENTER:"take_item",KEY_ESCAPE:"cancel"}
		if keys.has(code): action(ui,keys[code])
		return true
	if code==KEY_F and A.here(ui.run.state): return action(ui,"ground")
	if code==KEY_G: return action(ui,"drop_item")
	return false

func action(ui,id):
	var s = ui.run.state
	if ui.overlay not in ["","ground"] or not A.enabled(s): return false
	var old = A.title(A.current(s))
	var event = ""
	if id.begins_with("equip") or id in ["prev_weapon","next_weapon"]:
		var prior = s.arms.hand
		if A.select(s,int(id.right(1)) if id.begins_with("equip") else 0,{"prev_weapon":-1,"next_weapon":1}.get(id,0)) and s.arms.hand!=prior:
			event = "换回 "+old
	elif id=="ground" and A.here(s):
		pick = 0
		ui.overlay = "ground"
	elif id=="drop_item":
		if A.discard(s): event = "收回 "+old
		else: ui.intel.tell(ui,"短剑不可丢弃")
	elif ui.overlay=="ground":
		match id:
			"cancel": ui.overlay = ""
			"prev_item","next_item": pick = posmod(pick+(1 if id=="next_item" else -1),A.here(s).size())
			"use_site":
				ui.overlay = ""
				ui.interact()
			"take_item":
				var w = A.here(s)[pick]
				if A.take(s,pick):
					event = "放回 "+A.title(w)+" #%d"%w.id
					ui.overlay = ""
				else: ui.intel.tell(ui,"请先切换至要换出的武器")
	else: return false
	if event:
		ui.intel.notice = ""
		ui.reverse.clear()
		ui.run.history.note({"type":"manage","text":event,"pos":s.player.pos})
	ui.zones.clear()
	ui.refresh()
	return true

func debug(ui,s):
	for i in PAGES.size():
		ui.button("arms_page"+str(i),177+103*i,190,98,36,PAGES[i][0],"on" if page==i else "normal")
	var labels = PAGES[page][1]
	var i = 0
	for key in labels:
		var x = 188+(i%2)*461
		var y = 236+floori(i/2.0)*41
		ui.label(x,y+24,labels[key],16)
		ui.button(key+"-",x+175,y,55,34,"−")
		ui.center(x+280,y+23,str(s.rules[key]),16,ui.TEAL,true)
		ui.button(key+"+",x+330,y,55,34,"＋")
		i += 1
	ui.button("weapons_enabled",187,492,183,40,"额外武器  "+("开" if A.enabled(s) else "关"),"on" if A.enabled(s) else "normal")
	ui.button("arms_kind",382,492,115,40,A.NAMES[kind])
	ui.button("arms_grade",509,492,90,40,A.GRADES[grade])
	ui.button("arms_give",611,492,162,40,"获取指定武器","green",not A.enabled(s))
	ui.label(793,519,"满槽放脚下 · Shift 加减 10",15,ui.MUTED)
	var w = A.current(s)
	ui.label(187,562,"%s #%d   耐久 %s   "%[A.title(w),w.id,health(w)]+detail(s,w),16,ui.TEAL,true)
	ui.label(187,589,"本区     拾取 / 挥击 / 损坏 / 打断 / 击退 / 回能 / 回耐久 / 碰撞 / 满槽    ·    括号内为已撤销",15,ui.MUTED)
	for j in 4:
		var values = [A.NAMES[j]]
		for k in s.arms.stats[j]:
			var val = s.arms.stats[j][k]
			var undone = ui.run.history.audit[j][k]
			values.append("%.2f(%.2f)"%[val/100.0,undone/100.0] if k=="repair" else "%d(%d)"%[val,undone])
		ui.label(187,612+ j*24,"     ".join(values),15)
	ui.label(187,715,"供给和品质在生成时确定。首图禁紫。灰圈为打断免疫，青圈为停行动。",15,ui.GOLD)

func tune(ui,id):
	if id.begins_with("arms_page"): page = int(id.right(1))
	elif id=="arms_kind": kind = kind%3+1
	elif id=="arms_grade": grade = (grade+1)%4
	elif id=="arms_give" and ui.run.debug_edit("give_weapon",(kind-1)*4+grade):
		if ui.scenes.active: ui.scenes.capture_edit(ui.run)
		elif ui.scenes.trail: ui.scenes.A.mark(ui.scenes.trail,ui.run.state,"调试武器")
		ui.intel.tell(ui,"已获取 "+A.GRADES[grade]+A.NAMES[kind])
	ui.refresh()
