import { Palette } from './Design';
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
  @Prop @Watch('syncValue') fieldKey:number=-1;
  commit:(n:number)=>void=(_n:number):void=>{};
  aboutToAppear():void{this.syncValue();}
  syncValue():void{this.text=String(this.value);}
  private valid():boolean{
    const n=Number(this.text);
    return this.text.trim().length>0&&Number.isInteger(n)&&n>=this.min&&n<=this.max;
  }
  build(){
    Column({space:2}){
      Row({space:6}){
        Text(this.label).width(72).fontSize(13).fontColor(this.palette.muted)
        TextInput({text:this.text,placeholder:this.label}).type(InputType.Number).height(44).layoutWeight(1)
          .fontSize(15).fontColor(this.palette.text).backgroundColor(this.palette.background).borderRadius(8).padding({left:8,right:6})
          .onChange((v:string)=>{this.text=v;}).accessibilityText(this.label)
        Button('应用',{type:ButtonType.Normal}).width(52).padding(0).borderRadius(8).height(44).fontSize(14)
          .backgroundColor(this.palette.selected).fontColor(this.palette.text).accessibilityText('应用'+this.label)
          .enabled(this.valid()&&Number(this.text)!==this.value)
          .onClick(()=>{if(this.valid())this.commit(Number(this.text));})
      }.width('100%')
      if(!this.valid()){Text('请输入 '+this.min+' 至 '+this.max+' 的整数').fontSize(13).fontColor(this.palette.negative)}
    }.alignItems(HorizontalAlign.Start).width('100%')
  }
}

@Component
export struct HiddenPanel {
  @Prop palette:Palette=new Palette();
  build(){
    Column({space:10}){
      Row({space:6}){
        Text('✓').fontColor(this.palette.positive).fontWeight(FontWeight.Bold)
        Text('导出时自动清理').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.text)
      }.height(36)
      Text('仅处理导出副本中受支持的隐藏信息，原图不变。').fontSize(14).fontColor(this.palette.muted)
      Divider().color(this.palette.border)
      Text('清理范围').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.palette.text)
      Text('位置、设备、拍摄日期、EXIF、XMP、注释、缩略图及未经允许的容器扩展。').fontSize(14).fontColor(this.palette.muted)
      Text('保留格式必要结构和规定色彩配置。').fontSize(13).fontColor(this.palette.muted)
      Divider().color(this.palette.border)
      Text('画面中的号码、文字和二维码，仍需手动用不透明色块遮挡。').fontSize(14).fontColor(this.palette.warm)
    }.alignItems(HorizontalAlign.Start).width('100%')
  }
}

