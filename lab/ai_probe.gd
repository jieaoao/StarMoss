extends RefCounted
var data={}
var row
var damage
var frames=[]
var frame
func start(run):
 var r=run.state.rules
 data={"tactics":r.tactics,"aggro_limit":r.aggro_limit,"attack_limit":r.attack_limit,"aggro_max":r.aggro_max,"attack_max":r.attack_max,"hunt":r.hunt_enabled,"spawn":r.spawn_enabled,"phases":{},"samples":[]}
func before(run):
 var s=run.state
 var p=s.player.pos
 var phase=s.hunt.phase
 if not data.phases.has(phase):
  data.phases[phase]={"turns":0,"damage":0,"roles":[0,0,0,0],"seats":0,"warnings":0,"memory":0,"search":0,"signals":0,"yields":0,"wild":0,"peak_active":0,"peak_warnings":0,"terrain":0,"occupied":0,"warn_block":0,"clear":0,"pressure":0}
 row=data.phases[phase]
 damage=s.stats.damage
 row.turns+=1
 var red={}
 var taken={}
 var active=0
 var warnings=0
 var near=0
 for f in s.foes:
  taken[f.pos]=true
  if f.wild: row.wild+=1
  else:
   row.roles[f.role]+=1
   row.seats+=int(f.slot)
   row.memory+=int(f.mode=="memory")
   row.search+=int(f.mode=="search")
  if f.warning:
   warnings+=1
   if f.warning==1:
    for cell in f.locked: red[cell]=true
  if f.wild or f.role>0 or f.warning or (not s.rules.tactics and f.last!=null and not f.waiting):
   active+=1
   if abs(f.pos.x-p.x)+abs(f.pos.y-p.y)<=3: near+=1
 var degree=0
 var vacant=0
 var safe=0
 for d in run.DIRS:
  if not run.can_cross(p,p+d): continue
  degree+=1
  if taken.has(p+d): continue
  vacant+=1
  if not red.has(p+d): safe+=1
 var key="terrain" if degree<=1 else ("occupied" if vacant<=1 else ("warn_block" if safe<=1 else "clear"))
 row[key]+=1
 frame={"phase":phase,"x":p.x,"y":p.y,"hp":s.player.hp,"energy":s.player.energy,"near":near,"active":active,"warnings":warnings,"degree":degree,"vacant":vacant,"safe":safe,"block":key,"foes":[],"red":[],"warning":[]}
 for f in s.foes:
  frame.foes.append([f.pos.x,f.pos.y,4 if f.wild else f.role])
  if f.warning:
   for cell in f.locked:
    frame["red" if f.warning==1 else "warning"].append([cell.x,cell.y])
 row.peak_active=max(row.peak_active,active)
 row.peak_warnings=max(row.peak_warnings,warnings)
 if safe<=1 and near>=2:
  row.pressure+=1
  if data.samples.size()<12: data.samples.append([s.turn+1,p.x,p.y,phase,key,degree,vacant,safe,near])
func after(run):
 frame.loss=run.state.stats.damage-damage
 frame.end_hp=run.state.player.hp
 frame.end_pos=[run.state.player.pos.x,run.state.player.pos.y]
 frames.append(frame)
 row.damage+=run.state.stats.damage-damage
 for e in run.events:
  if e.type=="signal": row.signals+=1
  if e.type=="yield": row.yields+=1

