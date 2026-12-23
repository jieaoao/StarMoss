extends SceneTree
const Run = preload("res://core/run.gd")
const Rules = preload("res://core/settings.gd")
# target, attack, danger, coins, xp, contact, exploration
const STYLES = {
 "aggressive":[11,24,4,1,2,4,1],
 "careful":[4,12,25,1,2,-18,1],
 "greedy":[10,9,7,20,6,-6,2],
 "rush":[23,4,6,0,0,-3,1],
 "level":[9,14,9,1,12,-4,2],
 "balanced":[8,13,11,5,5,-6,3]}
var exits=[]
var distance={}
var visits={}

func steps_to(run,targets,from=null):
 var q=targets.duplicate()
 var dist={}
 for p in q: dist[p]=0
 var i=0
 while i<q.size():
  var p=q[i]
  i+=1
  if p==from: break
  for d in run.DIRS:
   var t=p+d
   if not dist.has(t) and run.can_cross(p,t):
    q.append(t)
    dist[t]=dist[p]+1
 return dist

func decide(run,style):
 var s=run.state
 var p=s.player.pos
 var w=STYLES[style]
 var red={}
 var enemies=[]
 var risk={}
 for f in s.foes:
  enemies.append(f.pos)
  if f.warning==1:
   for cell in f.locked: red[cell]=red.get(cell,0)+1
  if abs(f.pos.x-p.x)+abs(f.pos.y-p.y)<=2:
   for dir in run.DIRS:
    if run.can_cross(f.pos,f.pos+dir):
     risk[f.pos+dir]=risk.get(f.pos+dir,0)+1
 var targets=exits
 if style=="aggressive" and not enemies.is_empty(): targets=enemies
 if style in ["level","greedy"]:
  var loot=[]
  if style=="greedy": loot.append_array(s.coins.keys())
  for pos in s.beans:
   if s.beans[pos]!="h" or s.player.hp<s.rules.health: loot.append(pos)
  if not loot.is_empty(): targets=loot
 var dist=distance if targets==exits else steps_to(run,targets)
 var danger=red.get(p,0)*w[2]*4
 var best=-5.0-danger-risk.get(p,0)*w[2]-min(60,visits[p]*3)
 var key="."
 for i in 4:
  var dir=run.DIRS[i]
  if run.can_fire():
   var value=-danger
   var count=0
   for cell in run.weapon.cells(run,dir):
    var f=run.foe_at(cell)
    if not f: continue
    count+=1
    value+=w[1]
    if f.hp<=s.rules.power:
     value+=8
     if f.warning==1 and p in f.locked: value+=w[2]*4
   if count and value>best:
    best=value
    key="urdl"[i]
  var t=p+dir
  if not run.can_cross(p,t): continue
  var foe=run.foe_at(t)
  var value=(dist.get(p,0)-dist.get(t,dist.get(p,0)))*w[0]
  value-=red.get(t,0)*4*w[2]+risk.get(t,0)*w[2]
  value-=min(8,visits.get(t,0))*w[6]
  if t in exits and style in ["balanced","rush"]: value+=25
  if t in s.coins: value+=w[3]
  match s.beans.get(t,""):
   "v": value+=2*w[4]
   "o": value+=w[4]
   "h": value+=min(15,s.rules.health-s.player.hp)
  if foe:
   value=w[5]-danger+min(8,value)-6
   if foe.hp<=s.rules.ram: value+=7
  if value>best:
   key="URDL"[i]
   best=value
 return key

