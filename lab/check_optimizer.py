"""Optimizer smoke and resume checks; no real experiment or profile writes."""
from pathlib import Path
import tempfile
import threading
import lab
import optimizer

def rejected(call):
    try:call()
    except ValueError:return
    raise AssertionError('invalid plan accepted')

def test_design():
    m=lab.parse(dict(seeds='101-103'))
    cfg=dict(values={'hunt_max':65,'hunt_enabled':True,'sight':7},limits={'hunt_max':[1,9999],'sight':[0,50]},revision='test')
    rejected(lambda:optimizer.plan(m,{},cfg,[103,105]))
    rejected(lambda:optimizer.plan(m,dict(goals={'exit':[90,10,1]}),cfg,[201]))
    rejected(lambda:optimizer.plan(m,dict(ranges={'hunt_max':[65,65,1]}),cfg,[201]))
    optimizer.plan(m,dict(ranges={'hunt_max':[60,70,5],'sight':[6,8,1]},budget=20,
                          goals={'exit':[95,100,1]}),cfg,[201,202,203])
    def simulate(reverse):
        def run_set(offset,seeds,number,stage,patch):
            ok=bool(number) if stage=='train' or not reverse else not number
            return [dict(style='balanced',actual_seed=s,seed=s,first_hunt=-1,phases={},peak=1,hunts=0,
                         status='exit' if ok else 'death') for s in seeds]
        optimizer.search(m,run_set,lambda:None)
        return m['opt']['winner']
    first=simulate(False)
    assert not m['opt']['reasons']
    assert len({tuple(r['params'].values()) for r in m['opt']['ranking']})==9
    assert first==simulate(True) and m['opt']['reasons']
    print('OK: unique grid, constraints, held-out data does not affect choice, regression flagged')

def test_real():
    with tempfile.TemporaryDirectory(prefix='StarOpt-') as tmp:
        lab.HOME=Path(tmp)
        lab.PRE=lab.HOME/'empty'
        m=lab.plan(dict(seeds='917-918',hold='923',styles=['balanced'],turns=16,
                        budget=1,ranges={'hunt_max':[64,64,1]},edits={'sight':8}))
        i=lab.begin(m)
        class PauseAfterBatch:
            def is_set(self):
                return len(lab.records(i)['rows'])>=2
        lab.run(i,m,PauseAfterBatch())
        seen=lab.records(i)
        assert seen['state']=='已暂停' and len(seen['rows'])==2,seen['error']
        lab.run(i,lab.resume(i),threading.Event())
        full=lab.records(i)
        assert full['state']=='已完成' and len(full['rows'])==6,full['error']
        assert full['rows'][:2]==seen['rows']
        assert {r['seed'] for r in full['rows'] if r['stage']=='hold'}=={923}
        assert full['info']['opt']['reasons']
        rejected(lambda:lab.resume(i))
        print('OK: paused after baseline, resumed without duplicate trials, saved independent validation')
if __name__=='__main__':
    test_design()
    test_real()

