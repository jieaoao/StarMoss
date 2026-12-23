"""StarMoss Lab. Standalone, offline, standard library only."""
import sys, argparse, collections, contextlib, hashlib, json, os, re, shutil, sqlite3
import statistics, subprocess, tempfile, threading, time, webbrowser, zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

HERE=Path(__file__).resolve().parent
GAME=HERE.parent/'game'
HOME=Path(os.getenv('STARMOSS_LAB_DIR') or Path(os.getenv('LOCALAPPDATA',Path.home()))/'StarMossLab')
PRE=Path(os.getenv('APPDATA',Path.home()))/'StarMossDemo'/'presets_062'
ENGINE=Path(os.getenv('STARMOSS_ENGINE') or 'D:/DevTools/Godot/Godot_v4.6.3-stable_mono_win64/Godot_v4.6.3-stable_mono_win64.exe')
STYLES=dict(balanced='均衡推进',rush='直奔出口',careful='谨慎避险',aggressive='主动追怪',greedy='资源优先',level='经验优先')
import optimizer, archives
from preset_fields import FIELDS, GROUPS
def dump(x):
    return json.dumps(x,ensure_ascii=False,separators=(',',':'))
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def presets():
    options={'default':'工程默认'}
    for file in sorted(PRE.glob('slot_*.cfg')):
        if not re.fullmatch(r'slot_\d+\.cfg',file.name):continue
        slot=int(file.stem[5:])
        if slot in (0,3):continue
        try:
            title=re.search('^title="(.*)"',file.read_text(encoding='utf-8-sig',errors='replace'),re.M)
        except FileNotFoundError:continue
        options[file.stem]={1:'自动暂存',2:'切换前备份'}.get(slot,f'{slot-3:02d}　'+(title[1] if title else '未命名'))
    return options

def validated_edits(changes):
    if not isinstance(changes,dict) or any(k not in FIELDS or type(v) not in (int,bool) for k,v in changes.items()):
        raise ValueError('请使用受支持的整数参数或开关。')
    return changes

def revision(source):
    if source not in presets():raise ValueError('存档已移除，请刷新列表。')
    return sha(GAME/'balance.cfg' if source=='default' else PRE/(source+'.cfg'))

