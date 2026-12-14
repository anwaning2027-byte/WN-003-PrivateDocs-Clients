import {
  CAPS, samples, scenarios, issues, clone, clamp, validSize, oversize, dateString, rgb, encoding, newPlan,
  newSource, basicWatermark, defaultRegion, makeEffect, validatePlan, simulate, ratioDiffers,
  sizeLabel, byteLabel, formatLabel, pdfSimulation, themeLabel,
} from "./model.js";
import * as view from "./views.js";
import {paint} from "./image.js";

const main=document.querySelector("#main"), head=document.querySelector("#chrome"), dialog=document.querySelector("#dialog");
const live=document.querySelector("#announce");
const state={
  page:"home",theme:"system",editor:null,picker:null,result:null,queue:null,
  pdf:null,batch:null,estimate:null,serial:0, modalReturn:null,
};
const W=["home","picker","editor","pdf","batch","queue","result","privacy","about"];
let pointer=null, pinch=null;
const fingers=new Map();
let frame=0,renderWork=null;
const say=text=>{live.textContent="";requestAnimationFrame(()=>{live.textContent=text;});};
const id=()=>++state.serial;
const newPdf=()=>({items:[],settings:{paper:"A4",direction:"portrait",margin:24},removed:null,error:null,busy:false,testing:false,fail:false,progress:0,timer:null});
const newBatch=()=>({items:[],plan:newPlan(),tool:"watermark",ui:{lockRatio:false,more:false},fail:false,testing:false,folder:"处理副本"});
const titles={picker:"系统选择器（模拟）",editor:"图片工作台",pdf:"图片转 PDF",batch:"批量处理",queue:"处理队列",result:"结果",privacy:"隐私承诺",about:"关于"};
const dialogHeader=title=>`<div class="dialog-heading"><h2 id="dialog-title">${title}</h2>${view.button("","dismiss",{class:"icon-btn",icon:"close",title:"关闭对话框"})}</div>`;
const choice=(label,act,style="outline",value)=>view.button(label,act,{class:"btn "+style,value});

