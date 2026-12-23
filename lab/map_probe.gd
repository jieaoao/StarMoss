extends RefCounted
var data={}
var mandatory={}
func start(run):
 var s=run.state
 var b=s.board
 var path=b.shortest
 var cuts=[]
 var tight=0
 for i in range(1,path.size()-1):
  var blocked=path[i]
  if b.adj[blocked].size()<=2: tight+=1
  if b.adj[b.start].size()>1 and b.adj[blocked].size()==1: continue
  var seen={blocked:true,b.start:true}
  var q=[b.start]
  var ok=false
  var j=0
  while j<q.size():
   var u=q[j]
   j+=1
   if b.exits.has(u):
    ok=true
    break
   for n in b.adj[u]:
    if not seen.has(n):
     seen[n]=true
     q.append(n)
  if not ok:
   mandatory[blocked]=true
   cuts.append([blocked.x,blocked.y])
 data={"w":b.w,"h":b.h,"layout":hash([s.edges,b.start,b.exits.keys()]),"report":b.report,"shortest":path.size()-1,"tight":tight,"cuts":cuts,"cut_turns":0,"narrow_turns":0,"first_near":-1,"peak_near":0,"peak_at":[],"visits":{}}
func before(run):
 var s=run.state
 var p=s.player.pos
 var n=0
 for f in s.foes:
  if abs(f.pos.x-p.x)+abs(f.pos.y-p.y)<=3: n+=1
 if n and data.first_near<0: data.first_near=s.turn+1
 if n>data.peak_near:
  data.peak_near=n
  data.peak_at=[s.turn+1,p.x,p.y]
 data.cut_turns+=int(mandatory.has(p))
 data.narrow_turns+=int(s.board.adj[p].size()<=2)
 var key=str(p)
 data.visits[key]=data.visits.get(key,0)+1
func after(_run):
 pass
