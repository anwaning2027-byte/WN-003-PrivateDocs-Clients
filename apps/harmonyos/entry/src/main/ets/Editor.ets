import { Palette, canvasColor } from './Design';
import { AppScreen, Encoding, Effect, Mark, Plan, RectPx, Region, Size, Target, Tool, civilDate } from './Domain';
import { Store } from './Store';
import { changeMask, edgeAnchor, hitMask, maskHandles, MaskTarget } from './MaskGeometry';

@Component
export struct NumericField {
  @Prop label:string='';
  @Prop @Watch('syncValue') value:number=0;
  @Prop min:number=0;
  @Prop max:number=4096;
  @Prop palette:Palette=new Palette();
  @State text:string='';
  commit:(n:number)=>void=(_n:number):void=>{};
  aboutToAppear():void{this.syncValue();}
  syncValue():void{this.text=String(this.value);}
  build(){
    Row({space:8}){
      TextInput({text:this.text,placeholder:this.label}).type(InputType.Number).height(48).layoutWeight(1)
        .onChange((v:string)=>{this.text=v;}).accessibilityText(this.label)
      Button('应用').height(44).accessibilityText('应用'+this.label)
        .onClick(()=>{
          const n=Number(this.text);
          if(this.text.length&&Number.isInteger(n)&&n>=this.min&&n<=this.max)this.commit(n);
          else this.syncValue();
        })
    }.width('100%')
  }
}
@Component
export struct HiddenPanel {
  @Prop palette:Palette=new Palette();
  build(){
    Column({space:8}){
      Text('正式副本始终执行受支持的隐藏信息清理。').fontWeight(FontWeight.Bold).fontColor(this.palette.text)
      Text('范围包括受支持的位置、设备、拍摄日期、EXIF、XMP、注释、缩略图及未经允许的容器扩展。').fontColor(this.palette.muted)
      Text('保留格式必要结构和规定色彩配置。可见的文字、号码和二维码需要手动遮挡。').fontColor(this.palette.muted)
    }.alignItems(HorizontalAlign.Start).width('100%').padding(14).borderRadius(18).backgroundColor(this.palette.surface)
  }
}
// Bind option state directly. A positional @Builder boolean is just a snapshot.
@Component
export struct ChoiceChip {
  @Prop label:string='';
  @Prop active:boolean=false;
  @Prop palette:Palette=new Palette();
  action:()=>void=():void=>{};
  build(){
    Button((this.active?'✓ ':'')+this.label,{type:ButtonType.Normal})
      .height(44).borderRadius(9).padding({left:12,right:12})
      .backgroundColor(this.active?this.palette.accent:this.palette.background)
      .fontColor(this.active?Color.White:this.palette.text)
      .border({width:1,color:this.active?this.palette.accent:this.palette.border})
      .accessibilityDescription(this.active?'已选中':'未选中').onClick(()=>this.action())
  }
}
@Component
export struct PlanPanel {
  @Prop plan:Plan=new Plan();
  @Prop tool:Tool=Tool.Water;
  @Prop palette:Palette=new Palette();
  @Prop source:Size=new Size(1200,900);
  @Prop edge:number=4096;
  @Prop alpha:boolean=false;
  @Prop batch:boolean=false;
  @State lock:boolean=true;
  @State more:boolean=false;
  @State resize:boolean=false;
  @State custom:boolean=false;
  @State markText:string='';
  @State dateText:string='';
  @State who:string='';
  @State purpose:string='';
  commit:(plan:Plan)=>void=(_value:Plan):void=>{};
  estimate:()=>void=():void=>{};