function showDialog(title,html,wide=false) {
  if(!dialog.open)state.modalReturn=document.activeElement;
  dialog.classList.toggle("wide-dialog",Boolean(wide));
  dialog.classList.toggle("full-preview",wide==="full");
  dialog.innerHTML=dialogHeader(title)+`<div class="dialog-content">${html}</div>`;
  if(!dialog.open)dialog.showModal();
  dialog.querySelector("button")?.focus({preventScroll:true});
  refreshImages();
}
function hideDialog(){
  if(dialog.open)dialog.close();
}
dialog.addEventListener("close",()=>{
  const button=state.modalReturn;
  state.modalReturn=null;
  if(button?.isConnected)button.focus({preventScroll:true});
});
dialog.addEventListener("cancel",()=>{
  if(state.estimate?.pending)state.estimate=null;
});
function errorDialog(code){
  const [title,what,recover]=issues[code];
  const fixes=code==="cloud"?
    choice("模拟系统提供文件","cloud-available","primary"):choice("返回","dismiss","primary");
  showDialog(title,`<p>${what}</p><p class="muted">${recover}</p><div class="controls">${fixes}${code==="cloud"?choice("重新选择","dismiss"):""}</div>`);
}
function setTheme(v){
  state.theme=v;
  if(v==="system")delete document.documentElement.dataset.theme;
  else document.documentElement.dataset.theme=v;
  const dark=v==="dark"||(v==="system"&&matchMedia("(prefers-color-scheme: dark)").matches);
  document.querySelector('meta[name="theme-color"]').content=dark?"#151C24":"#F4F6F8";
}
matchMedia("(prefers-color-scheme: dark)").addEventListener("change",()=>setTheme(state.theme));
function originalOff(){
  if(!state.editor?.original)return;
  state.editor.original=false;
  const canvas=document.querySelector("#editor-canvas");
  canvas?.getContext("2d").clearRect(0,0,canvas.width,canvas.height);
  drawEditor();
}
function navigate(page,{replace=false,focus=true}={}){
  if(!W.includes(page))page="home";
  originalOff();
  state.estimate=null;
  hideDialog();
  state.page=page;
  history[replace?"replaceState":"pushState"]({ui1:page},"",page==="home"?"./":"#"+page);
  render();
  window.scrollTo(0,0);
  if(focus)main.focus({preventScroll:true});
}
window.addEventListener("popstate",e=>{
  const page=e.state?.ui1??"home";
  if(state.page==="queue"&&state.queue?.running&&page!=="queue")stopQueue(true,false);
  if(state.page==="pdf"&&state.pdf?.busy&&page!=="pdf")stopPdf();
  navigate(page,{replace:true});
});
function headerHtml(){
  const a=view.button("","theme",{class:"icon-btn",icon:"theme",title:"主题："+themeLabel[state.theme]});
  if(state.page==="home"){
    return `<div class="header-brand"><img src="./assets/brand.png" alt=""><span>晚宁共创计划</span></div>
      <div class="header-actions">${view.button("关于","about",{class:"btn quiet"})}${a}</div>`;
  }
  const back=view.button("","back",{class:"icon-btn",icon:"left",title:"返回"});
  if(state.page==="editor"){
    const e=state.editor;
    return `${back}<span class="header-title">${e.context==="pdf"?"逐页编辑":"图片工作台"}</span><div class="header-actions">
      ${view.button("","undo",{class:"icon-btn",icon:"undo",title:"撤销",disabled:!e.past.length})}
      ${view.button("","redo",{class:"icon-btn",icon:"redo",title:"重做",disabled:!e.future.length})}
      ${view.button(e.context==="pdf"?"完成本页":"导出",e.context==="pdf"?"done-page":"export",{class:"btn primary compact"})}</div>`;
  }
  return `${back}<span class="header-title">${titles[state.page]}</span><div class="header-actions">${a}</div>`;
}
function render() {
  if(state.page!=="home"&&!["privacy","about"].includes(state.page)&&!state[state.page]){
    state.page="home";
  }
  const old=document.activeElement;
  const oldId=old?.id;
  head.innerHTML=`<header class="header"><div class="shell header-inner">${headerHtml()}</div></header>`;
  main.innerHTML=view[state.page](state);
  if(state.page==="pdf"&&state.pdf.busy){
    main.querySelectorAll("button,input").forEach(control=>{
      if(control.dataset.action!=="pdf-cancel")control.disabled=true;
    });
  }
  refreshImages();
  if(oldId?.startsWith("f-")&&!dialog.open)document.getElementById(oldId)?.focus({preventScroll:true});
}
function visiblePaper(node){
  if(state.page==="result"&&state.result?.kind==="pdf")return state.result.items.find(i=>i.id===Number(node.dataset.paper));
  return state.pdf?.items.find(i=>i.id===Number(node.dataset.paper));
}
function safePaint(canvas,source,plan,opts){
  paint(canvas,source,plan,opts).catch(()=>say("合成预览无法读取。请刷新原型后重试。"));
}
function refreshImages(){
  if(state.page==="editor")sizeEditor();
  if(state.page==="result"&&state.result.kind==="image"){
    const result=state.result.data;
    safePaint(main.querySelector("#result-canvas"),result.source,result.plan,{result,output:true});
    safePaint(dialog.querySelector("#result-full"),result.source,result.plan,{result,output:true,max:1300});
  }
  const e=state.estimate?.data;
  if(e){
    safePaint(dialog.querySelector("#trial-before"),e.source,e.plan,{original:true,max:960});
    safePaint(dialog.querySelector("#trial-after"),e.source,e.plan,{result:e,output:true,max:960});
  }
  for(const node of document.querySelectorAll("[data-paper]")){
    if(!node.closest("dialog")||dialog.open){
      const item=visiblePaper(node);
      if(item)safePaint(node,item.source,item.plan,{output:true,paper:true,max:440});
    }
  }
}
function sizeEditor() {
  const e=state.editor, vp=document.querySelector("#workshot"), layer=document.querySelector("#picture-layer");
  if(!e||!vp||!layer)return;
  const fit=Math.max(.01,Math.min((vp.clientWidth-22)/e.source.w,(vp.clientHeight-18)/e.source.h));
  layer.style.width=Math.round(e.source.w*fit)+"px";
  layer.style.height=Math.round(e.source.h*fit)+"px";
  drawEditor();
}
function drawEditor(){
  const e=state.editor;
  safePaint(document.querySelector("#editor-canvas"),e.source,e.plan,{edit:true,original:e.original});
  updateCanvasMode();
}
function updateCanvasMode(){
  const e=state.editor, vp=document.querySelector("#workshot"), layer=document.querySelector("#picture-layer");
  if(!e||!vp||!layer)return;
  layer.style.setProperty("--pan-x",e.view.x+"px");
  layer.style.setProperty("--pan-y",e.view.y+"px");
  layer.style.setProperty("--zoom",e.view.zoom);
  vp.classList.toggle("original",e.original);
  const overlays=layer.querySelector("#regions");
  overlays.hidden=e.original;
  const toggle=main.querySelector('[data-action="toggle-original"]');
  if(toggle){toggle.setAttribute("aria-pressed",String(e.original));toggle.textContent=e.original?"退出原图":"切换原图";}
}
function requestEditorPaint(){
  if(frame)return;
  frame=requestAnimationFrame(()=>{
    frame=0;
    if(state.page!=="editor")return;
    const overlays=document.querySelector("#regions");
    if(overlays)overlays.innerHTML=state.editor.tool==="mask"?view.regions(state.editor):"";
    drawEditor();
  });
}
function startEditor(source,preset=null,context="single",pageId=null,plan=null){
  state.editor={
    source, context, pageId, plan:plan?clone(plan):newPlan(preset,source,context==="pdf"),
    past:[],future:[], tool:preset&&preset!=="shot"?"watermark":"mask", original:false,
    selected:-1, maskKind:"solid", maskColor:[38,55,71], view:{x:0,y:0,zoom:1},
    more:false,coords:false,collapsed:false,lockRatio:true,preset,cached:null,ratioConsent:false,
  };
  navigate("editor");
}
function openPicker(mode,preset=null,from="home"){
  state.picker={mode,preset,from,selected:[],source:"photos",extra:false};
  navigate("picker");
}
function addImported(keys,level=null){
  const p=state.picker, sources=keys.map(key=>newSource(key,samples[key].large?level:null));
  if(p.mode==="single"){startEditor(sources[0],p.preset);return;}
  if(p.mode==="pdf"){
    if(state.pdf.items.length+sources.length>CAPS.pages){
      showDialog("页数超过上限",`<p>最多 ${CAPS.pages} 页，本次所选图片尚未加入。</p>${choice("重新选择","dismiss","primary")}`);return;
    }
    state.pdf.items.push(...sources.map(source=>({source,plan:newPlan(null,source,true),id:id()})));
    state.pdf.error=null;
    navigate("pdf");return;
  }
  if(state.batch.items.length+sources.length>CAPS.pages){
    showDialog("图片数量超过上限",`<p>每次最多处理 ${CAPS.pages} 张图片，本次所选图片尚未加入。</p>${choice("重新选择","dismiss","primary")}`);return;
  }
  state.batch.items.push(...sources.map(source=>({source,id:id()})));
  navigate("batch");
}
function importKeys(keys){
  const large=keys.filter(key=>oversize(samples[key]));
  if(!large.length){addImported(keys);return;}
  state.picker.pending=keys;
  showDialog(large.length>1?"部分图片超出导入尺寸":"图片超出导入尺寸",`
    <p>${large.map(key=>samples[key].name+"（"+sizeLabel(samples[key].w,samples[key].h)+"）").join("、")}超过当前候选内核的像素或边长限制。</p>
    ${view.notice("缩小可能影响文字清晰度。以下尺寸只用于本次处理，原图不变。","warm")}
    <div class="stack"><label class="option"><input type="radio" name="import-size" value="max" checked>等比导入为 2360 × 1770</label>
    <label class="option"><input type="radio" name="import-size" value="small">等比导入为 2000 × 1500</label></div>
    <div class="controls">${choice("缩小后导入","import-resize","primary")}${choice("重新选择","dismiss")}${choice("取消","import-cancel","quiet")}</div>`);
}
function chooseFile(key){
  const p=state.picker, src=samples[key];
  if(src.error&&(src.error!=="deferred"||p.mode==="single")){errorDialog(src.error==="deferred"?"broken":src.error);return;}
  if(p.mode==="single"){importKeys([key]);return;}
  if(p.selected.includes(key))p.selected=p.selected.filter(k=>k!==key);
  else p.selected.push(key);
  render();
}
function current(){
  return state.page==="batch"?{owner:state.batch,ui:state.batch.ui,source:state.batch.items[0]?.source??newSource("document"),batch:true}:
    {owner:state.editor,ui:state.editor,source:state.editor.source,batch:false};
}
function amend(fn,repaint=true) {
  const {owner,batch}=current(), candidate=clone(owner.plan);
  fn(candidate);
  if(JSON.stringify(candidate)!==JSON.stringify(owner.plan)){
    if(!batch){
      owner.past.push(owner.plan);
      if(owner.past.length>32)owner.past.shift();
      owner.future.length=0;
      owner.cached=null;
      owner.ratioConsent=false;
    }
    owner.plan=candidate;
  }
  if(repaint)render();
}
function historyEdit(undo) {
  const e=state.editor, stack=undo?e.past:e.future, reverse=undo?e.future:e.past;
  if(!stack.length)return;
  reverse.push(e.plan);e.plan=stack.pop();e.cached=null;e.ratioConsent=false;
  e.selected=Math.min(e.selected,e.plan.regions.length-1);
  if(e.selected>=0)e.maskKind=e.plan.regions[e.selected].effect.kind;
  render();say(undo?"已撤销编辑":"已重做编辑");
}
function chooseMask(kind) {
  const e=state.editor;e.maskKind=kind;
  if(e.selected>=0)amend(plan=>{plan.regions[e.selected].effect=makeEffect(kind,e.maskColor);});
  else render();
}
function selectRegion(index) {
  const e=state.editor;
  e.selected=index;
  const effect=e.plan.regions[index]?.effect;
  if(effect){e.maskKind=effect.kind;if(effect.kind==="solid")e.maskColor=effect.color;}
}
function removeMask() {
  const e=state.editor, index=e.selected;
  if(index<0)return;
  amend(plan=>{plan.regions.splice(index,1);},false);
  selectRegion(Math.min(index,e.plan.regions.length-1));render();
}
function alterRect(field,value) {
  const e=state.editor,index=e.selected;
  if(index<0 || !Number.isFinite(value))return;
  amend(plan=>{
    const r=plan.regions[index].rect,s=e.source;
    const w=r.right-r.left,h=r.bottom-r.top;
    if(field==="rect-x"){r.left=clamp(value,0,s.w-w);r.right=r.left+w;}
    if(field==="rect-y"){r.top=clamp(value,0,s.h-h);r.bottom=r.top+h;}
    if(field==="rect-w")r.right=r.left+clamp(value,1,s.w-r.left);
    if(field==="rect-h")r.bottom=r.top+clamp(value,1,s.h-r.top);
  });
}
function askResize(){
  showDialog("允许为体积目标等比缩小？",`<p>试算将先尝试保持当前处理尺寸。若指定大小仍无法达到，原型会模拟等比缩小后重试。原图不变。</p>
    <div class="controls">${choice("允许缩小","approve-resize","primary")}${choice("保持当前尺寸","dismiss")}</div>`);
}
function allowResize() {
  hideDialog();
  amend(plan=>{plan.output_size=null;plan.target={max_kb:plan.target?.max_kb??200,allow_resize:true};});
}
function setSizeMode(mode) {
  if(mode==="auto"){askResize();return;}
  const {source}=current();
  amend(plan=>{
    plan.output_size=mode==="keep"?null:(plan.output_size??{width:source.w,height:source.h});
    if(plan.target)plan.target.allow_resize=false;
  });
}
function setOutSize(field,value){
  const {source,ui}=current();
  if(!Number.isInteger(value)||value<=0){say("请填写有效的正整数尺寸。");render();return;}
  amend(plan=>{
    if(!plan.output_size)return;
    const v=plan.output_size;
    if(field==="out-width"){
      v.width=value;
      if(ui.lockRatio)v.height=Math.max(1,Math.round(value*source.h/source.w));
    }else{
      v.height=value;
      if(ui.lockRatio)v.width=Math.max(1,Math.round(value*source.w/source.h));
    }
  });
}
function estimate(mode,consentedSize=false){
  const e=state.editor;
  const stamp=JSON.stringify(e.plan);
  if(ratioDiffers(e.source,e.plan.output_size)&&!e.ratioConsent&&!consentedSize){
    showDialog("输出宽高会改变画面比例",`<p>画面将按指定宽高拉伸。你也可以锁定比例后调整尺寸。</p>
      <div class="controls">${choice("确认按指定宽高处理","confirm-ratio","primary",mode)}${choice("返回调整","dismiss")}</div>`);
    return;
  }
  if(e.cached?.stamp===stamp){
    if(mode==="export")openImageResult(e.cached.data);
    else showTrial(e.cached.data);
    return;
  }
  state.estimate={pending:true,id:id(),mode};
  const token=state.estimate.id;
  showDialog(mode==="export"?"正在模拟导出":"正在试算",`<p>正在估计尺寸和编码大小。此步骤为模拟。</p><progress aria-label="试算中"></progress>${choice("取消","cancel-estimate")}`);
  setTimeout(()=>{
    if(state.page!=="editor"||state.estimate?.id!==token)return;
    const data=simulate(e.source,e.plan);
    if(data.error==="target"){
      state.estimate=null;
      showDialog("无法达到目标大小",`<p>在当前图像尺寸和编码设置下，本次模拟试算未达到 ${byteLabel(e.plan.target.max_kb*1000)}。尚未生成合格结果。</p>
        <div class="stack">
          ${choice("允许等比缩小后重试","retry-resize","primary",mode)}
          ${choice("修改目标大小","retry-target")}
          ${choice("取消体积限制并重新导出","retry-no-target")}
        </div>`);
      return;
    }
    if(data.error){state.estimate=null;errorDialog(data.error);return;}
    e.cached={stamp,data};
    if(mode==="export")openImageResult(data);
    else showTrial(data);
  },520);
}
function showTrial(data) {
  state.estimate={data,pending:false};
  showDialog("试算结果",`${view.badge("模拟编码 · 未接入 Rust")}
    <p class="stat"><strong>${byteLabel(data.bytes)}</strong> · ${sizeLabel(data.width,data.height)} · ${formatLabel(data.format)}${data.target?" · 模拟符合目标":""}</p>
    <div class="grid2"><figure><canvas id="trial-before" aria-label="原图对比"></canvas><figcaption class="subtle">原图</figcaption></figure>
    <figure><canvas id="trial-after" aria-label="模拟编码效果"></canvas><figcaption class="subtle">模拟编码</figcaption></figure></div>
    <div class="controls">${choice("使用这份结果","use-estimate","primary")}${choice("返回修改","dismiss")}</div>`,true);
}
function openImageResult(data) {
  state.result={kind:"image",data,save:"new",saveMode:"ok",shared:false,testing:false};
  navigate("result");
}
function closeSource() {
  if(state.editor?.context==="pdf"){navigate("pdf");return;}
  navigate("home");
}
function movePdf(pageId,dest) {
  const p=state.pdf, from=p.items.findIndex(row=>row.id===pageId);
  if(from<0||dest===from||dest<0||dest>=p.items.length)return;
  const [item]=p.items.splice(from,1);p.items.splice(dest,0,item);
  p.error=null;render();say("已移动到第 "+(dest+1)+" 页");
}
function finishPage() {
  const e=state.editor,p=state.pdf,page=p.items.find(i=>i.id===e.pageId);
  const error=validatePlan(e.source,e.plan);
  if(error){errorDialog(error);return;}
  if(page)page.plan=clone(e.plan);
  p.error=null;
  navigate("pdf");
}
function stopPdf(){
  const p=state.pdf;
  if(!p?.busy)return;
  clearTimeout(p.timer);
  p.busy=false;p.error="已取消 PDF 生成。整份文件未交付，可重新生成。";
  render();
}
function startPdf(){
  const p=state.pdf;
  if(!p.items.length||p.busy)return;
  p.busy=true;p.progress=0;p.error=null;
  const final=pdfSimulation(p.items);
  const tick=()=>{
    if(!p.busy||state.page!=="pdf")return;
    const failedIndex=final.index??(p.fail?Math.min(1,p.items.length-1):null);
    if(failedIndex===p.progress || (final.error==="pdfLimit"&&p.progress===p.items.length-1)){
      p.busy=false;p.error=final.error==="pdfLimit"?`第 ${p.progress+1} 页使预计 PDF 超过 32 MiB。整份文件未交付。可减少页数后重试。`:
        `第 ${failedIndex+1} 页「${p.items[failedIndex].source.name}」失败：${final.error?(issues[final.error]?.[0]??"读取失败"):"模拟读回校验失败"}。整份文件未交付。可修改或移除该页后重试。`;
      render();return;
    }
    p.progress++;
    if(p.progress===p.items.length){
      p.busy=false;
      state.result={kind:"pdf",data:final,settings:clone(p.settings),items:clone(p.items),save:"new",saveMode:"ok",shared:false,testing:false};
      navigate("result");return;
    }
    render();
    p.timer=setTimeout(tick,420);
  };
  render();
  p.timer=setTimeout(tick,510);
}
function showFolder() {
  showDialog("确认模拟保存位置",`<p>正式客户端会在开始处理前取得目标位置的写入权限。此原型只演示流程。</p>
    <label class="field">保存到 <select id="mock-folder"><option>处理副本</option><option>文档交付</option></select></label>
    <div class="controls">${choice("确认位置并开始","batch-start","primary")}${choice("演练权限不足","folder-denied")}${choice("取消","dismiss")}</div>`);
}
function startQueue(){
  const b=state.batch, folder=dialog.querySelector("#mock-folder")?.value??b.folder;
  state.queue={items:b.items.map((item,index)=>({...item,status:"waiting",reason:"",attempt:0,fault:b.fail&&index===1})),
    plan:clone(b.plan),folder,running:true,phase:"等待校验",timer:null};
  navigate("queue");
  scheduleQueue();
}
function scheduleQueue(){
  const q=state.queue;
  if(!q.running)return;
  const item=q.items.find(i=>i.status==="waiting");
  if(!item){q.running=false;q.phase="任务结束";render();return;}
  item.status="processing";item.attempt++;q.phase="校验输入";render();
  q.timer=setTimeout(()=>{
    if(!q.running)return;
    q.phase="处理图片";render();
    q.timer=setTimeout(()=>{
      if(!q.running)return;
      const mismatch=ratioDiffers(item.source,q.plan.output_size);
      const trial=simulate(item.source,q.plan);
      const error=item.source.error==="deferred"?"图片损坏":mismatch?"指定宽高不符合这张图片的比例":
        trial.error==="target"?"目标大小未达标":trial.error?(issues[trial.error]?.[0]??"资源上限"):item.fault&&item.attempt===1?"模拟保存失败":"";
      q.phase=error?"记录单项失败":"模拟写入副本";render();
      q.timer=setTimeout(()=>{
        if(!q.running)return;
        item.status=error?"failed":"saved";item.reason=error;
        scheduleQueue();
      },360);
    },450);
  },380);
}
function stopQueue(interrupted=false,repaint=true) {
  const q=state.queue;
  if(!q?.running)return;
  clearTimeout(q.timer);
  q.running=false;q.phase=interrupted?"任务中断，已保存项保留":"已取消，已保存项保留";
  q.items.forEach(item=>{if(item.status==="waiting"||item.status==="processing")item.status="stopped";});
  if(repaint)render();
}
function retryFailures() {
  const q=state.queue;
  if(q.running||!q.items.some(x=>x.status==="failed"))return;
  q.items=q.items.map(item=>item.status==="failed"?{...item,status:"waiting",reason:""}:item);
  q.phase="仅重试失败项";q.running=true;scheduleQueue();
}
function back(){
  switch(state.page){
    case "picker": navigate(state.picker.from);break;
    case "editor": closeSource();break;
    case "result": navigate(state.result.kind==="pdf"?"pdf":"editor");break;
    case "pdf": if(state.pdf.busy){stopPdf();return;}navigate("home");break;
    case "queue": if(state.queue.running){askQueueCancel(true);return;}navigate("batch");break;
    case "about": case "privacy": case "batch": navigate("home");break;
    default: navigate("home");
  }
}
function askQueueCancel(leave=false){
  showDialog("取消批量任务？",`<p>已经模拟保存的副本会保留，当前与未开始的项目会停止。</p>
    <div class="controls">${choice("取消任务","confirm-queue-cancel","primary",String(leave))}${choice("继续处理","dismiss")}</div>`);
}


