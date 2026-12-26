extends RefCounted

# Presentation only. The authoritative state has already been restored.
const A = preload("res://core/arms.gd")
var active = false
var moves = {}
var revive = {}
var cues = []
var lines = []
var duration = 0.72

func clear():
	active = false
	moves.clear()
	revive.clear()
	cues.clear()
	lines.clear()

func build(ui,old,events,retry=false):
	clear()
	var s = ui.run.state
	if not s.rules.weapon_version: return
	active = true
	duration = 0.51 if retry else 0.88
	var prior = {}
	var after = {}
	var labels = []
	for f in s.foes: prior[f.id] = f
	for f in old.foes:
		after[f.id] = f
		if retry and not prior.has(f.id): cue(f.pos,"撤回刷新",0.12)
	for f in s.foes:
		if not after.has(f.id):
			if retry: cue(f.pos,"复原",0.48)
			continue
	if old.focus!=s.focus: labels.append("推演 %d"%s.focus)
	if old.hunt.phase!=s.hunt.phase or old.hunt.stage!=s.hunt.stage:
		labels.append("恢复狂猎阶段")
	var n = events.size()
	for i in n:
		var e = events[n-i-1]
		var t = 0.15+0.69*(i+0.5)/n
		var p = e.get("pos",old.player.pos)
		match e.type:
			"manage":
				labels.append(e.text)
				cue(p,e.text,t)
			"spawn": cue(p,"撤回刷新",t)
			"walk": moves[0] = [e.to,e.from,t]
			"wear": labels.append("耐久 %.2f"%(e.value/100.0))
			"swing": labels.append("挥击 %d"%e.value)
			"axe_gain":
				if e.amount: labels.append("撤回返能 %d"%e.amount)
			"enemy_end":
				for f in s.foes:
					if not after.has(f.id): continue
					var now = after[f.id]
					if now.charge!=f.charge: cue(f.pos,"蓄力 %d"%f.charge,t)
					if now.warning!=f.warning or now.locked!=f.locked: cue(f.pos,"预警 %d"%f.warning,t)
			"loot": cue(p,"收回 "+e.item+" #%d"%e.uid,t)
			"pickup": cue(p,"放回 "+e.item+" #%d"%e.uid,t)
			"coin": cue(p,"放回金币",t)
			"bean","heal": cue(p,"恢复拾取物",t)
			"kill":
				revive[e.id] = t
				cue(p,"复原",t)
				if s.rules.drop: cue(p,"撤回掉金",t-0.025)
			"hit": cue(p,"+%d"%e.loss,t)
			"interrupt": cue(p,"撤销打断",t)
			"break": labels.append("恢复 "+e.item)
			"pursue","push":
				if prior.has(e.id) and (e.type=="push" or (after.has(e.id) and after[e.id].pos==e.to)):
					moves[e.id] = [e.to,e.from,t]
			"strike","attack":
				for cell in e.cells: cue(cell,"",t)
			"collision": cue(old.player.pos,"撤销碰撞",t)
			"xp":
				if e.levels: labels.append("等级 %d"%s.growth.level)
				labels.append("经验 −%d"%e.amount)
			"hunt_prize": labels.append("撤回狂猎奖励")
	if old.gold!=s.gold: labels.append("金币 %d"%s.gold)
	if old.player.energy!=s.player.energy: labels.append("能量 %d"%s.player.energy)
	if retry: labels = ["返回搜捕起点","强化与背包复原","本轮重试已用"]
	if not labels: labels.append("退回第 %d 步"%s.turn)
	for i in range(0,labels.size(),3):
		lines.append("   ·   ".join(labels.slice(i,i+3)))

func cue(p,text,t):
	cues.append([p,text,t])

func hidden(ui,id):
	return active and ui.age/duration<revive.get(id,0.0)

func position(ui,actor):
	if not moves.has(actor.id): return ui.cell(actor.pos)
	var m = moves[actor.id]
	var start = maxf(revive.get(actor.id,-0.1)+0.06,m[2]-0.09)
	var u = smoothstep(start,minf(1.0,start+0.19),ui.age/duration)
	return ui.cell(m[0]).lerp(ui.cell(m[1]),u)

func draw(ui):
	var progress = ui.age/duration
	if progress>=1:
		clear()
		return
	var r = 12*ui.cam.scale
	var used = {}
	for c in cues:
		var dt = progress-c[2]
		if dt<0 or dt>0.24: continue
		var pt = ui.cell(c[0])
		if not ui.cam.FRAME.grow(-10).has_point(pt): continue
		var color = Color(ui.TEAL,1-dt*3)
		ui.draw_circle(pt,r*(1.35-dt*2),color,false,2)
		if c[1] and r>6:
			var offset = used.get(c[0],0)
			var y = pt.y-16-dt*38-offset*17
			ui.center(pt.x+1,y+1,c[1],14,ui.INK,true)
			ui.center(pt.x,y,c[1],14,Color("acfff3",1-dt*1.4),true)
			used[c[0]] = offset+1
	var i = mini(lines.size()-1,floori(progress*lines.size()))
	ui.panel(222,96,510,40,ui.INK,ui.TEAL)
	ui.center(477,122,"◀  回溯    "+lines[i],15,ui.TEAL,true)