// Keep live option state on the child, including changes made by undo and redo.
@Component
struct PanelOption {
  @Prop label:string='';
  @Prop active:boolean=false;
  @Prop palette:Palette=new Palette();
  @Prop sample:string='';
  action:()=>void=():void=>{};
  build(){
    Button({type:ButtonType.Normal}){
      Column({space:3}){
        if(this.sample.length>0){
          Image(this.sample==='solid'?$r('app.media.mask_sample_solid'):
            this.sample==='mosaic'?$r('app.media.mask_sample_mosaic'):$r('app.media.mask_sample_blur'))
            .width(36).height(18).objectFit(ImageFit.Contain)
        }
        Text(this.label).maxLines(1).minFontSize(11).maxFontSize(14).fontSize(14)
          .fontWeight(this.active?FontWeight.Bold:FontWeight.Normal)
          .fontColor(this.active?Color.White:this.palette.text)
      }.width('100%')
    }.height(this.sample.length>0?58:44).width('100%').padding({left:2,right:2}).borderRadius(8)
      .backgroundColor(this.active?this.palette.accent:Color.Transparent)
      .accessibilityText(this.label).accessibilityDescription(this.active?'已选中':'未选中').onClick(()=>this.action())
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
      .height(44).borderRadius(9).padding({left:9,right:9}).fontSize(14)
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
  private validDate(value:string):boolean{
    if(!/^\d{4}-\d{2}-\d{2}$/.test(value))return false;
    const date=new Date(value+'T00:00:00Z');
    return !Number.isNaN(date.getTime())&&date.toISOString().slice(0,10)===value;
  }
  @Builder formats() {
    Text('输出格式').fontSize(14).fontColor(this.palette.muted)
    Row({space:3}){
      PanelOption({label:'JPEG',active:this.plan.encoding.format==='jpeg',palette:this.palette,action:()=>this.format('jpeg')}).layoutWeight(1)
      PanelOption({label:'PNG',active:this.plan.encoding.format==='png',palette:this.palette,action:()=>this.format('png')}).layoutWeight(1)
      PanelOption({label:'WebP',active:this.plan.encoding.format==='webp',palette:this.palette,action:()=>this.format('webp')}).layoutWeight(1)
    }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
  }
  @Builder quality() {
    if(this.plan.encoding.format==='jpeg'){
      NumericField({palette:this.palette,label:this.plan.target?'质量上限':'编码质量',
        value:this.plan.encoding.quality??85,min:1,max:100,
        commit:(v:number)=>{const p=this.plan.clone();p.encoding.quality=v;this.commit(p);}})
    }
  }
  @Builder water() {
    Row(){Text('启用水印').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.text).layoutWeight(1)
      Toggle({type:ToggleType.Switch,isOn:this.plan.watermark!==undefined}).selectedColor(this.palette.accent).onChange((on:boolean)=>{
        this.custom=false;this.more=false;this.markText='';this.dateText='';
        const p=this.plan.clone();p.watermark=on?new Mark():undefined;this.commit(p);
      })
    }
    if(this.plan.watermark){
      Row({space:8}){
        TextInput({placeholder:'自定义文字',text:this.markText||this.plan.watermark.text}).height(44).borderRadius(8).backgroundColor(this.palette.background).fontColor(this.palette.text).fontSize(15).layoutWeight(1).maxLength(48)
          .onChange((v:string)=>{this.markText=v;}).accessibilityText('水印文字')
        Button('应用',{type:ButtonType.Normal}).width(52).padding(0).borderRadius(8).backgroundColor(this.palette.accent).fontColor(Color.White).fontSize(14).height(44).enabled(this.markText.trim().length>0&&this.markText!==this.plan.watermark.text)
          .onClick(()=>this.mark((m:Mark)=>{m.text=this.markText||m.text;this.markText='';this.custom=false;}))
      }
      Text('快捷用途').fontSize(14).fontColor(this.palette.muted)
      Row({space:3}){
        PanelOption({label:'租房',active:this.plan.watermark.text==='仅限租房使用'&&!this.custom,palette:this.palette,action:()=>{this.custom=false;this.markText='';this.mark((m:Mark)=>{m.text='仅限租房使用';});}}).layoutWeight(1)
        PanelOption({label:'入职',active:this.plan.watermark.text==='仅限入职办理'&&!this.custom,palette:this.palette,action:()=>{this.custom=false;this.markText='';this.mark((m:Mark)=>{m.text='仅限入职办理';});}}).layoutWeight(1)
        PanelOption({label:'核验',active:this.plan.watermark.text==='仅限业务核验'&&!this.custom,palette:this.palette,action:()=>{this.custom=false;this.markText='';this.mark((m:Mark)=>{m.text='仅限业务核验';});}}).layoutWeight(1)
      }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
      Button(this.custom?'收起模板  −':'自定义模板  ＋',{type:ButtonType.Normal}).height(44).padding(0).fontSize(14)
        .backgroundColor(Color.Transparent).fontColor(this.palette.text).onClick(()=>{this.custom=!this.custom;})
      if(this.custom){
        TextInput({placeholder:'提交对象',text:this.who}).height(44).borderRadius(8).backgroundColor(this.palette.background).fontColor(this.palette.text).fontSize(15).maxLength(16).onChange((v:string)=>{this.who=v;})
        TextInput({placeholder:'用途',text:this.purpose}).height(44).borderRadius(8).backgroundColor(this.palette.background).fontColor(this.palette.text).fontSize(15).maxLength(18).onChange((v:string)=>{this.purpose=v;})
        Button('填入模板',{type:ButtonType.Normal}).borderRadius(8).backgroundColor(this.palette.accent).fontColor(Color.White).fontSize(14).height(44).enabled(!!this.who.trim()&&!!this.purpose.trim()).onClick(()=>{
          this.markText='';this.mark((m:Mark)=>{m.text='仅限'+this.who+' '+this.purpose;});this.custom=false;
        })
      }
      Row(){Text('附加日期').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.text).layoutWeight(1)
        Toggle({type:ToggleType.Switch,isOn:this.plan.watermark.date!==undefined}).selectedColor(this.palette.accent)
          .onChange((on:boolean)=>{this.dateText='';this.mark((m:Mark)=>{m.date=on?civilDate():undefined;});})
      }
      if(this.plan.watermark.date){
        Row({space:8}){
          TextInput({placeholder:'YYYY-MM-DD',text:this.dateText||this.plan.watermark.date}).height(44).borderRadius(8).backgroundColor(this.palette.background).fontColor(this.palette.text).fontSize(15).layoutWeight(1).maxLength(10)
            .onChange((v:string)=>{this.dateText=v;}).accessibilityText('水印日期')
          Button('应用',{type:ButtonType.Normal}).width(52).padding(0).accessibilityText('应用日期').borderRadius(8).backgroundColor(this.palette.accent).fontColor(Color.White).fontSize(14).height(44).enabled(this.validDate(this.dateText)&&this.dateText!==this.plan.watermark.date)
            .onClick(()=>{this.mark((m:Mark)=>{m.date=this.dateText;});this.dateText='';})
        }
        if(this.dateText.length>0&&!this.validDate(this.dateText)){
          Text('请输入有效日期，如 2026-01-31').fontSize(13).fontColor(this.palette.negative)
        }
      }
      Text('水印位置').fontSize(14).fontColor(this.palette.muted)
      Row({space:3}){
        PanelOption({label:'平铺',active:this.plan.watermark.placement==='tile',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.placement='tile';m.gap_px=42;})}).layoutWeight(1)
        PanelOption({label:'居中',active:this.plan.watermark.placement==='center',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.placement='center';m.gap_px=undefined;})}).layoutWeight(1)
        PanelOption({label:'左上角',active:this.plan.watermark.placement==='corner',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.placement='corner';m.gap_px=undefined;})}).layoutWeight(1)
      }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
      NumericField({palette:this.palette,label:'不透明度 %',value:Math.round(this.plan.watermark.opacity*100/255),min:1,max:100,
        commit:(v:number)=>this.mark((m:Mark)=>{m.opacity=Math.round(v*255/100);})})
      Divider().color(this.palette.border)
      Button(this.more?'收起样式  −':'更多样式  ＋',{type:ButtonType.Normal}).height(44).padding(0).fontSize(14)
        .backgroundColor(Color.Transparent).fontColor(this.palette.text).onClick(()=>{this.more=!this.more;})
      if(this.more){
        NumericField({palette:this.palette,label:'字号',value:this.plan.watermark.size_px,min:8,max:96,commit:(v:number)=>this.mark((m:Mark)=>{m.size_px=v;})})
        Row({space:3}){
          PanelOption({label:'蓝灰',active:this.plan.watermark.color[0]===56,palette:this.palette,action:()=>this.mark((m:Mark)=>{m.color=[56,86,112];})}).layoutWeight(1)
          PanelOption({label:'暖棕',active:this.plan.watermark.color[0]===148,palette:this.palette,action:()=>this.mark((m:Mark)=>{m.color=[148,97,46];})}).layoutWeight(1)
          PanelOption({label:'白色',active:this.plan.watermark.color[0]===255,palette:this.palette,action:()=>this.mark((m:Mark)=>{m.color=[255,255,255];})}).layoutWeight(1)
        }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
        Row({space:3}){
          PanelOption({label:'常规',active:this.plan.watermark.style==='regular',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.style='regular';})}).layoutWeight(1)
          PanelOption({label:'加重',active:this.plan.watermark.style==='emphasis',palette:this.palette,action:()=>this.mark((m:Mark)=>{m.style='emphasis';})}).layoutWeight(1)
        }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
        Text('旋转角度 '+this.plan.watermark.angle_degrees+'°').fontSize(14).fontColor(this.palette.muted)
        Slider({value:this.plan.watermark.angle_degrees,min:-90,max:90,step:1})
          .onChange((v:number,mode:SliderChangeMode)=>{if(mode===SliderChangeMode.End||mode===SliderChangeMode.Click)this.mark((m:Mark)=>{m.angle_degrees=Math.round(v);});})
        if(this.plan.watermark.placement==='tile'){
          NumericField({palette:this.palette,label:'平铺间距',value:this.plan.watermark.gap_px??42,min:8,max:512,
            commit:(v:number)=>this.mark((m:Mark)=>{m.gap_px=v;})})
        }
      }
    }else{
      Text('开启后可填写用途、附加日期和调整样式。').fontSize(14).fontColor(this.palette.muted)
    }
  }
  @Builder compress() {
    Row(){Text('启用体积限制').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.text).layoutWeight(1)
      Toggle({type:ToggleType.Switch,isOn:this.plan.target!==undefined}).selectedColor(this.palette.accent).onChange((on:boolean)=>{
        this.resize=false;
        const p=this.plan.clone();p.target=on?new Target():undefined;this.commit(p);
      })
    }
    if(this.plan.target){
      NumericField({palette:this.palette,label:'上限 KB',value:this.plan.target.max_kb,min:1,max:24000,commit:(v:number)=>this.targetValue(v)})
      Row({space:3}){
        PanelOption({label:'100',active:this.plan.target.max_kb===100,palette:this.palette,action:()=>this.targetValue(100)}).layoutWeight(1)
        PanelOption({label:'200',active:this.plan.target.max_kb===200,palette:this.palette,action:()=>this.targetValue(200)}).layoutWeight(1)
        PanelOption({label:'500',active:this.plan.target.max_kb===500,palette:this.palette,action:()=>this.targetValue(500)}).layoutWeight(1)
        PanelOption({label:'1000',active:this.plan.target.max_kb===1000,palette:this.palette,action:()=>this.targetValue(1000)}).layoutWeight(1)
      }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
      Text('1 KB = 1000 字节。无法满足上限时会提示。').fontSize(13).fontColor(this.palette.muted)
    }
    Divider().color(this.palette.border)
    Text('输出尺寸').fontSize(14).fontColor(this.palette.muted)
    Row({space:3}){
      PanelOption({label:'保持尺寸',active:!this.resize&&!this.plan.output_size&&!this.plan.target?.allow_resize,palette:this.palette,action:()=>this.resizeChoice(0)}).layoutWeight(1)
      PanelOption({label:'指定宽高',active:!this.resize&&!!this.plan.output_size,palette:this.palette,action:()=>this.resizeChoice(1)}).layoutWeight(1)
      PanelOption({label:'等比缩小',active:this.resize||!!this.plan.target?.allow_resize,palette:this.palette,action:()=>this.resizeChoice(2)}).layoutWeight(1)
    }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
    if(this.resize){
      Text(this.plan.target?'先尝试保持尺寸，必要时等比缩小。':'将开启 200 KB 体积限制，必要时等比缩小。').fontSize(14).fontColor(this.palette.text)
      Row({space:8}){
        Button('取消',{type:ButtonType.Normal}).height(44).borderRadius(8).layoutWeight(1).fontSize(14)
          .backgroundColor(this.palette.background).fontColor(this.palette.text).onClick(()=>{this.resize=false;})
        Button('确认缩小',{type:ButtonType.Normal}).height(44).borderRadius(8).layoutWeight(1).fontSize(14)
          .backgroundColor(this.palette.accent).fontColor(Color.White).onClick(()=>{
            const p=this.plan.clone();p.output_size=undefined;p.target=new Target(p.target?.max_kb??200,true);this.resize=false;this.commit(p);
          })
      }.width('100%')
    }
    if(this.plan.output_size&&!this.resize){
      Row(){Text('锁定比例').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.palette.text).layoutWeight(1)
        Toggle({type:ToggleType.Switch,isOn:this.lock}).selectedColor(this.palette.accent).onChange((v:boolean)=>{this.lock=v;})
      }
      NumericField({palette:this.palette,label:'宽度',value:this.plan.output_size.width,min:1,max:this.edge,commit:(v:number)=>this.geometry(v,true)})
      NumericField({palette:this.palette,label:'高度',value:this.plan.output_size.height,min:1,max:this.edge,commit:(v:number)=>this.geometry(v,false)})
      Text(this.batch?'不同来源比例不匹配时提示调整。':'变更宽高比后，导出需要再次确认。').fontSize(13).fontColor(this.palette.muted)
    }
    Divider().color(this.palette.border)
    this.formats()
    this.quality()
    if(!this.batch){Button('试算体积',{type:ButtonType.Normal}).width('100%').borderRadius(8).backgroundColor(this.palette.accent).fontColor(Color.White).fontSize(14).height(44).onClick(()=>this.estimate())}
  }
  @Builder formatPanel(){
    this.formats()
    this.quality()
    if(this.plan.encoding.format==='jpeg'&&this.alpha){
      Text('透明区域底色').fontSize(14).fontColor(this.palette.muted)
      Row({space:3}){
        PanelOption({label:'白色',active:this.plan.encoding.matte?.[0]===255,palette:this.palette,action:()=>{
          const p=this.plan.clone();p.encoding.matte=[255,255,255];this.commit(p);
        }}).layoutWeight(1)
        PanelOption({label:'深灰',active:this.plan.encoding.matte?.[0]===38,palette:this.palette,action:()=>{
          const p=this.plan.clone();p.encoding.matte=[38,55,71];this.commit(p);
        }}).layoutWeight(1)
      }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
    }
    if(this.plan.encoding.format==='png'){
      Text('无损压缩档位').fontSize(14).fontColor(this.palette.muted)
      Row({space:3}){
        PanelOption({label:'速度优先',active:this.plan.encoding.effort==='fast',palette:this.palette,action:()=>this.effort('fast')}).layoutWeight(1)
        PanelOption({label:'均衡',active:this.plan.encoding.effort==='balanced',palette:this.palette,action:()=>this.effort('balanced')}).layoutWeight(1)
        PanelOption({label:'压缩优先',active:this.plan.encoding.effort==='best',palette:this.palette,action:()=>this.effort('best')}).layoutWeight(1)
      }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
    }
    if(this.plan.encoding.format==='webp'){Text('WebP 仅无损输出，保留透明区域。').fontSize(13).fontColor(this.palette.muted)}
  }
  private effort(value:string):void{const p=this.plan.clone();p.encoding.effort=value;this.commit(p);}
  build(){
    Column({space:10}){
      if(this.tool===Tool.Water){this.water()}
      else if(this.tool===Tool.Compress){this.compress()}
      else if(this.tool===Tool.Format){this.formatPanel()}
      else if(this.tool===Tool.Hidden){HiddenPanel({palette:this.palette})}
    }.width('100%').padding({left:14,right:14,bottom:12}).alignItems(HorizontalAlign.Start).borderRadius(10).backgroundColor(this.palette.surface)
  }
}