function onAction(action,value) {
  if(!action)return;
  switch(action){
    case "home":navigate("home");break;
    case "back":back();break;
    case "privacy":navigate("privacy");break;
    case "about":navigate("about");break;
    case "theme":showDialog("显示主题",`<div class="stack">${Object.entries(themeLabel).map(([key,label])=>view.button(label,"set-theme",{value:key,pressed:state.theme===key,class:"segment"})).join("")}</div>`);break;
    case "set-theme":setTheme(value);hideDialog();render();break;
    case "dismiss":if(state.estimate?.pending)state.estimate=null;hideDialog();break;
    case "pick-single":openPicker("single");break;
    case "preset":openPicker("single",value);break;
    case "demo":startEditor(newSource("document"));break;
    case "pick-source":state.picker.source=value;render();break;
    case "pick-file":chooseFile(value);break;
    case "pick-commit":if(state.picker.selected.length)importKeys(state.picker.selected);break;
    case "import-cancel":hideDialog();navigate(state.picker.from);break;
    case "import-resize":addImported(state.picker.pending,dialog.querySelector('input[name="import-size"]:checked').value);break;
    case "cloud-available":
      if(state.picker.mode==="single")addImported(["cloud"]);
      else {if(!state.picker.selected.includes("cloud"))state.picker.selected.push("cloud");hideDialog();render();}
      break;
    case "tool":{
      const {owner}=current();originalOff();owner.tool=value;render();break;
    }
    case "toggle-tray":state.editor.collapsed=!state.editor.collapsed;render();break;
    case "undo":historyEdit(true);break;
    case "redo":historyEdit(false);break;
    case "effect":chooseMask(value);break;
    case "mask-select":selectRegion(Number(value));render();break;
    case "add-mask":{
      const e=state.editor;
      if(e.plan.regions.length>=CAPS.regions)return;
      amend(p=>{p.regions.push(defaultRegion(e.source,e.maskKind,e.maskColor));},false);
      selectRegion(e.plan.regions.length-1);render();say("已添加选区 "+(e.selected+1));break;
    }
    case "delete-mask":removeMask();break;
    case "toggle-original":case "hold-original":{
      if(action==="hold-original"&&fingers.size)break;
      if(state.editor.original)originalOff();else{state.editor.original=true;drawEditor();}break;
    }
    case "reset-view":state.editor.view={zoom:1,x:0,y:0};updateCanvasMode();break;
    case "zoom-in":case "zoom-out":{
      const v=state.editor.view;allowPanZoom(v,v.zoom*(action==="zoom-in"?1.25:.8));updateCanvasMode();break;
    }
    case "wm-preset":
      if(value==="custom"){
        showDialog("自定义用途模板",`<label class="field">提交对象<input id="wm-recipient" maxlength="16" autocomplete="off" placeholder="例如：示例公司"></label>
          <label class="field">办理用途<input id="wm-purpose" maxlength="18" autocomplete="off" placeholder="例如：入职核验"></label>
          ${choice("填入水印","wm-custom","primary")}`);
      }else amend(p=>{p.watermark.text=value;});
      break;
    case "wm-custom":{
      const to=dialog.querySelector("#wm-recipient").value.trim(), purpose=dialog.querySelector("#wm-purpose").value.trim();
      if(!to||!purpose){say("请填写提交对象和办理用途。");return;}
      hideDialog();amend(p=>{p.watermark.text="仅限"+to+" "+purpose;});break;
    }
    case "wm-placement":amend(p=>{p.watermark.placement=value;});break;
    case "wm-style":amend(p=>{p.watermark.style=value;});break;
    case "target-preset":amend(p=>{p.target={max_kb:Number(value),allow_resize:p.target?.allow_resize??false};});break;
    case "size-mode":setSizeMode(value);break;
    case "approve-resize":allowResize();break;
    case "encoding":amend(p=>{if(p.encoding.format!==value)p.encoding=encoding(value);});break;
    case "png-effort":amend(p=>{p.encoding.effort=value;});break;
    case "estimate":estimate("estimate");break;
    case "export":estimate("export");break;
    case "confirm-ratio":state.editor.ratioConsent=true;hideDialog();estimate(value,true);break;
    case "cancel-estimate":state.estimate=null;hideDialog();say("已取消试算");break;
    case "use-estimate":if(state.estimate?.data)openImageResult(state.estimate.data);break;
    case "retry-target":hideDialog();state.editor.tool="compress";state.editor.collapsed=false;render();document.getElementById("f-target-kb")?.focus();break;
    case "retry-resize":
      showDialog("允许等比缩小后重试？",`<p>确认后允许为目标体积等比缩小。本次会移除严格指定的输出宽高，保留原图。</p><div class="controls">
        ${choice("确认并重试","do-retry-resize","primary",value)}${choice("返回修改","retry-target")}</div>`);break;
    case "do-retry-resize":allowResize();estimate(value);break;
    case "retry-no-target":hideDialog();amend(p=>{p.target=null;});estimate("export");break;
    case "next-image":
      if(state.result.kind==="pdf"){state.pdf=newPdf();navigate("pdf");}
      else openPicker("single");
      break;
    case "result-back":navigate(state.result.kind==="pdf"?"pdf":"editor");break;
    case "save-result":{
      const r=state.result;
      if(r.save==="saved")break;
      if(r.saveMode!=="ok"){r.save="failed";render();errorDialog(r.saveMode);}
      else{r.save="saved";render();say("模拟保存成功。");}
      break;
    }
    case "save-simulation":state.result.saveMode=value;render();break;
    case "share-result":
      showDialog("模拟系统分享","<p>此原型只演示调用分享界面。接收结果由系统和接收应用管理。</p>"+choice("模拟调用分享","share-confirm","primary"));break;
    case "share-confirm":state.result.shared=true;hideDialog();render();break;
    case "view-result": {
      const r=state.result;
      const content=r.kind==="pdf"?r.items.map((i,n)=>`<figure>${view.paperView(r.settings,i.id,n,i.source)}<figcaption>第 ${n+1} 页 · ${i.source.name}</figcaption></figure>`).join(""):
       '<canvas class="cv-full" id="result-full" aria-label="模拟编码结果全屏预览"></canvas>';
      showDialog("结果预览",content+view.badge("模拟结果"),"full");break;
    }
    case "open-pdf":state.pdf=newPdf();navigate("pdf");break;
    case "pdf-add":openPicker("pdf",null,"pdf");break;
    case "pdf-paper":state.pdf.settings.paper=value;state.pdf.error=null;render();break;
    case "pdf-direction":state.pdf.settings.direction=value;state.pdf.error=null;render();break;
    case "pdf-margin":state.pdf.settings.margin=Number(value);state.pdf.error=null;render();break;
    case "pdf-up":case "pdf-down":{
      const page=Number(value), idx=state.pdf.items.findIndex(i=>i.id===page);
      movePdf(page,idx+(action==="pdf-up"?-1:1));break;
    }
    case "pdf-grip":break;
    case "pdf-delete":{
      const p=state.pdf, idx=p.items.findIndex(i=>i.id===Number(value));
      if(idx<0)return;
      const [item]=p.items.splice(idx,1);p.removed={idx,item};p.error=null;render();break;
    }
    case "pdf-undo":{
      const p=state.pdf,{idx,item}=p.removed;
      if(p.items.length>=CAPS.pages){say("页数已达上限。");return;}
      p.items.splice(idx,0,item);p.removed=null;render();break;
    }
    case "pdf-preview-one":{
      const index=state.pdf.items.findIndex(i=>i.id===Number(value)), item=state.pdf.items[index];
      showDialog("第 "+(index+1)+" 页预览",view.paperView(state.pdf.settings,item.id,index,item.source)+view.badge("版式与处理效果均为示意"),true);break;
    }
    case "pdf-edit":{
      const i=state.pdf.items.find(i=>i.id===Number(value));
      startEditor(i.source,null,"pdf",i.id,i.plan);break;
    }
    case "done-page":finishPage();break;
    case "pdf-generate":startPdf();break;
    case "pdf-cancel":stopPdf();break;
    case "open-batch":state.batch=newBatch();openPicker("batch",null,"batch");break;
    case "batch-pick":openPicker("batch",null,"batch");break;
    case "batch-remove":state.batch.items.splice(Number(value),1);render();break;
    case "folder":showFolder();break;
    case "folder-denied":showDialog("保存权限不足","<p>未开始批量任务。请选择另一个保存位置或重试授权。</p>"+choice("重选保存位置","folder","primary"));break;
    case "batch-start":startQueue();break;
    case "queue-cancel":askQueueCancel();break;
    case "confirm-queue-cancel":hideDialog();stopQueue(false,value!=="true");if(value==="true")navigate("batch");break;
    case "retry-failed":retryFailures();break;
    case "open-folder":showDialog("模拟打开保存位置",`<p>所选位置为「${state.queue.folder}」。本原型未在系统创建或打开文件夹。</p>${choice("知道了","dismiss","primary")}`);break;
    case "feedback":
      showDialog("反馈与建议",'<p>打开晚宁项目页后，请勿上传真实证件、敏感截图或隐私资料。</p><a class="btn primary" href="https://anwaning.online/projects/privatedocs" target="_blank" rel="noopener noreferrer">打开项目页 ↗</a>');break;
    case "licenses":
      showDialog("许可证与资源说明",`<div class="links">
        <a href="./licenses/MIT.txt" target="_blank" rel="noopener noreferrer">第一方内核与 C ABI · MIT</a>
        <a href="./licenses/OFL-NotoSansSC.txt" target="_blank" rel="noopener noreferrer">内核字体 · OFL 1.1</a>
        <a href="./licenses/LICENSE-ICC.txt" target="_blank" rel="noopener noreferrer">ICC 资源 · CC0</a>
        <a href="./licenses/DEPENDENCIES.txt" target="_blank" rel="noopener noreferrer">候选内核第三方许可清单</a></div>`);break;
  }
}