  private mark(update:(mark:Mark)=>void):void{
    const p=this.plan.clone(),m=p.watermark??new Mark();
    update(m);p.watermark=m;this.commit(p);
  }
  private format(f:string):void{
    if(this.plan.encoding.format===f)return;
    const p=this.plan.clone();p.encoding=new Encoding(f);this.commit(p);
  }
  private targetValue(n:number):void{
    const p=this.plan.clone();p.target=new Target(n,p.target?.allow_resize??false);this.commit(p);
  }
  private resizeChoice(mode:number):void{
    this.resize=mode===2;
    if(this.resize)return;
    const p=this.plan.clone();
    p.output_size=mode===1?new Size(this.source.width,this.source.height):undefined;
    if(p.target)p.target.allow_resize=false;
    this.commit(p);
  }
  private geometry(n:number,width:boolean):void{
    const p=this.plan.clone(),s=p.output_size??new Size(this.source.width,this.source.height);
    if(width){s.width=n;if(this.lock)s.height=Math.max(1,Math.round(n*this.source.height/this.source.width));}
    else {s.height=n;if(this.lock)s.width=Math.max(1,Math.round(n*this.source.width/this.source.height));}
    p.output_size=s;this.commit(p);
  }
  @Builder formats() {
    Flex({wrap:FlexWrap.Wrap}){
      ChoiceChip({label:'JPG',active:this.plan.encoding.format==='jpeg',palette:this.palette,action:()=>this.format('jpeg')})
      ChoiceChip({label:'PNG',active:this.plan.encoding.format==='png',palette:this.palette,action:()=>this.format('png')})
      ChoiceChip({label:'WebP',active:this.plan.encoding.format==='webp',palette:this.palette,action:()=>this.format('webp')})
    }
  }
  @Builder quality() {
    if(this.plan.encoding.format==='jpeg'){
      NumericField({palette:this.palette,label:this.plan.target?'质量上限':'编码质量',
        value:this.plan.encoding.quality??85,min:1,max:100,
        commit:(v:number)=>{const p=this.plan.clone();p.encoding.quality=v;this.commit(p);}})
    }
  }
  @Builder water() {
    Row(){Text('启用水印').fontColor(this.palette.text).layoutWeight(1)
      Toggle({type:ToggleType.Switch,isOn:this.plan.watermark!==undefined}).onChange((on:boolean)=>{
        const p=this.plan.clone();p.watermark=on?new Mark():undefined;this.commit(p);
      })
    }
    if(this.plan.watermark){
      Row({space:8}){
        TextInput({placeholder:'自定义文字',text:this.markText||this.plan.watermark.text}).layoutWeight(1).maxLength(48)
          .onChange((v:string)=>{this.markText=v;}).accessibilityText('水印文字')
        Button('应用').height(44).onClick(()=>this.mark((m:Mark)=>{m.text=this.markText||m.text;this.markText='';this.custom=false;}))
      }
      Text('快捷用途').fontColor(this.palette.muted)
      Flex({wrap:FlexWrap.Wrap}){
        ChoiceChip({label:'租房',active:this.plan.watermark.text==='仅限租房使用'&&!this.custom,palette:this.palette,action:()=>{this.custom=false;this.markText='';this.mark((m:Mark)=>{m.text='仅限租房使用';});}})
        ChoiceChip({label:'入职',active:this.plan.watermark.text==='仅限入职办理'&&!this.custom,palette:this.palette,action:()=>{this.custom=false;this.markText='';this.mark((m:Mark)=>{m.text='仅限入职办理';});}})
        ChoiceChip({label:'核验',active:this.plan.watermark.text==='仅限业务核验'&&!this.custom,palette:this.palette,action:()=>{this.custom=false;this.markText='';this.mark((m:Mark)=>{m.text='仅限业务核验';});}})
        ChoiceChip({label:'自定义模板',active:this.custom,palette:this.palette,action:()=>{this.custom=!this.custom;}})
      }
      if(this.custom){
        TextInput({placeholder:'提交对象',text:this.who}).maxLength(16).onChange((v:string)=>{this.who=v;})
        TextInput({placeholder:'用途',text:this.purpose}).maxLength(18).onChange((v:string)=>{this.purpose=v;})
        Button('填入模板').enabled(!!this.who.trim()&&!!this.purpose.trim()).onClick(()=>{
          this.markText='';this.mark((m:Mark)=>{m.text='仅限'+this.who+' '+this.purpose;});this.custom=false;
        })
      }
      Row(){Text('附加日期').fontColor(this.palette.text).layoutWeight(1)
        Toggle({type:ToggleType.Switch,isOn:this.plan.watermark.date!==undefined})
          .onChange((on:boolean)=>this.mark((m:Mark)=>{m.date=on?civilDate():undefined;}))
      }
      if(this.plan.watermark.date){
        Row({space:8}){
          TextInput({placeholder:'YYYY-MM-DD',text:this.dateText||this.plan.watermark.date}).layoutWeight(1).maxLength(10)
            .onChange((v:string)=>{this.dateText=v;}).accessibilityText('水印日期')
          Button('应用日期').onClick(()=>{if(/^\d{4}-\d{2}-\d{2}$/.test(this.dateText))this.mark((m:Mark)=>{m.date=this.dateText;});})
        }
      }
      Flex({wrap:FlexWrap.Wrap}){
        ChoiceChip({label:'平铺',active:this.plan.watermark.placement==='tile',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.placement='tile';m.gap_px=42;})})
        ChoiceChip({label:'居中',active:this.plan.watermark.placement==='center',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.placement='center';m.gap_px=undefined;})})
        ChoiceChip({label:'左上角',active:this.plan.watermark.placement==='corner',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.placement='corner';m.gap_px=undefined;})})
      }
      NumericField({palette:this.palette,label:'不透明度 %',value:Math.round(this.plan.watermark.opacity*100/255),min:1,max:100,
        commit:(v:number)=>this.mark((m:Mark)=>{m.opacity=Math.round(v*255/100);})})
      ChoiceChip({label:this.more?'收起更多样式':'更多样式',active:this.more,palette:this.palette,action:()=>{this.more=!this.more;}})
      if(this.more){
        NumericField({palette:this.palette,label:'字号',value:this.plan.watermark.size_px,min:8,max:96,commit:(v:number)=>this.mark((m:Mark)=>{m.size_px=v;})})
        Flex({wrap:FlexWrap.Wrap}){
          ChoiceChip({label:'蓝灰',active:this.plan.watermark.color[0]===56,palette:this.palette,action:()=>this.mark((m:Mark)=>{m.color=[56,86,112];})})
          ChoiceChip({label:'暖棕',active:this.plan.watermark.color[0]===148,palette:this.palette,action:()=>this.mark((m:Mark)=>{m.color=[148,97,46];})})
          ChoiceChip({label:'白色',active:this.plan.watermark.color[0]===255,palette:this.palette,action:()=>this.mark((m:Mark)=>{m.color=[255,255,255];})})
          ChoiceChip({label:'常规',active:this.plan.watermark.style==='regular',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.style='regular';})})
          ChoiceChip({label:'加重',active:this.plan.watermark.style==='emphasis',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.style='emphasis';})})
        }
        Text('旋转角度 '+this.plan.watermark.angle_degrees+'°').fontColor(this.palette.muted)
        Slider({value:this.plan.watermark.angle_degrees,min:-90,max:90,step:1})
          .onChange((v:number,mode:SliderChangeMode)=>{if(mode===SliderChangeMode.End||mode===SliderChangeMode.Click)this.mark((m:Mark)=>{m.angle_degrees=Math.round(v);});})
        if(this.plan.watermark.placement==='tile'){
          NumericField({palette:this.palette,label:'平铺间距',value:this.plan.watermark.gap_px??42,min:8,max:512,
            commit:(v:number)=>this.mark((m:Mark)=>{m.gap_px=v;})})
        }
      }
    }
  }
  @Builder compress() {
    Row(){Text('启用体积限制').fontColor(this.palette.text).layoutWeight(1)
      Toggle({type:ToggleType.Switch,isOn:this.plan.target!==undefined}).onChange((on:boolean)=>{
        const p=this.plan.clone();p.target=on?new Target():undefined;this.commit(p);
      })
    }
    if(this.plan.target){
      NumericField({palette:this.palette,label:'目标大小 KB',value:this.plan.target.max_kb,min:1,max:24000,commit:(v:number)=>this.targetValue(v)})
      Flex({wrap:FlexWrap.Wrap}){
        ChoiceChip({label:'100 KB',active:this.plan.target.max_kb===100,palette:this.palette,action:()=>this.targetValue(100)})
        ChoiceChip({label:'200 KB',active:this.plan.target.max_kb===200,palette:this.palette,action:()=>this.targetValue(200)})
        ChoiceChip({label:'500 KB',active:this.plan.target.max_kb===500,palette:this.palette,action:()=>this.targetValue(500)})
        ChoiceChip({label:'1 MB',active:this.plan.target.max_kb===1000,palette:this.palette,action:()=>this.targetValue(1000)})
      }
      Text('最终文件不得超过目标大小。1 KB = 1000 字节。').fontColor(this.palette.muted)
    }
    Flex({wrap:FlexWrap.Wrap}){
      ChoiceChip({label:'保持尺寸',active:!this.resize&&!this.plan.output_size&&!this.plan.target?.allow_resize,palette:this.palette,action:()=>this.resizeChoice(0)})
      ChoiceChip({label:'指定宽高',active:!this.resize&&!!this.plan.output_size,palette:this.palette,action:()=>this.resizeChoice(1)})
      ChoiceChip({label:'允许等比缩小',active:this.resize||!!this.plan.target?.allow_resize,palette:this.palette,action:()=>this.resizeChoice(2)})
    }
    if(this.resize){
      Text('允许为目标体积等比缩小？先尝试保持源尺寸，原图不变。').fontColor(this.palette.text)
      Flex({wrap:FlexWrap.Wrap}){
        ChoiceChip({label:'确认允许缩小',active:false,palette:this.palette,action:()=>{
          const p=this.plan.clone();p.output_size=undefined;p.target=new Target(p.target?.max_kb??200,true);this.resize=false;this.commit(p);
        }})
        ChoiceChip({label:'取消',active:false,palette:this.palette,action:()=>{this.resize=false;}})
      }
    }
    if(this.plan.output_size){
      Row(){Text('锁定比例').fontColor(this.palette.text).layoutWeight(1)
        Toggle({type:ToggleType.Switch,isOn:this.lock}).onChange((v:boolean)=>{this.lock=v;})
      }
      NumericField({palette:this.palette,label:'宽度',value:this.plan.output_size.width,min:1,max:this.edge,commit:(v:number)=>this.geometry(v,true)})
      NumericField({palette:this.palette,label:'高度',value:this.plan.output_size.height,min:1,max:this.edge,commit:(v:number)=>this.geometry(v,false)})
      Text(this.batch?'不同来源比例不匹配时提示调整。':'变更宽高比后，导出需要再次确认。').fontColor(this.palette.muted)
    }
    this.formats()
    this.quality()
    if(!this.batch){Button('试算').onClick(()=>this.estimate())}
  }
  @Builder formatPanel(){
    this.formats()
    this.quality()
    if(this.plan.encoding.format==='jpeg'&&this.alpha){
      Text('透明区域底色')
      Flex({wrap:FlexWrap.Wrap}){
        ChoiceChip({label:'白色',active:this.plan.encoding.matte?.[0]===255,palette:this.palette,action:()=>{
          const p=this.plan.clone();p.encoding.matte=[255,255,255];this.commit(p);
        }})
        ChoiceChip({label:'深灰',active:this.plan.encoding.matte?.[0]===38,palette:this.palette,action:()=>{
          const p=this.plan.clone();p.encoding.matte=[38,55,71];this.commit(p);
        }})
      }
    }
    if(this.plan.encoding.format==='png'){
      Text('无损压缩档位')
      Flex({wrap:FlexWrap.Wrap}){
        ChoiceChip({label:'速度优先',active:this.plan.encoding.effort==='fast',palette:this.palette,action:()=>this.effort('fast')})
        ChoiceChip({label:'均衡',active:this.plan.encoding.effort==='balanced',palette:this.palette,action:()=>this.effort('balanced')})
        ChoiceChip({label:'压缩优先',active:this.plan.encoding.effort==='best',palette:this.palette,action:()=>this.effort('best')})
      }
    }
    if(this.plan.encoding.format==='webp'){Text('WebP 仅无损输出，保留透明区域。').fontColor(this.palette.muted)}
  }
  private effort(value:string):void{const p=this.plan.clone();p.encoding.effort=value;this.commit(p);}
  build(){
    Column({space:7}){
      if(this.tool===Tool.Water){this.water()}
      else if(this.tool===Tool.Compress){this.compress()}
      else if(this.tool===Tool.Format){this.formatPanel()}
      else if(this.tool===Tool.Hidden){HiddenPanel({palette:this.palette})}
    }.width('100%').padding(13).alignItems(HorizontalAlign.Start).borderRadius(18).backgroundColor(this.palette.surface)
  }
}

