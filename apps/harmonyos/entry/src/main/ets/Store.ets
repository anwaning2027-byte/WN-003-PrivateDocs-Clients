import { image } from '@kit.ImageKit';
import { BatchLine, Caps, CoreError, Encoding, Page, Paper, PdfPagePlan, PdfPlan, Pending, PickMode,
  Plan, Product, Progress, AppScreen, Source, Target, Tool, Mark, civilDate, errorText } from './Domain';
import { Kernel } from './Kernel';
import { Platform } from './Platform';
import { Scenario } from './Design';
import { PRIVACY_POLICY_VERSION } from './PrivacyPolicy';

@Observed
export class Store {
  screen:AppScreen=AppScreen.Privacy;
  tool:Tool=Tool.Mask;
  cap?:Caps;
  plan:Plan=new Plan();
  batchPlan:Plan=new Plan();
  source?:Source;
  original?:image.PixelMap;
  preview?:image.PixelMap;
  before?:image.PixelMap;
  after?:image.PixelMap;
  originalVisible:boolean=false;
  selectedRegion:number=-1;
  result?:Product;
  resultMap?:image.PixelMap;
  resultPage:number=0;
  saved:boolean=false;
  shared:boolean=false;
  notice:string='';
  busy:boolean=false;
  progress:Progress=new Progress();
  mode:PickMode=PickMode.Single;
  scenario?:Scenario;
  pending:Pending[]=[];
  pages:Page[]=[];
  paper:Paper=new Paper();
  removed?:Page;
  removedAt:number=0;
  batchSources:Source[]=[];
  lines:BatchLine[]=[];
  batchSnapshot?:Plan;
  cached:string='';
  ratioConsent:string='';
  ratioPending:boolean=false;
  ratioCompare:boolean=false;
  targetFailed:boolean=false;
  pageKey:string='';
  origin:AppScreen=AppScreen.Editor;
  canUndo:boolean=false;
  canRedo:boolean=false;
  foreground:boolean=true;
  privacyAccepted:boolean=false;
  firstRunPrivacy:boolean=true;
  declined:boolean=false;
  private disposed:boolean=false;
  private session:string='0';
  private job:string='0';
  private cancelEarly:boolean=false;
  private past:Plan[]=[];
  private future:Plan[]=[];
  platform?:Platform;