function changeField(el) {
  const key=el.dataset.field,v=el.value,n=Number(v),checked=el.checked;
  if(key==="pdf-fail"){state.pdf.fail=checked;return;}
  if(key==="batch-fail"){state.batch.fail=checked;return;}
  if(key==="lock-ratio"){current().ui.lockRatio=checked;return;}
  if(key.startsWith("rect-")){alterRect(key,n);return;}
  if(key==="out-width"||key==="out-height"){setOutSize(key,n);return;}
  if(key==="mask-color"){
    const e=state.editor;e.maskColor=rgb(v);
    if(e.selected>=0)amend(p=>{p.regions[e.selected].effect=makeEffect("solid",e.maskColor);});
    return;
  }
  amend(p=>{
    if(key==="target-on")p.target=checked?{max_kb:200,allow_resize:false}:null;
    if(key==="target-kb")p.target.max_kb=clamp(n||1,1,24000);
    if(key==="jpg-quality")p.encoding.quality=clamp(n,1,100);
    if(key==="jpg-matte")p.encoding.matte=rgb(v);
    if(key==="wm-on"){p.watermark=checked?basicWatermark():null;return;}
    const w=p.watermark;
    if(!w)return;
    if(key==="wm-text")w.text=v.trim();
    if(key==="wm-date-on")w.date=checked?dateString():null;
    if(key==="wm-date")w.date=v||null;
    if(key==="wm-alpha")w.opacity=Math.round(clamp(n,5,100)*255/100);
    if(key==="wm-size")w.size_px=clamp(n||8,8,96);
    if(key==="wm-color")w.color=rgb(v);
    if(key==="wm-angle")w.angle_degrees=clamp(n,-90,90);
    if(key==="wm-gap")w.gap_px=clamp(n||16,16,200);
  });
}

