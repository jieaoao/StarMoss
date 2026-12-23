const tuning=(()=>{
 let source,raw,choice,style,mode='train',preset,steps,styles,goalLabels
 const make=(tag,text='',cls='')=>{const e=document.createElement(tag);e.textContent=text;e.className=cls;return e}
 const button=(label,click)=>{const b=make('button',label);b.type='button';b.onclick=click;return b}
 const input=(label,v,lo=0,hi=9999,step=1)=>{
  const e=make('input');Object.assign(e,{type:'number',value:v,min:lo,max:hi,step,required:true})
  e.setAttribute('aria-label',label);return e
 }
 function head(id,labels){
  const h=make('div','','qhead');for(let l of labels)h.append(make('span',l));$(id).append(h)
 }
 const axes=()=>[...document.querySelectorAll('#axes .axis')]
 function add(k,range){
  if(axes().length>=8)return
  const row=make('div','','axis'),wrap=make('div'),sel=make('select'),note=make('small')
  sel.setAttribute('aria-label','搜索参数')
  for(let key of info.optimizer.keys)opt(sel,key,info.fields[key])
  sel.value=k||info.optimizer.keys.find(x=>!axes().some(r=>r.querySelector('select').value===x))
  wrap.append(sel,note)
  const lo=input('下限',0),hi=input('上限',0),step=input('步长',1,1,9999)
  function defaults(r){
   const key=sel.value,cur=source.values[key],span=source.limits[key]
   let min=span[0],max=span[1]
   if(key==='enemy_max')min=Math.max(min,source.values.enemy_min)
   if(key==='attack_cost')max=Math.min(max,source.values.max_energy)
   const gap=Math.max(1,Math.round(cur*.12))
   const vals=r||[Math.max(min,cur-gap),Math.min(max,cur+gap),gap]
   lo.min=hi.min=min;lo.max=hi.max=max
   lo.value=vals[0];hi.value=vals[1];step.value=vals[2]
   note.textContent='A 原值 '+cur+' · '+min+'～'+max
   estimate()
  }
  row.append(wrap,lo,hi,step,button('×',()=>{row.remove();estimate()}));$('axes').append(row)
  sel.onchange=()=>defaults()
  defaults(range)
 }
 function config(){
  const ranges={},goals={}
  for(const row of axes()){
   const k=row.querySelector('select').value
   if(k in ranges)throw Error('请移除重复的搜索参数。')
   ranges[k]=[...row.querySelectorAll('input')].map(e=>e.valueAsNumber)
  }
  for(const row of document.querySelectorAll('#targets .goal'))goals[row.dataset.k]=[...row.querySelectorAll('input')].map(e=>e.valueAsNumber)
  return {ranges,goals,seeds:$('trainSeeds').value,hold:$('testSeeds').value,budget:$('budget').valueAsNumber}
 }
 function seeds(text){
  const seen=new Set()
  for(let part of text.trim().split(/[,，\s]+/)){
   if(!/^\d+(-\d+)?$/.test(part))throw Error('种子格式示例 917-921,930')
   const [a,b=a]=part.split('-').map(Number)
   if(a<1||a>b||b>2147483646||b-a>999)throw Error('请检查种子范围。')
   for(let i=a;i<=b;i++)seen.add(i)
  }
  return seen
 }
 function estimate(){
  $('addAxis').disabled=axes().length>=8
  try{
   const c=config(),train=seeds(c.seeds),test=seeds(c.hold)
   if([...train].some(k=>test.has(k)))throw Error('两组地图种子必须分开。')
   let size=1,inside=true
   for(let [k,[l,h,s]] of Object.entries(c.ranges)){
    if(!(s>=1&&h>=l))throw Error('检查上下限和步长。')
    size*=Math.floor((h-l)/s)+1
    const v=source.values[k];inside=inside&&v>=l&&v<=h&&(v-l)%s===0
   }
   const count=Math.min(size-Number(inside),c.budget)
   if(!count)throw Error('请至少添加一个不同于 A 组的候选值。')
   const n=((count+1)*train.size+2*test.size)*styles.length
   if(n>1000)throw Error('预计 '+n+' 局，超过 1000 局，请缩小预算。')
   $('estimate').textContent=count+' 个候选 + 基准 · 共 '+n+' 局'
   $('tuneError').textContent='';$('runTune').disabled=false
  }catch(e){$('estimate').textContent='';$('tuneError').textContent=e.message;$('runTune').disabled=true}
 }
 function open(){
  error('')
  source=editor.baseline()
  const {preset:key,revision,edits}=editor.payload()
  preset={preset:key,revision,edits}
  styles=[...document.querySelectorAll('#styles input:checked')].map(x=>x.value)
  steps=+$('turns').value
  if(!styles.length||!$('turns').reportValidity())return error('请选择打法并填写步数上限。')
  $('tuneSource').textContent='基准 A · '+info.presets[key]+'（含临时修改） · '+styles.map(x=>info.styles[x]).join('、')+' · 最多 '+steps+' 步。忽略 B 组。'
  const old=axes().map(r=>[r.querySelector('select').value,[...r.querySelectorAll('input')].map(e=>e.valueAsNumber)])
  $('axes').replaceChildren()
  head('axes',['参数','最小','最大','步长',''])
  for(let [k,v] of old.length?old:Object.entries(info.optimizer.ranges))add(k,v)
  if(!$('targets').children.length){
   head('targets',['目标','下限','上限','权重'])
   for(let [k,[label,l,h,weight,scale,max]] of Object.entries(info.optimizer.goals)){
    const row=make('div','','goal');row.dataset.k=k
    row.append(make('span',label),input(label+'下限',l,0,max,'any'),input(label+'上限',h,0,max,'any'),input(label+'权重',weight,0,10,'any'))
    $('targets').append(row)
   }
  }
  estimate();$('tune').showModal()
 }
 function setup(){
  $('optButton').onclick=()=>{try{open()}catch(e){error(e.message)}}
  $('cancelTune').onclick=()=>$('tune').close()
  $('addAxis').onclick=()=>add()
  $('tuneForm').oninput=estimate
  $('tuneForm').onsubmit=async e=>{
   e.preventDefault();$('runTune').disabled=true
   try{
    const num=await api('optimize',{...preset,...config(),styles,turns:steps,name:$('name').value})
    $('tune').close()
    await init(num)
   }catch(err){if($('tune').open)$('tuneError').textContent=err.message;else error(err.message)}
   finally{$('runTune').disabled=false}
  }
 }
 function subset(){
  return {...raw,rows:raw.rows.filter(r=>r.stage===mode&&(r.candidate===0||r.candidate===choice))}
 }
 function select(which,stage){
  choice=which;mode=stage;rec=subset()
  variant=rec.rows.some(r=>r.variant==='B')?'B':'A'
  $('filter').value='';$('style').value=style
  panel();render()
 }
 const num=x=>x==null?'—':Number(x.toFixed(2))
 const describe=r=>Object.entries(r.params).map(([k,v])=>info.fields[k]+' '+v).join(' · ')
 function panel(){
  const box=$('optResults'),m=raw.info,o=m.opt
  box.replaceChildren()
  const h=make('div','','row')
  h.append(make('h2','自动寻优 · '+o.phase))
  if(['已暂停','失败'].includes(raw.state)){
   const resume=button('继续寻优',async()=>{
    resume.disabled=true
    try{await init(await api('resume',{id}))}finally{resume.disabled=false}
   });resume.disabled=!!info.running;h.append(resume)
  }
  const picker=make('select')
  picker.setAttribute('aria-label','排名明细打法')
  for(const s of m.styles)opt(picker,s,info.styles[s])
  picker.value=style;picker.onchange=()=>{style=picker.value;panel();$('style').value=style;if(rec.rows.length)render()}
  h.append(picker)
  box.append(h)
  const bar=make('progress');bar.id='optProgress';bar.value=raw.rows.length;bar.max=m.total
  box.append(bar,make('div',raw.state+'　'+raw.rows.length+'/'+m.total+' 局 · '+m.source+' · '+o.budget+' 个候选 · 排名按全部所选打法等权计算，表内指标按所选打法显示。','muted'))
  const status=make('div');status.id='optStatus'
  if(o.reasons&&raw.state==='已完成'){
   let text=o.reasons.join('、')
   for(let k of m.styles)text=text.replaceAll(k,info.styles[k])
   status.className=text?'caution':''
   status.textContent=(text?'建议保留 A　·　'+text:'候选在两组地图上的综合偏差均下降，可进入试玩。')+'\n候选 #'+o.winner+'　'+describe(o.validation[1])
  }else status.textContent='搜索地图 '+m.seeds.length+' 张 · 验证地图 '+o.hold.length+' 张。验证完成前不作推荐。'
  box.append(status)
  if(o.validation?.length===2){
   const [a,b]=o.validation.map(r=>r.styles[style])
   const bad=Object.entries(o.goals).filter(([k,[l,h,w]])=>w&&(b[k]==null||b[k]<l||b[k]>h)).map(([k])=>goalLabels[k][0])
   const delta=b.peak-a.peak
   status.textContent+='\n'+info.styles[style]+'验证 · 最重 10 步 '+a.peak+' → '+b.peak+' 伤害'+(delta>0?'（增加 '+delta+'）':'')+'　'+(bad.length?'未达目标：'+bad.join('、'):'已达启用目标')
  }
  if(o.validation?.length===2){
   for(const k of m.styles){
    const [a,b]=o.validation.map(r=>r.styles[k])
    if(b.peak>a.peak){
     const worst=raw.rows.filter(r=>r.stage==='hold'&&r.variant==='B'&&r.style===k).sort((x,y)=>y.peak-x.peak)[0]
     status.className='caution'
     status.textContent+='\n注意 · '+info.styles[k]+'最重 10 步承伤从 '+a.peak+' 升至 '+b.peak+'，可复盘种子 '+worst.seed+' 第 '+worst.peakStep+' 步。'
    }
   }
  }
  const details=make('details')
  details.append(make('summary','目标、种子与计算口径'))
  const lines=['搜索 '+m.seeds.join(', ')+'　验证 '+o.hold.join(', '),'基准临时调整 '+(editor.describe(m)||'无'),...Object.entries(o.ranges).map(([k,[l,h,s]])=>info.fields[k]+' '+l+'～'+h+'，步长 '+s)]
  for(const [k,[l,h,w]] of Object.entries(o.goals))if(w)lines.push(goalLabels[k][0]+' '+l+'～'+h+' · 权重 '+w+' · 每偏离 '+goalLabels[k][4]+' 计 1')
  lines.push('只计超出目标区间的距离；缺失启用的指标计 5。每种打法按权重取平均后加上截尾比例，最后各打法等权平均。偏差越小越好。')
  const text=make('div',lines.join('\n'),'muted');text.id='optSummary';details.append(text);box.append(details)
  function table(label,rows,stage){
   if(!rows?.length)return
   box.append(make('h3',label))
   const scroll=make('div','','scroll'),table=make('table'),head=table.createTHead().insertRow()
   const keys=['normal','active','first','exit','block','complete','peak']
   for(const title of ['方案','综合偏差','常态 / 10 步','狂猎 / 10 步','首猎','抵达 %','围堵 %','完整 %','峰值','死亡 / 到顶',''])head.append(make('th',title))
   const body=table.createTBody()
   for(let r of rows){
    const x=r.styles[style],tr=body.insertRow()
    if(stage===mode&&choice===r.number)tr.className='sel'
    const label=make('td')
    label.append(button(r.number?'#'+r.number:'A 基准',()=>select(r.number,stage)),make('div',describe(r),'muted'))
    tr.append(label)
    const score=make('td');score.append(make('span',r.loss.toFixed(3),'barchip'));tr.append(score)
    for(let k of keys){
     const [l,h,w]=o.goals[k]||[0,0,0]
     const cell=make('td',num(x[k]),w&&(x[k]==null||x[k]<l||x[k]>h)?'miss':'')
     if(k==='active')cell.append(make('small',x.activeTurns+' 步'))
     tr.append(cell)
    }
    tr.append(make('td',x.died+' / '+x.limits))
    const use=make('td')
    if(r.number)use.append(button('带入 B 组',()=>editor.useCandidate(m,r.params)))
    tr.append(use)
   }
   scroll.append(table);box.append(scroll)
  }
  table('独立验证 · 仅复测基准与搜索领先方案',o.validation,'hold')
  table('搜索排名 · 点击方案编号查看曲线和回放',o.ranking,'train')
  if(rec.rows.length)box.append(make('div','下方对局 · '+(mode==='hold'?'独立验证':'搜索地图')+' · A 基准'+(choice?' 与 B 候选 #'+choice:''),'viewLabel'))
 }
 function show(data){
  const opt=data.info.opt
  $('optResults').hidden=!opt
  if(!opt){raw=null;return data}
  raw=data;style=data.info.styles[0];goalLabels=info.optimizer.goals
  mode=opt.validation?.length===2?'hold':'train'
  choice=opt.winner||opt.ranking.find(x=>x.number)?.number||0
  rec=subset()
  panel()
  return rec
 }
 function sync(value){if(rec.info.opt&&value!=='all'){style=value;panel()}}
 return {setup,show,sync}
})()

