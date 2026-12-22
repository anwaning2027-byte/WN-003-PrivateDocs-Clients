import { common } from '@kit.AbilityKit';
import { fileIo as fs, fileUri, picker } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { image } from '@kit.ImageKit';
import { colorSpaceManager } from '@kit.ArkGraphics2D';
import { systemShare } from '@kit.ShareKit';
import { preferences, uniformTypeDescriptor as utd } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { pdfService } from '@kit.PDFKit';
import { Caps, CoreError, Encoding, Pending, Plan, Product, Size, Source } from './Domain';
import { Kernel } from './Kernel';
import { orientationValue } from './ImportOrientation';

export class Imported {
  source: Source;
  session: string;
  thumbnail: image.PixelMap;

  constructor(source: Source, session: string, thumbnail: image.PixelMap) {
    this.source = source;
    this.session = session;
    this.thumbnail = thumbnail;
  }
}
class DecodedPixels {
  alpha: boolean;
  size: Size;
  premultiplied: boolean;
  bytes?: ArrayBuffer;

  constructor(alpha: boolean, size: Size, premultiplied: boolean, bytes?: ArrayBuffer) {
    this.alpha = alpha;
    this.size = size;
    this.premultiplied = premultiplied;
    this.bytes = bytes;
  }
}
export class Platform {
  private root: string;
  context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
    this.root=context.cacheDir+'/privatedocs-session';
  }
  async start():Promise<void>{
    try {await fs.mkdir(this.root,true);}catch(_e){}
    for(const name of await fs.listFile(this.root)){
      if(/^[0-9a-f-]+\.(input|png|pdf|jpg|webp)$/.test(name)){
        try{await fs.unlink(this.root+'/'+name);}catch(_e){}
      }
    }
  }
  async hasAcceptedPrivacy(policyVersion:string):Promise<boolean>{
    const store=await preferences.getPreferences(this.context,'privatedocs-privacy');
    return (await store.get('explicitConsentPolicyV2',''))===policyVersion;
  }
  async acceptPrivacy(policyVersion:string):Promise<void>{
    const store=await preferences.getPreferences(this.context,'privatedocs-privacy');
    await store.put('explicitConsentPolicyV2',policyVersion);
    await store.flush();
  }
  private temp(extension:string):string{
    return this.root+'/'+util.generateRandomUUID()+'.'+extension;
  }
  async choose(photo:boolean,multiple:boolean,max:number):Promise<string[]>{
    if(photo){
      const options=new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType=photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber=multiple?max:1;
      return (await new photoAccessHelper.PhotoViewPicker().select(options)).photoUris;
    }
    const options=new picker.DocumentSelectOptions();
    options.maxSelectNumber=multiple?max:1;
    return new picker.DocumentViewPicker(this.context).select(options);
  }
  async fileBytes(uri:string,cap:number):Promise<ArrayBuffer>{
    try{
      return await this.readAuthorized(uri,cap);
    }catch(e){
      if(e instanceof CoreError)throw e as Error;
      throw new CoreError(33);
    }
  }
  private async readAuthorized(uri:string,cap:number):Promise<ArrayBuffer>{
    const fd=await fs.open(uri,fs.OpenMode.READ_ONLY);
    try{
      const size=(await fs.stat(fd.fd)).size;
      if(size<=0)throw new CoreError(33);
      if(size>cap)throw new CoreError(22);
      const result=new Uint8Array(size);
      let used=0;
      while(used<size){
        const buffer=new ArrayBuffer(Math.min(65536,size-used));
        const n=await fs.read(fd.fd,buffer);
        if(n<=0||n>buffer.byteLength)throw new CoreError(33);
        result.set(new Uint8Array(buffer,0,n),used);used+=n;
      }
      if(await fs.read(fd.fd,new ArrayBuffer(1))!==0)throw new CoreError(33);
      return result.buffer;
    }finally{await fs.close(fd);}
  }
  async put(path:string,bytes:ArrayBuffer,existing:boolean=false):Promise<void>{
    const f=await fs.open(path,fs.OpenMode.WRITE_ONLY | (existing?fs.OpenMode.TRUNC:fs.OpenMode.CREATE|fs.OpenMode.TRUNC));
    try {
      let offset=0;
      while(offset<bytes.byteLength){
        const position=await fs.write(f.fd,bytes.slice(offset,Math.min(offset+65536,bytes.byteLength)));
        if(position<=0)throw new CoreError(34);
        offset+=position;
      }
      await fs.fsync(f.fd);
    }finally{await fs.close(f);}
  }
  async pick(uri:string,name:string,cap:Caps):Promise<Pending>{
    const path=this.temp('input');
    try{
      await this.put(path,await this.fileBytes(uri,cap.input));
      return await this.inspect(path,name,cap);
    }catch(e){
      try{await fs.unlink(path);}catch(_e){}
      throw e as Error;
    }
  }
  async sample(name:string,cap:Caps):Promise<Pending>{
    if(!['document','employment','rental','chat'].includes(name))throw new CoreError(16);
    const data=await this.context.resourceManager.getRawFileContent('runtime/samples/'+name+'.png');
    if(data.byteLength>cap.input)throw new CoreError(22);
    const path=this.temp('png');
    await this.put(path,data.buffer.slice(data.byteOffset,data.byteOffset+data.byteLength));
    return this.inspect(path,'虚构资料示例',cap);
  }
  private async inspect(path:string,name:string,cap:Caps):Promise<Pending>{
    const data=await this.fileBytes(path,cap.input);
    const format=this.inputFormat(data);
    let src:image.ImageSource|undefined=undefined;
    try{
      src=image.createImageSource(data);
      const info=await src.getImageInfo();
      const heic=format==='heic';
      if((await src.getFrameCount())!==1)throw new CoreError(17);
      const w=info.size.width,h=info.size.height;
      if(w<=0||h<=0)throw new CoreError(18);
      const needsResize=!cap.fits(new Size(w,h));
      if(format==='webp'&&needsResize&&this.webpHasExif(data))throw new CoreError(19);
      // The encoded path leaves EXIF validation and the oriented size to Rust.
      const orientation=(heic||(needsResize&&format!=='webp'))?await this.orientation(src):1;
      return new Pending(name,path,orientation>=5?new Size(h,w):new Size(w,h),orientation,heic);
    }catch(e){
      if(e instanceof CoreError)throw e as Error;
      throw new CoreError(format==='heic'?-101:18);
    }finally{if(src)await src.release();}
  }
  private inputFormat(input:ArrayBuffer):string{
    const h=new Uint8Array(input);
    if(h.length>=3&&h[0]===255&&h[1]===216&&h[2]===255)return 'jpeg';
    if(h.length>=8&&h[0]===137&&h[1]===80&&h[2]===78&&h[3]===71&&h[4]===13&&h[5]===10&&h[6]===26&&h[7]===10)return 'png';
    const four=(index:number):string=>String.fromCharCode(h[index],h[index+1],h[index+2],h[index+3]);
    if(h.length>=12&&four(0)==='RIFF'&&four(8)==='WEBP')return 'webp';
    if(h.length>=16&&four(4)==='ftyp'){
      const primary=four(8);
      if(['heic','heix','hevc','hevx','mif1','msf1'].includes(primary))return 'heic';
    }
    throw new CoreError(16);
  }
  private webpHasExif(data:ArrayBuffer):boolean{
    const view=new DataView(data);
    for(let offset=12;offset+8<=view.byteLength;){
      if(view.getUint32(offset)===0x45584946)return true; // EXIF
      const size=view.getUint32(offset+4,true);
      const next=offset+8+size+(size%2);
      if(next>view.byteLength)throw new CoreError(18);
      offset=next;
    }
    return false;
  }
  private async orientation(src:image.ImageSource):Promise<number>{
    const options:image.ImagePropertyOptions={index:0,defaultValue:'1'};
    try{
      return orientationValue(await src.getImageProperty(image.PropertyKey.ORIENTATION,options));
    }catch(_e){throw new CoreError(19);}
  }
  private async orient(map:image.PixelMap,orientation:number):Promise<void>{
    if(orientation===2||orientation===5||orientation===7)await map.flip(true,false);
    if(orientation===4)await map.flip(false,true);
    if(orientation===3)await map.rotate(180);
    if(orientation===6||orientation===7)await map.rotate(90);
    if(orientation===5||orientation===8)await map.rotate(270);
  }
  async ingest(p:Pending,target:Size|undefined,cap:Caps,forMulti:boolean):Promise<Imported>{
    const desired=target??p.original;
    if(!cap.fits(desired))throw new CoreError(22);
    const data=await this.fileBytes(p.path,cap.input);
    const adapted=p.heic||target!==undefined;
    let session=adapted?'0':await Kernel.open(data);
    let file=p.path;
    let actualAlpha=false;
    try{
      if(!adapted&&this.inputFormat(data)==='jpeg'){
        const size=Kernel.size(session);
        return new Imported(new Source(p.name,file,size,size,false),session,await Kernel.original(session));
      }
      const src=image.createImageSource(data);
      let pixels:DecodedPixels;
      try{pixels=await this.readPixels(src,p,desired,cap,adapted);}
      finally{await src.release();}
      actualAlpha=pixels.alpha;
      if(pixels.bytes)session=await Kernel.open(pixels.bytes,pixels.size,pixels.premultiplied);
      if(adapted&&forMulti){
        const plan=new Plan();plan.encoding=new Encoding('png');
        const job=Kernel.check(await Kernel.call(18,session,1,0,0,Kernel.encode(JSON.stringify(plan)))).fields[1];
        try{
          Kernel.check(await Kernel.call(10,job));
          const png=await Kernel.read(job);
          if(png.bytes.byteLength>cap.input)throw new CoreError(22);
          file=this.temp('png');
          await this.put(file,png.bytes);
        }finally{Kernel.release(job);}
      }
      const size=Kernel.size(session);
      return new Imported(new Source(p.name,file,adapted?p.original:size,size,actualAlpha),session,await Kernel.original(session));
    }catch(e){
      Kernel.release(session);
      if(file!==p.path){try{await fs.unlink(file);}catch(_e){}}
      if(e instanceof CoreError)throw e as Error;
      throw new CoreError(p.heic?-101:18);
    }
  }
  private async readPixels(src:image.ImageSource,p:Pending,desired:Size,cap:Caps,adapted:boolean):Promise<DecodedPixels>{
    const options:image.DecodingOptions={desiredSize:p.orientation>=5?
      {width:desired.height,height:desired.width}:{width:desired.width,height:desired.height},
      desiredPixelFormat:image.PixelMapFormat.RGBA_8888,editable:adapted};
    const map=await src.createPixelMap(options);
    try{
      if(adapted){
        await this.orient(map,p.orientation);
        try{
          if(map.getColorSpace().getColorSpaceName()!==colorSpaceManager.ColorSpace.SRGB){
            await map.applyColorSpace(colorSpaceManager.create(colorSpaceManager.ColorSpace.SRGB));
            if(map.getColorSpace().getColorSpaceName()!==colorSpaceManager.ColorSpace.SRGB)throw new CoreError(21);
          }
        }catch(_e){throw new CoreError(21);}
      }
      const info=await map.getImageInfo(),size=new Size(info.size.width,info.size.height);
      if(info.pixelFormat!==image.PixelMapFormat.RGBA_8888)throw new CoreError(17);
      if(!cap.fits(size)||size.area()*4>cap.raw||map.getPixelBytesNumber()!==size.area()*4)throw new CoreError(22);
      const alpha=info.alphaType;
      if(adapted){
        if(size.width!==desired.width||size.height!==desired.height)throw new CoreError(19);
        if(alpha!==image.AlphaType.PREMUL&&alpha!==image.AlphaType.UNPREMUL&&alpha!==image.AlphaType.OPAQUE)throw new CoreError(17);
      }
      if(!adapted&&alpha===image.AlphaType.OPAQUE)return new DecodedPixels(false,size,false);
      const pixels=new ArrayBuffer(size.area()*4);
      await map.readPixelsToBuffer(pixels);
      const rgba=new Uint8Array(pixels);
      let transparent=false;
      for(let i=3;i<rgba.length;i+=4){if(rgba[i]!==255){transparent=true;break;}}
      return new DecodedPixels(transparent,size,alpha===image.AlphaType.PREMUL,adapted?pixels:undefined);
    }finally{await map.release();}
  }
  async outputFolder(name:string):Promise<string>{
    if(name!=='copies'&&name!=='delivery')throw new CoreError(1);
    const path=this.context.filesDir+'/privatedocs-'+name+'/'+util.generateRandomUUID();
    await fs.mkdir(path,true);
    return path;
  }
  async save(product:Product):Promise<boolean>{
    const options=new picker.DocumentSaveOptions();
    options.newFileNames=['隐私文档.'+product.extension()];
    const choices=await new picker.DocumentViewPicker(this.context).save(options);
    if(!choices.length)return false;
    await this.put(choices[0],product.bytes,true);
    return true;
  }
  async share(product:Product):Promise<void>{
    const path=this.temp(product.extension());
    await this.put(path,product.bytes);
    await this.sharePath(path,product.extension());
  }
  async sharePath(path:string,extension:string):Promise<void>{
    const u=utd.getUniformDataTypeByFilenameExtension('.'+extension);
    const data=new systemShare.SharedData({utd:u,uri:fileUri.getUriFromPath(path)});
    await new systemShare.ShareController(data).show(this.context,{
      selectionMode:systemShare.SelectionMode.SINGLE,previewMode:systemShare.SharePreviewMode.DETAIL
    });
  }
  async pdfPage(product:Product,index:number):Promise<image.PixelMap>{
    const path=this.temp('pdf');
    await this.put(path,product.bytes);
    const document=new pdfService.PdfDocument();
    let loaded=false;
    try{
      if(document.loadDocument(path,'')!==pdfService.ParseResult.PARSE_SUCCESS)throw new CoreError(30);
      loaded=true;
      const page=document.getPage(index);
      try{return page.getPagePixelMap();}finally{page.release();}
    }finally{
      try{if(loaded)document.releaseDocument();}
      finally{await fs.unlink(path);}
    }
  }
  async license():Promise<string>{
    const names=['MIT.txt','OFL-NotoSansSC.txt','LICENSE-ICC.txt','DEPENDENCIES.txt'];
    const texts:string[]=[];
    const decoder=util.TextDecoder.create('utf-8');
    for(const n of names)texts.push(decoder.decodeToString(await this.context.resourceManager.getRawFileContent('runtime/licenses/'+n)));
    texts.push(decoder.decodeToString(await this.context.resourceManager.getRawFileContent('rust_notices.txt')));
    return texts.join('\n\n');
  }
}
