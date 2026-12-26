extends SceneTree
const Run = preload("res://core/run.gd")
func _init():
	var run = Run.new()
	for index in [2,5]:
		var c = run.World.Config.read_config()
		c.w = run.World.Config.SIZES[index].x
		c.h = run.World.Config.SIZES[index].y
		run.World.load_zone(run,c,run.World.spec(360),false)
		var s = run.state
		s.invincible = true
		var base = OS.get_static_memory_usage()
		var start = Time.get_ticks_usec()
		for i in 5: run.wait_turn()
		print(c.w,"x",c.h," generation ",run.generation_ms," ms, 5 normal avg ",(Time.get_ticks_usec()-start)/5000.0," ms, retained frames ",run.history.frames.size()," KB ",(OS.get_static_memory_usage()-base)/1024.0)
		start = Time.get_ticks_usec()
		for i in 100:
			for d in run.DIRS: run.weapon.cells(run,d)
		print("Q ms ",(Time.get_ticks_usec()-start)/100000.0)
		s.rules.hunt_limit = false
		run.debug_edit("begin")
		start = Time.get_ticks_usec()
		run.forecast()
		print("E ms ",(Time.get_ticks_usec()-start)/1000.0," count ",s.foes.size())
		start = Time.get_ticks_usec()
		for i in 5: run.wait_turn()
		print("wild ms ",(Time.get_ticks_usec()-start)/5000.0)
		var probe = Run.new()
		probe.state = Run.History.snapshot(s)
		assert(probe.Deep.begin(probe))
		var vision = preload("res://core/vision.gd")
		var total = 0
		var count = 0
		for i in 8:
			assert(probe.wait_turn())
			var t = Time.get_ticks_usec()
			var v = vision.build(probe)
			total += Time.get_ticks_usec()-t
			count = v.tracks.size()
		print("enhanced ",c.w,"x",c.h," foes ",probe.state.foes.size()," 8 previews mean ms ",total/8000.0," tracks ",count)
		for i in 8: assert(probe.rewind())
		assert(probe.state.foes==s.foes and probe.state.rng==s.rng)
		for phase in ["pack","rage"]:
			var steps = s.rules[phase+"_time"]
			start = Time.get_ticks_usec()
			for i in steps: run.wait_turn()
			print(phase," avg ms ",(Time.get_ticks_usec()-start)/1000.0/steps)
		if index==2:
			base = OS.get_static_memory_usage()
			for i in 200: run.wait_turn()
			print("after 200 turns memory delta KB ",(OS.get_static_memory_usage()-base)/1024.0," foes ",s.foes.size())
			base = OS.get_static_memory_usage()
			s = null
			for i in 8: run.World.load_zone(run,c,run.World.spec(i+4),true)
			print("after 8 zones delta KB ",(OS.get_static_memory_usage()-base)/1024.0)
	quit()
