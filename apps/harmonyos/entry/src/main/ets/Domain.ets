import { image } from '@kit.ImageKit';

export class Size {
  constructor(public width: number, public height: number) {}
  label(): string { return this.width + ' × ' + this.height; }
  area(): number { return this.width * this.height; }
}
export class RectPx {
  constructor(public left: number, public top: number, public right: number, public bottom: number) {}
}
export class Effect {
  color?: number[];
  block_px?: number;
  radius_px?: number;
  constructor(public kind: string = 'solid') {
    if (kind === 'solid') this.color = [38,55,71];
    else if (kind === 'mosaic') this.block_px = 18;
    else this.radius_px = 18;
  }
}
export class Region {
  constructor(public rect: RectPx, public effect: Effect = new Effect()) {}
}
export class Mark {
  date?: string;
  size_px: number = 30;
  color: number[] = [56,86,112];
  opacity: number = 102;
  placement: string = 'tile';
  style: string = 'regular';
  angle_degrees: number = -30;
  gap_px?: number = 42;
  constructor(public text: string = '仅限业务核验') {}
  clone(): Mark {
    const m = new Mark(this.text);
    m.date=this.date; m.size_px=this.size_px; m.color=this.color.slice(); m.opacity=this.opacity;
    m.placement=this.placement; m.style=this.style; m.angle_degrees=this.angle_degrees; m.gap_px=this.gap_px;
    return m;
  }
}
export class Encoding {
  quality?: number;
  matte?: number[];
  effort?: string;
  constructor(public format: string = 'jpeg') {
    if (format === 'jpeg') { this.quality=85; this.matte=[255,255,255]; }
    if (format === 'png') this.effort = 'balanced';
  }
  clone(): Encoding {
    const e = new Encoding(this.format);
    e.quality=this.quality;e.matte=this.matte?.slice();e.effort=this.effort;return e;
  }
}
export class Target {
  constructor(public max_kb: number=200, public allow_resize: boolean=false) {}
}
export class Plan {
  version: number=2;
  regions: Region[]=[];
  watermark?: Mark;
  output_size?: Size;
  target?: Target;
  encoding: Encoding=new Encoding();
  clone(): Plan {
    const p=new Plan();
    p.regions=this.regions.map(r=>{
      const e=new Effect(r.effect.kind);
      e.color=r.effect.color?.slice();
      e.block_px=r.effect.block_px;
      e.radius_px=r.effect.radius_px;
      return new Region(new RectPx(r.rect.left,r.rect.top,r.rect.right,r.rect.bottom),e);
    });
    p.watermark=this.watermark?.clone();
    if(this.output_size)p.output_size=new Size(this.output_size.width,this.output_size.height);
    if(this.target)p.target=new Target(this.target.max_kb,this.target.allow_resize);
    p.encoding=this.encoding.clone();
    return p;
  }
}
export class Paper {
  constructor(public paper: string='a4', public orientation: string='portrait', public margin_points: number=24) {}
  ratio(): number {
    const r=this.paper==='a4'?595.28/841.89:612/792;
    return this.orientation==='portrait'?r:1/r;
  }
}
export class PdfPagePlan {
  constructor(public input_index: number, public edit: Plan) {}
}
export class PdfPlan {
  version: number=1;
  constructor(public layout: Paper, public pages: PdfPagePlan[]) {}
}
export class Source {
  constructor(public name: string, public path: string, public original: Size, public size: Size, public alpha: boolean) {}
}
export class Page {
  constructor(public source: Source, public plan: Plan, public thumb?: image.PixelMap) {}
}
export class Pending {
  constructor(public name: string,public path: string,public original: Size,public orientation: number,public heic: boolean) {}
}
export class Caps {
  constructor(public edge: number,public pixels: number,public input: number,public raw: number,public items: number,public pdf: number) {}
  fits(s: Size): boolean { return s.width>0&&s.height>0&&Math.max(s.width,s.height)<=this.edge&&s.area()<=this.pixels; }
  legal(s: Size,factor: number=1): Size {
    const r=Math.min(1,this.edge/Math.max(s.width,s.height),Math.sqrt(this.pixels/s.area()))*factor;
    return new Size(Math.max(1,Math.floor(r*s.width)),Math.max(1,Math.floor(r*s.height)));
  }
}
export class Product {
  constructor(public format: number,public size: Size,public pages: number,public bytes: ArrayBuffer) {}
  extension(): string { return this.format===1?'png':this.format===2?'jpg':this.format===3?'webp':this.format===5?'pdf':'rgba'; }
}
export class Progress {
  constructor(public state: number=0,public phase: number=0,public done: number=0,public total: number=0,public failure: number=0) {}
}
export class BatchLine {
  constructor(public source: Source,public outcome: number=0,public error: number=0,public saved: string='') {}
}
export enum Screen { Home,Editor,Result,Pdf,Batch,Queue,Privacy,About }
export enum Pick { Single,Pdf,Batch }
export enum Tool { Mask='遮挡',Water='水印',Compress='压缩',Format='格式',Hidden='隐藏信息' }
export class CoreError extends Error {
  constructor(public status: number){super(errorText(status));}
}
export function errorText(code: number): string {
  if (code===3) return '有任务正在运行，请稍后重试。';
  if (code===16||code===17) return '不支持此图片格式，请重新选择静态图片。';
  if (code===18) return '图片无法解码，请重新选择完整图片。';
  if (code===19) return '无法确认图片方向，请重新选择或先保存为普通图片。';
  if (code===20||code===21) return '不支持此色彩配置，未生成副本。';
  if (code===22||code===35||code===36) return '超过输入、内存或输出上限。未生成合格副本。';
  if (code===26) return '水印含缺字，请修改文字后重试。';
  if (code===27) return '画面容不下水印，请调小字号或缩短文字。';
  if (code===28) return '任务已取消，已保存项保留。';
  if (code===29||code===30) return '生成或校验失败，未交付文件。';
  if (code===31||code===32) return '无法达到目标大小。可修改目标或明确允许等比缩小。';
  if (code===33) return '暂时无法读取系统图片，请等待下载或重新选择。';
  if (code===34) return '保存失败。请检查目录权限及可用空间。';
  return '处理未完成。请核对参数后重试。';
}
export function civilDate(): string {
  const d = new Date();
  return d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0');
}
export function bytesLabel(n: number): string {
  return n>=1000000?(n/1000000).toFixed(2)+' MB':(n/1000).toFixed(1)+' KB';
}