  async start(platform:Platform):Promise<void>{
    // Window reattachment must not purge session files or reset navigation.
    if(this.platform || this.disposed)return;
    this.platform=platform;
    await this.guard(async()=>{
      if(await platform.hasAcceptedPrivacy(PRIVACY_POLICY_VERSION))await this.enter(platform,false);
    });
  }
  private async guard(action:()=>Promise<void>):Promise<void>{
    if(this.busy||this.disposed)return;
    this.busy=true;this.cancelEarly=false;this.progress=new Progress();
    const timer=setInterval(()=>{
      if(this.job!=='0')this.progress=Kernel.poll(this.job);
    },140);
    try{await action();}
    catch(e){
      if(e instanceof CoreError&&(e.status===31||e.status===32))this.targetFailed=true;
      else if(e instanceof CoreError)this.notice=errorText(e.status);
      else this.notice='系统文件操作未完成。请检查权限、下载状态或可用空间。';
    }
    finally{clearInterval(timer);this.busy=false;this.job='0';if(this.disposed)this.dispose();}
  }
  go(screen:AppScreen):void{this.originalVisible=false;this.screen=screen;}
  private async enter(platform:Platform,explicit:boolean):Promise<void>{
    await platform.start();
    const limits=Kernel.caps();
    if(explicit)await platform.acceptPrivacy(PRIVACY_POLICY_VERSION);
    this.cap=limits;this.privacyAccepted=true;this.firstRunPrivacy=false;
    this.go(AppScreen.Home);
  }
  async acceptPrivacy():Promise<void>{
    const platform=this.platform;
    if(!platform||!this.firstRunPrivacy||this.declined||!this.foreground)return;
    await this.guard(async()=>{await this.enter(platform,true);});
  }
  declinePrivacy():void{
    if(this.firstRunPrivacy&&!this.busy)this.declined=true;
  }
  setForeground(foreground:boolean):void{
    this.foreground=foreground;
    if(!foreground)this.originalVisible=false;
  }
  // A transient background signal during folding isn't an explicit cancellation.
  dispose():void{
    this.disposed=true;
    if(this.busy){this.cancel();return;}
    this.releaseEditor();this.newPdf();this.platform=undefined;
  }
  cancel():void{this.cancelEarly=true;Kernel.cancel(this.job);}
  private bind(job:string):void{this.job=job;if(this.cancelEarly||this.disposed)Kernel.cancel(job);}
  async pick(photo:boolean):Promise<void>{
    const cap=this.cap,p=this.platform;
    if(!cap||!p)return;
    await this.guard(async()=>{
      const remain=cap.items-(this.mode===PickMode.Pdf?this.pages.length:this.mode===PickMode.Batch?this.batchSources.length:0);
      if(remain<1)throw new CoreError(22);
      const uris=await p.choose(photo,this.mode!==PickMode.Single,remain);
      if(this.cancelEarly||!uris.length)return;
      const count=this.mode===PickMode.Single?1:remain;
      if(uris.length>count)throw new CoreError(22);
      const items:Pending[]=[], rejected:string[]=[];
      for(let i=0;i<uris.length;i++){
        if(this.cancelEarly)return;
        try{items.push(await p.pick(uris[i],'所选图片 '+(i+1),cap));}
        catch(e){
          if(this.mode===PickMode.Single)throw e as Error;
          rejected.push('第 '+(i+1)+' 项：'+(e instanceof CoreError?errorText(e.status):'无法读取文件。'));
        }
      }
      if(this.cancelEarly)return;
      if(items.some(i=>!cap.fits(i.original)))this.pending=items;
      else if(items.length>0)await this.accept(items,0);
      if(rejected.length>0)this.reportRejected(rejected);
    });
  }
  async sample():Promise<void>{
    if(!this.cap||!this.platform)return;
    const p=this.platform,cap=this.cap;
    this.mode=PickMode.Single;this.scenario=undefined;
    await this.guard(async()=>{await this.accept([await p.sample('document',cap)],0);});
  }
  async approveImport(factor:number):Promise<void>{
    const list=this.pending;this.pending=[];
    await this.guard(async()=>{await this.accept(list,factor);});
  }
  private async accept(items:Pending[],factor:number):Promise<void>{
    const cap=this.cap,p=this.platform;
    if(!cap||!p)return;
    const rejected:string[]=[];
    for(let i=0;i<items.length;i++){
      const item=items[i];
      if(this.cancelEarly)throw new CoreError(28);
      const adapted=await p.ingest(item,cap.fits(item.original)?undefined:cap.legal(item.original,factor),cap,this.mode!==PickMode.Single)
        .catch((e: Error)=>{
          if(this.mode===PickMode.Single||e instanceof CoreError&&e.status===28)throw e as Error;
          rejected.push('第 '+(i+1)+' 项：'+(e instanceof CoreError?errorText(e.status):'无法读取文件。'));
          return undefined;
        });
      if(adapted===undefined)continue;
      if(this.cancelEarly){Kernel.release(adapted.session);await adapted.thumbnail.release();throw new CoreError(28);}
      if(this.mode===PickMode.Single){
        const first=new Plan();
        first.encoding=new Encoding(this.scenario?.format??(adapted.source.alpha?'png':'jpeg'));
        if(this.scenario?.text){first.watermark=new Mark(this.scenario.text);first.watermark.date=civilDate();}
        await this.install(adapted.source,adapted.session,adapted.thumbnail,first);
      }else if(this.mode===PickMode.Pdf){
        Kernel.release(adapted.session);
        const plan=new Plan();plan.encoding=new Encoding('png');
        this.pages=this.pages.concat(new Page(adapted.source,plan,adapted.thumbnail));
        this.go(AppScreen.Pdf);
      }else{
        Kernel.release(adapted.session);
        await adapted.thumbnail.release();
        this.batchSources=this.batchSources.concat(adapted.source);
        this.go(AppScreen.Batch);
      }
    }
    if(rejected.length>0)this.reportRejected(rejected);
  }
  private reportRejected(rejected:string[]):void{
    this.notice='有 '+rejected.length+' 张图片未导入。\n'+rejected.slice(0,3).join('\n');
  }
  private async install(s:Source,id:string,thumb:image.PixelMap,plan:Plan):Promise<void>{
    try{await Kernel.edit(id,plan,true);if(this.cancelEarly)throw new CoreError(28);}catch(e){Kernel.release(id);await thumb.release();throw e as Error;}
    // Keep the previous result usable until replacement input is accepted.
    if(this.mode===PickMode.Single)this.releaseEditor();
    this.source=s;this.session=id;this.original=thumb;this.preview=thumb;this.plan=plan;
    this.past=[];this.future=[];this.canUndo=false;this.canRedo=false;this.clearCache();
    this.tool=plan.watermark?Tool.Water:Tool.Mask;
    this.go(AppScreen.Editor);
    // Kernel.original already returned the identical 960 px PNG for an unedited image.
    if(plan.watermark||plan.regions.length>0)await this.refresh();
  }
  private clearCache():void{
    this.cached='';this.ratioConsent='';
    this.before?.release();this.after?.release();this.before=undefined;this.after=undefined;
  }
  private releasePreview():void{
    if(this.preview!==this.original)this.preview?.release();
    this.preview=undefined;
  }
  releaseEditor():void{
    Kernel.release(this.session);this.session='0';
    this.releasePreview();
    this.original?.release();this.original=undefined;
    this.source=undefined;this.selectedRegion=-1;this.pageKey='';this.originalVisible=false;this.result=undefined;
    this.resultMap?.release();this.resultMap=undefined;this.clearCache();
  }
  async editPage(page:Page):Promise<void>{
    const p=this.platform,cap=this.cap;
    if(!p||!cap)return;
    await this.guard(async()=>{
      this.releaseEditor();
      const session=await Kernel.open(await p.fileBytes(page.source.path,cap.input));
      let thumbnail:image.PixelMap;
      try{thumbnail=await Kernel.original(session);}catch(e){Kernel.release(session);throw e as Error;}
      this.pageKey=page.source.path;
      await this.install(page.source,session,thumbnail,page.plan.clone());
    });
  }
  donePage():void{
    if(this.busy||!this.pageKey||!this.preview)return;
    const key=this.pageKey, bitmap=this.preview;
    this.pages=this.pages.map(p=>{
      if(p.source.path!==key)return p;
      p.thumb?.release();return new Page(p.source,this.plan.clone(),bitmap);
    });
    if(this.preview===this.original)this.original=undefined;
    this.preview=undefined;
    this.releaseEditor();this.go(AppScreen.Pdf);
  }
  async edit(next:Plan):Promise<void>{
    if(JSON.stringify(this.plan)===JSON.stringify(next))return;
    await this.guard(async()=>{
      await Kernel.edit(this.session,next);
      this.past.push(this.plan);
      if(this.past.length>31)this.past.shift();
      this.future=[]; this.plan=next;
      this.canUndo=true;this.canRedo=false;this.clearCache();
      await this.refresh();
    });
  }
  async step(undo:boolean):Promise<void>{
    await this.guard(async()=>{
      if((undo&&this.past.length===0)||(!undo&&this.future.length===0))return;
      Kernel.check(await Kernel.call(5,this.session,undo?1:2));
      if(undo){this.future.push(this.plan);this.plan=this.past.pop() as Plan;}
      else{this.past.push(this.plan);this.plan=this.future.pop() as Plan;}
      this.canUndo=this.past.length>0;this.canRedo=this.future.length>0;this.clearCache();
      await this.refresh();
    });
  }
  async retryPreview():Promise<void>{
    if(this.screen!==AppScreen.Editor||!this.source||this.preview)return;
    await this.guard(async()=>{await this.refresh();});
  }
  private async refresh():Promise<void>{
    this.releasePreview();
    const draft=this.plan.clone();
    draft.target=undefined;draft.output_size=undefined;draft.encoding=new Encoding('png');
    const j=Kernel.check(await Kernel.call(18,this.session,2,960,0,Kernel.encode(JSON.stringify(draft)))).fields[1];
    this.bind(j);
    try{
      Kernel.check(await Kernel.call(10,j));
      const next=await Kernel.pixel(await Kernel.read(j));
      if(this.cancelEarly){await next.release();throw new CoreError(28);}
      this.releasePreview();
      this.preview=next;
    }finally{Kernel.release(j);this.job='0';}
  }
  movePage(from:number,to:number):void{
    if(from<0||to<0||from>=this.pages.length||to>=this.pages.length||to===from)return;
    const reordered=this.pages.slice();
    const moved=reordered.splice(from,1)[0];
    reordered.splice(to,0,moved);
    this.pages=reordered;
  }
  dropPage(index:number):void{
    if(index<0||index>=this.pages.length)return;
    this.removed?.thumb?.release();
    this.removed=this.pages[index];this.removedAt=index;
    this.pages=this.pages.filter((_p,i)=>i!==index);
  }
  undoDrop():void{
    const page=this.removed;if(!page)return;
    const all=this.pages.slice();all.splice(Math.min(this.removedAt,all.length),0,page);this.pages=all;this.removed=undefined;
  }
  newPdf():void{
    this.pages.forEach(p=>p.thumb?.release());this.removed?.thumb?.release();this.removed=undefined;
    this.pages=[];this.paper=new Paper();this.go(AppScreen.Pdf);
  }
  private async showProduct(product:Product,origin:AppScreen):Promise<void>{
    this.resultMap?.release();this.resultMap=undefined;
    this.result=product;this.resultPage=0;this.saved=false;this.shared=false;this.origin=origin;
    try {
      this.resultMap=product.format===5?await this.platform?.pdfPage(product,0):await Kernel.pixel(product);
    }catch(_e){this.notice='预览暂不可用。已经校验的副本仍可保存。';}
  }
  async exportImage(compare:boolean,approve:boolean=false):Promise<void>{
    const source=this.source;if(this.busy||!source||!this.preview||this.session==='0')return;
    const stamp=JSON.stringify(this.plan), size=this.plan.output_size;
    if(size&&Math.abs((size.width/size.height)/(source.size.width/source.size.height)-1)>.012&&this.ratioConsent!==stamp&&!approve){
      this.ratioPending=true;this.ratioCompare=compare;return;
    }
    if(approve)this.ratioConsent=stamp;
    if(this.result&&this.cached===stamp){if(!compare)this.go(AppScreen.Result);return;}
    await this.guard(async()=>{
      const j=await Kernel.prepare(this.session,compare?3:1);
      this.bind(j);
      try{
        Kernel.check(await Kernel.call(10,j));
        const result=await Kernel.read(j);
        if(this.cancelEarly)throw new CoreError(28);
        if(compare){
          this.before=await Kernel.pixel(await Kernel.read(j,1));
          this.after=await Kernel.pixel(await Kernel.read(j,2));
        }
        await this.showProduct(result,AppScreen.Editor);
        if(this.cancelEarly){this.clearCache();throw new CoreError(28);}
        this.cached=stamp;
        if(!compare)this.go(AppScreen.Result);
      }finally{Kernel.release(j);this.job='0';}
    });
  }
  async recover(resize:boolean):Promise<void>{
    const p=this.plan.clone();
    if(resize){p.output_size=undefined;p.target=new Target(p.target?.max_kb??200,true);}
    else p.target=undefined;
    await this.edit(p);
    if(JSON.stringify(p)===JSON.stringify(this.plan))await this.exportImage(false);
  }
  async generatePdf():Promise<void>{
    if(!this.pages.length)return;
    await this.guard(async()=>{
      const plan=new PdfPlan(this.paper,this.pages.map((p,i)=>new PdfPagePlan(i,p.plan)));
      const j=Kernel.check(await Kernel.call(8,'0',0,0,0,Kernel.encode(JSON.stringify(plan)))).fields[1];
      this.bind(j);
      try{
        const r=await Kernel.call(11,j,0,0,0,new ArrayBuffer(0),this.pages.map(p=>p.source.path));
        const code=Kernel.num(r,0);
        if(code!==0){
          const completed=Kernel.poll(j).done;
          const page=completed<this.pages.length&&![28,30,36].includes(code)?'第 '+(completed+1)+' 页：':'';
          throw new Error(page+errorText(code)+' 整份 PDF 未交付。');
        }
        await this.showProduct(await Kernel.read(j),AppScreen.Pdf);
        this.go(AppScreen.Result);
      }finally{Kernel.release(j);this.job='0';}
    });
  }
  async viewPage(index:number):Promise<void>{
    const product=this.result,p=this.platform;
    if(!product||!p||index<0||index>=product.pages||product.format!==5)return;
    await this.guard(async()=>{
      const preview=await p.pdfPage(product,index);
      this.resultMap?.release();this.resultMap=preview;this.resultPage=index;
    });
  }
  async save():Promise<void>{
    const r=this.result,p=this.platform;
    if(!r||!p||this.saved)return;
    await this.guard(async()=>{this.saved=await p.save(r);});
  }
  async share():Promise<void>{
    const r=this.result,p=this.platform;
    if(!r||!p)return;
    await this.guard(async()=>{await p.share(r);this.shared=true;});
  }
  async shareBatch(line:BatchLine):Promise<void>{
    const platform=this.platform;
    if(!platform||!line.saved)return;
    await this.guard(async()=>{await platform.sharePath(line.saved,line.saved.split('.').pop()??'jpg');});
  }
  async batch(folder:string,retry:boolean=false):Promise<void>{
    const p=this.platform;
    if(!p)return;
    await this.guard(async()=>{
      const list=retry?this.lines.filter(l=>l.outcome===2&&!l.saved).map(l=>l.source):this.batchSources;
      if(!list.length)return;
      const plan=retry?this.batchSnapshot??this.batchPlan:this.batchPlan;
      const size=plan.output_size;
      if(size&&list.some(s=>Math.abs((size.width/size.height)/(s.size.width/s.size.height)-1)>.012)){
        this.notice='指定宽高会改变部分来源比例。请改用保持尺寸或允许等比缩小。';return;
      }
      this.batchSnapshot=plan.clone();
      if(!retry)this.lines=list.map(s=>new BatchLine(s));
      const dest=await p.outputFolder(folder);
      const j=Kernel.check(await Kernel.call(9,'0',list.length,0,0,Kernel.encode(JSON.stringify(plan)))).fields[1];
      this.bind(j);this.go(AppScreen.Queue);
      try{
        const result=await Kernel.call(12,j,0,0,0,new ArrayBuffer(0),list.map(s=>s.path),dest);
        const code=Kernel.num(result,0);
        this.progress=Kernel.poll(j);
        const rows=list.map((_s,i)=>Kernel.item(j,i));
        if(code!==0&&code!==28&&!rows.some(r=>Number(r[0])===0))throw new CoreError(code);
        this.lines=this.lines.map(line=>{
          const pos=list.findIndex(s=>s.path===line.source.path);
          if(pos<0)return line;
          const r=rows[pos],outcome=Number(r[0])===0?Number(r[1]):4;
          const format=Number(r[3]),ext=format===1?'png':format===2?'jpg':'webp';
          return new BatchLine(line.source,outcome,Number(r[2]),outcome===1?dest+'/'+String(pos+1).padStart(3,'0')+'.'+ext:'');
        });
      }finally{Kernel.release(j);this.job='0';}
    });
  }
}