func trial(job):
 var profiles=preload("res://core/profiles.gd")
 var source="A" if job.has("patch") else job.variant
 var rec=profiles.new().read_file("res://ready"+source+".cfg")
 if rec.is_empty(): return {}
 var pr=rec.data
 for k in job.get("patch",{}):
  if k=="density": pr.world[k]=int(job.patch[k])
  else: pr.rules[k]=int(job.patch[k])
 pr.locked=true
 pr.start.seed=int(job.seed)
 var rules=pr.rules
 rules.seed=int(job.seed)
 var run=Run.new()
 if FileAccess.file_exists("res://fixed.stm"):
  var archive=preload("res://scenes.gd")
  var book=archive.read("res://fixed.stm")
  if book.is_empty() or book.initial.turn!=0 or book.initial.board.stage!=1 or book.initial.board.zone!=1:
   printerr("固定对照仅支持兼容的首区初始模板")
   return {}
  run=archive.restore(book,0)
  if not run: return {}
  archive.configure(run,pr)
  job.seed=run.state.board.seed
  pr.start.seed=job.seed
  rules=run.state.rules
  pr.world=pr.world.duplicate(true)
 elif not profiles.launch(run,pr): return {}
 var mp=preload("res://map_probe.gd").new()
 var ai=preload("res://ai_probe.gd").new()
 mp.start(run)
 ai.start(run)
 var base=run.state.rules.duplicate(true)
 var s=run.state
 exits.clear()
 visits.clear()
 for x in s.map[0].length():
  var cell=Vector2i(x,0)
  if run.walkable(cell): exits.append(cell)
 if job.generated: exits=s.board.exits.keys()
 distance=steps_to(run,exits)
 if not distance.has(s.player.pos): return {}
 var start=distance[s.player.pos]
 var best=start
 var top=-1
 var first=-1
 var xp=0
 var overflow=0
 var mob_count=s.foes.size()
 var collisions=0
 var unlocked=[]
 var route=""
 var style=job.style
 var prior=["health","power","ram","length","pierce"]
 var initial=hash([s.map,s.edges,s.beans,s.player.pos,exits,s.foes.map(func(f):return f.pos)])
 var status="limit"
 var next=s.next_id
 for step in int(job.turns):
  while not s.growth.pending.is_empty():
   var taken=false
   for k in prior:
    var idx=s.growth.pending[0].find(k)
    if idx>=0:
     if not run.claim(idx): return {}
     taken=true
     break
   if not taken: return {}
  var p=s.player.pos
  visits[p]=visits.get(p,0)+1
  ai.before(run)
  mp.before(run)
  var action=decide(run,style)
  var prev=s.player.energy
  var level=s.growth.level
  var d="URDL".find(action.to_upper())
  var ok=run.wait_turn() if d<0 else (run.act(run.DIRS[d]) if action==action.to_upper() else run.attack(run.DIRS[d]))
  if not ok or s.turn!=step+1: return {}
  ai.after(run)
  route+=action
  if s.player.pos!=p: overflow+=max(0,prev+rules.move_gain-rules.max_energy)
  for e in run.events:
   if e.type=="bean": xp+=e.xp
   if e.type=="collision": collisions+=1
  if s.growth.level>level: unlocked.append(s.turn)
  if first<0 and s.hunt.started>0: first=s.turn
  best=min(best,distance[s.player.pos])
  if s.player.hp<=0:
   status="death"
   break
  if s.player.pos in exits and top<0: top=s.turn
  if s.complete:
   status="goal"
   break
  if (job.stop_top or job.generated) and top>=0:
   status="exit" if job.generated else "top"
   break
 var result={"initial_foes":mob_count,"actual_seed":s.board.actual_seed if job.generated else 0,"style":style,"seed":int(job.seed),"mode":job.mode,"variant":job.variant,"terrain":initial,
  "status":status,"turns":s.turn,"hp":s.player.hp,"level":s.growth.level,"kills":s.kills,
  "gold":s.gold,"bean_xp":xp,"kill_xp":s.kills*rules.kill_xp,"spawns":s.next_id-next,
  "collisions":collisions,"first_hunt":first,"hunts":s.hunt.completed,"wild_kills":s.hunt.total,
  "top":top,"start_distance":start,"best_distance":best,"overflow":overflow,
  "upgrades":s.growth.taken,"level_turns":unlocked,"route":route}
 result.merge(s.stats)
 result.hunt_phases=s.hunt.metrics
 result.ai=ai.data
 result.board=mp.data
 result.trace=ai.frames
 result.config={"rules":base,"world":s.board.config,"caps":pr.caps,"start":pr.start}
 result.config.invincible=s.invincible
 if FileAccess.file_exists("res://fixed.stm"): result.config.tuning_world=pr.world
 result.edges=s.edges
 result.gates=exits.map(func(t):return [t.x,t.y])
 return result

func _init():
 var args=OS.get_cmdline_user_args()
 var jobs=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 for job in jobs:
  var row=trial(job)
  if row.is_empty():
   printerr("Invalid settings or incompatible state: ",job)
   quit(2)
   return
  var out=FileAccess.open("res://trial%d.json"%int(job.idx),FileAccess.WRITE)
  out.store_string(JSON.stringify(row))
  out.close()
 quit(0)


