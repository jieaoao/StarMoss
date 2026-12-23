"""Deterministic first-field search. The holdout never participates in selection."""
import math
import random
import statistics
from preset_fields import FIELDS

# label, preferred interval, weight, units per deviation point, maximum allowed goal
GOALS={
    'normal':['常态每 10 步承伤',4,6,2,2,9999],
    'active':['狂猎每 10 步承伤',15,20,1,5,9999],
    'first':['首猎中位步数',50,60,2,10,1000],
    'exit':['抵达率 %',70,80,2,10,100],
    'block':['常态围堵率 %',0,5,2,5,100],
    'complete':['完整狂猎比例 %',50,100,0,20,100],
    'peak':['最重 10 步承伤上限',0,60,0,20,9999]
}
KEYS="""hunt_max sight hunt_duration hunt_step hunt_kill hunt_prep hunt_period hunt_warning
aggro_max attack_max signal_range chase_range memory_steps sweep_steps attack_rest
period patrol_period charge_time warning_time enemy_max enemy_power enemy_health enemy_ram
power length pierce ram move_gain attack_cost density spawn_interval spawn_distance wild_interval""".split()
KEYS += [stage+"_"+field for stage in ("gather","pack","rage") for field in ("time","move","seats","cycle","ratio","count","spawn")]
DEFAULT={'hunt_max':[60,80,5],'sight':[6,9,1]}
DEFAULT_GOALS={k:v[1:4] for k,v in GOALS.items()}
def settings():
    return dict(keys=KEYS,goals=GOALS,ranges=DEFAULT,budget=6)

def plan(m,x,profile,hold):
    if m['against'] or m['changes']:raise ValueError('寻优只读取 A 组，请勿传入 B 组。')
    if set(m['seeds']) & set(hold):raise ValueError('搜索与验证种子必须分开。')
    ranges=x.get('ranges',DEFAULT)
    goals=x.get('goals',DEFAULT_GOALS)
    budget=x.get('budget',6)
    if type(budget)!=int or not 1<=budget<=100:raise ValueError('候选预算为 1～100 个。')
    if not isinstance(goals,dict) or not goals:raise ValueError('请设置目标。')
    for key,lim in goals.items():
        if key not in GOALS or not isinstance(lim,list) or len(lim)!=3 or any(type(a) not in (int,float) or not math.isfinite(a) for a in lim):
            raise ValueError('目标需要下限、上限、权重。')
        if not 0<=lim[0]<=lim[1]<=GOALS[key][5] or not 0<=lim[2]<=10:
            raise ValueError(GOALS[key][0]+' 的区间或权重不正确。')
    if not any(v[2] for v in goals.values()):raise ValueError('至少一项目标权重大于 0。')
    if not isinstance(ranges,dict) or not 1<=len(ranges)<=8:raise ValueError('请选 1～8 个参数。')
    vals=profile['values']
    if vals.get("staged") and set(ranges)&{"hunt_kill","hunt_prep","hunt_duration","hunt_period","wild_interval"}:
        raise ValueError("三阶段已启用，请改用各阶段参数。")
    if not vals.get("staged") and any(k.startswith(("gather_","pack_","rage_")) for k in ranges):
        raise ValueError("请先启用三阶段节奏。")
    locked={'aggro_max':'aggro_limit','attack_max':'attack_limit','signal_range':'broadcast',
            'density':'auto_count','charge_time':'charging',
            'spawn_interval':'spawn_enabled','wild_interval':'spawn_enabled','spawn_distance':'spawn_enabled'}
    if not vals['hunt_enabled'] and any(goals.get(k,[0,0,0])[2] for k in ('active','first','complete')):
        raise ValueError('A 组关闭了狂猎，请启用狂猎或将对应权重设为 0。')
    base={}
    size=1
    base_inside=True
    for k,r in ranges.items():
        if k not in KEYS or not isinstance(r,list) or len(r)!=3 or any(type(n)!=int for n in r):
            raise ValueError('每个可调参数都需要整数下限、上限和步长。')
        lo,hi,step=r
        left,right=profile['limits'][k]
        if k=='enemy_max':left=max(left,vals['enemy_min'])
        if k=='attack_cost':right=min(right,vals['max_energy'])
        if not left<=lo<=hi<=right or step<1:
            raise ValueError(f'{FIELDS[k]} 范围应在 {left}～{right} 内，步长至少为 1。')
        flag=locked.get(k)
        if (flag and not vals[flag]) or (k.startswith('hunt_') and not vals['hunt_enabled']):
            raise ValueError(FIELDS[k]+' 对应的功能未开启。')
        grid=range(lo,hi+1,step)
        size*=len(grid)
        base[k]=vals[k]
        base_inside &= vals[k] in grid
    budget=min(budget,size-int(base_inside))
    if not budget:raise ValueError('只有原值可选，请扩大搜索范围。')
    total=((budget+1)*len(m['seeds'])+2*len(hold))*len(m['styles'])
    if total>1000:raise ValueError(f'预计 {total} 局，超过 1000 局。请减少预算、种子或打法。')
    m.update(total=total,revision=profile['revision'],name='寻优 · '+(m['name'] or m['source']),
             opt=dict(ranges=ranges,goals=goals,budget=budget,base=base,hold=hold,ranking=[],phase='搜索基准'))
    return m