def prepare_profiles(root,m,save_name='',save_seed=0):
    jobs=[]
    for key in ('A','B') if m.get('compare') else ('A',):
        b=key=='B'
        src=(m.get('against') if b else '') or m['preset']
        expected=(m.get('revisionB') if b and m.get('against') else m.get('revision'))
        if src not in presets():raise ValueError('存档不存在，请重新读取。')
        if src=='default':
            fingerprint=sha(root/'balance.cfg')
        else:
            path=root/f'input{key}.cfg'
            shutil.copyfile(PRE/(src+'.cfg'),path)
            fingerprint=sha(path)
        if b and not m.get('against') and fingerprint!=m['files']['presetA']:
            raise ValueError('复制期间存档变化，请刷新。')
        if expected and expected!=fingerprint:raise ValueError('游戏中的配置已经变化，请刷新存档后重新编辑。')
        m['files']['preset'+key]=fingerprint
        patch={} if b and m.get('against') else dict(m.get('edits',{}))
        if b:patch.update(m['changes'])
        jobs.append(dict(id=key,changes=validated_edits(patch),title=save_name or '测试副本',publish=bool(save_name),save_seed=save_seed))
    (root/'profiles.json').write_text(dump(jobs),encoding='utf8')
    proc=subprocess.run([str(ENGINE),'--headless','--quit-after','2','--path',str(root),'--script','res://profiles_lab.gd'],
        env={**os.environ,'DOTNET_ROOT':os.environ.get('DOTNET_ROOT',str(Path.home()/'.dotnet'))},capture_output=True,timeout=40,
        encoding='utf8',errors='replace',creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
    dest=root/'profiles-out.json'
    if proc.returncode or 'ERROR:' in proc.stderr or not dest.exists():raise ValueError('游戏配置读取失败。'+(proc.stdout+proc.stderr)[-600:])
    results=json.loads(dest.read_bytes())
    for job in jobs:
        key=job['id']
        result=results[key]
        if not result or result.get('error'):
            msg=(result or {}).get('error','格式异常')
            for field in sorted(FIELDS,key=len,reverse=True):
                msg=re.sub(r'\b'+field+r'\b',FIELDS[field],msg)
            raise ValueError(key+' 组 · '+msg)
        result['revision']=m['files']['preset'+key]
    if 'B' in results:
        a,b=results['A']['values'],results['B']['values']
        m['diff']={k:[a[k],b[k]] for k in FIELDS if a.get(k)!=b.get(k)}
    return results

def publish(file):
    # Exclusive publication of a fully verified native file. No existing slot is replaced.
    PRE.mkdir(parents=True,exist_ok=True)
    last=max([3]+[int(x[1]) for f in PRE.iterdir() if (x:=re.fullmatch(r'slot_(\d+)\.cfg(?:\.(?:bak|tmp))?',f.name))])
    with tempfile.NamedTemporaryFile(dir=PRE,prefix='.lab-',delete=False) as fp:
        staged=Path(fp.name)
        fp.write(file.read_bytes())
    try:
        for slot in range(last+1,last+101):
            target=PRE/f'slot_{slot:02d}.cfg'
            try:
                if os.name=='nt':os.rename(staged,target)
                else:os.link(staged,target)
                return target.stem
            except FileExistsError:continue
        raise ValueError('无法分配新编号，请刷新存档。')
    finally:staged.unlink(missing_ok=True)

def profile(request,save=False):
    src=request['preset']
    name=request.get('title','').strip() if save else ''
    locked=request.get('saveSeed',0) if save else 0
    if save and (not 1<=len(name)<=16 or not name.isprintable() or not request.get('revision')):
        raise ValueError('请输入 1～16 个可显示字符并先读入配置。')
    if type(locked)!=int or not 0<=locked<=2147483646:raise ValueError('无效的地图种子。')
    m=dict(preset=src,revision=request.get('revision'),edits=validated_edits(request.get('edits',{})))
    with tempfile.TemporaryDirectory(prefix='StarPreset-') as td:
        root=Path(td)
        snapshot(root,m)
        data=prepare_profiles(root,m,name,locked)['A']
        if save:
            if revision(src)!=data['revision']:raise ValueError('游戏中的配置已变化，请重新读取。')
            key=publish(root/'readyA.cfg')
            data.update(preset=key,revision=revision(key),presets=presets())
        return data


@contextlib.contextmanager
def db():
    HOME.mkdir(exist_ok=True,parents=True)
    with contextlib.closing(sqlite3.connect(HOME/'experiments.sqlite',timeout=20)) as c:
        with c:
            c.execute('CREATE TABLE IF NOT EXISTS experiments(id INTEGER PRIMARY KEY,info TEXT,state TEXT,error TEXT)')
            c.execute('CREATE TABLE IF NOT EXISTS trials(id INTEGER,idx INTEGER,stats TEXT,detail BLOB,PRIMARY KEY(id,idx))')
            yield c
def parse(x):
    source=x.get('preset','default')
    if source not in presets(): raise ValueError('找不到预设')
    styles=x.get('styles',['balanced'])
    if not isinstance(styles,list) or not styles or len(styles)!=len(set(styles)) or any(s not in STYLES for s in styles): raise ValueError('请选打法')
    steps=int(x.get('turns',145))
    if not 1<=steps<=1000: raise ValueError('步数需在 1 到 1000')
    fixed=x.get("fixed","")
    if fixed:
        if fixed not in archives.library(GAME):raise ValueError("固定模板不存在，请刷新")
        x=dict(x,seeds="923")  # Single job, replaced with the template seed below.
    seeds=[]
    for term in re.split(r'[,，\s]+',str(x.get('seeds','923')).strip()):
        a,_,b=term.partition('-')
        if not a.isdecimal() or (_ and not b.isdecimal()) or not 1<=int(a)<=int(b or a)<=2147483646 or int(b or a)-int(a)>999:
            raise ValueError('种子示例 917-924,930')
        seeds.extend(range(int(a),int(b or a)+1))
    seeds=list(dict.fromkeys(seeds))
    edits=validated_edits(x.get('edits',{}))
    changes=validated_edits(x.get('changes',{}))
    against=x.get('against','')
    if against and against not in presets():raise ValueError('找不到 B 组存档。')
    compare=bool(against or changes)
    total=len(styles)*len(seeds)*(1+compare)
    if not 1<=total<=1000: raise ValueError('每批最多 1000 局，含对照')
    return dict(fixed=fixed,preset=source,source=presets()[source],edits=edits,against=against,compare=compare,
                sourceB=presets()[against] if against else '沿用 A',revision=x.get('revision'),revisionB=x.get('revisionB'),styles=styles,seeds=seeds,turns=steps,changes=changes,total=total,name=str(x.get('name','')).strip()[:50],date=time.strftime('%Y-%m-%d %H:%M:%S'))
def check(row,j):
    t=row['trace']
    if any(row[k]!=j[k] for k in ('seed','style','variant')) or not len(t)==row['turns']==len(row['route']) or sum(f['loss'] for f in t)!=row['damage'] or row['hp']!=t[-1]['end_hp']:
        raise ValueError('回放与结算不一致')
    if any(row['config']['rules'].get(k,row['config']['world'].get(k))!=v for k,v in j['changes'].items() if k not in ('spawn_cap','wild_cap')):
        raise ValueError('参数未实际生效')
    bins=[]
    for i in range(0,len(t),10):
        g=t[i:i+10]
        bins.append([len(g),sum(f['loss'] for f in g),sum(f['near']>0 for f in g),sum(f['safe']<=1 and f['near']>=2 for f in g),sum(f['end_hp'] for f in g)])
    phases=row['ai']['phases']
    assert sum(p['turns'] for p in phases.values())==len(t)
    board=row['board']
    stats={k:row[k] for k in 'seed actual_seed terrain style variant status turns level kills hp damage first_hunt hunts start_distance initial_foes gold'.split()}
    peak,pos=max((sum(v['loss'] for v in t[i:i+10]),-i) for i in range(max(1,len(t)-9)))
    flags=[]
    if row['status']=='death':flags.append('死亡')
    if row['status']=='limit':flags.append('步数到顶')
    if peak>=40:flags.append('集中受伤')
    if '.....' in row['route']:flags.append('连续等待')
    if any(f['vacant']==0 and f['near']>=2 for f in t):flags.append('无空邻格')
    return dict(stats,hunt_phases=row.get("hunt_phases",[]),phases=phases,bins=bins,peak=peak,peakStep=1-pos,flags=flags,w=board['w'],h=board['h'],cuts=len(board['cuts']),first=board['first_near'],end=t[-1]['end_pos'],idx=j['idx'])
def records(i):
    with db() as c:
        meta=c.execute('SELECT info,state,error FROM experiments WHERE id=?',(i,)).fetchone()
        if not meta: raise ValueError('实验不存在')
        rows=[json.loads(r[0]) for r in c.execute('SELECT stats FROM trials WHERE id=? ORDER BY idx',(i,))]
    return dict(info=json.loads(meta[0]),state=meta[1],error=meta[2],rows=rows)
def report(i):
    rec=records(i)
    m=rec['info']
    lines=[f"#{i} {m['date']} {m['version']} {m['source']} 首区 {len(rec['rows'])}/{m['total']} {rec['state']} {rec['error']}"]
    if m.get("fixed"):lines.append("固定模板 "+m["fixed"]+" · 地形、初始分布和资源固定，密度仅影响刷新上限")
    if m.get('edits'):lines.append('A 调整 '+dump(m['edits']))
    if m.get('against') or m['changes']:lines.append('B '+m.get('sourceB','沿用 A')+' '+dump(m['changes']))
    if m.get('against') and m.get('diff'):
        lines.append('A → B '+dump(m['diff']))
    if 'opt' in m:
        lines.extend(optimizer.summary(m,STYLES))
        rec['rows']=[r for r in rec['rows'] if r['stage']=='hold']
    for style in m['styles']:
        groups=[]
        for v in 'AB':
            g=[x for x in rec['rows'] if x['style']==style and x['variant']==v]
            if not g: continue
            groups.append(g)
            first=[x['first_hunt'] for x in g if x['first_hunt']>=0]
            lines.append(f"{v} {STYLES[style]} {g[0]['w']}×{g[0]['h']} {len(g)}局 抵达/死亡/截尾 "+'/'.join(str(sum(x['status']==k for x in g)) for k in ['exit','death','limit'])+f" 进入狂猎{len(first)} 完整{sum(x['hunts']>0 for x in g)} 首猎中位{statistics.median(first) if first else '—'}")
            for key,label in [('normal','常态'),('active','狂猎')]:
                total=collections.Counter()
                for x in g:
                    total.update({k:v for k,v in x['phases'].get(key,{}).items() if isinstance(v,int)})
                n=total['turns']
                if n:lines.append(f"{label} {n}步 每10步承伤{10*total['damage']/n:.2f} 围堵{total['pressure']/n:.1%}")
            for phase,label in zip(('gather','pack','rage','rest','cool'),('搜捕','围猎','暴走','疲劳','冷却')):
                stages=[m for x in g for m in x.get('hunt_phases',[]) if m['phase']==phase]
                if not stages: continue
                totals=collections.Counter()
                for m in stages:
                    totals.update({k:v for k,v in m.items() if isinstance(v,int)})
                n=totals['turns']
                directions=list(map(sum,zip(*(m['directions'] for m in stages))))
                if n: lines.append(f"{label} {len(stages)}次 进入人数合计{totals['entrants']} {n}步 承伤{totals['damage']} 每10步{10*totals['damage']/n:.2f} 击杀{totals['kills']} 三面包围{totals['boxed']} 死亡{totals['deaths']} 可走0至4方向{directions}")
            worst=max(g,key=lambda x:x['peak'])
            lines.append(f"最重10步 {worst['peak']} 伤害，种子{worst['seed']} 第{worst['peakStep']}步起；死亡种子(前8) "+str([x['seed'] for x in g if x['status']=='death'][:8]))
        if len(groups)==2:
            matches=[(x,y) for x,y in zip(*groups) if all(x[k]==y[k] for k in ['seed','terrain','actual_seed'])]
            lines.append(f"同图配对 {len(matches)}/{len(groups[0])}"+(f" 平均承伤差 B-A {statistics.mean(y['damage']-x['damage'] for x,y in matches):+.2f}" if matches else '，仅比较分组'))
    return '\n'.join(lines)
def snapshot(root,m):
    (root/'core').mkdir()
    files={}
    for source in [GAME/n for n in ['project.godot','balance.cfg','ruins.txt','ruins.walls.txt','scenes.gd']]+sorted((GAME/'core').glob('*.gd'))+sorted(HERE.glob('*.gd')):
        name=source.name if source.parent==HERE else source.relative_to(GAME).as_posix()
        files[name]=sha(source)
        shutil.copyfile(source,root/name)
        if sha(root/name)!=files[name]: raise ValueError('复制时文件变化')
    text=(root/'project.godot').read_text(encoding='utf8')
    m['version']=re.search('config/version="([^"]+)"',text)[1]
    (root/'project.godot').write_text('config_version=5\n[application]\nconfig/name="StarMossLab"\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="StarMossLab/engine"\n',encoding='utf8')
    m['files']=files
    m['engine']=str(ENGINE)
    m['lab']=sha(HERE/'lab.py')
    try:m['commit']=subprocess.check_output(['git','rev-parse','--short','HEAD'],cwd=HERE,text=True,stderr=subprocess.DEVNULL).strip()
    except (OSError,subprocess.SubprocessError):m['commit']='—'
def begin(m):
    m['version']='—'
    m['pid']=os.getpid()
    with db() as c:
        return c.execute("INSERT INTO experiments(info,state,error) VALUES(?,'运行中','')",(dump(m),)).lastrowid
def plan(x):
    if x.get("fixed"):raise ValueError("固定模板仅用于常规实验")
    # Only the A source and its unsaved edits are used in the search.
    m=parse(x)
    hold=parse(dict(seeds=x.get('hold','941-945')))['seeds']
    cfg=profile(dict(preset=m['preset'],revision=m['revision'],edits=m['edits']))
    return optimizer.plan(m,x,cfg,hold)

def execute(i,m,stop,root,env):
    def commit():
        with db() as c:c.execute('UPDATE experiments SET info=? WHERE id=?',(dump(m),i))
    def batches(jobs):
        for at in range(0,len(jobs),4):
            if stop.is_set():raise InterruptedError('已请求停止')
            batch=jobs[at:at+4]
            path=root/'jobs.json'
            path.write_text(dump(batch),encoding='utf8')
            proc=subprocess.run([str(ENGINE),'--headless','--quit-after','2','--path',str(root),'--script','res://trial.gd','--',str(path)],env=env,timeout=300,capture_output=True,encoding='utf8',errors='replace',creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
            log=proc.stdout+proc.stderr
            if proc.returncode or 'ERROR:' in log:
                raise RuntimeError(f"种子 {batch[0]['seed']} 起，请检查参数范围、预设及版本。"+log[-1400:])
            for j in batch:
                file=root/f"trial{j['idx']}.json"
                row=json.loads(file.read_bytes())
                if m.get("fixed"):
                    j["seed"]=row["seed"]
                    j["changes"]={k:v for k,v in j["changes"].items() if k not in row["config"]["world"]}
                    m["seeds"]=[row["seed"]]
                    commit()
                stats=check(row,j)
                if 'stage' in j:
                    stats.update(stage=j['stage'],candidate=j['candidate'],params=j['patch'])
                blob=zlib.compress(file.read_bytes(),3)
                with db() as c:c.execute('INSERT INTO trials VALUES(?,?,?,?)',(i,j['idx'],dump(stats),blob))
                file.unlink()
                yield stats
    commit()
    if 'opt' in m:
        cached={r['idx']:r for r in records(i)['rows']}
        def run_set(offset,seeds,number,stage,patch):
            jobs=[]
            done=[]
            if stop.is_set():raise InterruptedError()
            for seed in seeds:
                for style in m['styles']:
                    idx=offset+len(done)+len(jobs)
                    if idx in cached:
                        r=cached[idx]
                        if (r['seed'],r['style'],r['candidate'],r['stage'],r['params'])!=(seed,style,number,stage,patch):
                            raise ValueError('旧进度与当前方案不一致，请新建实验。')
                        done.append(r)
                    else:
                        jobs.append(dict(seed=seed,style=style,mode='full',turns=m['turns'],idx=idx,variant='B' if number else 'A',
                                         candidate=number,stage=stage,patch=patch,changes={**m['edits'],**patch},generated=True,stop_top=True))
            return sorted(done+list(batches(jobs)),key=lambda r:r['idx'])
        optimizer.search(m,run_set,commit)
    else:
        jobs=[]
        for seed in m['seeds']:
            for style in m['styles']:
                for v in ('AB' if m['compare'] else 'A'):
                    jobs.append(dict(seed=seed,style=style,mode='full',turns=m['turns'],idx=len(jobs),variant=v,changes=({**({} if m['against'] else m['edits']),**m['changes']} if v=='B' else m['edits']),generated=True,stop_top=True))
        for _ in batches(jobs):pass

def resume(i):
    rec=records(i)
    m=rec['info']
    if 'opt' not in m or rec['state'] not in ('已暂停','失败'):
        raise ValueError('这项实验不能续算。')
    with db() as c:
        changed=c.execute("UPDATE experiments SET state='运行中',error='' WHERE id=? AND state=?",(i,rec['state']))
        if changed.rowcount!=1:raise ValueError('实验状态已改变。')
    return m

def run(i,m,stop):
    state,error='已完成',''
    try:
        if not ENGINE.is_file():raise ValueError('未找到 Godot，设置 STARMOSS_ENGINE')
        with tempfile.TemporaryDirectory(prefix='StarLab-') as td:
            root=Path(td)
            old=m.get('files')
            snapshot(root,m)
            if m.get("fixed"):
                shutil.copyfile(archives.library(GAME)[m["fixed"]],root/"fixed.stm")
                m["files"]["fixed"]=sha(root/"fixed.stm")
            cfg=prepare_profiles(root,m)
            if 'opt' in m:
                m['files']['optimizer']=sha(HERE/'optimizer.py')
                m['files']['runner']=m['lab']
                if old and old!=m['files']:
                    raise ValueError('游戏、实验室或配置已变，不能混用旧进度，请新建寻优。')
                if any(cfg['A']['values'][k]!=v for k,v in m['opt']['base'].items()):
                    raise ValueError('基准参数已变，请重新读取 A 组。')
            env=os.environ.copy()
            env.setdefault('DOTNET_ROOT',str(Path.home()/'.dotnet'))
            execute(i,m,stop,root,env)
    except (InterruptedError,KeyboardInterrupt):
        state='已暂停' if 'opt' in m else '已停止'
    except Exception as exc:
        state,error='失败',str(exc)[:1800]
    finally:
        with db() as c:c.execute('UPDATE experiments SET state=?,error=? WHERE id=?',(state,error,i))
        (HOME/f'report-{i}.txt').write_text(report(i),encoding='utf8')


def inspect_trial(i,seed,style,variant):
    rec=records(i)
    if 'opt' in rec['info']:
        rec['rows']=[r for r in rec['rows'] if r['stage']=='hold']
    stat=next((r for r in rec['rows'] if (r['seed'],r['style'],r['variant'])==(seed,style,variant)),None)
    if not stat:raise ValueError('实验中没有这组种子、打法和参数')
    with db() as c:
        r=json.loads(zlib.decompress(c.execute('SELECT detail FROM trials WHERE id=? AND idx=?',(i,stat['idx'])).fetchone()[0]))
    start=stat['peakStep']
    print(f"#{i} {seed} {style} {variant} {stat['status']} {stat['turns']}步 承伤{stat['damage']} 最重段从{start}开始")
    print("步 阶段 位置 动作 生命 承伤 近敌 原路/空格/避警")
    for j,f in enumerate(r['trace'],1):
        if start<=j<start+10:
            print(j,f["phase"],(f["x"],f["y"]),r['route'][j-1],f["end_hp"],f["loss"],f["near"],f"{f['degree']}/{f['vacant']}/{f['safe']}")

def history():
    with db() as c:
        return [dict(id=i,state=state,n=n,search=json.loads(info).get('opt',{}).get('phase'),**{k:v for k,v in json.loads(info).items() if k in ('name','source','date','version','total')}) for i,info,state,n in c.execute('SELECT id,info,state,(SELECT COUNT(*) FROM trials t WHERE t.id=e.id) FROM experiments e ORDER BY id DESC')]
class Handler(BaseHTTPRequestHandler):
    def log_message(self,*args):pass
    def reply(self,data,kind='application/json',code=200):
        if not isinstance(data,bytes):data=dump(data).encode()
        self.send_response(code)
        self.send_header('Content-Type',kind+'; charset=utf-8')
        self.send_header('Content-Length',str(len(data)))
        self.send_header('Cache-Control','no-store')
        self.send_header('X-Frame-Options','DENY')
        self.end_headers()
        self.wfile.write(data)
    def do_GET(self):
        path=urlsplit(self.path).path
        if self.headers.get('Host')!=self.server.host:return self.send_error(403)
        try:
            if path=='/optimize.js':return self.reply((HERE/'optimize.js').read_bytes(),'text/javascript')
            if path=='/editor.js':return self.reply((HERE/'editor.js').read_bytes(),'text/javascript')
            if path in ('/','/app.js','/style.css'):
                file,kind={'/':('index.html','text/html'),'/app.js':('app.js','text/javascript'),'/style.css':('style.css','text/css')}[path]
                return self.reply((HERE/file).read_bytes(),kind)
            if path=='/index':return self.reply(dict(templates=list(archives.library(GAME)),optimizer=optimizer.settings(),history=history(),styles=STYLES,fields=FIELDS,groups=GROUPS,presets=presets(),running=self.server.current if self.server.worker and self.server.worker.is_alive() else None))
            if re.fullmatch(r'/data/\d+',path):return self.reply(records(int(path[6:])))
            if re.fullmatch(r'/report/\d+',path):return self.reply(report(int(path[8:])).encode(),'text/plain')
            if re.fullmatch(r'/trial/\d+/\d+',path):
                with db() as c:
                    row=c.execute('SELECT detail FROM trials WHERE id=? AND idx=?',path.split('/')[2:]).fetchone()
                if row:return self.reply(zlib.decompress(row[0]))
            self.send_error(404)
        except (BrokenPipeError,ConnectionResetError):pass
        except Exception as e:self.reply(str(e),code=400)
    def do_POST(self):
        srv=self.server
        if self.headers.get('Host')!=srv.host or self.headers.get('Origin')!='http://'+srv.host or self.headers.get('Content-Type')!='application/json':
            return self.send_error(403)
        try:
            n=int(self.headers.get('Content-Length',0))
            if not 0<n<=16000:raise ValueError('请求长度无效')
            request=json.loads(self.rfile.read(n))
            with srv.lock:
                if self.path in ('/profile','/save'):
                    return self.reply(profile(request,self.path=='/save'))
                if self.path=='/archive':
                    with db() as c:
                        title=archives.export_trial(sys.modules[__name__],c,int(request['id']),int(request['idx']),int(request['point']))
                    return self.reply(title)
                if self.path=='/close':
                    if srv.worker and srv.worker.is_alive():raise ValueError('请先停止测试，等当前批次结束后再关闭。')
                    self.reply(True)
                    threading.Thread(target=srv.shutdown,daemon=True).start()
                    return
                if self.path=='/stop':
                    srv.stop.set()
                    return self.reply(True)
                if self.path not in ('/start','/optimize','/resume'):return self.send_error(404)
                if srv.worker and srv.worker.is_alive():raise ValueError('已有实验正在运行')
                if self.path=='/resume':
                    number=int(request['id'])
                    m=resume(number)
                    srv.current=number
                else:
                    m=plan(request) if self.path=='/optimize' else parse(request)
                    srv.current=begin(m)
                srv.stop.clear()
                srv.worker=threading.Thread(target=run,args=(srv.current,m,srv.stop))
                srv.worker.start()
                self.reply(srv.current)
        except Exception as e:self.reply(str(e),code=400)
def serve(port,open_tab):
    with ThreadingHTTPServer(('127.0.0.1',port),Handler) as srv:
        srv.host='127.0.0.1:'+str(srv.server_port)
        srv.current=srv.worker=None
        srv.lock=threading.Lock()
        srv.stop=threading.Event()
        url='http://'+srv.host+'/'
        print('StarMoss Lab  |  '+url+'\nCtrl+C to close',flush=True)
        if open_tab:webbrowser.open(url)
        try:srv.serve_forever()
        except KeyboardInterrupt:srv.stop.set()
if __name__=='__main__':
    if not sys.stdout.isatty(): sys.stdout.reconfigure(encoding='utf-8')
    parser=argparse.ArgumentParser()
    parser.add_argument('mode',choices=['serve','run','report','list','inspect','optimize','resume'],nargs='?',default='serve')
    parser.add_argument('--variant',choices=['A','B'],default='A')
    parser.add_argument('--hold',default='941-945')
    parser.add_argument('--plan',type=Path)
    parser.add_argument('--id',type=int)
    parser.add_argument('--port',type=int,default=0)
    parser.add_argument('--no-browser',action='store_true')
    parser.add_argument('--preset',default='default')
    parser.add_argument('--fixed',default='')
    parser.add_argument('--seeds')
    parser.add_argument('--turns',type=int,default=145)
    parser.add_argument('--styles',nargs='+',default=['balanced'])
    parser.add_argument('--name',default='')
    parser.add_argument('--against',default='')
    parser.add_argument('--compare',nargs='*',default=[])
    args=parser.parse_args()
    if args.seeds is None:args.seeds='917-921' if args.mode=='optimize' else '923'
    if args.mode=='serve':serve(args.port,not args.no_browser)
    elif args.mode=='list':print(dump(history()))
    elif args.mode in ('report','inspect'):
        try:
            experiment=args.id or history()[0]['id']
            if args.mode=='report':print(report(experiment))
            else:inspect_trial(experiment,int(args.seeds),args.styles[0],args.variant)
        except (ValueError,IndexError) as exc:parser.error(str(exc) if args.id else '请核对实验编号和种子')
    else:
        try:
            if args.mode=='resume':
                if args.id is None:parser.error('请提供 --id')
                i=args.id
                m=resume(i)
            else:
                data=dict(vars(args),changes={k:int(v) for k,v in (x.split('=',1) for x in args.compare)})
                if args.plan:data.update(json.loads(args.plan.read_text(encoding='utf-8-sig')))
                m=plan(data) if args.mode=='optimize' else parse(data)
                i=begin(m)
        except (ValueError,KeyError,TypeError,OSError) as e:parser.error(str(e))
        run(i,m,threading.Event())
        print(report(i))
        if records(i)['state']!='已完成':raise SystemExit(1)
