from pathlib import Path
from collections import Counter
import json,statistics as st,random
random.seed(63)
runs={}
for path in Path('.').glob('pack*.log'):
 for line in path.read_text(encoding='utf-8-sig').splitlines():
  assert "ERROR" not in line
  if not line.startswith('RESULT '):continue
  x=json.loads(line[7:])
  assert x['turns']==len(x['trace']) and sum(a[-1] for a in x['trace'])==x['damage']
  runs[x['seed'],x['style'],x['variant']]=x
print(len(runs))
assert len(runs)==480
for i,s,v in runs:assert runs[i,s,v]['terrain']==runs[i,s,'current']['terrain']
def stats(t):
 if not t:return [0]*8
 return [len(t)]+[round(st.mean(q),2) for q in zip(*[(10*a[-1],100*(a[1]>0),100*(a[1]>=2 and a[4]<=1),100*a[5],a[2],a[1],100*(a[1]>=2)) for a in t])]
out={}
for style in ['all','balanced','careful','rush','aggressive']:
 cur=[x for (i,s,v),x in runs.items() if v=='current' and (style=='all' or s==style)]
 def alt(x,v):return runs[x['seed'],x['style'],v]
 print(style,len(cur),Counter(x['status'] for x in cur),sum(x['first_hunt']>0 for x in cur),sum(x['hunts'] for x in cur),sum(x['route'].count('.') for x in cur),sum(x['turns'] for x in cur))
 def phase(t):
  return [stats([a for x in t for a in x['trace'] if a[0]==p]) for p in ['normal','prep','active','rest','cool']]
 phases=phase(cur)
 print('phase',phases[0],phases[2])
 if style=='all':print(phases,phase([alt(x,'free') for x in cur])[:1],len(set(x['terrain'] for x in cur)))
 series=[[stats([a for x in cur for a in alt(x,v)['trace'][k:k+10]]) for k in range(0,140,10)] for v in ['current','off','free']]
 hunts=[x for x in cur if x['first_hunt']>0]
 def section(x,k):return x['trace'][max(0,x['first_hunt']+k):x['first_hunt']+k+5]
 byhunt=[stats([a for x in hunts for a in section(x,k)]) for k in range(-25,25,5)]
 print('hunt',byhunt[5:9])
 matched=[]
 for x in hunts:
  b=x['first_hunt']
  y=alt(x,'off')
  if x['route'][:b-5]!=y['route'][:b-5]:continue
  matched.append([x['seed'],sum(a[-1] for a in x['trace'][b:b+20]),sum(a[-1] for a in y['trace'][b:b+20]),len(x['trace'][b:b+20]),len(y['trace'][b:b+20])])
 if matched:
  print('paired',len(matched),[round(st.mean(q),2) for q in list(zip(*matched))[1:]])
  if style=='all':
   ids=sorted(set(a[0] for a in matched))
   dif={i:[a[1]-a[2] for a in matched if a[0]==i] for i in ids}
   boot=sorted(st.mean(d for i in random.choices(ids,k=len(ids)) for d in dif[i]) for _ in range(3000))
   print('ci',boot[75],boot[-76],Counter(x['style'] for x in hunts))
 out[style]=[len(cur),len(hunts),series,byhunt,phases]
Path('chart.json').write_text(json.dumps(out,separators=(',',':')))