def evaluate(rows,styles,goals):
    metrics={}
    losses=[]
    for style in styles:
        g=[v for v in rows if v['style']==style]
        def phase(name,key):
            return sum(v['phases'].get(name,{}).get(key,0) for v in g)
        norm=phase('normal','turns')
        active=phase('active','turns')
        first=[v['first_hunt'] for v in g if v['first_hunt']>=0]
        d=dict(normal=10*phase('normal','damage')/norm if norm else None,
               active=10*phase('active','damage')/active if active else None,
               first=statistics.median(first) if first else None,
               exit=100*sum(v['status']=='exit' for v in g)/len(g),
               block=100*phase('normal','pressure')/norm if norm else None,
               complete=100*sum(v['hunts']>0 for v in g)/len(g),
               peak=max(v['peak'] for v in g),n=len(g),entered=len(first),activeTurns=active,
               died=sum(v['status']=='death' for v in g),limits=sum(v['status']=='limit' for v in g))
        penalty=0
        missing=[]
        for k,(low,high,weight) in goals.items():
            if not weight:continue
            if d[k] is None:
                missing.append(k)
                penalty+=weight*5
            else:
                penalty+=weight*max(0,low-d[k],d[k]-high)/GOALS[k][4]
        loss=penalty/sum(x[2] for x in goals.values())+d['limits']/len(g)
        d.update(missing=missing,loss=round(loss,5))
        losses.append(loss)
        metrics[style]=d
    return dict(loss=round(statistics.mean(losses),5),styles=metrics)

def choose(opt,done):
    """Interleave broad, reproducible sampling with neighbors of the best tested point."""
    ranges=opt['ranges']
    axes={k:range(lo,hi+1,step) for k,(lo,hi,step) in ranges.items()}
    def point(rank):
        out={}
        for k,axis in axes.items():
            rank,j=divmod(rank,len(axis))
            out[k]=axis[j]
        return out
    def fresh(x):return all(x!=r['params'] for r in done)
    size=math.prod(map(len,axes.values()))
    if len(done)>2 and len(done)%2==1:
        for entry in sorted(done,key=lambda r:r['loss']):
            for k,axis in axes.items():
                for direction in (-1,1):
                    v=entry['params'][k]+direction*axis.step
                    p={**entry['params'],k:v}
                    if v in axis and all(p[z] in axes[z] for z in axes) and fresh(p):return p
    # Mixed-radix indexing avoids constructing the Cartesian product.
    rng=random.Random(923+len(done))
    pool=[]
    for _ in range(64):
        p=point(rng.randrange(size))
        if fresh(p):pool.append(p)
    if pool:
        def separation(p):
            return min(sum(((p[k]-r['params'][k])/max(1,axis[-1]-axis[0]))**2 for k,axis in axes.items()) for r in done)
        return max(pool,key=separation)
    return next(point(i) for i in range(len(done)+1) if fresh(point(i)))

