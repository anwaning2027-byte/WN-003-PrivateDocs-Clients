import native, { NativeReply } from 'libentry.so';
import { util } from '@kit.ArkTS';
import { image } from '@kit.ImageKit';
import { Caps, CoreError, Plan, Product, Progress, Size } from './Domain';

export class Kernel {
  static num(r: NativeReply, i: number): number { return Number(r.fields[i]); }
  static check(r: NativeReply): NativeReply {
    if(Number(r.fields[0])!==0)throw new CoreError(Number(r.fields[0]));
    return r;
  }
  static async call(op: number,id: string='0',a: number=0,b: number=0,c: number=0,
    bytes: ArrayBuffer=new ArrayBuffer(0),paths: string[]=[],directory: string=''): Promise<NativeReply> {
    return native.invoke(op,id,a,b,c,bytes,paths,directory);
  }
  static caps(): Caps {
    const r=Kernel.check(native.inspect(0,'0',0));
    if(Math.floor(Kernel.num(r,7)/65536)!==1)throw new CoreError(24);
    return new Caps(Kernel.num(r,1),Kernel.num(r,2),Kernel.num(r,3),Kernel.num(r,4),Kernel.num(r,5),Kernel.num(r,6));
  }
  static encode(text: string): ArrayBuffer {
    const data=new util.TextEncoder().encodeInto(text);
    return data.buffer.slice(data.byteOffset,data.byteOffset+data.byteLength);
  }
  static async open(data: ArrayBuffer, raw?: Size, premultiplied: boolean=false): Promise<string> {
    const r=raw?await Kernel.call(2,'0',raw.width,raw.height,premultiplied?1:0,data):
      await Kernel.call(1,'0',0,0,0,data);
    return Kernel.check(r).fields[1];
  }
  static size(id: string):Size {
    const r=Kernel.check(native.inspect(3,id,0));
    return new Size(Kernel.num(r,2),Kernel.num(r,3));
  }
  static async edit(id: string,plan: Plan,reset: boolean=false):Promise<void> {
    Kernel.check(await Kernel.call(4,id,reset?1:2,0,0,Kernel.encode(JSON.stringify(plan))));
  }
  static async prepare(id:string,mode:number):Promise<string> {
    return Kernel.check(await Kernel.call(7,id,mode,mode===1?0:960)).fields[1];
  }
  static async original(id:string):Promise<image.PixelMap> {
    const p=new Plan();
    p.encoding.format='png';p.encoding.quality=undefined;p.encoding.matte=undefined;p.encoding.effort='balanced';
    const j=Kernel.check(await Kernel.call(18,id,2,960,0,Kernel.encode(JSON.stringify(p)))).fields[1];
    try {
      Kernel.check(await Kernel.call(10,j));
      return Kernel.pixel(await Kernel.read(j));
    }finally{Kernel.release(j);}
  }
  static release(id:string):void {if(id!=='0')native.inspect(17,id,0);}
  static cancel(id:string):void {if(id!=='0')native.inspect(14,id,0);}
  static poll(id:string):Progress {
    const f=native.inspect(13,id,0).fields;
    return new Progress(Number(f[1]),Number(f[2]),Number(f[3]),Number(f[4]),Number(f[5]));
  }
  static item(id:string,index:number):string[]{return native.inspect(16,id,index).fields;}
  static async read(id:string,slot:number=0):Promise<Product>{
    const info=Kernel.check(native.inspect(15,id,slot));
    const length=Kernel.num(info,4);
    if(length<1||length>Kernel.caps().pdf)throw new CoreError(22);
    const result=Kernel.check(await Kernel.call(19,id,slot,length));
    return new Product(Kernel.num(info,1),new Size(Kernel.num(info,2),Kernel.num(info,3)),Kernel.num(info,5),result.bytes);
  }
  static async pixel(product:Product):Promise<image.PixelMap>{
    if(product.format===4){
      const info:image.InitializationOptions={size:{width:product.size.width,height:product.size.height},
        srcPixelFormat:image.PixelMapFormat.RGBA_8888,pixelFormat:image.PixelMapFormat.RGBA_8888,alphaType:image.AlphaType.UNPREMUL,editable:false};
      return image.createPixelMap(product.bytes,info);
    }
    const src=image.createImageSource(product.bytes);
    try {return await src.createPixelMap();}finally{await src.release();}
  }
}
