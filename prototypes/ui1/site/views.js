import {
  CAPS, samples, knownSamples, scenarioSamples, scenarios, paper, sizeLabel, byteLabel,
  formatLabel, effectLabel, hex, ratioDiffers,
} from "./model.js";

export const esc=value=>String(value??"").replace(/[&<>"']/g,c=>({ "&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;" }[c]));
export const icon=(name,extra="")=>`<i aria-hidden="true" class="icon ${extra}" style="--icon:url('./assets/icons/${name}.png')"></i>`;
export const button=(label,action,options={})=>`<button type="button" class="${options.class??"btn"}" data-action="${action}" ${options.value!==undefined?`data-value="${esc(options.value)}"`:""} ${options.disabled?"disabled":""} ${options.pressed!==undefined?`aria-pressed="${options.pressed}"`:""} ${options.title?`aria-label="${esc(options.title)}" title="${esc(options.title)}"`:""}>${options.icon?icon(options.icon):""}${label}</button>`;
export const badge=label=>`<span class="badge">${label}</span>`;
export const notice=(text,type="")=>`<div class="notice ${type}" ${type==="error"?'role="alert"':""}>${icon(type==="error"||type==="warm"?"alert":type==="success"?"check":"info")}<span>${text}</span></div>`;
const headings=(title,text)=>`<div class="page-head"><h1>${title}</h1>${text?`<p class="muted">${text}</p>`:""}</div>`;
const bar=(text,act,opts={})=>`<div class="actionbar">${button(text,act,{class:"btn primary",...opts})}</div>`;
const opts=(list,act,val)=>`<div class="controls">${list.map(([value,label])=>button(label,act,{class:"segment",value,pressed:String(value)===String(val)})).join("")}</div>`;
const field=(label,name,value,attrs="")=>`<label class="field" for="f-${name}"><span>${label}</span><input id="f-${name}" data-field="${name}" value="${esc(value)}" ${attrs}></label>`;
const number=(label,name,value,min=1,max=4096)=>field(label,name,value,`type="number" inputmode="numeric" min="${min}" max="${max}" step="1"`);
const check=(label,name,value)=>`<label class="option"><input id="f-${name}" type="checkbox" data-field="${name}" ${value?"checked":""}><span>${label}</span></label>`;
const slider=(label,name,value,min,max,suffix="")=>`<label class="field" for="f-${name}"><span class="row spread">${label}<output class="stat" data-for="${name}" data-suffix="${suffix}">${value}${suffix}</output></span><input type="range" id="f-${name}" data-field="${name}" min="${min}" max="${max}" value="${value}"></label>`;
const group=(label,inner)=>`<fieldset class="set"><legend>${label}</legend>${inner}</fieldset>`;
const link=(label,url)=>`<a target="_blank" rel="noopener noreferrer" href="${url}">${label} ↗</a>`;

export function home() {
  return `<div class="home step-main shell">
  <section aria-labelledby="home-title" class="home-head"><div><h1 id="home-title">隐私文档</h1>
  ${button("离线处理 · 无广告 · 无需账号","privacy",{icon:"privacy",class:"btn trust"})}</div></section>
  <button class="hero" data-action="pick-single">
    <span class="hero-cta"><span class="hero-icon">${icon("image")}</span><h2>选择图片</h2><p>遮挡、水印、压缩、清除隐藏信息</p></span>
    <span class="hero-art" aria-hidden="true"><img src="./assets/document.png" alt=""></span>
    ${icon("right","hero-arrow")}
  </button>
  <div class="grid2 secondary-grid">
    <button class="tile" data-action="open-pdf"><span class="icon-box">${icon("pdf")}</span><strong>图片转 PDF</strong><span class="subtle">多图合并与排序</span></button>
    <button class="tile" data-action="open-batch"><span class="icon-box warm">${icon("batch")}</span><strong>批量处理</strong><span class="subtle">多张图片统一处理</span></button>
  </div>
  <div class="block-head"><h2>场景预设</h2></div>
  <div class="grid2">${Object.entries(scenarios).map(([id,s])=>`
    <button class="preset" data-action="preset" data-value="${id}"><span class="icon-box ${id==="rental"?"warm":""}">${icon(s.icon)}</span>
    <span><strong>${s.name}</strong><span class="subtle">${s.description}</span></span>${icon("right","icon-chev")}</button>`).join("")}</div>
  <button class="demo" data-action="demo"><img src="./assets/document.png" alt=""><span><strong>试试示例图片</strong><span class="subtle">使用虚构资料体验功能</span></span>${icon("right","icon-chev")}</button>
  </div>`;
}
export function picker(state) {
  const mode=state.picker.mode, multi=mode!=="single";
  const files=keys=>keys.map(key=>{
    const s=samples[key], chosen=state.picker.selected.includes(key);
    return `<button class="file" data-action="pick-file" data-value="${key}" ${multi?`aria-pressed="${chosen}"`:""}>
      <img src="${s.url}" alt=""><span><strong>${s.name}</strong><small class="muted stat">${s.format} · ${sizeLabel(s.w,s.h)}</small></span>
      ${chosen?`<span class="chosen" aria-hidden="true">${icon("check")}</span>`:""}</button>`;
  }).join("");
  return `<div class="step-main shell">
    ${headings("选择图片",state.picker.preset?scenarios[state.picker.preset].name:"模拟系统选择器 · 只使用内置合成素材")}
    <div class="stack">
      ${opts([["photos","相册"],["files","文件"]],"pick-source",state.picker.source)}
      <div class="pick-grid">${files(state.picker.source==="files"?["employment","rental","document","chat"]:knownSamples)}</div>
      <details ${state.picker.extra?"open":""}><summary>体验导入异常与超限图片</summary><div class="pick-grid">${files(scenarioSamples)}</div></details>
    </div>
    ${multi?bar("导入已选图片（"+state.picker.selected.length+"）","pick-commit",{disabled:!state.picker.selected.length}):""}
  </div>`;
}
export function regions(editor) {
  return editor.plan.regions.map(({rect,effect},i)=>{
    const p=(n,axis)=>(n/axis*100).toFixed(4)+"%";
    const selected=i===editor.selected;
    return `<div class="region ${selected?"selected":""}" data-region="${i}" style="left:${p(rect.left,editor.source.w)};top:${p(rect.top,editor.source.h)};width:${p(rect.right-rect.left,editor.source.w)};height:${p(rect.bottom-rect.top,editor.source.h)}" aria-hidden="true">${selected?["nw","n","ne","e","se","s","sw","w"].map(k=>`<span class="handle ${k}" data-handle="${k}"></span>`).join(""):""}</div>`;
  }).join("");
}
export function toolTabs(active,plan,allowed) {
  const info = {
    mask:["遮挡","mask",plan.regions.length ? "已添加 "+plan.regions.length+" 个选区" : ""],
    watermark:["水印","watermark",plan.watermark?"已开启":""],
    compress:["压缩","compress",plan.target?"已限制大小":plan.output_size?"已指定尺寸":""],
    format:["格式","format",plan.encoding.format!=="jpeg"?"输出 "+formatLabel(plan.encoding.format):""],
    privacy:["隐藏信息","privacy","导出默认清理"],
  };
  return `<nav class="tool-tabs" aria-label="图片工具" style="--items:${allowed.length}">${allowed.map(v=> {
    const [label,glyph,state]=info[v];
    return `<button type="button" class="tool-tab" data-action="tool" data-value="${v}" aria-pressed="${active===v}" ${state?`aria-label="${label}，${state}"`:""}>${icon(glyph)}<span>${label}</span>${state?'<span class="tool-dot" aria-hidden="true"></span>':""}</button>`;
  }).join("")}</nav>`;
}
function maskPanel(editor) {
  const {plan,selected,maskKind}=editor, r=plan.regions[selected];
  const rect=r?.rect;
  return `<div class="stack">
   <div class="row spread"><strong>遮挡方式</strong><span class="muted stat">${plan.regions.length} / ${CAPS.regions} 个选区</span></div>
   ${opts(Object.entries(effectLabel),"effect",maskKind)}
   ${maskKind!=="solid"?notice("马赛克和模糊仅能弱化视觉信息，不建议用于必须移除的敏感文字、证件号码及二维码。","warm"):""}
   <div class="controls">${button("添加遮挡","add-mask",{class:"btn primary",icon:"plus",disabled:plan.regions.length>=CAPS.regions})}
    ${button("删除选区","delete-mask",{class:"btn outline",icon:"delete",disabled:!r})}</div>
   ${plan.regions.length?opts(plan.regions.map((_,index)=>[index,"选区 "+(index+1)]),"mask-select",selected):'<p class="subtle">添加遮挡后，可在画布移动选区、拖动边角或用数字调整。</p>'}
   ${r?`<details ${editor.coords?"open":""}><summary>精确调整选区位置与尺寸</summary>
    <div class="inline-4">${number("左侧","rect-x",rect.left,0,editor.source.w-1)}${number("顶部","rect-y",rect.top,0,editor.source.h-1)}
     ${number("宽度","rect-w",rect.right-rect.left,1,editor.source.w)}${number("高度","rect-h",rect.bottom-rect.top,1,editor.source.h)}</div>
    </details>`:""}
   ${maskKind==="solid"?field("色块颜色","mask-color",hex(r?.effect.color??[38,55,71]),'type="color"'):""}
  </div>`;
}
function watermarkPanel(plan,more) {
  const w=plan.watermark;
  return `<div class="stack">${check("启用水印","wm-on",!!w)}
    ${w?`${field("自定义文字","wm-text",w.text,'maxlength="48" autocomplete="off"')}
    ${group("快捷用途",opts([["仅限租房使用","租房"],["仅限入职办理","入职"],["仅限业务核验","业务核验"],["custom","自定义模板"]],"wm-preset",w.text))}
    ${check("附加日期","wm-date-on",!!w.date)}${w.date?field("水印日期","wm-date",w.date,'type="date"'):""}
    ${group("排列方式",opts([["tile","平铺"],["center","居中"],["corner","左上角"]],"wm-placement",w.placement))}
    ${slider("不透明度","wm-alpha",Math.round(w.opacity/255*100),5,100,"%")}
    <details ${more?"open":""}><summary>更多样式</summary><div class="stack grid2">
     ${number("字号","wm-size",w.size_px,8,96)}${field("水印颜色","wm-color",hex(w.color),'type="color"')}
    </div><div class="stack">
     ${group("字重",opts([["regular","常规"],["emphasis","加重"]],"wm-style",w.style))}
     ${slider("旋转角度","wm-angle",w.angle_degrees,-90,90,"°")}
     ${w.placement==="tile"?number("平铺间距","wm-gap",w.gap_px??42,16,200):""}
    </div></details>`:'<p class="subtle">启用后可填写用途和日期。示例默认采用斜向平铺。</p>'}
  </div>`;
}
function formatPanel(plan,source) {
  const e=plan.encoding, descriptions={
    jpeg:"有损编码，适合证件副本和体积受限的材料。",
    png:"无损编码并保留透明区域，适合截图和字形边缘。",
    webp:"此版本仅无损输出，可保留透明区域。",
  };
  return `<div class="stack">
    ${group("输出格式",opts([["jpeg","JPG"],["png","PNG"],["webp","WebP"]],"encoding",e.format))}
    <p class="subtle">${descriptions[e.format]}</p>
    ${e.format==="jpeg"?slider(plan.target?"编码质量上限":"编码质量","jpg-quality",e.quality,1,100):""}
    ${e.format==="png"?group("无损压缩档位",opts([["fast","速度优先"],["balanced","均衡"],["best","压缩优先"]],"png-effort",e.effort)):""}
    ${source?.alpha&&e.format==="jpeg"?field("透明区域底色","jpg-matte",hex(e.matte),'type="color"'):""}
    ${plan.target&&e.format!=="jpeg"?notice("严格的体积上限可能难以用无损编码达到。可自行选择 JPG。","warm"):""}
  </div>`;
}
function compressPanel(plan,source,ui,batch) {
  const sizeMode=plan.output_size?"custom":plan.target?.allow_resize?"auto":"keep";
  return `<div class="stack">
    ${check("启用体积限制","target-on",!!plan.target)}
    ${plan.target?`${number("目标大小（KB）","target-kb",plan.target.max_kb,1,24000)}
      ${opts([[100,"100 KB"],[200,"200 KB"],[500,"500 KB"],[1000,"1 MB"]],"target-preset",plan.target.max_kb)}
      <p class="subtle">输出必须小于或等于目标大小。1 KB = 1000 字节。</p>`:""}
    ${group("输出尺寸",opts([["keep","保持尺寸"],["custom","指定宽高"],["auto","允许等比缩小"]],"size-mode",sizeMode))}
    ${plan.output_size?`<div class="grid2">${number("宽度（px）","out-width",plan.output_size.width)}${number("高度（px）","out-height",plan.output_size.height)}</div>
      ${check("锁定比例","lock-ratio",ui.lockRatio)}
      ${batch?'<p class="subtle">此宽高会应用到每一项。比例不同的图片会报错，保持其原画面比例。</p>':ratioDiffers(source,plan.output_size)?notice("目标宽高与源比例不同。导出前须确认是否拉伸。","warm"):""}`:""}
    <div class="row spread"><strong>输出格式</strong><span class="muted">${formatLabel(plan.encoding.format)}</span></div>
    ${opts([["jpeg","JPG"],["png","PNG"],["webp","WebP"]],"encoding",plan.encoding.format)}
    ${plan.encoding.format==="jpeg"?slider(plan.target?"编码质量上限":"编码质量","jpg-quality",plan.encoding.quality,1,100):""}
    ${!batch?button("试算","estimate",{class:"btn outline",icon:"compress"}):""}
  </div>`;
}
export const hiddenInfo=()=>`<div class="stack">
  ${notice("正式副本会清理受支持的隐藏信息。")}
  <p><strong>清理范围</strong><br>位置、设备、拍摄日期、EXIF、XMP、注释、缩略图和未获准的容器扩展。</p>
  <p><strong>可能保留</strong><br>所选格式必要的文件结构和适用的固定色彩配置。</p>
  <p><strong>需要手动遮挡</strong><br>画面上看得到的文字、号码、头像和二维码。</p>
  </div>`;
export function toolPanel(plan,active,source,ui,batch=false) {
  return {mask:()=>maskPanel(ui),watermark:()=>watermarkPanel(plan,ui.more),compress:()=>compressPanel(plan,source,ui,batch),
    format:()=>formatPanel(plan,source),privacy:hiddenInfo}[active]();
}
export function editor(state) {
  const e=state.editor, s=e.source, pdf=e.context==="pdf";
  const tools=pdf?["mask","watermark","privacy"]:["mask","watermark","compress","format","privacy"];
  return `<div class="step-main shell editor">
  <div class="editor-topline">${badge("示意预览 · 模拟处理")}<span class="subtle stat">${s.originalW!==s.w?`来源 ${sizeLabel(s.originalW,s.originalH)} · `:""}处理 ${sizeLabel(s.w,s.h)}${s.format==="HEIC"?" · 平台解码模拟":""}</span></div>
  <div class="workshot" id="workshot" aria-label="编辑画布" aria-describedby="canvas-hint">
    <div class="picture-layer" id="picture-layer"><canvas id="editor-canvas" aria-label="当前图片的模拟处理预览"></canvas><div class="regions" id="regions">${e.tool==="mask"?regions(e):""}</div></div>
  </div>
  <div class="canvas-actions" id="canvas-hint">
    <div class="row">${button("按住看原图","hold-original",{class:"btn quiet",icon:"eye"})}${button(e.original?"退出原图":"切换原图","toggle-original",{class:"btn quiet",pressed:e.original})}</div>
    <div class="row">${button("−","zoom-out",{class:"icon-btn",title:"缩小画布"})}${button("+","zoom-in",{class:"icon-btn",title:"放大画布"})}${button("适配","reset-view",{class:"btn quiet"})}</div>
  </div>
  <section class="stack" aria-label="工具托盘">
    ${toolTabs(e.tool,e.plan,tools)}
    ${button(e.collapsed?"展开工具托盘":"收起工具托盘","toggle-tray",{class:"btn quiet",icon:e.collapsed?"down":"up"})}
    ${e.collapsed?"":`<div class="panel tool-pane">${toolPanel(e.plan,e.tool,e.source,e)}</div>`}
  </section></div>`;
}
export function paperView(settings,id,index,source,edit=false){
  const [pw,ph]=paper(settings.paper,settings.direction);
  const py=(100*settings.margin/ph).toFixed(3)+"%", px=(100*settings.margin/pw).toFixed(3)+"%";
  return `<div class="paper-mock ${settings.direction}" style="--pw:${pw};--ph:${ph};--px:${px};--py:${py}">
      <div class="paper-image"><canvas data-paper="${id}" aria-label="第 ${index+1} 页${edit?"处理布局":"预览"}，${source.name}"></canvas></div>
    </div>`;
}
export function pdf(state) {
  const p=state.pdf, s=p.settings;
  return `<div class="step-main shell">
   ${headings("图片转 PDF","每张图一页，等比居中，保留完整画面。")}
   <div class="large-stack">
   <div class="row spread"><span class="muted stat">${p.items.length} / ${CAPS.pages} 页</span>
     ${button("添加图片","pdf-add",{class:"btn outline",icon:"plus",disabled:p.items.length>=CAPS.pages})}</div>
   ${p.items.length?`<div class="paper-grid" id="pdf-grid">${p.items.map((item,i)=>`<article class="paper-card" data-page="${item.id}">
     ${paperView(s,item.id,i,item.source,true)}<p class="paper-meta"><strong>第 ${i+1} 页</strong> · ${item.source.name}</p>
     <div class="paper-buttons">
      ${button("","pdf-grip",{value:item.id,class:"icon-btn grab",icon:"grip",title:"拖动第 "+(i+1)+" 页排序"})}
      ${button("","pdf-up",{value:item.id,class:"icon-btn",icon:"up",title:"前移第 "+(i+1)+" 页",disabled:i===0})}
      ${button("","pdf-down",{value:item.id,class:"icon-btn",icon:"down",title:"后移第 "+(i+1)+" 页",disabled:i===p.items.length-1})}
      ${button("","pdf-delete",{value:item.id,class:"icon-btn",icon:"delete",title:"删除第 "+(i+1)+" 页"})}
     </div>
     <div class="row">${button("预览","pdf-preview-one",{value:item.id,class:"btn compact"})}${button("编辑","pdf-edit",{value:item.id,class:"btn compact"})}</div>
   </article>`).join("")}</div>`:notice("还没有页面。添加至少一张合成图片后预览版式。")}
   ${p.removed?`<div class="row spread notice"><span>已移除 1 页</span>${button("撤销删除","pdf-undo",{class:"btn outline"})}</div>`:""}
   <div class="panel stack">
    ${group("纸张大小",opts([["A4","A4"],["Letter","Letter"]],"pdf-paper",s.paper))}
    ${group("页面方向",opts([["portrait","纵向"],["landscape","横向"]],"pdf-direction",s.direction))}
    ${group("边距",opts([[0,"无边距"],[24,"标准边距 · 24 pt"]],"pdf-margin",s.margin))}
   </div>
   ${p.error?notice(p.error,"error"):""}
   ${p.busy?`<div class="panel stack" role="status"><strong>正在模拟生成与校验</strong><progress value="${p.progress}" max="${p.items.length}"></progress>${button("取消生成","pdf-cancel",{class:"btn outline"})}</div>`:""}
   <details ${p.testing?"open":""}><summary>模拟生成故障</summary>${check("演练第 2 页校验失败","pdf-fail",p.fail)}</details>
   </div>
   ${bar("模拟生成 PDF","pdf-generate",{disabled:p.busy||p.items.length===0})}
  </div>`;
}
export function batch(state) {
  const b=state.batch;
  return `<div class="step-main shell">
   ${headings("批量处理","把同一方案用于多张图片，逐项处理和交付。")}
   <div class="large-stack">
    <div class="row spread"><strong>已选 ${b.items.length} 张</strong>${button("选择图片","batch-pick",{icon:"plus",class:"btn outline"})}</div>
    ${b.items.length?`<div class="panel queue-list">${b.items.map((item,i)=>`<div class="row spread"><span>${item.source.name}</span>
      ${button("","batch-remove",{value:i,class:"icon-btn",icon:"delete",title:"移除 "+item.source.name})}</div>`).join("")}</div>`:notice("还没有选图。选择合成素材以体验批处理。")}
    <section>
    ${toolTabs(b.tool,b.plan,["watermark","compress","format","privacy"])}
    <div class="panel tool-pane">${toolPanel(b.plan,b.tool,b.items[0]?.source,b.ui,true)}</div>
    </section>
    <details ${b.testing?"open":""}><summary>模拟任务异常</summary>${check("让第二项模拟保存失败（首次）","batch-fail",b.fail)}</details>
   </div>
   ${bar("确认保存位置","folder",{disabled:!b.items.length})}
  </div>`;
}
export function queue(state) {
  const q=state.queue, labels={waiting:"未开始",processing:"处理中",saved:"模拟已保存",failed:"失败",stopped:"未完成"};
  const done=q.items.filter(i=>["saved","failed"].includes(i.status)).length;
  const saved=q.items.filter(i=>i.status==="saved").length;
  const failed=q.items.filter(i=>i.status==="failed").length;
  const plan=q.plan;
  return `<div class="step-main shell large-stack">
    ${headings(q.running?"正在模拟批处理":"批量处理结果",q.running?"各项独立交付。":"保存状态为原型模拟。")}
    <div class="panel stack"><strong role="status" class="stat">已处理 ${done} / ${q.items.length}</strong><progress max="${q.items.length}" value="${done}"></progress>
     <div class="row spread"><span>已保存 <strong>${saved}</strong></span><span>失败 <strong>${failed}</strong></span><span>未完成 <strong>${q.items.length-done}</strong></span></div>
     <p class="subtle">${q.phase} · ${q.folder}</p>
     <p class="subtle">${formatLabel(plan.encoding.format)} · ${plan.watermark?"用途水印 · ":""}${plan.target?"≤ "+plan.target.max_kb+" KB · ":""}清理隐藏信息</p>
    </div>
    <ul class="queue-list panel">${q.items.map(({source,status,reason})=>`<li><img src="${source.url}" alt=""><div><strong>${source.name}</strong>${reason?`<small class="muted">${reason}</small>`:""}</div><div class="queue-state ${status}">${labels[status]}</div></li>`).join("")}</ul>
    ${q.running?button("取消任务","queue-cancel",{class:"btn outline"}):`<div class="controls">
      ${button("仅重试失败项","retry-failed",{class:"btn primary",disabled:!failed})}
      ${button("模拟打开保存位置","open-folder",{class:"btn outline",disabled:!saved})}
      ${button("返回首页","home",{class:"btn quiet"})}</div>`}
  </div>`;
}
export function result(state) {
  const r=state.result, p=r.kind==="pdf", data=r.data;
  const processing=p?"合并图片 · 等比排版 · 清理隐藏信息":[
    data.plan.regions.length ? "遮挡" : null,data.plan.watermark?"水印":null,
    data.plan.target?"体积限制":null,data.plan.output_size || (data.width!==data.source.w || data.height!==data.source.h)?"尺寸调整":null,
    "输出 "+formatLabel(data.format),"清理隐藏信息",
  ].filter(Boolean).join(" · ");
  return `<div class="step-main shell large-stack">
  <div class="page-head"><h1>导出结果</h1>${badge("模拟结果 · 未接入 Rust")}</div>
  ${notice("示例文件校验通过（模拟）。请检查可见内容。","success")}
  <button class="result-image" data-action="view-result" aria-label="全屏查看结果">
   ${p?paperView(r.settings,r.items[0].id,0,r.items[0].source):'<canvas id="result-canvas" aria-label="模拟编码结果"></canvas>'}
   <span class="row" style="justify-content:center">${icon("expand")} 全屏查看${p?" PDF":"结果"}</span>
  </button>
  <div class="panel stack">
    <dl class="res-list">
      <div><dt>格式</dt><dd>${formatLabel(data.format)}</dd></div>
      <div><dt>模拟文件大小</dt><dd class="stat">${byteLabel(data.bytes)}</dd></div>
      ${p?`<div><dt>页数与纸张</dt><dd>${data.count} 页 · ${r.settings.paper} ${r.settings.direction==="portrait"?"纵向":"横向"}</dd></div>`:
      `<div><dt>最终尺寸</dt><dd class="stat">${sizeLabel(data.width,data.height)}</dd></div>
      <div><dt>体积目标</dt><dd class="stat">${data.target?"≤ "+byteLabel(data.target)+" · 模拟符合":"未限制"}</dd></div>
      ${data.source.w!==data.source.originalW?`<div style="grid-column:1/-1"><dt>来源与处理尺寸</dt><dd class="stat">${sizeLabel(data.source.originalW,data.source.originalH)} → ${sizeLabel(data.source.w,data.source.h)}</dd></div>`:""}`}
    </dl>
    <div><strong>处理项目</strong><p class="subtle">${processing}</p></div>
    <p class="subtle">受支持的位置、设备等隐藏信息不会复制到正式副本。可见内容请自行检查。</p>
  </div>
  <div class="panel stack">
    ${notice(r.save==="saved"?"模拟保存成功。原始图片未被修改。":r.save==="failed"?"模拟保存失败。当前结果仍可再次尝试保存。":"已生成（模拟），尚未保存。",r.save==="saved"?"success":r.save==="failed"?"error":"")}
    ${r.shared?notice("已模拟调用系统分享。接收结果不由本应用保证。"):""}
    <div class="grid2">${button(r.save==="saved"?"副本已保存（模拟）":"模拟保存副本","save-result",{class:"btn primary",icon:"save",disabled:r.save==="saved"})}
     ${button("模拟系统分享","share-result",{class:"btn outline",icon:"share"})}</div>
    <p class="subtle">原始图片未被修改。正式客户端分享后，文件由接收应用管理。</p>
    <details ${r.testing?"open":""}><summary>模拟保存异常</summary>
     ${opts([["ok","正常"],["permission","权限不足"],["space","储存空间不足"]],"save-simulation",r.saveMode)}</details>
  </div>
  <div class="row spread">${button("返回修改","result-back",{class:"btn outline"})}${button(p?"处理下一份":"处理下一张","next-image",{class:"btn quiet"})}</div>
 </div>`;
}
export function privacy() {
 return `<div class="step-main shell large-stack">${headings("隐私承诺","隐私文档 · 完全离线的图片隐私与交付工具")}
 <div class="panel stack"><h2>让处理留在设备上</h2><p>正式版的设计目标是本机处理，无账号、广告、内购和遥测。你决定何时保存或分享副本。系统可能先下载云端文件，图片处理仍在本机进行。</p></div>
 <div class="panel stack"><h2>遮挡与隐藏信息</h2><p>不透明色块会替换选区内的画面。马赛克和模糊只弱化视觉信息。图片中的可见文字和二维码需要主动遮挡。</p>${hiddenInfo()}</div>
 ${notice("本原型仅使用本地提供的合成资料。正式客户端的网络权限、系统保存和分享仍需实测。")}
 ${button("关于隐私文档","about",{class:"btn outline"})}</div>`;
}
export function about() {
 return `<div class="step-main shell large-stack">${headings("关于隐私文档","晚宁共创计划 #003")}
 <div class="panel stack"><div class="row"><img src="./assets/brand.png" alt="" width="48" height="48"><div><h2>隐私文档</h2><p class="subtle">UI-1 浏览器交互原型</p></div></div>
  <dl class="res-list"><div><dt>原型版本</dt><dd>UI-1</dd></div><div><dt>内核候选版本</dt><dd>0.1.0</dd></div><div><dt>C ABI</dt><dd>1.0</dd></div></dl>
  ${notice("Rust 内核未接入此原型。")}
 </div>
 <div class="panel links">
  ${link("隐私声明","https://anwaning.online/legal/apps/privatedocs")}
  ${link("开源内核与 MIT 许可证","https://github.com/anwaning2027-byte/WN-003-PrivateDocs/blob/main/LICENSE")}
  ${button("本地查看许可与第三方清单","licenses",{class:"btn outline"})}
  ${button("反馈与建议","feedback",{class:"btn outline"})}
  </div><p class="quote">晚风轻起 · 宁静致远</p></div>`;
}
