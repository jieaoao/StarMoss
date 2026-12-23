const $=id=>document.getElementById(id), sum=(r,fn)=>r.reduce((a,x)=>a+fn(x),0)
const opt=(e,v,l)=>e.add(new Option(l,v)), pct=(x,n)=>n?(100*x/n).toFixed(1)+'%':'—'
const phases={normal:'常态',prep:'预备',active:'狂猎',rest:'恢复',cool:'冷却'}
const blocks={clear:'至少两方向',occupied:'怪物占位',terrain:'地形限制',warn_block:'预警封路'}
const action={U:'上移',R:'右移',D:'下移',L:'左移',u:'向上攻击',r:'向右攻击',d:'向下攻击',l:'向左攻击','.':'等待'}
let info,rec,other,id,variant='A',group=[],trial,timer,selected,plot=[],tick=0,request=0
const labels={exit:'抵达',death:'死亡',limit:'步数上限',goal:'目标'}
const error=x=>{$('error').hidden=!x;$('error').textContent=x||''}
window.onunhandledrejection=e=>error(e.reason.message)
async function api(path,data){
 const r=await fetch('/'+path,data?{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)}:{})
 const v=await r.json();if(!r.ok)throw Error(v);return v
}
$('form').onsubmit=async e=>{
 e.preventDefault();error('')
 $('go').disabled=true
 try{
 const num=await api('start',{name:$('name').value,...editor.payload(),fixed:$('fixed').value,seeds:$('seeds').value,turns:+$('turns').value,styles:[...document.querySelectorAll('#styles input:checked')].map(x=>x.value)})
 await init(num)
 }finally{$('go').disabled=!!info.running}
}
$('stop').onclick=async()=>{await api('stop',{});$('stop').disabled=true;$('stop').textContent='正在结束当前批次…'}
async function init(target){
 clearTimeout(tick)
 info=await api('index')
 if(!$('styles').children.length){
 for(const key of info.templates)opt($('fixed'),key,key==='923'?'923 · 绝境突围':key)
 $('fixed').onchange=()=>{$('seeds').disabled=$('optButton').disabled=!!$('fixed').value}
 await editor.setup();tuning.setup()
 for(let [k,v] of Object.entries(info.styles)){
 const l=document.createElement('label'),c=document.createElement('input');c.type='checkbox';c.checked=k==='balanced';c.value=k;l.append(c,v);$('styles').append(l)
 }}
 $('hist').replaceChildren()
 for(let x of info.history)opt($('hist'),x.id,'#'+x.id+' '+(x.name||x.date)+' · '+x.state)
 $('go').disabled=!!info.running;$('optButton').disabled=!!info.running||!!$('fixed').value;$('stop').hidden=!info.running
 if(!info.running){$('stop').disabled=false;$('stop').textContent='跑完当前批次后停止'}
 const job=info.history.find(x=>x.id===info.running)
 if(job&&!job.search){$('stop').textContent='跑完当前批次后停止';$('stop').disabled=false}
 if(job?.search){$('stop').textContent='暂停寻优 · 保留进度';$('stop').disabled=false}
 $('progress').textContent=job?'#'+job.id+' '+(job.search||'')+'　已记录 '+job.n+' / '+job.total+' 局':''
 if(info.history.length)await load(target||info.running||info.history[0].id)
 if(info.running)tick=setTimeout(poll,1500)
}
async function poll(){
 const res=await api('index')
 if(!res.running)return init(id)
 const j=res.history.find(x=>x.id===res.running)
 $('progress').textContent='#'+j.id+' '+(j.search||'')+'　已记录 '+j.n+' / '+j.total+' 局'
 if(id===j.id&&j.search&&j.search!==rec?.info?.opt?.phase)await load(id)
 tick=setTimeout(poll,1500)
}
$('hist').onchange=()=>load(+$('hist').value)
async function load(num){
 stop();request++;id=num;const data=await api('data/'+id);if(id!==num)return
 rec=tuning.show(data);other=null;variant='A';$('hist').value=id
 const m=rec.info;error(rec.error)
 $('meta').textContent='#'+id+'  /  v'+m.version+'  /  '+m.date
 $('title').textContent=m.name||m.source+' · '+rec.state
 $('result').hidden=!rec.rows.length;$('empty').hidden=!!rec.rows.length;$('empty').textContent=rec.state+'　'+data.rows.length+' / '+m.total+' 局'
 $('report').hidden=false;$('report').href='/report/'+id
 $('style').replaceChildren();for(let k of m.styles)opt($('style'),k,info.styles[k])
 opt($('style'),'all','合并打法')
 $('other').replaceChildren();opt($('other'),'','对比历史实验…')
 for(let x of info.history)if(x.id!==id&&x.n&&!x.search)opt($('other'),x.id,'#'+x.id+' '+(x.name||x.date)+' · A 组')
 $('params').textContent=m.source+'　·　'+rec.state+' '+data.rows.length+'/'+m.total+' 局　·　上限 '+m.turns+' 步　'+editor.describe(m)
 $('filter').value='';if(rec.rows.length)render()
}
$('other').onchange=async()=>{let j=$('other').value;let x=j?await api('data/'+j):null;if(j===$('other').value){other=x;render()}}
$('style').onchange=()=>{render();tuning.sync($('style').value)};$('metric').onchange=chart;$('filter').onchange=list
function phase(rows,k){
 let n=0,d=0,p=0
 for(let r of rows){let f=r.phases[k];if(f){n+=f.turns;d+=f.damage;p+=f.pressure}}
 return [n?(d*10/n).toFixed(2):'—',pct(p,n),n]
}
function render(){
 const match=x=>$('style').value==='all'||x.style===$('style').value
 const vs=[...new Set(rec.rows.map(x=>x.variant))]
 $('variants').replaceChildren()
 for(let v of vs){const b=document.createElement('button');b.textContent=v==='A'?'A　基准':'B　对照';b.className=v===variant?'on':'';b.onclick=()=>{variant=v;render()};$('variants').append(b)}
 group=rec.rows.filter(x=>match(x)&&x.variant===variant)
 const n=group.length, arr=group.filter(x=>x.first_hunt>=0).map(x=>x.first_hunt).sort((a,b)=>a-b)
 const med=arr.length?(arr[Math.floor(arr.length/2)]+arr[Math.floor((arr.length-1)/2)])/2:'—'
 const a=phase(group,'normal'),h=phase(group,'active')
 const count=k=>group.filter(x=>x.status===k).length
 $('stats').innerHTML=[['首区抵达率',pct(count('exit'),n),count('exit')+'/'+n+' 局 · 死亡 '+count('death')],['首猎中位步数',med,arr.length+' 局进入 · '+group.filter(x=>x.hunts).length+' 局完成'],['常态每 10 步承伤',a[0],a[2]+' 步 · 围堵 '+a[1]],['狂猎每 10 步承伤',h[0],h[2]+' 步 · 围堵 '+h[1]]].map(([l,v,s])=>'<div>'+l+'<strong>'+v+'</strong><small>'+s+'</small></div>').join('')
 const alt=variant==='A'?'B':'A', ref=(other||rec).rows.filter(x=>match(x)&&x.variant===(other?'A':alt))
 plot=[[variant+' 组',group,'#0c836b']]
 if(ref.length)plot.push([other?'历史 #'+$('other').value+' A':alt+' 组',ref,'#c46b32'])
 const pairs=group.map(x=>[x,ref.find(y=>y.style===x.style&&x.seed===y.seed&&x.actual_seed===y.actual_seed&&x.terrain===y.terrain)]).filter(p=>p[1])
 const same=other?other.info.turns===rec.info.turns&&other.info.files['trial.gd']===rec.info.files['trial.gd']:true
 $('comparison').hidden=!other&&vs.length<2
 $('comparison').textContent=!ref.length?'没有相同打法的参照局':!same?'步数上限或策略版本不同，仅展示趋势。':'同图同打法 '+pairs.length+' / '+n+' 对　'+(pairs.length?'所选组相对参照组 · 平均承伤 '+signed(sum(pairs,([x,y])=>x.damage-y.damage)/pairs.length)+'　抵达率 '+signed(sum(pairs,([x,y])=>Number(x.status==="exit")-Number(y.status==="exit"))*100/pairs.length)+' 个百分点':'地图或种子不同，仅展示分组趋势')
 chart();list()
}
const signed=x=>(x>0?'+':'')+x.toFixed(1)
function ctx(c){
 const w=c.clientWidth,h=c.clientHeight,k=window.devicePixelRatio||1
 c.width=w*k;c.height=h*k;const g=c.getContext('2d');g.scale(k,k);return [g,w,h]
}
function keys(el,items){el.innerHTML=items.map(([c,v])=>'<span style="--dot:'+c+'">'+v+'</span>').join('')}
function chart(){
 if(!plot.length||$('result').hidden)return
 const c=$('chart'),[g,w,h]=ctx(c),m=+$('metric').value
 let len=1,max=1
 keys($('legend'),plot.map(([label,r,color])=>[color,label+' · '+r.length+' 局']))
 for(const o of plot){
 let bins=[]
 for(let r of o[1])r.bins.forEach((b,i)=>{let a=bins[i]??=[0,0];a[0]+=b[0];a[1]+=b[m]})
 for(let a of bins){a[1]=a[1]/a[0]*[0,10,100,100,1][m];max=Math.max(max,a[1])}
 o[3]=bins;len=Math.max(len,bins.length)
 }
 max=Math.ceil(max/4)*4
 const X=i=>40+(w-62)*i/Math.max(1,len-1),Y=y=>h-28-y/max*(h-43)
 g.font='12px system-ui';g.fillStyle='#57706c';g.textAlign='right'
 for(let j=0;j<=4;j++){let y=Y(max*j/4);g.fillText(max*j/4,32,y+4);g.fillStyle='#e5ebe7';g.fillRect(40,y,w-55,1);g.fillStyle='#57706c'}
 g.textAlign='center'
 for(let i=0;i<len;i+=Math.max(1,Math.ceil(len*46/w)))g.fillText((i+1)*10,X(i),h-6)
 for(let [,r,color,bins] of plot){
 g.strokeStyle=g.fillStyle=color;g.lineWidth=2.5;g.beginPath()
 bins.forEach((a,i)=>g.lineTo(X(i),Y(a[1])));g.stroke()
 bins.forEach((a,i)=>{g.beginPath();g.arc(X(i),Y(a[1]),3,0,7);g.fill()})
 }
 $('tip').textContent='横轴为每 10 步区间末步，结束后不再计入。指向曲线查看样本量。'
 c.onpointermove=e=>{const i=Math.max(0,Math.min(len-1,Math.round((e.offsetX-40)/(w-62)*(len-1))))
 $('tip').textContent=(10*i+1)+'–'+(10*i+10)+' 步　'+plot.map(([name,,,b])=>name+' '+(b[i]?b[i][1].toFixed(2)+'（'+b[i][0]+' 次行动）':'—')).join('　')}
}
function list(){
 stop();request++;trial=null;$('replay').hidden=true
 const rows=group.filter(x=>!$('filter').value||x.flags.includes($('filter').value))
 $('runs').innerHTML=rows.map(x=>'<tr data-i="'+x.idx+'"><td><button>'+x.seed+'</button></td><td>'+info.styles[x.style]+'</td><td>'+labels[x.status]+'</td><td>'+x.turns+'</td><td>'+(x.first_hunt<0?'—':x.first_hunt)+'</td><td>'+x.damage+'</td><td>'+x.kills+'</td><td>'+x.peak+'</td><td class="warn">'+x.flags.join(' · ')+'</td></tr>').join('')||'<tr><td colspan="9">无匹配对局</td></tr>'
 for(let tr of $('runs').rows)if(tr.dataset.i)tr.onclick=()=>pick(+tr.dataset.i,true)
 if(rows.length)pick(rows.reduce((a,b)=>a.peak>=b.peak?a:b).idx)
}
$('archive').onclick=async()=>{
 stop()
 $('archive').disabled=true
 try{
 const name=await api('archive',{id,idx:selected.idx,point:+$('seek').value})
 $('archived').textContent='已导出 '+name+'，请打开 F2 → 测试场景'
 }finally{$('archive').disabled=false}
}
async function pick(idx,jump){
 $('archived').textContent=''
 stop();const current=++request
 const data=await api('trial/'+id+'/'+idx)
 if(current!==request)return
 trial=data;selected=group.find(x=>x.idx===idx)
 for(let tr of $('runs').rows)tr.classList.toggle('sel',+tr.dataset.i===idx)
 $('replay').hidden=false
 $('rtitle').textContent='种子 '+trial.seed+'　·　'+info.styles[trial.style]+'　'+variant
 $('seek').max=trial.turns;$('seek').value=selected.peakStep
 $('config').textContent=JSON.stringify({实际种子:trial.actual_seed,版本:rec.info.commit,参数对比:rec.info.diff,阶段统计:trial.ai,参数:trial.config},null,2)
 draw()
 if(jump)$('replay').scrollIntoView({behavior:'smooth',block:'nearest'})
}
function stop(){clearInterval(timer);timer=null;$('play').textContent='播放'}
function move(n){$('seek').value=n;draw()}
$('seek').oninput=()=>{stop();draw()}
$('layer').onchange=draw
$('prev').onclick=()=>{stop();move(+$('seek').value-1)}
$('next').onclick=()=>{stop();move(+$('seek').value+1)}
$('peak').onclick=()=>{stop();move(selected.peakStep)}
$('play').onclick=()=>{
 if(timer)return stop()
 if(+$('seek').value===trial.turns)move(1)
 $('play').textContent='暂停'
 timer=setInterval(()=>{const n=+$('seek').value;if(n>=trial.turns)stop();else move(n+1)},340)
}
function draw(){
 if(!trial||$('replay').hidden||$('result').hidden)return
 const n=+$('seek').value,t=trial,f=t.trace[n-1],layer=$('layer').value,b=t.board
 $('step').textContent='第 '+n+' / '+t.turns+' 步'
 $('phase').textContent=phases[f.phase]
 $('action').textContent=action[t.route[n-1]]+'　生命 '+f.hp+' → '+f.end_hp+(f.loss?'　−'+f.loss:'')
 $('details').innerHTML=[['坐标','('+f.x+', '+f.y+') → ('+f.end_pos.join(', ')+')'],['行动前能量',f.energy],['近敌 / 全图活跃 / 预警',f.near+' / '+f.active+' / '+f.warnings],['可走 → 空格 → 避开预警',f.degree+' → '+f.vacant+' → '+f.safe],['退路判断',blocks[f.block]]].map(([l,v])=>'<div class="row">'+l+'<b>'+v+'</b></div>').join('')
 const deaths=group.filter(r=>r.terrain===t.terrain&&r.actual_seed===t.actual_seed&&r.status==='death')
 $('mapstats').textContent=b.w+'×'+b.h+'　最短 '+b.shortest+' 步　必经格 '+b.cuts.length+'　死端 '+b.report.dead+'　独立环 '+b.report.cycles+'　初始怪 '+t.initial_foes+'　'+(layer==='death'?'同组同图死亡 '+deaths.length+' 局':'本局峰值近场怪 '+b.peak_near+' 只（含隔墙）')
 const [g,W,H]=ctx($('board')),zoom=layer==='zoom',size=Math.min((W-16)/(zoom?13:b.w),(H-16)/(zoom?13:b.h))
 const cx=zoom?Math.max(6.5,Math.min(b.w-6.5,f.x+.5)):b.w/2,cy=zoom?Math.max(6.5,Math.min(b.h-6.5,f.y+.5)):b.h/2
 const X=x=>W/2+(x-cx)*size,Y=y=>H/2+(y-cy)*size
 const tile=(x,y,c)=>{g.fillStyle=c;g.fillRect(X(x),Y(y),size,size)}
 const dot=(x,y,c,r)=>{g.fillStyle=c;g.beginPath();g.arc(X(x+.5),Y(y+.5),r*size,0,7);g.fill()}
 g.fillStyle='#1a4240';g.fillRect(X(0),Y(0),size*b.w,size*b.h)
 let legend=[['#1b9e7a','出口']]
 if(layer==='heat'||layer==='death'){
 const counts={}
 for(let [x,y] of layer==='heat'?t.trace.map(a=>[a.x,a.y]):deaths.map(a=>a.end))counts[[x,y]]=(counts[[x,y]]||0)+1
 const max=Math.max(1,...Object.values(counts))
 for(let [k,v] of Object.entries(counts)){
 let [x,y]=k.split(',').map(Number);tile(x,y,'hsl('+(54-54*v/max)+' 95% 62%)')
 if(layer==='death')dot(x,y,'#ff6558',.85)
 }
 legend.push(['#ef7955',layer==='heat'?'全局停留 · 最深 '+max+' 次':'死亡点'])
 }else{
 for(let [x,y] of f.warning)tile(x,y,'#88622f')
 for(let [x,y] of f.red)tile(x,y,'#af4144')
 g.beginPath();g.strokeStyle='#7ed6f5';g.lineWidth=Math.max(1,size*.09)
 for(let a of t.trace.slice(0,n))g.lineTo(X(a.x+.5),Y(a.y+.5))
 g.stroke()
 const colors=['#a4b8b4','#ff927c','#e5aeff','#8dacff','#ff546c']
 for(let [x,y,r] of f.foes)dot(x,y,colors[r],.29)
 legend.push(['#3991c2','路线'],['#a4b8b4','无职责'],['#ff927c','主攻'],['#c788ec','牵制'],['#8dacff','候补'],['#ff546c','狂猎'],['#88622f','预警'],['#af4144','本步落击'])
 }
 for(let [x,y] of t.gates)tile(x,y,'#35c78d')
 g.strokeStyle='#97b5aa';g.lineWidth=Math.max(.7,size*.075);g.beginPath()
 for(let y=0;y<=b.h;y++)for(let x=0;x<=b.w;x++){
 if(X(x)<-size||X(x)>W||Y(y)<-size||Y(y)>H)continue
 if(x<b.w&&t.edges[2*y][2*x+1]==='-'){g.moveTo(X(x),Y(y));g.lineTo(X(x+1),Y(y))}
 if(y<b.h&&t.edges[2*y+1][2*x]==='|'){g.moveTo(X(x),Y(y));g.lineTo(X(x),Y(y+1))}
 }
 g.stroke();dot(f.x,f.y,'#fff',.41);dot(f.x,f.y,'#12b9e5',.28)
 legend.unshift(['#12b9e5','玩家']);keys($('keys'),legend)
}
window.onresize=()=>{chart();draw()}
$('close').onclick=async()=>{
 if(!confirm('关闭本机实验室？已保存的实验会保留。'))return
 await api('close',{});clearTimeout(tick);stop()
 document.body.innerHTML='<main><h1>实验室已关闭</h1><p>可以关闭此页面。下次双击「启动测试实验室.cmd」即可重新查看记录。</p></main>'
}
init()