@Component
export struct EditorScreen {
  @ObjectLink store:Store;
  @Prop palette:Palette=new Palette();
  @State selected:number=-1;
  @State shape:string='solid';
  @State collapsed:boolean=false;
  @State zoom:number=1;
  @State panX:number=0;
  @State panY:number=0;
  @Prop halfFold:boolean=false;
  @State viewWidth:number=360;
  @State viewHeight:number=600;
  @State canvasHeight:number=310;
  @State canvasWidth:number=340;
  @State ghost: RectPx | undefined = undefined;
  @State canvasOwnsTouch:boolean=false;
  private fingers:number[]=[];
  private activeMask?:MaskTarget;
  private startRect?:RectPx;
  private startPlan?:Plan;
  private startSource?:string;
  private startX:number=0;
  private startY:number=0;
  private startScale:number=1;
  private baseX:number=0;
  private baseY:number=0;
  private baseZoom:number=1;
  private span:number=1;
  private pinchA:number=-1;
  private pinchB:number=-1;
  private multi:boolean=false;

  private sourceSize():Size {
    return this.store.source?.size??new Size(1200,900);
  }
  private sideBySide():boolean {
    return this.halfFold ? this.viewWidth>this.viewHeight : this.viewWidth>=720 || (this.viewWidth>=520&&this.viewHeight<360);
  }
  private resizeCanvas(w:number,h:number):void {
    if(!(w>0&&h>0)||(this.canvasWidth===w&&this.canvasHeight===h))return;
    // Keep the source pixel under the viewport centre fixed across a resize.
    const old=this.canvasScale();
    this.resetTouch();
    this.canvasWidth=w;this.canvasHeight=h;
    const ratio=this.canvasScale()/old;
    this.panX*=ratio;this.panY*=ratio;
    this.clampPan();
  }
  private clampPan():void {
    const size=this.sourceSize(), scale=this.canvasScale();
    const x=Math.max(0,(size.width*scale-this.canvasWidth)/2);
    const y=Math.max(0,(size.height*scale-this.canvasHeight)/2);
    this.panX=Math.max(-x,Math.min(x,this.panX));
    this.panY=Math.max(-y,Math.min(y,this.panY));
  }
  private currentShape():string {
    return this.store.plan.regions[this.selected]?.effect.kind??this.shape;
  }
  private canvasScale():number {
    const s=this.sourceSize();
    return Math.min(this.canvasWidth/s.width,Math.max(1,this.canvasHeight-10)/s.height)*this.zoom;
  }
  private left():number {
    return (this.canvasWidth-this.sourceSize().width*this.canvasScale())/2+this.panX;
  }
  private top():number {
    return (this.canvasHeight-this.sourceSize().height*this.canvasScale())/2+this.panY;
  }
  private rect(index:number):RectPx {
    return index===this.selected&&this.ghost?this.ghost:(this.store.plan.regions[index]?.rect??new RectPx(0,0,1,1));
  }
  private resetTouch():void {
    this.canvasOwnsTouch=false; this.fingers=[]; this.multi=false;
    this.ghost=undefined; this.activeMask=undefined; this.startRect=undefined;
    this.startPlan=undefined; this.startSource=undefined;
    this.pinchA=-1; this.pinchB=-1;
  }
  private startTouch(point:TouchObject):void {
    this.startX=point.x; this.startY=point.y; this.startScale=this.canvasScale();
    this.baseX=this.panX; this.baseY=this.panY;
    if(this.store.tool===Tool.Mask&&!this.store.originalVisible&&!this.store.busy&&this.store.source) {
      this.activeMask=hitMask(this.store.plan.regions,this.selected,(point.x-this.left())/this.startScale,
        (point.y-this.top())/this.startScale,this.startScale);
      if(this.activeMask) {
        this.selected=this.activeMask.index;
        const region=this.store.plan.regions[this.selected];
        this.shape=region.effect.kind; this.startRect=region.rect;
        this.startPlan=this.store.plan; this.startSource=this.store.source.path;
      }
    }
    this.canvasOwnsTouch=this.activeMask!==undefined||this.zoom>1;
  }
  private pinch(a:TouchObject,b:TouchObject,begin:boolean):void {
    const x=(a.x+b.x)/2, y=(a.y+b.y)/2;
    const distance=Math.max(1,Math.hypot(a.x-b.x,a.y-b.y));
    if(begin) {
      this.pinchA=a.id; this.pinchB=b.id;
      this.canvasOwnsTouch=true;
      this.startX=x; this.startY=y; this.span=distance;
      this.baseX=this.panX; this.baseY=this.panY; this.baseZoom=this.zoom;
      return;
    }
    this.zoom=Math.max(1,Math.min(5,this.baseZoom*distance/this.span));
    const ratio=this.zoom/this.baseZoom, cx=this.canvasWidth/2, cy=this.canvasHeight/2;
    this.panX=this.zoom>1?x-cx-ratio*(this.startX-cx-this.baseX):0;
    this.panY=this.zoom>1?y-cy-ratio*(this.startY-cy-this.baseY):0;
    this.clampPan();
  }
  private drag(point:TouchObject):void {
    const dx=point.x-this.startX, dy=point.y-this.startY;
    if(this.activeMask&&this.startRect) {
      if(this.ghost||Math.hypot(dx,dy)>=3) {
        this.ghost=changeMask(this.startRect,this.sourceSize(),this.activeMask.edge,dx,dy,this.startScale);
      }
    } else if(this.canvasOwnsTouch&&this.zoom>1) {
      this.panX=this.baseX+dx; this.panY=this.baseY+dy;this.clampPan();
    }
  }
  private finish(point:TouchObject):void {
    if(this.multi||!this.activeMask||!this.startRect||this.store.plan!==this.startPlan||
      this.store.source?.path!==this.startSource||!this.store.foreground||this.store.busy||this.store.originalVisible||this.store.tool!==Tool.Mask)return;
    this.drag(point);
    const r=this.ghost, before=this.startRect;
    if(r&&(r.left!==before.left||r.top!==before.top||r.right!==before.right||r.bottom!==before.bottom)) {
      const plan=this.store.plan.clone();
      plan.regions[this.activeMask.index].rect=r;
      this.store.edit(plan);
    }
  }
  private touch(event:TouchEvent):void {
    if(event.type===TouchType.Cancel){this.resetTouch();return;}
    if(event.type===TouchType.Down) {
      const wasEmpty=this.fingers.length===0;
      for(const point of event.changedTouches) {
        if(!this.fingers.includes(point.id))this.fingers.push(point.id);
      }
      if(this.fingers.length>=2&&!this.multi) {
        const a=event.touches.find(p=>p.id===this.fingers[0]);
        const b=event.touches.find(p=>p.id===this.fingers[1]);
        this.multi=true; this.ghost=undefined; this.activeMask=undefined;
        if(a&&b)this.pinch(a,b,true);
      } else if(wasEmpty&&this.fingers.length===1&&event.changedTouches.length>0) {
        this.startTouch(event.changedTouches[0]);
      }
      return;
    }
    if(event.type===TouchType.Move) {
      if(this.multi) {
        const a=event.touches.find(p=>p.id===this.pinchA);
        const b=event.touches.find(p=>p.id===this.pinchB);
        if(a&&b&&this.fingers.includes(a.id)&&this.fingers.includes(b.id))this.pinch(a,b,false);
      } else {
        const point=event.touches.find(p=>p.id===this.fingers[0]);
        if(point)this.drag(point);
      }
      return;
    }
    if(event.type===TouchType.Up) {
      const point=event.changedTouches.find(p=>p.id===this.fingers[0]);
      if(point&&this.fingers.length===1)this.finish(point);
      this.fingers=this.fingers.filter(id=>!event.changedTouches.some(p=>p.id===id));
      if(this.fingers.length===0)this.resetTouch();
    }
  }
  private add():void{
    const p=this.store.plan.clone(),s=this.store.source?.size;
    if(!s||p.regions.length>=32)return;
    const l=Math.floor(s.width/4),t=Math.floor(s.height/3);
    p.regions.push(new Region(new RectPx(l,t,Math.max(l+1,Math.floor(s.width*3/4)),Math.max(t+1,Math.floor(s.height*2/3))),new Effect(this.currentShape())));
    this.selected=p.regions.length-1;this.store.edit(p);
  }
  private exact(index:number,field:number,value:number):void{
    const p=this.store.plan.clone(),r=p.regions[index].rect,s=this.store.source?.size;
    if(!s)return;
    if(field===0){const w=r.right-r.left;r.left=Math.min(value,s.width-w);r.right=r.left+w;}
    if(field===1){const h=r.bottom-r.top;r.top=Math.min(value,s.height-h);r.bottom=r.top+h;}
    if(field===2)r.right=r.left+Math.min(value,s.width-r.left);
    if(field===3)r.bottom=r.top+Math.min(value,s.height-r.top);
    this.store.edit(p);
  }
  @Builder region(i:number){
    Rect().width((this.rect(i).right-this.rect(i).left)*this.canvasScale()).height((this.rect(i).bottom-this.rect(i).top)*this.canvasScale())
      .fill(Color.Transparent).stroke(i===this.selected?this.palette.warm:Color.White).strokeWidth(2)
      .position({x:this.rect(i).left*this.canvasScale(),y:this.rect(i).top*this.canvasScale()})
    if(this.selected===i){
      ForEach(maskHandles,(edge:string)=>{
        Blank().width(10).height(10).backgroundColor(this.palette.warm).borderRadius(5)
          .position({x:edgeAnchor(this.rect(i),edge,true)*this.canvasScale()-5,y:edgeAnchor(this.rect(i),edge,false)*this.canvasScale()-5})
          .accessibilityLevel('no')
      })
    }
  }
  @Builder canvas(){
    Stack({alignContent:Alignment.TopStart}){
      Stack({alignContent:Alignment.TopStart}){
        if(this.store.originalVisible?this.store.original:this.store.preview){
          Image(this.store.originalVisible?this.store.original:this.store.preview).width('100%').height('100%').objectFit(ImageFit.Fill)
            .accessibilityText(this.store.originalVisible?'原图':'内核处理预览')
        }
        if(!this.store.originalVisible&&this.store.tool===Tool.Mask){
          ForEach(this.store.plan.regions,(_r:Region,i:number)=>{this.region(i);},(_r:Region,i:number)=>String(i))
        }
      }.width(this.sourceSize().width*this.canvasScale()).height(this.sourceSize().height*this.canvasScale())
        .position({x:this.left(),y:this.top()}).hitTestBehavior(HitTestMode.None)
    }.width('100%').height('100%').borderRadius(16).backgroundColor(canvasColor).clip(true)
      .onAreaChange((_old:Area,next:Area)=>{this.resizeCanvas(Number(next.width),Number(next.height));})
      .onTouch((event:TouchEvent)=>this.touch(event))
  }
  @Builder maskPanel(){
    Column({space:8}){
      Flex({wrap:FlexWrap.Wrap}){
        ForEach(['solid','mosaic','blur'],(kind:string)=>{
          Button((this.currentShape()===kind?'✓ ':'')+(kind==='solid'?'不透明色块':kind==='mosaic'?'马赛克':'模糊')).height(44)
            .backgroundColor(this.currentShape()===kind?this.palette.accent:this.palette.background).fontColor(this.currentShape()===kind?Color.White:this.palette.text)
            .accessibilityDescription(this.currentShape()===kind?'已选中':'').onClick(()=>{
              this.shape=kind;
              if(this.selected>=0&&this.selected<this.store.plan.regions.length){
                const p=this.store.plan.clone();p.regions[this.selected].effect=new Effect(kind);this.store.edit(p);
              }
            })
        })
      }
      if(this.currentShape()!=='solid')Text('马赛克和模糊仅能弱化视觉信息，不建议用于必须移除的敏感文字、证件号码及二维码。').fontColor(this.palette.warm)
      Flex({wrap:FlexWrap.Wrap}){
        Button('添加遮挡').height(44).enabled(this.store.plan.regions.length<32&&!this.store.busy).onClick(()=>this.add())
        Button('删除选区').height(44).enabled(this.selected>=0&&this.selected<this.store.plan.regions.length&&!this.store.busy).onClick(()=>{
          const p=this.store.plan.clone();p.regions.splice(this.selected,1);this.selected=-1;this.store.edit(p);
        })
      }
      Text(this.store.plan.regions.length+' / 32 个选区').fontColor(this.palette.muted)
      Flex({wrap:FlexWrap.Wrap}){
        ForEach(this.store.plan.regions,(_r:Region,i:number)=>{
          Button((this.selected===i?'✓ ':'')+'选区 '+(i+1)).height(44).backgroundColor(this.selected===i?this.palette.accent:this.palette.background)
            .fontColor(this.selected===i?Color.White:this.palette.text).accessibilityDescription(this.selected===i?'已选中':'').onClick(()=>{this.selected=i;this.shape=this.store.plan.regions[i].effect.kind;})
        },(_r:Region,i:number)=>String(i))
      }
      if(this.selected>=0&&this.selected<this.store.plan.regions.length){
        Text('精确调整选区位置与尺寸').fontColor(this.palette.text)
        NumericField({palette:this.palette,label:'左侧',value:this.rect(this.selected).left,max:this.store.source?.size.width??4096,commit:(v:number)=>this.exact(this.selected,0,v)})
        NumericField({palette:this.palette,label:'顶部',value:this.rect(this.selected).top,max:this.store.source?.size.height??4096,commit:(v:number)=>this.exact(this.selected,1,v)})
        NumericField({palette:this.palette,label:'宽度',value:this.rect(this.selected).right-this.rect(this.selected).left,min:1,max:this.store.source?.size.width??4096,commit:(v:number)=>this.exact(this.selected,2,v)})
        NumericField({palette:this.palette,label:'高度',value:this.rect(this.selected).bottom-this.rect(this.selected).top,min:1,max:this.store.source?.size.height??4096,commit:(v:number)=>this.exact(this.selected,3,v)})
      }
    }.alignItems(HorizontalAlign.Start).padding(14).borderRadius(18).backgroundColor(this.palette.surface).width('100%')
  }
  build(){
    Flex({direction:this.sideBySide()?FlexDirection.Row:FlexDirection.Column}){
      Column(){
        this.canvas()
      }.width(this.sideBySide()?'50%':'100%').height(this.sideBySide()?'100%':this.halfFold?'50%':'43%')
        .padding(this.halfFold?14:8).flexShrink(0)
      Scroll(){
      Column({space:9}){
        if(this.store.source){
          Text((this.store.source.original.label()===this.store.source.size.label()?'':'来源 '+this.store.source.original.label()+' · ')+'处理 '+this.store.source.size.label())
            .fontColor(this.palette.muted)
        }
        Flex({wrap:FlexWrap.Wrap}){
          Button('按住看原图').height(44).onTouch((event:TouchEvent)=>{
            if(event.type===TouchType.Down)this.store.originalVisible=true;
            if(event.type===TouchType.Up||event.type===TouchType.Cancel)this.store.originalVisible=false;
          })
          Button(this.store.originalVisible?'退出原图':'切换原图').height(44).onClick(()=>{this.store.originalVisible=!this.store.originalVisible;})
          Button('适配').height(44).onClick(()=>{this.resetTouch();this.zoom=1;this.panX=0;this.panY=0;})
        }
        Flex({wrap:FlexWrap.Wrap}){
          ForEach(this.store.pageKey?[Tool.Mask,Tool.Water,Tool.Hidden]:[Tool.Mask,Tool.Water,Tool.Compress,Tool.Format,Tool.Hidden],(tool:Tool)=>{
            Button((this.store.tool===tool?'✓ ':'')+tool+(tool===Tool.Mask&&this.store.plan.regions.length>0||tool===Tool.Water&&this.store.plan.watermark||tool===Tool.Compress&&this.store.plan.target?' ·':''))
              .height(48).backgroundColor(this.store.tool===tool?this.palette.accent:this.palette.surface)
              .fontColor(this.store.tool===tool?Color.White:this.palette.text).accessibilityDescription(this.store.tool===tool?'已选中':'').onClick(()=>{
                this.store.originalVisible=false;this.store.tool=tool;
              })
          })
        }
        Button(this.collapsed?'展开工具托盘':'收起工具托盘').height(44).onClick(()=>{this.collapsed=!this.collapsed;})
        if(!this.collapsed){
          if(this.store.tool===Tool.Mask){this.maskPanel()}
          else{PlanPanel({plan:this.store.plan,tool:this.store.tool,palette:this.palette,source:this.store.source?.size??new Size(1200,900),
            edge:this.store.cap?.edge??4096,alpha:this.store.source?.alpha??false,commit:(p:Plan)=>{this.store.edit(p);},estimate:()=>{this.store.exportImage(true);}})}
        }
        if(this.store.before&&this.store.after&&this.store.result){
          Text('经内核真实编码与校验 · '+this.store.result.size.label())
          Row({space:6}){
            Column(){Image(this.store.before).height(120).objectFit(ImageFit.Contain);Text('处理前')}.layoutWeight(1)
            Column(){Image(this.store.after).height(120).objectFit(ImageFit.Contain);Text('编码结果')}.layoutWeight(1)
          }
          Button('使用这份结果').onClick(()=>this.store.go(AppScreen.Result))
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding(12).enabled(!this.store.busy)
      }.width(this.sideBySide()?'50%':'100%').height(this.sideBySide()?'100%':this.halfFold?'50%':'57%')
        .padding(this.halfFold?10:0)
    }.width('100%').height('100%')
      .onAreaChange((_old:Area,next:Area)=>{
        if(Number(next.width)>0&&Number(next.height)>0){
          this.viewWidth=Number(next.width);this.viewHeight=Number(next.height);
        }
      })
      .onDisAppear(()=>{this.resetTouch();this.store.originalVisible=false;})
  }
}
