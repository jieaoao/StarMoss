extends SceneTree
const Run = preload("res://core/run.gd")

func _init():
	var run = Run.new()
	var args = OS.get_cmdline_user_args()
	var n = clampi(int(args[0]),1,10000) if args.size() else 100
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../checks"))
	var file = FileAccess.open("res://../checks/maps_%d.csv"%n,FileAccess.WRITE)
	if not file:
		printerr("Cannot open batch CSV, error ",FileAccess.get_open_error())
		quit(1)
		return
	var c = run.World.Config.read_config()
	var keys = ["ms","shortest","walls","dead","foes","resources"]
	file.store_csv_line(["seed","attempts","fallback","errors"]+keys+["longest_exit","connected","cycles","depth","corridor","open","nearby","blue","rare","heart","risk"])
	var sums = [0.,0.,0.,0.,0.,0.]
	var peak = 0.0
	var longest = 0
	var shortest = 999999
	var failed = 0
	var fallback = 0
	var retries = 0
	var first = 0
	for i in n:
		var id = 1+((i+1)*104729)%2147483646
		if not run.World.load_zone(run,c,run.World.spec(id),false):
			failed += 1
			file.store_csv_line([str(id),"failed"])
			continue
		var b = run.state.board
		var q = b.report
		var values = [run.generation_ms,q.routes.min(),q.walls,q.dead,q.foes,run.state.beans.size()]
		for j in values.size(): sums[j] += values[j]
		first += int(b.errors.is_empty())
		fallback += int(b.fallback)
		retries += b.errors.size()
		peak = maxf(peak,run.generation_ms)
		longest = maxi(longest,q.routes.max())
		shortest = mini(shortest,q.routes.min())
		file.store_csv_line([id,b.errors.size(),b.fallback,JSON.stringify(b.errors)]+values+[q.routes.max(),q.connected,q.cycles,q.depth,q.corridor,q.open,q.nearby,q.blue,q.rare,q.heart,q.risk])
		if (i+1)%100==0: file.flush()
	file.close()
	print("n=",n," first%=",100.0*first/n," retries=",retries," fallback=",fallback," failed=",failed," peak ms=",peak," routes=",shortest,"..",longest)
	for j in keys.size(): print(keys[j]," avg ",sums[j]/maxi(1,n-failed))
	quit(int(failed>0))
