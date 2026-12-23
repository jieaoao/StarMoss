extends SceneTree

const Run = preload("res://core/run.gd")
# Uppercase = movement, lowercase = attack, dot = wait.
const ROUTE = "UUUuRLuuUULLDLLLDLllLULLLUULLLuUuLDRDULURRRRURUURrrULRRRRuuUULULURURrrDULUUlllLLLDDUllLLLRURRRRRRRRRRDDRRDddUURRUDUrrrRRRRdDDDLDDLDLDDRDRDRRRRDDrrrRRRDDrrLUUULUUURRUUuUuDDLDDLDDLLULDDRRDDll"
const SURVIVAL = "UUUuRLuuUUUUUuUuULLlUDlLLLULLLLUUUrRrRURRUuuLLULlLlLUlUDLLlLLRDDLDDLDrrRDDDRDDUDUDUDRrUlDUllDLrULRrDDDRDRDDRDRDlllDRRDULrDUrrLUuUUURRURRURRUuuURURUuUuUUURllRlRRRRRRDRRRURRDDUUURRUUuUuURRUULDULUULLLLLDDLUllUlDUlLLrDLLUDUDUrrdDLLDURDUDrruUDLL"
const CAUTIOUS = "...R.......R....D....uLD..ll..UD.RRl........................................................................U..R..DRURDLUrrrRDUrDURLRLDLLrrRURDLUDUrrrRRUUUU...L.....................uL...rr..L....L..L.....D....................................................R.....LUDUDUDUDUDUDUD.RLrUDrrRUlU.R....U........lD...uL...U.Lr......................D..........U...dR....D...uR..D....................R...U.......................RDRDLRLRLRLRLD"
const PRIORITY = ["health","power","ram","length","pierce"]

func submit(run,code):
	if code==".":
		return run.wait_turn()
	var dir = run.DIRS["URDL".find(code.to_upper())]
	return run.act(dir) if code==code.to_upper() else run.attack(dir)

func _init():
	var normal = replay(SURVIVAL)
	var cautious = replay(CAUTIOUS)
	var basic = replay(ROUTE)
	print("Routes and final-step replay: ",normal and basic and cautious)
	quit(0 if normal and basic and cautious else 1)

func replay(route):
	var fixed = route==ROUTE
	var run = Run.new()
	var s = run.state
	run.debug_edit("tactics")
	run.debug_edit("staged")
	run.debug_edit("dual")
	s.rules.aggro_max = 3
	if not fixed:
		# Preserve the exact pre-0.6.3 input recordings on their original rules.
		run.debug_edit("aggro_limit")
		run.debug_edit("attack_limit")
	if fixed:
		run.debug_edit("hunt_enabled")
		run.debug_edit("spawn_enabled")
	for code in route:
		while not s.growth.pending.is_empty():
			for key in PRIORITY:
				var idx = s.growth.pending[0].find(key)
				if idx>=0:
					run.claim(idx)
					break
		if not submit(run,code):
			printerr("Route blocked after ",s.turn)
			return false
	print("Turns ",s.turn," kills ",s.kills," level ",s.growth.level," HP ",s.player.hp," gold ",s.gold)
	print("Fixed: ",fixed," hunt ",s.hunt," stats ",s.stats)
	var snapshot = s.duplicate(true)
	var ok = run.rewind() and submit(run,route.right(1)) and run.state==snapshot
	if route==CAUTIOUS:
		return ok and s.complete and s.player.hp==75 and s.hunt.completed==3 and not s.invincible
	if fixed:
		return ok and s.foes.is_empty() and s.player.hp>0 and s.complete
	return ok and s.hunt.completed==2 and s.player.hp==0