document.addEventListener("click",event=>{
  const b=event.target.closest("button[data-action]");
  if(!b||b.disabled)return;
  if(b.dataset.action==="hold-original"&&event.detail!==0)return;
  onAction(b.dataset.action,b.dataset.value);
});
document.addEventListener("change",event=>{
  if(event.target.matches("[data-field]"))changeField(event.target);
});
document.addEventListener("input",event=>{
  const el=event.target;
  if(el.type!=="range")return;
  const output=el.closest("label")?.querySelector("output");
  if(output)output.value=el.value+(output.dataset.suffix??"");
});
document.addEventListener("toggle",event=>{
  if(event.target.tagName!=="DETAILS" || !event.target.isConnected)return;
  const open=event.target.open;
  if(state.page==="picker")state.picker.extra=open;
  if(state.page==="pdf")state.pdf.testing=open;
  if(state.page==="result")state.result.testing=open;
  if(state.page==="batch"){
    if(event.target.querySelector('[data-field="batch-fail"]'))state.batch.testing=open;
    else state.batch.ui.more=open;
  }
  if(state.page==="editor"){
    if(event.target.querySelector('[data-field="rect-x"]'))state.editor.coords=open;
    if(event.target.querySelector('[data-field="wm-angle"]'))state.editor.more=open;
  }
},true);
document.addEventListener("keydown",e=>{
  if(e.key==="Escape")originalOff();
  if(state.page==="editor"&&!dialog.open&&(e.ctrlKey||e.metaKey)&&e.key.toLowerCase()==="z"&&!e.target.matches("input,textarea")){
    e.preventDefault();historyEdit(!e.shiftKey);
  }
});
function protect(){
  originalOff();
  if(!document.hidden)return;
  hideDialog();
  state.estimate=null;
  document.body.dataset.shielded="true";
  if(state.queue?.running)stopQueue(true,state.page==="queue");
  if(state.pdf?.busy)stopPdf();
}
document.addEventListener("visibilitychange",()=>{
  if(document.hidden)protect();
  else delete document.body.dataset.shielded;
});
window.addEventListener("blur",originalOff);
window.addEventListener("resize",()=>{if(state.page==="editor")sizeEditor();});

