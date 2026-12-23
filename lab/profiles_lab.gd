extends SceneTree
# Use the game's own legacy migration and validity checks. No live user:// writes.
const Store=preload("res://core/profiles.gd")
const Run=preload("res://core/run.gd")

func fail(message):
 return {"error":message}

func prepare(job):
 var bank=Store.new()
 var p=Store.defaults()
 var source="res://input"+job.id+".cfg"
 if FileAccess.file_exists(source):
  var rec=bank.read_file(source)
  if rec.is_empty(): return fail("预设损坏或不兼容，请在 F2 核对或改选其他存档。")
  p=rec.data
 if p.fixed or p.invincible or p.start.stage!=1 or p.start.zone!=1:
  return fail("仅支持普通版随机首区。请在游戏中关闭无敌，切回第一阶段第一区后另存。")
 var bounds=Store.Settings.LIMITS.duplicate(true)
 bounds.merge(Store.Config.BOUNDS)
 var values={}
 for part in [p.rules,p.world]:
  for key in part:
   if part[key] is int or part[key] is bool:
    values[key]=part[key]
    if not bounds.has(key) and part[key] is int:
     bounds[key]=[1 if key=="first_xp" else 0,999]
 for key in ["spawn_cap","wild_cap"]:
  values[key]=p.caps.get(key,0)
  bounds[key]=[0,1500]
 for k in job.changes:
  if not values.has(k) or k=="seed": return fail("不可修改参数 "+k)
  var value=job.changes[k]
  if values[k] is bool:
   if not value is bool: return fail(k+" 必须是开关")
  else:
   if not (value is float or value is int) or int(value)!=value: return fail(k+" 请输入整数")
   value=int(value)
   var limits=bounds[k]
   if value<limits[0] or value>limits[1]: return fail("%s 允许 %d～%d"%[k,limits[0],limits[1]])
   if k in ["width","enemy_width"] and value%2==0: return fail("攻击宽度必须是奇数。")
  if k in ["spawn_cap","wild_cap"]:
   if value==0: p.caps.erase(k)
   else:
    p.caps[k]=value
    p.rules[k]=value
  elif p.world.has(k): p.world[k]=value
  else: p.rules[k]=value
  values[k]=value
 if p.rules.initial_energy>p.rules.max_energy: return fail("初始能量不能超过能量上限。")
 for keys in [["enemy_min","enemy_max"],["spawn_min","spawn_max"],["wild_min","wild_max"],["front_min","front_max"],["flank_min","flank_max"],["reserve_min","reserve_max"],["blue","blue_max"],["rare","rare_max"],["heart","heart_max"],["risk","risk_max"]]:
  if values[keys[0]]>values[keys[1]]: return fail(keys[0]+" 不能高于 "+keys[1])
 if not p.rules.kills_1<p.rules.kills_2 or not p.rules.kills_2<p.rules.kills_3:
  return fail("三档击杀要求需要依次递增。")
 if not Store.valid(p): return fail("游戏拒绝该组合，请检查上下限、能量或地图设置。")
 if job.get("save_seed",0)>0:
  p.locked=true
  p.start.seed=int(job.save_seed)
 var cfg=ConfigFile.new()
 cfg.set_value("preset","title",job.title)
 cfg.set_value("preset","time",Time.get_datetime_string_from_system(false,true))
 cfg.set_value("preset","data",p)
 var dest="res://ready"+job.id+".cfg"
 if cfg.save(dest)!=OK: return fail("无法导出预设。")
 var reread=bank.read_file(dest)
 if reread.get("data")!=p or reread.get("title")!=job.title:
  return fail("游戏回读校验失败。")
 if job.get("publish",false):
  var probe=reread.data
  probe.locked=true
  if not Store.launch(Run.new(),probe): return fail("该配置无法生成地图，请先检查地图参数。")
 return {"values":values,"limits":bounds,"locked":p.locked,"seed":p.start.seed}

func _init():
 var jobs=JSON.parse_string(FileAccess.get_file_as_string("res://profiles.json"))
 var result={}
 for job in jobs:
  result[job.id]=prepare(job)
 var file=FileAccess.open("res://profiles-out.json",FileAccess.WRITE)
 file.store_string(JSON.stringify(result))
 file.close()
 quit(0)
