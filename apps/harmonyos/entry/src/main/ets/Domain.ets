import { image } from '@kit.ImageKit';

export class Size {
  width: number;
  height: number;

  constructor(width: number, height: number) {
    this.width = width;
    this.height = height;
  }
  label(): string { return this.width + ' × ' + this.height; }
  area(): number { return this.width * this.height; }
}
export class RectPx {
  left: number;
  top: number;
  right: number;
  bottom: number;

  constructor(left: number, top: number, right: number, bottom: number) {
    this.left = left;
    this.top = top;
    this.right = right;
    this.bottom = bottom;
  }
}
export class Effect {
  color?: number[];
  block_px?: number;
  radius_px?: number;
  kind: string;

  constructor(kind: string = 'solid') {
    this.kind = kind;
    if (kind === 'solid') this.color = [38,55,71];
    else if (kind === 'mosaic') this.block_px = 18;
    else this.radius_px = 18;
  }
}
export class Region {
  rect: RectPx;
  effect: Effect;

  constructor(rect: RectPx, effect: Effect = new Effect()) {
    this.rect = rect;
    this.effect = effect;
  }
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
  text: string;

  constructor(text: string = '仅限业务核验') {
    this.text = text;
  }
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
  format: string;

  constructor(format: string = 'jpeg') {
    this.format = format;
    if (format === 'jpeg') { this.quality=85; this.matte=[255,255,255]; }
    if (format === 'png') this.effort = 'balanced';
  }
  clone(): Encoding {
    const e = new Encoding(this.format);
    e.quality=this.quality;e.matte=this.matte?.slice();e.effort=this.effort;return e;
  }
}
export class Target {
  max_kb: number;
  allow_resize: boolean;

  constructor(max_kb: number=200, allow_resize: boolean=false) {
    this.max_kb = max_kb;
    this.allow_resize = allow_resize;
  }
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
  paper: string;
  orientation: string;
  margin_points: number;

  constructor(paper: string='a4', orientation: string='portrait', margin_points: number=24) {
    this.paper = paper;
    this.orientation = orientation;
    this.margin_points = margin_points;
  }
  ratio(): number {
    const r=this.paper==='a4'?595.28/841.89:612/792;
    return this.orientation==='portrait'?r:1/r;
  }
}
export class PdfPagePlan {
  input_index: number;
  edit: Plan;

  constructor(input_index: number, edit: Plan) {
    this.input_index = input_index;
    this.edit = edit;
  }
}
export class PdfPlan {
  version: number=1;
  layout: Paper;
  pages: PdfPagePlan[];

  constructor(layout: Paper, pages: PdfPagePlan[]) {
    this.layout = layout;
    this.pages = pages;
  }
}
export class Source {
  name: string;
  path: string;
  original: Size;
  size: Size;
  alpha: boolean;

  constructor(name: string, path: string, original: Size, size: Size, alpha: boolean) {
    this.name = name;
    this.path = path;
    this.original = original;
    this.size = size;
    this.alpha = alpha;
  }
}
export class Page {
  source: Source;
  plan: Plan;
  thumb?: image.PixelMap;

  constructor(source: Source, plan: Plan, thumb?: image.PixelMap) {
    this.source = source;
    this.plan = plan;
    this.thumb = thumb;
  }
}
export class Pending {
  name: string;
  path: string;
  original: Size;
  orientation: number;
  heic: boolean;

  constructor(name: string, path: string, original: Size, orientation: number, heic: boolean) {
    this.name = name;
    this.path = path;
    this.original = original;
    this.orientation = orientation;
    this.heic = heic;
  }
}
export class Caps {
  edge: number;
  pixels: number;
  input: number;
  raw: number;
  items: number;
  pdf: number;

  constructor(edge: number, pixels: number, input: number, raw: number, items: number, pdf: number) {
    this.edge = edge;
    this.pixels = pixels;
    this.input = input;
    this.raw = raw;
    this.items = items;
    this.pdf = pdf;
  }
  fits(s: Size): boolean { return s.width>0&&s.height>0&&Math.max(s.width,s.height)<=this.edge&&s.area()<=this.pixels; }
  legal(s: Size,factor: number=1): Size {
    const r=Math.min(1,this.edge/Math.max(s.width,s.height),Math.sqrt(this.pixels/s.area()))*factor;
    return new Size(Math.max(1,Math.floor(r*s.width)),Math.max(1,Math.floor(r*s.height)));
  }
}
export class Product {
  format: number;
  size: Size;
  pages: number;
  bytes: ArrayBuffer;

  constructor(format: number, size: Size, pages: number, bytes: ArrayBuffer) {
    this.format = format;
    this.size = size;
    this.pages = pages;
    this.bytes = bytes;
  }
  extension(): string { return this.format===1?'png':this.format===2?'jpg':this.format===3?'webp':this.format===5?'pdf':'rgba'; }
}
export class Progress {
  state: number;
  phase: number;
  done: number;
  total: number;
  failure: number;

  constructor(state: number=0, phase: number=0, done: number=0, total: number=0, failure: number=0) {
    this.state = state;
    this.phase = phase;
    this.done = done;
    this.total = total;
    this.failure = failure;
  }
}
export class BatchLine {
  source: Source;
  outcome: number;
  error: number;
  saved: string;

  constructor(source: Source, outcome: number=0, error: number=0, saved: string='') {
    this.source = source;
    this.outcome = outcome;
    this.error = error;
    this.saved = saved;
  }
}
export enum AppScreen { Home,Editor,Result,Pdf,Batch,Queue,Privacy,About }
export enum PickMode { Single,Pdf,Batch }
export enum Tool { Mask='遮挡',Water='水印',Compress='压缩',Format='格式',Hidden='隐藏信息' }
export class CoreError extends Error {
  status: number;

  constructor(status: number) {
    super(errorText(status));
    this.status = status;
  }
}
export function errorText(code: number): string {
  if (code===3) return '有任务正在运行，请稍后重试。';
  if (code===16) return '不支持此格式，请选择静态 JPG、PNG 或 WebP 图片。';
  if (code===17) return '不支持动态图或此像素格式，请另存为普通静态图片。';
  if (code===-101) return '当前设备无法读取此 HEIC 图片，请先转为 JPG 或 PNG。';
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