function fingerDistance(){
  const [a,b]=fingers.values();
  return Math.hypot(a.x-b.x,a.y-b.y);
}
function allowPanZoom(v,zoom){
  const target=clamp(zoom,1,5);
  if(target===1){v.x=0;v.y=0;}
  v.zoom=target;
}
function finishRegion(p,cancelled=false) {
  const e=state.editor;
  if(!p?.before||state.page!=="editor")return;
  if(cancelled)e.plan=p.before;
  else if(JSON.stringify(p.before)!==JSON.stringify(e.plan)){
    e.past.push(p.before);
    if(e.past.length>32)e.past.shift();
    e.future.length=0;e.cached=null;e.ratioConsent=false;
  }
}
function toRegion(p,dx,dy){
  const e=state.editor, r=e.plan.regions[p.index].rect,start=p.start,h=e.source.h,w=e.source.w;
  const ww=start.right-start.left, hh=start.bottom-start.top;
  if(!p.handle){
    r.left=clamp(start.left+dx,0,w-ww);r.right=r.left+ww;
    r.top=clamp(start.top+dy,0,h-hh);r.bottom=r.top+hh;
    return;
  }
  if(p.handle.includes("w"))r.left=clamp(start.left+dx,0,r.right-1);
  if(p.handle.includes("e"))r.right=clamp(start.right+dx,r.left+1,w);
  if(p.handle.includes("n"))r.top=clamp(start.top+dy,0,r.bottom-1);
  if(p.handle.includes("s"))r.bottom=clamp(start.bottom+dy,r.top+1,h);
}
document.addEventListener("pointerdown",event=>{
  if(event.button>0)return;
  const grip=event.target.closest('[data-action="pdf-grip"]');
  if(grip&&state.page==="pdf"&&!state.pdf.busy){
    const el=grip.closest(".paper-card");
    grip.setPointerCapture(event.pointerId);
    el.classList.add("dragging");
    pointer={kind:"sheet",pid:event.pointerId,page:Number(grip.dataset.value),el};return;
  }
  if(state.page!=="editor")return;
  if(event.target.closest('[data-action="hold-original"]')){
    event.target.closest("button").setPointerCapture(event.pointerId);
    state.editor.original=true;drawEditor();
    pointer={kind:"hold",pid:event.pointerId};return;
  }
  const viewport=event.target.closest("#workshot");
  if(!viewport)return;
  const e=state.editor;
  viewport.setPointerCapture(event.pointerId);
  fingers.set(event.pointerId,{x:event.clientX,y:event.clientY});
  if(fingers.size===2){
    if(pointer?.kind==="region")finishRegion(pointer);
    pinch={distance:Math.max(1,fingerDistance()), zoom:e.view.zoom};pointer=null;return;
  }
  const region=event.target.closest("[data-region]");
  if(region&&!e.original){
    const index=Number(region.dataset.region);
    selectRegion(index);
    const start=clone(e.plan.regions[index].rect);
    const rect=viewport.querySelector("#picture-layer").getBoundingClientRect();
    pointer={kind:"region",pid:event.pointerId,index,start,before:clone(e.plan),
      handle:event.target.closest("[data-handle]")?.dataset.handle,
      boxW:rect.width,boxH:rect.height,x:event.clientX,y:event.clientY};
    requestEditorPaint();
  }else{
    pointer={kind:"pan",pid:event.pointerId,x:event.clientX,y:event.clientY,vx:e.view.x,vy:e.view.y};
  }
});
document.addEventListener("pointermove",event=>{
  if(state.page!=="editor"||!fingers.has(event.pointerId))return;
  const e=state.editor;
  fingers.set(event.pointerId,{x:event.clientX,y:event.clientY});
  if(pinch&&fingers.size===2){allowPanZoom(e.view,pinch.zoom*fingerDistance()/pinch.distance);updateCanvasMode();return;}
  if(pointer?.pid!==event.pointerId)return;
  const dx=event.clientX-pointer.x,dy=event.clientY-pointer.y;
  if(pointer.kind==="region"){
    toRegion(pointer,Math.round(dx*e.source.w/pointer.boxW),Math.round(dy*e.source.h/pointer.boxH));requestEditorPaint();
  }
  if(pointer.kind==="pan"&&e.view.zoom>1){
    const vp=document.querySelector("#workshot");
    e.view.x=clamp(pointer.vx+dx,-vp.clientWidth,vp.clientWidth);
    e.view.y=clamp(pointer.vy+dy,-vp.clientHeight,vp.clientHeight);
    updateCanvasMode();
  }
});
function endPointer(event) {
  const cancelled=event.type==="pointercancel";
  fingers.delete(event.pointerId);
  if(fingers.size<2)pinch=null;
  const p=pointer;
  if(!p||p.pid!==event.pointerId)return;
  pointer=null;
  if(p.kind==="hold"){originalOff();return;}
  if(p.kind==="region"){finishRegion(p,cancelled);render();return;}
  if(p.kind==="sheet"){
    p.el.classList.remove("dragging");
    if(cancelled||state.page!=="pdf")return;
    const dest=document.elementFromPoint(event.clientX,event.clientY)?.closest("[data-page]");
    if(dest)movePdf(p.page,state.pdf.items.findIndex(i=>i.id===Number(dest.dataset.page)));
  }
}
document.addEventListener("pointerup",endPointer);
document.addEventListener("pointercancel",endPointer);

setTheme("system");
navigate("home",{replace:true,focus:false});