@Component
export struct EditorScreen {
  @ObjectLink store:Store;
  @Prop palette:Palette=new Palette();
  @State selected:number=-1;
  @State shape:string='solid';
  @State collapsed:boolean=false;
  @State precise:boolean=false;
  @State allRegions:boolean=false;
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
  private wasComparing:boolean=false;
  private pressedAt:number=0;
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

  aboutToAppear():void{
    this.selected=this.store.selectedRegion;
  }
  private selectRegion(index:number):void{
    if(index!==this.selected){this.precise=false;this.allRegions=false;}
    this.selected=index;
    this.store.selectedRegion=index;
  }
  private sourceSize():Size {
    return this.store.source?.size??new Size(1200,900);
  }
  private sideBySide():boolean {
    return this.halfFold ? this.viewWidth>=560&&this.viewWidth>this.viewHeight : this.viewWidth>=720 || (this.viewWidth>=560&&this.viewHeight<360);
  }
  private railWidth():number{
    return this.sideBySide()?(this.viewWidth>=960?92:68):0;
  }
  private traySize():number{
    if(this.collapsed)return 0;
    if(this.sideBySide())return this.halfFold?Math.floor(this.viewWidth/2):Math.min(368,Math.max(236,Math.floor(this.viewWidth*0.35)));
    return Math.min(336,Math.floor(this.viewHeight*(this.halfFold?0.45:0.34)));
  }
  private boardWidth():number{
    return this.sideBySide()?Math.max(1,this.viewWidth-this.traySize()-this.railWidth()):this.viewWidth;
  }
  private boardHeight():number{
    return this.sideBySide()?this.viewHeight:Math.max(1,this.viewHeight-this.traySize()-62);
  }
  private changeZoom(factor:number):void{
    this.resetTouch();
    const old=this.zoom;
    this.zoom=Math.min(5,Math.max(1,this.zoom*factor));
    this.panX*=this.zoom/old;this.panY*=this.zoom/old;
    this.clampPan();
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
        this.selectRegion(this.activeMask.index);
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
  private swatches:string[]=['#263747','#486881','#111111','#FFFFFF','#A9B7C1','#B18F78'];
  private inkNames:string[]=['深蓝灰','雾蓝','墨黑','白色','浅灰','暖棕'];
  @State ink:string='#263747';
  private colorValue(value:string):number[]{
    return [parseInt(value.slice(1,3),16),parseInt(value.slice(3,5),16),parseInt(value.slice(5,7),16)];
  }
  private hasRegion():boolean{
    return this.selected>=0&&this.selected<this.store.plan.regions.length;
  }
  private colorHex(effect:Effect):string{
    return effect.color?'#'+effect.color.map((n:number)=>n.toString(16).padStart(2,'0')).join('').toUpperCase():this.ink;
  }
  private activeInk():string{
    return this.hasRegion()?this.colorHex(this.store.plan.regions[this.selected].effect):this.ink;
  }
  private changeColor(value:string):void{
    if(this.store.busy||this.currentShape()!=='solid'||this.activeInk()===value)return;
    this.ink=value;
    if(this.hasRegion()){
      const next=this.store.plan.clone();
      next.regions[this.selected].effect.color=this.colorValue(value);
      this.store.edit(next);
    }
  }
  private chooseMode(kind:string):void{
    if(this.store.busy||kind===this.currentShape())return;
    if(this.currentShape()==='solid')this.ink=this.activeInk();
    this.shape=kind;
    if(!this.hasRegion())return;
    const next=this.store.plan.clone();
    const effect=new Effect(kind);
    if(kind==='solid')effect.color=this.colorValue(this.ink);
    next.regions[this.selected].effect=effect;
    this.store.edit(next);
  }
  private removeRegion():void{
    if(!this.hasRegion()||this.store.busy)return;
    const next=this.store.plan.clone();
    next.regions.splice(this.selected,1);
    this.precise=false;
    this.selectRegion(Math.min(this.selected,next.regions.length-1));
    if(next.regions.length<2)this.allRegions=false;
    this.store.edit(next);
  }
  private regionSize(i:number):string{
    const r=this.rect(i);
    return (r.right-r.left)+' × '+(r.bottom-r.top);
  }
  private modeLabel(kind:string):string{
    return kind==='solid'?'色块':kind==='mosaic'?'马赛克':'模糊';
  }
  private add():void{
    const p=this.store.plan.clone(),s=this.store.source?.size;
    if(!s||this.store.busy||p.regions.length>=32)return;
    const l=Math.floor(s.width/4),t=Math.floor(s.height/3);
    p.regions.push(new Region(new RectPx(l,t,Math.max(l+1,Math.floor(s.width*3/4)),Math.max(t+1,Math.floor(s.height*2/3))),new Effect(this.currentShape())));
    if(this.currentShape()==='solid')p.regions[p.regions.length-1].effect.color=this.colorValue(this.activeInk());
    this.allRegions=false;this.selectRegion(p.regions.length-1);this.store.edit(p);
  }
  private exact(index:number,field:number,value:number):void{
    if(!this.hasRegion()||index!==this.selected||this.store.busy)return;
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
    }.width('100%').height('100%').borderRadius(9).backgroundColor(this.palette.selected).clip(true)
      .onAreaChange((_old:Area,next:Area)=>{this.resizeCanvas(Number(next.width),Number(next.height));})
      .onTouch((event:TouchEvent)=>this.touch(event))
  }
  @Builder inkStrip(){
    Scroll(){
      Row(){
        ForEach(this.swatches,(value:string,i:number)=>{
          Button({type:ButtonType.Normal}){
            Stack(){
              Text(this.activeInk()===value?'✓':'').width(29).height(29).borderRadius(6)
                .backgroundColor(value).border({width:1,color:this.palette.border})
                .fontColor(i>=3?Color.Black:Color.White).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center)
            }.width(37).height(37).borderRadius(9)
              .border({width:2,color:this.activeInk()===value?this.palette.text:Color.Transparent})
          }.width(44).height(44).padding(0).borderRadius(9).backgroundColor(Color.Transparent)
            .accessibilityText(this.inkNames[i]).accessibilityDescription(this.activeInk()===value?'已选中':'未选中')
            .onClick(()=>this.changeColor(value))
        })
      }
    }.width('100%').scrollable(ScrollDirection.Horizontal).align(Alignment.Start).scrollBar(BarState.Auto)
  }
  @Builder regionRow(i:number){
    Button({type:ButtonType.Normal}){
      Row({space:6}){
        Text(this.selected===i?'✓':'').width(16).fontColor(this.palette.text).fontSize(15)
        Text('选区 '+(i+1)).fontSize(14).fontColor(this.palette.text).fontWeight(FontWeight.Medium)
        Text(this.modeLabel(this.store.plan.regions[i]?.effect.kind??'solid')).fontSize(12).fontColor(this.palette.muted)
        Text(this.regionSize(i)).layoutWeight(1).textAlign(TextAlign.End).fontSize(13).fontColor(this.palette.muted)
          .minFontSize(10).maxFontSize(13).maxLines(1)
      }.width('100%')
    }.width('100%').height(44).padding({left:8,right:10}).borderRadius(8)
      .backgroundColor(this.selected===i?this.palette.selected:Color.Transparent)
      .accessibilityDescription(this.selected===i?'已选中':'未选中')
      .onClick(()=>{this.selectRegion(i);this.shape=this.currentShape();this.allRegions=false;})
  }
  @Builder coordinates(){
    Button({type:ButtonType.Normal}){
      Row(){
        Text('精确调整 · 像素').fontSize(14).fontColor(this.palette.muted).layoutWeight(1)
        Text(this.precise?'收起  −':'展开  ＋').fontSize(13).fontColor(this.palette.text)
      }.width('100%')
    }.height(44).width('100%').padding(0).backgroundColor(Color.Transparent)
      .onClick(()=>{this.precise=!this.precise;})
    if(this.precise){
      NumericField({palette:this.palette,fieldKey:this.selected,label:'左侧',value:this.rect(this.selected).left,
        max:this.sourceSize().width-this.rect(this.selected).right+this.rect(this.selected).left,commit:(v:number)=>this.exact(this.selected,0,v)})
      NumericField({palette:this.palette,fieldKey:this.selected,label:'顶部',value:this.rect(this.selected).top,
        max:this.sourceSize().height-this.rect(this.selected).bottom+this.rect(this.selected).top,commit:(v:number)=>this.exact(this.selected,1,v)})
      NumericField({palette:this.palette,fieldKey:this.selected,label:'宽度',value:this.rect(this.selected).right-this.rect(this.selected).left,
        min:1,max:this.sourceSize().width-this.rect(this.selected).left,commit:(v:number)=>this.exact(this.selected,2,v)})
      NumericField({palette:this.palette,fieldKey:this.selected,label:'高度',value:this.rect(this.selected).bottom-this.rect(this.selected).top,
        min:1,max:this.sourceSize().height-this.rect(this.selected).top,commit:(v:number)=>this.exact(this.selected,3,v)})
    }
  }
  @Builder maskPanel(){
    Column({space:6}){
      Row({space:3}){
        PanelOption({label:'不透明色块',sample:'solid',active:this.currentShape()==='solid',palette:this.palette,action:()=>this.chooseMode('solid')}).layoutWeight(1)
        PanelOption({label:'马赛克',sample:'mosaic',active:this.currentShape()==='mosaic',palette:this.palette,action:()=>this.chooseMode('mosaic')}).layoutWeight(1)
        PanelOption({label:'模糊',sample:'blur',active:this.currentShape()==='blur',palette:this.palette,action:()=>this.chooseMode('blur')}).layoutWeight(1)
      }.width('100%').padding(3).borderRadius(10).backgroundColor(this.palette.background)
      if(this.currentShape()==='solid'){
        this.inkStrip()
      }else{
        Text('仅弱化画面。敏感文字、证件号码和二维码请用不透明色块。').fontColor(this.palette.warm).fontSize(13).padding({top:4,bottom:4})
      }
      Divider().color(this.palette.border)
      Row({space:4}){
        Text(this.store.plan.regions.length+' / 32').fontSize(13).fontColor(this.palette.muted).layoutWeight(1)
        if(this.hasRegion()){
          Button('删除',{type:ButtonType.Normal}).height(44).width(48).padding(0).fontSize(14)
            .fontColor(this.palette.negative).backgroundColor(Color.Transparent).accessibilityText('删除选区 '+(this.selected+1))
            .onClick(()=>this.removeRegion())
        }
        Button(this.store.plan.regions.length>=32?'已达上限':'＋ 添加选区',{type:ButtonType.Normal})
          .height(44).padding({left:10,right:10}).fontSize(14).borderRadius(8)
          .fontColor(Color.White).backgroundColor(this.palette.accent).enabled(this.store.plan.regions.length<32&&!this.store.busy)
          .onClick(()=>this.add())
      }.width('100%')
      if(this.store.plan.regions.length===0){
        Text('添加选区后，拖动调整位置和大小。').fontSize(13).fontColor(this.palette.muted)
      }else{
        if(!this.allRegions&&this.hasRegion()){
          ForEach([this.selected],(i:number)=>{this.regionRow(i);},(i:number)=>String(i))
        }else{
          ForEach(this.store.plan.regions,(_r:Region,i:number)=>{this.regionRow(i);},(_r:Region,i:number)=>String(i))
        }
        if(this.store.plan.regions.length>1&&this.hasRegion()){
          Button(this.allRegions?'收起列表':'查看全部 '+this.store.plan.regions.length+' 个选区',{type:ButtonType.Normal})
            .width('100%').height(44).fontSize(14).fontColor(this.palette.text).backgroundColor(this.palette.background)
            .borderRadius(8).onClick(()=>{this.allRegions=!this.allRegions;})
        }
        if(this.hasRegion()){this.coordinates()}
      }
    }.alignItems(HorizontalAlign.Start).padding({left:14,right:14}).width('100%')
  }
  private panelScroll:Scroller=new Scroller();
  private icon(tool:Tool):Resource {
    const night=this.palette.background==='#151C24';
    if(tool===Tool.Mask)return night?$r('app.media.tool_mask_dark'):$r('app.media.tool_mask_light');
    if(tool===Tool.Water)return night?$r('app.media.tool_water_dark'):$r('app.media.tool_water_light');
    if(tool===Tool.Compress)return night?$r('app.media.tool_compress_dark'):$r('app.media.tool_compress_light');
    if(tool===Tool.Format)return night?$r('app.media.tool_format_dark'):$r('app.media.tool_format_light');
    return night?$r('app.media.tool_info_dark'):$r('app.media.tool_info_light');
  }
  @Builder tools(){
    ForEach(this.store.pageKey?[Tool.Mask,Tool.Water,Tool.Hidden]:[Tool.Mask,Tool.Water,Tool.Compress,Tool.Format,Tool.Hidden],(tool:Tool)=>{
      Button({type:ButtonType.Normal}){
        Column({space:3}){
          Image(this.icon(tool)).width(22).height(22)
          Text(tool===Tool.Hidden?'元数据':tool).fontSize(13).maxLines(1).minFontSize(10).maxFontSize(13)
            .fontWeight(this.store.tool===tool?FontWeight.Bold:FontWeight.Normal).fontColor(this.palette.text)
        }
      }.width(this.sideBySide()?this.railWidth()-8:Math.floor((this.viewWidth-12)/(this.store.pageKey?3:5)))
        .padding(0).height(54).borderRadius(9).backgroundColor(this.store.tool===tool&&!this.collapsed?this.palette.selected:Color.Transparent)
        .accessibilityText(tool+(this.store.tool===tool&&!this.collapsed?' 已展开，再点收起':' 展开设置'))
        .onClick(()=>{
          this.store.originalVisible=false;
          if(this.store.tool!==tool){
            this.allRegions=false;this.precise=false;
            if(!this.collapsed)this.panelScroll.scrollTo({xOffset:0,yOffset:0,animation:false});
          }
          this.collapsed=this.store.tool===tool?!this.collapsed:false;
          this.store.tool=tool;
        })
    })
  }
  @Builder controls(){
    Row({space:1}){
      if(this.boardWidth()>390&&this.store.source){
        Text(this.store.source.size.label()).fontSize(13).layoutWeight(1).fontColor(this.palette.muted)
      }
      Button('−',{type:ButtonType.Normal}).width(44).padding(0).height(44).fontSize(21)
        .backgroundColor(Color.Transparent).fontColor(this.palette.text).enabled(this.zoom>1)
        .accessibilityText('缩小').onClick(()=>this.changeZoom(0.8))
      Button(Math.round(this.zoom*100)+'%',{type:ButtonType.Normal}).height(44).padding(3).fontSize(14)
        .backgroundColor(Color.Transparent).fontColor(this.palette.text).accessibilityText('恢复适配')
        .onClick(()=>{this.resetTouch();this.zoom=1;this.panX=0;this.panY=0;})
      Button('＋',{type:ButtonType.Normal}).width(44).padding(0).height(44).fontSize(18)
        .backgroundColor(Color.Transparent).fontColor(this.palette.text).enabled(this.zoom<5)
        .accessibilityText('放大').onClick(()=>this.changeZoom(1.25))
      Button(this.store.originalVisible?'看效果':'对比原图',{type:ButtonType.Normal}).height(44).fontSize(13).padding(3)
        .borderRadius(8).backgroundColor(this.store.originalVisible?this.palette.accent:this.palette.surface)
        .fontColor(this.store.originalVisible?Color.White:this.palette.text)
        .onTouch((event:TouchEvent)=>{
          if(event.type===TouchType.Down){
            this.pressedAt=Date.now();this.wasComparing=this.store.originalVisible;this.store.originalVisible=true;
          }
          if(event.type===TouchType.Up||event.type===TouchType.Cancel)this.store.originalVisible=false;
        }).onClick(()=>{
          if(!this.pressedAt)this.store.originalVisible=!this.store.originalVisible;
          else if(Date.now()-this.pressedAt<320)this.store.originalVisible=!this.wasComparing;
          this.pressedAt=0;
        }).accessibilityText('轻点切换或按住对比原图')
    }.width('100%').height(46).justifyContent(FlexAlign.Center)
  }
  build(){
    Flex({direction:this.sideBySide()?FlexDirection.Row:FlexDirection.Column}){
      if(this.sideBySide()){
        Scroll(){Column({space:6}){this.tools()}.padding({top:6,bottom:6})}
          .width(this.railWidth()).height('100%').backgroundColor(this.palette.surface).flexShrink(0)
      }
      Column(){
        Column(){this.canvas()}.layoutWeight(1).width('100%')
        this.controls()
      }.width(this.boardWidth()).height(this.boardHeight()).padding({left:6,right:6,top:6}).flexShrink(0)
      if(!this.collapsed){
        Scroll(this.panelScroll){
          Column({space:6}){
            Row(){
              Text(this.store.tool===Tool.Mask?'隐私遮挡':this.store.tool===Tool.Hidden?'元数据':this.store.tool)
                .fontWeight(FontWeight.Bold).fontColor(this.palette.text).fontSize(16).layoutWeight(1)
              if(this.store.source&&this.store.source.original.label()===this.store.source.size.label()&&this.boardWidth()<=390){
                Text(this.store.source.size.label()).fontSize(12).fontColor(this.palette.muted)
              }
              Button('收起',{type:ButtonType.Normal}).height(44).fontSize(14).backgroundColor(Color.Transparent)
                .fontColor(this.palette.muted).onClick(()=>{this.collapsed=true;})
            }.width('100%').padding({left:14})
            if(this.store.source&&this.store.source.original.label()!==this.store.source.size.label()){
              Text('来源 '+this.store.source.original.label()+' · 处理 '+this.store.source.size.label())
                .padding({left:14}).fontSize(13).fontColor(this.palette.muted)
            }
          if(this.store.tool===Tool.Mask){this.maskPanel()}
          else{PlanPanel({plan:this.store.plan,tool:this.store.tool,palette:this.palette,source:this.store.source?.size??new Size(1200,900),
            edge:this.store.cap?.edge??4096,alpha:this.store.source?.alpha??false,commit:(p:Plan)=>{this.store.edit(p);},estimate:()=>{this.store.exportImage(true);}})}
        if(this.store.before&&this.store.after&&this.store.result){
          Text('试算结果 · '+this.store.result.size.label()).fontSize(14).fontColor(this.palette.text)
          Row({space:6}){
            Column(){Image(this.store.before).height(120).objectFit(ImageFit.Contain);Text('处理前')}.layoutWeight(1)
            Column(){Image(this.store.after).height(120).objectFit(ImageFit.Contain);Text('编码结果')}.layoutWeight(1)
          }
          Button('使用这份结果',{type:ButtonType.Normal}).borderRadius(9).backgroundColor(this.palette.accent).onClick(()=>this.store.go(AppScreen.Result))
        }
          }.alignItems(HorizontalAlign.Start).width('100%').padding({bottom:12})
        }.width(this.sideBySide()?this.traySize():this.viewWidth).height(this.sideBySide()?this.viewHeight:this.traySize())
          .backgroundColor(this.palette.surface).flexShrink(0)
      }
      if(!this.sideBySide()){
        Row(){this.tools()}.width('100%').height(62).justifyContent(FlexAlign.SpaceEvenly)
          .backgroundColor(this.palette.surface).flexShrink(0)
      }
    }.width('100%').height('100%')
      .onAreaChange((_old:Area,next:Area)=>{
        if(Number(next.width)>0&&Number(next.height)>0){
          this.viewWidth=Number(next.width);this.viewHeight=Number(next.height);
        }
      })
      .onDisAppear(()=>{this.resetTouch();this.store.originalVisible=false;})
  }
}
