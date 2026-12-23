"""Small isolated acceptance test. Run py -3 -B lab/check.py."""
import json
import tempfile
import threading
import zlib
from pathlib import Path
import lab

with tempfile.TemporaryDirectory(prefix='StarLab-check-') as tmp:
    lab.HOME=Path(tmp)
    opts=lab.parse(dict(seeds='917,917',turns=15,styles=list(lab.STYLES),changes={'hunt_max':65}))
    i=lab.begin(opts)
    lab.run(i,opts,threading.Event())
    rec=lab.records(i)
    assert rec['state']=='已完成',rec['error']
    assert len(rec['rows'])==12
    assert len({x['terrain'] for x in rec['rows']})==1
    with lab.db() as c:
        for idx,blob in c.execute('SELECT idx,detail FROM trials'):
            row=json.loads(zlib.decompress(blob))
            assert row['trace'][-1]['end_hp']==rec['rows'][idx]['hp']
            if row['variant']=='B':assert row['config']['rules']['hunt_max']==65
    assert lab.report(i)==(lab.HOME/f'report-{i}.txt').read_text(encoding='utf8')
    for item in [dict(seeds='0'),dict(seeds='1-501',styles=['balanced','rush']),dict(changes={'unknown':1}),dict(preset='../game')]:
        try:lab.parse(item)
        except ValueError:continue
        raise AssertionError(item)
    stop=threading.Event()
    stop.set()
    j=lab.begin(opts)
    lab.run(j,opts,stop)
    assert lab.records(j)['state']=='已停止'
    print('OK: 6 strategies x 2 groups, paired terrain, replay, report, validation, stop')

    fixed=lab.parse(dict(fixed="923",turns=125,styles=["balanced"],changes={"pack_seats":4},edits={"hunt_max":30}))
    test_id=lab.begin(fixed)
    lab.run(test_id,fixed,threading.Event())
    result=lab.records(test_id)
    assert result["state"]=="已完成" and len(result["rows"])==2,result["error"]
    assert len({r["terrain"] for r in result["rows"]})==1
    assert "围猎" in lab.report(test_id)
    import os
    from unittest.mock import patch
    with patch.dict(os.environ,{"APPDATA":tmp}),lab.db() as db:
        lab.archives.export_trial(lab,db,test_id,0,32)
        assert len(list(Path(tmp).glob("StarMossDemo/scenes/*.stm")))==1
    print("OK: fixed 923, paired stages, report and takeover export")
    # Publish only in a disposable game store. Simulate an occupied backup-only slot.
    lab.PRE=lab.HOME/'presets_062'
    lab.PRE.mkdir()
    (lab.PRE/'slot_04.cfg.bak').write_bytes(b'keep')
    draft=lab.profile({'preset':'default'})
    assert set(lab.FIELDS)<=draft['values'].keys()
    req=dict(preset='default',revision=draft['revision'],title='独立预设',saveSeed=923,
             edits={'hunt_max':63,'w':25,'h':60,'density':80,'broadcast':False,'spawn_cap':39})
    saved=lab.profile(req,True)
    assert saved['preset']=='slot_05' and saved['presets']['slot_05'].startswith('02')
    opened=lab.profile({'preset':'slot_05'})
    assert opened['locked'] and opened['seed']==923
    assert all(opened['values'][k]==v for k,v in req['edits'].items())
    assert (lab.PRE/'slot_04.cfg.bak').read_bytes()==b'keep'
    for invalid in [dict(edits={'enemy_min':12,'enemy_max':4}),dict(edits={'width':2}),
                    dict(revision='stale'),dict(title=''),dict(preset='../other')]:
        try:lab.profile({**req,**invalid},True)
        except ValueError:continue
        raise AssertionError(invalid)
    assert len(list(lab.PRE.iterdir()))==2
    ab=lab.parse(dict(preset='default',against='slot_05',edits={'power':19},changes={'power':16},turns=4))
    n=lab.begin(ab)
    lab.run(n,ab,threading.Event())
    assert lab.records(n)['state']=='已完成',lab.records(n)['error']
    with lab.db() as c:
        vals=[json.loads(zlib.decompress(x[0]))['config'] for x in c.execute('SELECT detail FROM trials WHERE id=? ORDER BY idx',(n,))]
        assert [v['rules']['power'] for v in vals]==[19,16]
        assert vals[1]['caps']['spawn_cap']==39 and not vals[1]['rules']['broadcast']
    print('OK: F2 save, readback, slot numbering, stale edits, bounds, independent comparison')
