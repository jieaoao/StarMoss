extends RefCounted

# One bit per stage, keyed by local hunt number. Replaying the trigger action
# after rewinding into the previous round must not grant another scan.
static func used(s,stage):
	return (s.insight_spent.get(s.hunt.started,0) & (1<<stage))!=0

static func active(s):
	return s.rules.hunt_enabled and s.rules.staged and s.hunt.phase=="active" and not s.ended

static func remaining(s):
	var view = s.insight
	if view.is_empty() or not active(s) or view.round!=s.hunt.started or view.stage!=s.hunt.stage: return 0
	return clampi(view.until-s.turn,0,s.hunt.left)

static func expire(s):
	if not s.insight.is_empty() and remaining(s)==0: s.insight = {}

static func rollback(s,previous):
	s.insight = {}
	s.insight_spent = previous.insight_spent

static func blocked(s):
	if s.ended or s.player.hp<=0: return "倒下后无法发动洞察"
	if not s.rules.insight_enabled: return "战术洞察已在 F2 关闭"
	if not active(s): return "仅搜捕、围猎和暴走时可用"
	if remaining(s): return ""
	if used(s,s.hunt.stage): return "本阶段洞察已用，回溯不返还次数"
	if not s.foes.any(func(f): return f.wild): return "暂无参猎怪，本次未消耗洞察"
	return ""

static func capture(run):
	var s = run.state
	if s.rules.time_v2: return false
	if blocked(s)!="" or remaining(s)>0: return false
	var h = s.hunt
	var view = {"round":h.started,"stage":h.stage,"turn":s.turn,"until":s.turn+s.rules.insight_turns,
		"marks":{},"occupied":{s.player.pos:true},"goals":{},"counts":[0,0,0]}
	for f in s.foes:
		view.occupied[f.pos] = true
		if not f.wild: continue
		var role = 0
		var goal = null
		if s.rules.dual:
			role = 2 if f.role==2 else int(f.role>0)
			# aim is the assigned junction. target may be a temporary detour.
			goal = f.aim if role==2 and f.aim!=null else f.target
		elif f.mode in ["chase","search"]:
			goal = f.last
		if goal!=null and not run.walkable(goal): goal = null
		view.marks[f.pos] = {"id":f.id,"role":role,"goal":goal,
			"mobile":s.rules.movement and not f.warning and not f.retreat and f.mode!="watch"}
		view.counts[role] += 1
		if role==2 and goal!=null: view.goals[goal] = view.goals.get(goal,0)+1
	if view.marks.is_empty(): return false
	s.insight = view
	s.insight_spent = s.insight_spent.duplicate()
	s.insight_spent[h.started] = s.insight_spent.get(h.started,0) | (1<<h.stage)
	return true

# On selection only. Topology is fixed within the area. Occupancy, position
# and destination come exclusively from the scan, even if the hunter died.
static func route(run,start):
	var s = run.state
	if not remaining(s) or not s.insight.marks.has(start): return []
	var view = s.insight
	var mark = view.marks[start]
	var goal = mark.goal
	if goal==null or goal==start or not mark.mobile: return []
	var queue = [start]
	var parent = {start:start}
	var head = 0
	while head<queue.size():
		var p = queue[head]
		head += 1
		for d in run.DIRS:
			var next = p+d
			if parent.has(next) or (next!=goal and view.occupied.has(next)) or not run.can_cross(p,next): continue
			parent[next] = p
			if next==goal:
				var result = [goal]
				while result.back()!=start: result.append(parent[result.back()])
				result.reverse()
				return result
			queue.append(next)
	return []
