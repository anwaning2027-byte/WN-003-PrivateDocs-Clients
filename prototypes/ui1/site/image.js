import { hex } from "./model.js";

const cache = new Map();
const generation = new WeakMap();
function getImage(url) {
  if (!cache.has(url)) {
    cache.set(url,new Promise((good,bad)=>{
      const img = new Image();
      img.onload = () => good(img);
      img.onerror = bad;
      img.src = url;
    }));
  }
  return cache.get(url);
}
function sheet(w,h) {
  const canvas = document.createElement("canvas");
  canvas.width=w; canvas.height=h;
  return canvas;
}
function drawMask(ctx, ratioX, ratioY, region) {
  const {left,top,right,bottom} = region.rect;
  const x=Math.floor(left*ratioX), y=Math.floor(top*ratioY);
  const w=Math.max(1,Math.ceil(right*ratioX)-x), h=Math.max(1,Math.ceil(bottom*ratioY)-y);
  const {effect} = region;
  if (effect.kind === "solid") {
    ctx.fillStyle=hex(effect.color);ctx.fillRect(x,y,w,h);return;
  }
  const pixel = effect.kind === "mosaic" ? Math.max(3,effect.block_px*ratioX) : 1;
  const temp=sheet(Math.max(1,Math.ceil(w/pixel)),Math.max(1,Math.ceil(h/pixel)));
  temp.getContext("2d").drawImage(ctx.canvas,x,y,w,h,0,0,temp.width,temp.height);
  ctx.save();
  ctx.beginPath();ctx.rect(x,y,w,h);ctx.clip();
  if (effect.kind === "blur") ctx.filter="blur("+Math.max(1,effect.radius_px*ratioX)+"px)";
  else ctx.imageSmoothingEnabled=false;
  ctx.drawImage(temp,x,y,w,h);
  ctx.restore();
}
function drawMark(ctx, width, height, mark, ratio) {
  const text=[mark.text,mark.date].filter(Boolean).join(" ");
  if(!text) return;
  ctx.save();
  ctx.fillStyle=hex(mark.color);ctx.globalAlpha=mark.opacity/255;
  const sz=Math.max(9,mark.size_px*ratio);
  ctx.font=(mark.style==="emphasis" ? "700 " : "500 ")+sz+'px "Microsoft YaHei",system-ui,sans-serif';
  ctx.textBaseline="middle";
  const length=ctx.measureText(text).width;
  if(mark.placement==="corner"){ctx.translate(sz,sz*1.25);ctx.rotate(mark.angle_degrees*Math.PI/180);ctx.fillText(text,0,0);}
  else {
    ctx.translate(width/2,height/2);ctx.rotate(mark.angle_degrees*Math.PI/180);
    if(mark.placement==="center") ctx.fillText(text,-length/2,0);
    else {
      const diag=Math.hypot(width,height);
      const xStep=Math.max(sz*2,length+(mark.gap_px??42)*ratio);
      const yStep=Math.max(sz*1.75,sz+(mark.gap_px??42)*ratio);
      for(let y=-Math.ceil(diag/yStep/2)*yStep;y<=diag/2;y+=yStep)
        for(let x=-Math.ceil(diag/xStep/2)*xStep;x<=diag/2;x+=xStep)
          ctx.fillText(text,x-length/2,y);
    }
  }
  ctx.restore();
}

export async function paint(canvas, source, plan, options = {}) {
  if(!canvas || !source) return;
  const token=Symbol();
  generation.set(canvas,token);
  const original=options.original || !plan;
  const result=options.result;
  const w=options.edit || original ? source.w : (result?.width || plan.output_size?.width || source.w);
  const h=options.edit || original ? source.h : (result?.height || plan.output_size?.height || source.h);
  const zoom=Math.min(1,(options.max ?? 900)/Math.max(w,h));
  const tw=Math.max(1,Math.round(w*zoom)), th=Math.max(1,Math.round(h*zoom));
  // The original fixture is never drawn into a visible edited canvas before all simulated effects are applied.
  const img=await getImage(source.url);
  if(generation.get(canvas)!==token || !canvas.isConnected) return;
  const frame=sheet(tw,th), ctx=frame.getContext("2d");
  if(!original && options.output && !options.paper && plan.encoding.format==="jpeg"){
    ctx.fillStyle=hex(plan.encoding.matte ?? [255,255,255]);ctx.fillRect(0,0,tw,th);
  }
  if(options.paper){ctx.fillStyle="white";ctx.fillRect(0,0,tw,th);}
  if(result?.format==="jpeg" && result.q<70 && !original){
    ctx.filter="blur("+Math.max(.15,(70-result.q)/85)+"px)";
  }
  ctx.drawImage(img,0,0,tw,th);
  ctx.filter="none";
  if(!original){
    const solids=plan.regions.filter(v=>v.effect.kind==="solid");
    const soft=plan.regions.filter(v=>v.effect.kind!=="solid");
    for(const region of [...solids,...soft,...(soft.length ? solids : [])]) {
      drawMask(ctx,tw/source.w,th/source.h,region);
    }
    if(plan.watermark)drawMark(ctx,tw,th,plan.watermark,tw/source.w);
  }
  canvas.width=tw;canvas.height=th;
  canvas.getContext("2d").drawImage(frame,0,0);
}