def rank_key(r):
    return r['loss'],r['cost'],r['number']

def search(m,run_set,commit):
    o=m['opt']
    base=o['base']
    o['ranking']=[]
    for field in ('winner','validation','reasons'):o.pop(field,None)
    scores=[]
    offset=0
    seen=set()
    hold_seen=set()
    def measure(stage,number,params):
        nonlocal offset
        is_test=stage=='hold'
        seeds=o['hold'] if is_test else m['seeds']
        o['phase']=('独立验证' if is_test else '搜索')+(' · 基准' if not number else f' · 候选 {number}')
        commit()
        change={k:v for k,v in params.items() if v!=base[k]}
        rows=run_set(offset,seeds,number,stage,change)
        offset+=len(rows)
        actual={r['actual_seed'] for r in rows}
        if is_test:
            if actual & seen:raise ValueError('重试生成后实际种子重叠，请换一组验证种子。')
            hold_seen.update(actual)
        else:seen.update(actual)
        result=evaluate(rows,m['styles'],o['goals'])
        result.update(number=number,params=params,cost=round(sum(abs(v-base[k])/max(1,abs(base[k])) for k,v in change.items()),6))
        return result
    for index in range(o['budget']+1):
        params=choose(o,scores) if index else base
        scores.append(measure('train',index,params))
        o['ranking']=sorted(scores,key=rank_key)
        commit()
    # Freeze a single challenger before reading any held-out outcome.
    winner=min(scores[1:],key=rank_key)
    o['winner']=winner['number']
    o['validation']=[]
    for entry in (scores[0],winner):
        o['validation'].append(measure('hold',entry['number'],entry['params']))
        commit()
    a,b=o['validation']
    assert offset==m['total']
    reasons=[]
    if winner['loss']>=scores[0]['loss']:reasons.append('搜索未优于基准')
    if b['loss']>=a['loss']:reasons.append('独立验证未优于基准')
    if len(hold_seen)<3 or len(seen)<3:reasons.append('有效地图少于 3 张')
    for style in m['styles']:
        x,y=a['styles'][style],b['styles'][style]
        if y['loss']>x['loss']:reasons.append(style+' 验证退步')
        if any(e['styles'][style]['missing'] for e in (scores[0],winner,a,b)):reasons.append(style+' 缺少阶段样本')
        if y['limits']:reasons.append(style+' 验证有截尾')
        if o['goals'].get('block',[0,0,0])[2] and y['block'] is not None and y['block']>o['goals']['block'][1]:
            reasons.append(style+' 常态围堵超过目标')
    o['reasons']=reasons
    o['phase']='完成'
    commit()
def summary(m,styles):
    opt=m['opt']
    lines=[f"寻优 {opt['phase']}，训练种子 {m['seeds']}，验证种子 {opt['hold']}，偏差越小越好。",'目标 '+str(opt['goals'])]
    for r in opt['ranking'][:5]:
        lines.append(f"搜索 #{r['number']} 偏差 {r['loss']:.3f} {r['params']}")
    for r in opt.get('validation',[]):
        lines.append(f"独立验证 #{r['number']} 偏差 {r['loss']:.3f} {r['params']}")
        for style,x in r['styles'].items():
            lines.append(styles[style]+' '+' / '.join(v[0]+' '+('—' if x[k] is None else str(round(x[k],2))) for k,v in GOALS.items())+f" 死亡{x['died']} 截尾{x['limits']} 狂猎{x['activeTurns']}步")
    if len(opt.get('validation',[]))==2:
        for key,name in styles.items():
            if key not in m['styles']:continue
            a,b=[r['styles'][key]['peak'] for r in opt['validation']]
            if b>a:lines.append(f'注意 · {name} 最重 10 步承伤从 {a} 增至 {b}')
    if 'reasons' in opt:
        lines.append('保留 A · '+'、'.join(opt['reasons']) if opt['reasons'] else '验证偏差下降，建议试玩候选。')
    return lines

