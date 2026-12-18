extends RefCounted

const THEMES = ["星苔","荧光","紫晶","余烬","砂岩","深海"]
const COLORS = ["65edac","74bbff","cf92ff","ff906e","ffdb80","5aebe3"]
const SIZES = [Vector2i(30,21),Vector2i(30,45),Vector2i(40,75),Vector2i(45,75),Vector2i(60,90),Vector2i(90,120)]
const BOUNDS = {
	"w":[15,120],"h":[15,150],"stages":[1,9],"zones":[1,9],"roads":[1,10],
	"branches":[0,100],"walls":[0,80],"loops":[0,100],"dead":[0,100],"narrow":[0,100],
	"rooms":[0,60],"side":[2,12],"cover":[0,400],"gates":[0,2],"double":[0,100],
	"shop":[5,150],"nodes":[0,20],"retries":[0,20],"base":[1,18000],"auto_count":[0,1],
	"enemies":[0,1500],"normal":[1,1500],"wild":[1,1500],"density":[0,300],"safe":[1,100],
	"blue":[0,18000],"blue_max":[0,18000],"rare":[0,2000],"rare_max":[0,2000],
	"heart":[0,2000],"heart_max":[0,2000],"risk":[0,80],"risk_max":[0,80],
	"cluster":[0,100],"hall_w":[11,31],"hall_h":[9,25]}
const PROFILE = "user://world_060.cfg"

static func read_config(path="res://balance.cfg"):
	var cfg = ConfigFile.new()
	if cfg.load(path)!=OK or not cfg.has_section("world"):
		return {}
	var c = {}
	for k in BOUNDS:
		var v = cfg.get_value("world",k)
		if typeof(v)!=TYPE_INT:
			return {}
		c[k] = clampi(v,BOUNDS[k][0],BOUNDS[k][1])
	for k in ["map_seed","map_stage","map_zone","map_theme"]:
		if cfg.has_section_key("world",k): c[k] = int(cfg.get_value("world",k))
	c.pools = cfg.get_value("world","pools",[])
	for key in ["blue","rare","heart","risk"]:
		c[key+"_max"] = maxi(c[key],c[key+"_max"])
	return c

static func save_config(c,path=PROFILE):
	var cfg = ConfigFile.new()
	for k in c:
		cfg.set_value("world",k,c[k])
	return cfg.save(path)==OK

static func pool(c,stage):
	var options = []
	if c.pools is Array and c.pools.size()>=stage and c.pools[stage-1] is Array:
		for n in c.pools[stage-1]:
			if n in [1,2,3,4,5,6] and n not in options:
				options.append(n)
	return options if options.size() else [1,2,3,4,5,6]
