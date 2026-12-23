"""Read-only Lab trial -> self-contained Godot scenario, with full trace verification."""
import json, os, shutil, subprocess, tempfile, uuid, zlib
from pathlib import Path

def library(game):
    return {'923':game/'scenarios'/'923.stm', **{
        p.stem:p for p in sorted((Path(os.getenv('APPDATA',Path.home()))/'StarMossDemo'/'scenes').glob('*.stm'))
        if p.stem!='923'}}

def export_trial(lab,db,i,idx,point,builtin=False):
    m=json.loads(db.execute('SELECT info FROM experiments WHERE id=?',(i,)).fetchone()[0])
    row=json.loads(zlib.decompress(db.execute('SELECT detail FROM trials WHERE id=? AND idx=?',(i,idx)).fetchone()[0]))
    if not 0<=point<=row['turns']:raise ValueError('回合越界')
    title='923 · 绝境突围' if builtin else f"Lab {i}-{idx} · {row['seed']} · {point}步"
    row.update(title=title,version=m['version'],builtin=builtin,point=point,
        note=f"Lab #{i} {row['variant']} · {lab.STYLES[row['style']]} · {row['turns']} 步逐帧核验",
        source=dict(id=i,idx=idx,style=row['style'],terrain=row['terrain'],date=m['date'],commit=m.get('commit')))
    with tempfile.TemporaryDirectory(prefix='StarArchive-') as td:
        root=Path(td)
        now={}
        lab.snapshot(root,now)
        if any(now['files'].get(k)!=v for k,v in m['files'].items() if k.startswith('core/')):
            raise ValueError('原核心版本不同，请在对应版本导出')
        if m.get('fixed'):
            shutil.copyfile(library(lab.GAME)[m['fixed']],root/'fixed.stm')
            if lab.sha(root/'fixed.stm')!=m['files']['fixed']:raise ValueError('原始模板已变化')
        (root/'row.json').write_text(json.dumps(row),encoding='utf8')
        proc=subprocess.run([str(lab.ENGINE),'--headless','--path',td,'--script','res://archive_trial.gd'],
            env={**os.environ,'DOTNET_ROOT':os.environ.get('DOTNET_ROOT',str(Path.home()/'.dotnet'))},
            capture_output=True,encoding='utf8',errors='replace',timeout=60,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
        if proc.returncode or 'ERROR:' in proc.stderr or not (root/'result.stm').exists():
            raise ValueError('无法核验，未导出。'+(proc.stdout+proc.stderr)[-1100:])
        dest=library(lab.GAME)['923'] if builtin else Path(os.environ['APPDATA'])/'StarMossDemo'/'scenes'/f'Lab-{i}-{idx}-{point}-{uuid.uuid4().hex[:8]}.stm'
        dest.parent.mkdir(parents=True,exist_ok=True)
        with dest.open('xb') as f:f.write((root/'result.stm').read_bytes())
        if builtin:print(proc.stdout)
        return title
