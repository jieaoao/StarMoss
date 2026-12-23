// The current A and B drafts stay local until a test or an explicit new-slot save.
const editor=(()=>{
 const src={A:null,B:null},draft={A:{},B:{}}
 const select=g=>$(g==='A'?'preset':'presetB')
 const inherited=()=>!select('B').value
 const ref=g=>g==='B'&&inherited()?'A':g
 const vals=g=>({...src[ref(g)]?.values,...(g==='B'&&inherited()?draft.A:{})})
 const changes=g=>({...((g==='B'&&inherited())?draft.A:{}),...draft[g]})
 const fmt=v=>typeof v==='boolean'?(v?'开':'关'):v
 const summary=d=>Object.entries(d).map(([k,v])=>info.fields[k]+' '+fmt(v)).join('、')
 let editing,base,local,tab,loading=0,busy=false
 function refreshBrief(){
  for(const g of ['A','B']){
   const el=$(g.toLowerCase()+'Brief'),profile=src[ref(g)]
   select(g).disabled=!!loading
   $(g==='A'?'editA':'editB').disabled=!profile||!!loading
   if(!profile){el.textContent=loading?'读取中…':'无法使用此存档';continue}
   const v={...vals(g),...draft[g]}
   const short=v.w+'×'+v.h+' · 攻击 '+v.power+' · '+(v.hunt_enabled?'狂猎 '+v.hunt_max:'关闭狂猎')
   el.textContent=(g==='B'&&inherited()?'沿用 A 组':short)+(Object.keys(draft[g]).length?'　已改 '+summary(draft[g]):'')
  }
  const diff=$('diff')
  diff.hidden=!src.A||!src[ref('B')]||(inherited()&&!Object.keys(draft.B).length)
  if(!diff.hidden){
   const a={...vals('A'),...draft.A},b={...vals('B'),...draft.B}
   const delta=Object.keys(info.fields).filter(k=>a[k]!==b[k])
   $('diffCount').textContent='A → B · '+delta.length+' 项参数不同'
   $('diffList').replaceChildren()
   for(const k of delta){
    const line=document.createElement('div'),value=document.createElement('b')
    line.className='row';value.textContent=fmt(a[k])+' → '+fmt(b[k])
    line.append(info.fields[k],value);$('diffList').append(line)
   }
  }
  $('editB').textContent=inherited()&&!Object.keys(draft.B).length?'＋ 调整 B 组参数':'查看 / 修改 B 组'
  $('refreshPreset').disabled=!!loading
 }
 function options(map,a,b){
  info.presets=map
  for(const g of ['A','B']){
   const el=select(g);el.replaceChildren()
   if(g==='B')opt(el,'','沿用 A 组 · 可单独调参')
   for(const [key,title] of Object.entries(map))opt(el,key,title)
   const key=g==='A'?a:b
   el.value=map[key]?key:g==='A'?(map.slot_01?'slot_01':'default'):''
  }
 }
 async function read(g){
  const key=select(g).value
  draft[g]={};src[g]=null
  if(!key){refreshBrief();return}
  loading++;refreshBrief()
  try{src[g]={...await api('profile',{preset:key}),key}}
  catch(e){src[g]={key,failed:true};error(e.message)}
  finally{loading--;if(src[g]?.failed)src[g]=null;refreshBrief()}
 }
 async function reload(first=false){
  if(!first&&Object.keys({...draft.A,...draft.B}).length&&!confirm('重新读取游戏存档会清除两组未另存的调整，继续吗？'))return
  error('');$('savedNotice').textContent=''
  const map=first?info.presets:(await api('index')).presets
  options(map,select('A').value,select('B').value)
  await Promise.all([read('A'),read('B')])
 }
 function setup(){
  for(const g of ['A','B']){
   select(g).onchange=async()=>{
    if((Object.keys(draft[g]).length||(g==='A'&&inherited()&&Object.keys(draft.B).length))&&!confirm('切换后将清除依赖此存档的临时调整，继续吗？')){
     select(g).value=src[g]?.key||'';return
    }
    if(g==='A'&&inherited())draft.B={}
    error('');$('savedNotice').textContent='';await read(g)
   }
  }
  $('refreshPreset').onclick=()=>reload()
  $('editA').onclick=()=>openEditor('A')
  $('editB').onclick=()=>openEditor('B')
  $('dismiss').onclick=()=>{if(!busy)$('editor').close()}
  $('editor').oncancel=e=>{if(busy)e.preventDefault()}
  $('findField').oninput=fields
  $('resetDraft').onclick=()=>{local={};$('editError').textContent='';fields()}
  $('saveAs').onclick=()=>{if(!busy){saveMode($('savePanel').hidden);if(!$('savePanel').hidden)$('newTitle').focus()}}
  $('editForm').onsubmit=apply
  return reload(true)
 }
 function saveMode(on){
  $('savePanel').hidden=!on
  $('newTitle').disabled=!on
  $('newTitle').required=on
  $('saveAs').textContent=on?'返回编辑':'另存到游戏…'
  $('applyDraft').textContent=on?'确认新增 F2 存档':'应用到本次测试'
 }
 function openEditor(g){
  editing=g;base=vals(g);local={...draft[g]}
  const key=ref(g),p=src[key]
  $('editorTitle').textContent='编辑 '+g+' 组 · '+info.presets[p.key]
  $('profileMeta').textContent=(key!==g?'以当前 A 组为基础。':'')+'测试使用左侧种子。修改只在实验室生效，另存时会分配新编号。'
  $('saveInfo').textContent='不勾选时保留原档地图设置（'+(p.locked?'锁定 '+p.seed:'每局随机')+'）。已有档案不会被覆盖。'
  $('useSeed').checked=false
  $('newTitle').value=''
  $('editError').textContent='';$('findField').value=''
  saveMode(false);tab=Object.keys(info.groups)[0];fields()
  $('editor').showModal()
 }
 function preview(){
  const n=Object.keys(local).length
  $('changePreview').textContent=n?'已改 '+n+' 项　'+Object.entries(local).map(([k,v])=>info.fields[k]+' '+fmt(base[k])+' → '+(Number.isNaN(v)?'待填写':fmt(v))).join('　'):'尚无额外调整'
 }
 function fields(){
  const search=$('findField').value.trim().toLowerCase()
  const list=$('fieldList'),tabs=$('fieldTabs')
  list.replaceChildren();tabs.replaceChildren()
  const panels={...info.groups,'已修改':Object.fromEntries(Object.keys(local).map(k=>[k,info.fields[k]]))}
  for(const [section,all] of Object.entries(panels)){
   const btn=document.createElement('button')
   btn.type='button';btn.textContent=section;btn.className=!search&&tab===section?'on':''
   btn.onclick=()=>{tab=section;$('findField').value='';fields()}
   tabs.append(btn)
   if(search?section==='已修改':tab!==section)continue
   const entries=Object.entries(all).filter(([k,l])=>Object.hasOwn(base,k)&&(!search||l.includes(search)||k.includes(search)))
   if(!entries.length)continue
   const h=document.createElement('h3');h.textContent=section;list.append(h)
   if(section==='刷新与密度'){
    const tip=document.createElement('small')
    tip.textContent='关闭按面积缩放后密度百分比无效。手动上限填 0 表示随地图计算，正数优先于基数，实际值受可用位置限制。'
    list.append(tip)
   }
   const grid=document.createElement('div');grid.className='fieldGrid';list.append(grid)
   for(const [k,label] of entries){
    const bool=typeof base[k]==='boolean',el=document.createElement(bool?'select':'input')
    const wrap=document.createElement('label'),note=document.createElement('span')
    el.dataset.key=k;el.setAttribute('aria-label',label)
    let range=''
    if(bool){opt(el,'true','开启');opt(el,'false','关闭')}
    else{
     const [lo,hi]=src[ref(editing)].limits[k]
     el.type='number';el.min=lo;el.max=hi;el.required=true
     el.step=['width','enemy_width'].includes(k)?2:1
     range='　'+lo+'～'+hi+(el.step==='2'?' 奇数':'')
    }
    el.value=local[k]??base[k]
    note.textContent='原值 '+fmt(base[k])+range
    wrap.classList.toggle('dirty',k in local)
    el.oninput=()=>{
     const val=bool?el.value==='true':el.valueAsNumber
     if(val===base[k])delete local[k];else local[k]=val
     wrap.classList.toggle('dirty',k in local);$('editError').textContent='';preview()
    }
    wrap.append(label,el,note);grid.append(wrap)
   }
  }
  if(!list.children.length)list.textContent=search?'没有匹配的参数':'当前组尚无调整'
  list.scrollTop=0;preview()
 }
 async function apply(e){
  e.preventDefault();if(busy)return
  const g=editing,p=src[ref(g)],save=!$('savePanel').hidden
  const edits={...(g==='B'&&inherited()?draft.A:{}),...local}
  const payload={preset:p.key,revision:p.revision,edits}
  try{
   for(const [k,v] of Object.entries(edits))if(typeof v!=='boolean'&&!Number.isInteger(v))throw Error('请填入整数 · '+info.fields[k])
   if(save){
    payload.title=$('newTitle').value.trim()
    if($('useSeed').checked){
     const seed=Number($('seeds').value)
     if(!Number.isInteger(seed)||seed<1||seed>2147483646)throw Error('锁定地图时，左侧种子必须是单个正整数。')
     payload.saveSeed=seed
    }
   }
   busy=true;$('editor').setAttribute('aria-busy','true')
   $('editForm').inert=true
   const data=await api(save?'save':'profile',payload)
   if(save){
    options(data.presets,g==='A'?data.preset:select('A').value,g==='B'?data.preset:select('B').value)
    src[g]={...data,key:data.preset};draft[g]={}
    $('savedNotice').textContent='已新增并选中 '+data.presets[data.preset]+'。回游戏重新打开 F2 → 存档 → 载入并重开。'
   }else{
    draft[g]={...local};$('savedNotice').textContent=''
   }
   if(g==='A'&&inherited())for(const [k,v] of Object.entries(draft.B))if(vals('B')[k]===v)delete draft.B[k]
   error('');refreshBrief();$('editor').close()
  }catch(err){$('editError').textContent=err.message}
  finally{busy=false;$('editor').removeAttribute('aria-busy');$('editForm').inert=false}
 }
 function payload(){
  if(loading||!src.A||(!inherited()&&!src.B))throw Error('请先读取有效的游戏存档。')
  return {preset:src.A.key,revision:src.A.revision,edits:draft.A,against:select('B').value,revisionB:src.B?.revision,changes:draft.B}
 }
 function describe(m){
  return [m.edits&&summary(m.edits)?'A 调整 '+summary(m.edits):'',m.against?'B 来源 '+m.sourceB:'',summary(m.changes)?'B 调整 '+summary(m.changes):''].filter(Boolean).join('　·　')
 }
 function baseline(){
  if(loading||!src.A)throw Error('请先读取有效的 A 组。')
  return {values:{...vals('A'),...draft.A},limits:src.A.limits}
 }
 async function useCandidate(m,params){
  if(loading||busy)return
  if(!confirm('将恢复本次寻优的 A 组设置，并把候选载入 B 组，替换页面当前两组草稿。游戏存档不会被修改，继续吗？'))return
  const map=(await api('index')).presets
  const p=await api('profile',{preset:m.preset,revision:m.revision})
  if(Object.entries(m.opt.base).some(([k,v])=>(m.edits[k]??p.values[k])!==v))throw Error('基准已变化，请重新寻优。')
  options(map,m.preset,'');src.A={...p,key:m.preset};src.B=null
  draft.A={...m.edits};draft.B=Object.fromEntries(Object.entries(params).filter(([k,v])=>v!==m.opt.base[k]))
  $('seeds').value=m.opt.hold.join(',');$('turns').value=m.turns
  for(let el of document.querySelectorAll('#styles input'))el.checked=m.styles.includes(el.value)
  $('savedNotice').textContent='已带入候选与验证种子，尚未写入游戏。'
  refreshBrief()
  openEditor('B')
 }
 return {setup,payload,describe,baseline,useCandidate}
})()

