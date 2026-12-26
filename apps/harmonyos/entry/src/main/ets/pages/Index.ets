import { common, Want } from '@kit.AbilityKit';
import { LengthMetrics } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { Palette, light, darkPalette, scenarios, Scenario } from '../Design';
import { ChoiceChip, EditorScreen, HiddenPanel, PlanPanel } from '../Editor';
import { Store } from '../Store';
import { Platform } from '../Platform';
import { AppScreen, Page, BatchLine, Paper, PickMode, Plan, Size, Source, Pending, Tool, bytesLabel, errorText } from '../Domain';
import { PRIVACY_POLICY_VERSION, PRIVACY_POLICY_SECTIONS, PrivacyPolicySection } from '../PrivacyPolicy';

@Entry
@Component
struct Index {
  @State windowWidth:number=360;
  @State windowHeight:number=640;
  @StorageLink('halfFold') halfFold:boolean=false;
  @StorageLink('sessionStore') model: Store = new Store();
  @StorageLink('foreground') @Watch('handleForeground') foreground: boolean=true;
  @StorageLink('darkMode') dark: boolean=false;
  @State prompt: string='';
  @State licenseText: string='';
  @State batchTool: Tool=Tool.Water;
  @State preview: image.PixelMap | undefined = undefined;
  @State full:boolean=false;
  private palette():Palette {return this.dark?darkPalette():light;}
  aboutToAppear():void{
    const context=this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.handleForeground();
    this.model.start(new Platform(context));
  }
  private handleForeground():void{this.model.setForeground(this.foreground);}
  onBackPress():boolean{
    if(this.prompt||this.full){this.prompt='';this.full=false;return true;}
    if(this.model.notice){this.model.notice='';return true;}
    if(this.model.firstRunPrivacy){
      if(!this.model.busy)this.exitPrivacy();
      return true;
    }
    if(this.model.pending.length){this.model.pending=[];return true;}
    if(this.model.ratioPending||this.model.targetFailed){this.model.ratioPending=false;this.model.targetFailed=false;return true;}
    if(this.model.screen===AppScreen.Home)return false;
    this.back();return true;
  }
  private exitPrivacy():void{
    const context=this.getUIContext().getHostContext() as common.UIAbilityContext;
    context.terminateSelf().catch(()=>{this.model.notice='未退出，请使用系统返回键重试。';});
  }
  private back():void{
    if(this.model.busy){
      if(this.model.screen===AppScreen.Queue)this.prompt='cancel';
      else this.model.cancel();
      return;
    }
    if(this.model.screen===AppScreen.Editor){const page=!!this.model.pageKey;this.model.releaseEditor();this.model.go(page?AppScreen.Pdf:AppScreen.Home);}
    else if(this.model.screen===AppScreen.Result)this.model.go(this.model.origin);
    else if(this.model.screen===AppScreen.Queue)this.model.go(AppScreen.Batch);
    else this.model.go(AppScreen.Home);
  }
  private select(mode:PickMode,scenario?:Scenario):void{this.model.mode=mode;this.model.scenario=scenario;this.prompt='picker';}
  private title():string{
    switch(this.model.screen){
      case AppScreen.Home:return '隐私文档';
      case AppScreen.Editor:return '图片工作台';
      case AppScreen.Pdf:return '图片转 PDF';
      case AppScreen.Batch:return '批量处理';
      case AppScreen.Queue:return '任务队列';
      case AppScreen.About:return '关于';
      case AppScreen.Privacy:return '隐私政策';
      default:return '结果';
    }
  }
  private async licenses():Promise<void>{
    const p=this.model.platform;if(!p)return;
    try{this.licenseText=await p.license();this.prompt='licenses';}
    catch(_e){this.model.notice='无法打开离线许可证。';}
  }
  private async feedback():Promise<void>{
    this.prompt='';
    const context=this.getUIContext().getHostContext() as common.UIAbilityContext;
    const want:Want={action:'ohos.want.action.viewData',uri:'https://anwaning.online/projects/privatedocs',entities:['entity.system.browsable']};
    try{await context.startAbility(want);}catch(_e){this.model.notice='没有可用的系统浏览器。';}
  }
  @Builder action(label:string,op:()=>void,primary:boolean=false,enabled:boolean=true){
    Button(label,{type:ButtonType.Normal}).height(44).borderRadius(9).fontSize(15)
      .backgroundColor(primary?this.palette().accent:this.palette().surface)
      .fontColor(primary?Color.White:this.palette().text).border({width:1,color:this.palette().border})
      .enabled(enabled).onClick(op)
  }
  @Builder header(){
    Row({space:4}){
      if(this.model.screen===AppScreen.Home||this.model.firstRunPrivacy){
        Image($rawfile('runtime/samples/brand.png')).width(36).height(36).accessibilityLevel('no')
      }else{
        Button('‹',{type:ButtonType.Normal}).fontSize(28).width(44).height(44).backgroundColor(this.palette().surface).fontColor(this.palette().text)
          .accessibilityText('返回').onClick(()=>this.back())
      }
      Text(this.title()).fontSize(this.model.screen===AppScreen.Home?24:18).maxLines(2).textOverflow({overflow:TextOverflow.Ellipsis}).fontWeight(FontWeight.Bold).fontColor(this.palette().text).layoutWeight(1)
      if(this.model.screen===AppScreen.Home){this.action('关于',()=>this.model.go(AppScreen.About))}
      if(this.model.screen===AppScreen.Editor){
        Button('↶',{type:ButtonType.Normal}).fontSize(24).width(44).height(44).backgroundColor(this.palette().surface).fontColor(this.palette().text)
          .accessibilityText('撤销').enabled(this.model.canUndo&&!this.model.busy).onClick(()=>this.model.step(true))
        Button('↷',{type:ButtonType.Normal}).fontSize(24).width(44).height(44).backgroundColor(this.palette().surface).fontColor(this.palette().text)
          .accessibilityText('重做').enabled(this.model.canRedo&&!this.model.busy).onClick(()=>this.model.step(false))
        Button(this.model.pageKey?'完成本页':'导出',{type:ButtonType.Normal}).height(44).borderRadius(10)
          .backgroundColor(this.palette().accent).fontColor(Color.White)
          .enabled(!this.model.busy&&!!this.model.source&&!!this.model.preview)
          .onClick(()=>{if(this.model.pageKey)this.model.donePage();else this.model.exportImage(false);})
      }
    }.width('100%').padding({left:12,right:12}).constraintSize({minHeight:56}).backgroundColor(this.palette().surface)
  }
  @Builder tile(label:string,detail:string,key:string,op:()=>void){
    Column({space:6}){
      Image($rawfile('runtime/icons/'+key+'.png')).width(28).height(28).padding(5)
        .borderRadius(9).backgroundColor(this.palette().accent).accessibilityLevel('no')
      Text(label).fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
      Text(detail).fontSize(13).fontColor(this.palette().muted)
    }.alignItems(HorizontalAlign.Start).layoutWeight(1).constraintSize({minHeight:100}).padding(12)
      .borderRadius(12).backgroundColor(this.palette().surface).border({width:1,color:this.palette().border})
      .onClick(op).accessibilityDescription(label)
  }
  private wide():boolean{
    return this.windowWidth>=760&&(!this.halfFold||this.windowWidth>this.windowHeight);
  }
  @Builder route(icon:string,label:string,open:()=>void){
    Row({space:12}){
      Image($rawfile('runtime/icons/'+icon+'.png')).width(28).height(28).padding(4).backgroundColor(this.palette().accent).borderRadius(7)
      Text(label).fontWeight(FontWeight.Medium).fontColor(this.palette().text).layoutWeight(1)
      Text('›').fontSize(24).fontColor(this.palette().muted)
    }.width('100%').constraintSize({minHeight:60}).padding(12).onClick(open).accessibilityText(label)
  }
  @Builder home(){
    Text('离线处理  ·  无广告  ·  无需账号').fontSize(15).fontColor(this.palette().muted).onClick(()=>this.model.go(AppScreen.Privacy))
    Flex({direction:this.wide()?FlexDirection.Row:FlexDirection.Column,justifyContent:FlexAlign.SpaceBetween}){
      Column({space:16}){
        Button({type:ButtonType.Normal}){
          Row({space:10}){
            Image($rawfile('runtime/icons/image.png')).width(25).height(25)
            Text('选择图片').fontSize(20).fontWeight(FontWeight.Bold).fontColor(Color.White)
          }
        }.width('100%').height(64).borderRadius(12).backgroundColor(this.palette().accent)
          .onClick(()=>this.select(PickMode.Single)).accessibilityText('选择图片')
        Column(){
          this.route('pdf','图片转 PDF',()=>this.model.newPdf())
          Divider().color(this.palette().border)
          this.route('batch','批量处理',()=>{
            this.model.batchSources=[];this.model.batchPlan=new Plan();this.model.go(AppScreen.Batch);this.select(PickMode.Batch);
          })
        }.width('100%').borderRadius(12).backgroundColor(this.palette().surface)
          .border({width:1,color:this.palette().border})
      }.width(this.wide()?'45%':'100%').padding({top:10})
      Column({space:10}){
        Text('常用场景').fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
        Row({space:10}){this.preset(scenarios[0],'person');this.preset(scenarios[1],'pdf')}.width('100%')
        Row({space:10}){this.preset(scenarios[2],'key');this.preset(scenarios[3],'mask')}.width('100%')
      }.width(this.wide()?'51%':'100%').padding({top:this.wide()?10:20}).alignItems(HorizontalAlign.Start)
    }.width('100%')
    Row({space:10}){
      Image($rawfile('runtime/samples/document.png')).width(48).height(38).objectFit(ImageFit.Contain)
      Text('使用虚构示例体验').fontSize(15).fontColor(this.palette().muted).layoutWeight(1)
      Text('›').fontColor(this.palette().muted)
    }.height(52).width('100%').onClick(()=>this.model.sample())
  }
  @Builder preset(s:Scenario,icon:string){this.tile(s.name,s.description,icon,()=>this.select(PickMode.Single,s));}
  @Builder pageCell(i:number){
    Column({space:4}){
      Row({space:10}){
        Stack(){
          if(this.model.pages[i].thumb){
            Image(this.model.pages[i].thumb).width('100%').height('100%').objectFit(ImageFit.Contain)
          }
        }.width(76).height(60).backgroundColor(this.palette().background).borderRadius(6)
          .onClick(()=>{this.preview=this.model.pages[i].thumb;this.prompt='preview';}).accessibilityText('预览')
        Column({space:4}){
          Text((i+1)+'. '+this.model.pages[i].source.name).fontColor(this.palette().text).fontWeight(FontWeight.Medium)
          Text(this.model.pages[i].source.size.label()).fontSize(13).fontColor(this.palette().muted)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text('☰').width(44).height(48).fontSize(20).textAlign(TextAlign.Center).fontColor(this.palette().muted)
          .accessibilityText('上下拖动调整顺序')
          .gesture(PanGesture({direction:PanDirection.Vertical}).onActionEnd((e:GestureEvent)=>{
            if(Math.abs(e.offsetY)<22)return;
            const step=Math.sign(e.offsetY)*Math.max(1,Math.round(Math.abs(e.offsetY)/124));
            this.model.movePage(i,Math.max(0,Math.min(this.model.pages.length-1,i+step)));
          }))
      }.width('100%')
      Row(){
        Button('上移',{type:ButtonType.Normal}).enabled(i>0).onClick(()=>this.model.movePage(i,i-1))
          .layoutWeight(1).height(44).fontSize(14).padding(0).backgroundColor(Color.Transparent).fontColor(this.palette().text)
        Button('下移',{type:ButtonType.Normal}).enabled(i+1<this.model.pages.length).onClick(()=>this.model.movePage(i,i+1))
          .layoutWeight(1).height(44).fontSize(14).padding(0).backgroundColor(Color.Transparent).fontColor(this.palette().text)
        Button('编辑',{type:ButtonType.Normal}).onClick(()=>this.model.editPage(this.model.pages[i]))
          .layoutWeight(1).height(44).fontSize(14).padding(0).backgroundColor(Color.Transparent).fontColor(this.palette().text)
        Button('删除',{type:ButtonType.Normal}).onClick(()=>this.model.dropPage(i))
          .layoutWeight(1).height(44).fontSize(14).padding(0).backgroundColor(Color.Transparent).fontColor(this.palette().negative)
      }.width('100%')
      Divider().color(this.palette().border)
    }.width('100%').padding({left:10,right:10,top:10})
  }
  @Builder pdf(){
    Flex({direction:this.wide()?FlexDirection.Row:FlexDirection.Column,justifyContent:FlexAlign.SpaceBetween}){
      Column({space:10}){
        if(this.model.pages.length){
          Text('共 '+this.model.pages.length+' 张图片 · 点缩略图预览').fontColor(this.palette().muted)
          Column(){
            ForEach(this.model.pages,(page:Page,i:number)=>{this.pageCell(i)},(page:Page,i:number)=>page.source.path+'#'+i)
          }.width('100%').backgroundColor(this.palette().surface).borderRadius(12)
        }else{
          Text('选择图片，按顺序合成 PDF').fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
          Text('每张图一页，等比居中，不裁切。').fontColor(this.palette().muted)
        }
        Button('＋  添加图片',{type:ButtonType.Normal}).width('100%').height(50).borderRadius(10)
          .backgroundColor(this.palette().surface).fontColor(this.palette().accent)
          .border({width:1,color:this.palette().muted,style:BorderStyle.Dashed}).onClick(()=>this.select(PickMode.Pdf))
        if(this.model.removed){this.action('撤销删除',()=>this.model.undoDrop())}
      }.alignItems(HorizontalAlign.Start).width(this.wide()?'55%':'100%')
      Column({space:10}){
        Text('PDF 设置').fontWeight(FontWeight.Bold).fontColor(this.palette().text)
        Flex({wrap:FlexWrap.Wrap,alignItems:ItemAlign.Center}){
          Text('纸张').width(72).fontSize(15).fontColor(this.palette().muted)
          ChoiceChip({label:'A4',active:this.model.paper.paper==='a4',palette:this.palette(),action:()=>{this.model.paper=new Paper('a4',this.model.paper.orientation,this.model.paper.margin_points);}})
          ChoiceChip({label:'Letter',active:this.model.paper.paper==='letter',palette:this.palette(),action:()=>{this.model.paper=new Paper('letter',this.model.paper.orientation,this.model.paper.margin_points);}})
        }.width('100%')
        Flex({wrap:FlexWrap.Wrap,alignItems:ItemAlign.Center}){
          Text('方向').width(72).fontSize(15).fontColor(this.palette().muted)
          ChoiceChip({label:'纵向',active:this.model.paper.orientation==='portrait',palette:this.palette(),action:()=>{this.model.paper=new Paper(this.model.paper.paper,'portrait',this.model.paper.margin_points);}})
          ChoiceChip({label:'横向',active:this.model.paper.orientation==='landscape',palette:this.palette(),action:()=>{this.model.paper=new Paper(this.model.paper.paper,'landscape',this.model.paper.margin_points);}})
        }.width('100%')
        Flex({wrap:FlexWrap.Wrap,alignItems:ItemAlign.Center}){
          Text('边距').width(72).fontSize(15).fontColor(this.palette().muted)
          ChoiceChip({label:'无边距',active:this.model.paper.margin_points===0,palette:this.palette(),action:()=>{this.model.paper=new Paper(this.model.paper.paper,this.model.paper.orientation,0);}})
          ChoiceChip({label:'标准 24 pt',active:this.model.paper.margin_points===24,palette:this.palette(),action:()=>{this.model.paper=new Paper(this.model.paper.paper,this.model.paper.orientation,24);}})
        }.width('100%')
      }.alignItems(HorizontalAlign.Start).width(this.wide()?'42%':'100%').padding({top:this.wide()?0:20})
    }.width('100%')
  }
  @Builder batch(){
    Flex({direction:this.wide()?FlexDirection.Row:FlexDirection.Column,justifyContent:FlexAlign.SpaceBetween}){
      Column({space:8}){
        Text('已选 '+this.model.batchSources.length+' 张图片').fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
        ForEach(this.model.batchSources,(s:Source,i:number)=>{
          Row({space:8}){
            Text(String(i+1)).fontColor(this.palette().muted)
            Column({space:3}){
              Text(s.name).fontColor(this.palette().text)
              Text(s.size.label()).fontSize(13).fontColor(this.palette().muted)
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
            this.action('移除',()=>{this.model.batchSources=this.model.batchSources.filter(p=>p.path!==s.path);})
          }.width('100%').padding(6).backgroundColor(this.palette().surface)
        },(s:Source,i:number)=>s.path+'#'+i)
        Button('＋  选择图片',{type:ButtonType.Normal}).width('100%').height(48).borderRadius(10)
          .backgroundColor(this.palette().surface).fontColor(this.palette().accent).onClick(()=>this.select(PickMode.Batch))
      }.width(this.wide()?'44%':'100%').alignItems(HorizontalAlign.Start)
      Column({space:10}){
        Text('统一处理设置').fontWeight(FontWeight.Bold).fontColor(this.palette().text)
    Flex({wrap:FlexWrap.Wrap}){
      ForEach([Tool.Water,Tool.Compress,Tool.Format,Tool.Hidden],(t:Tool)=>{ChoiceChip({label:t,active:this.batchTool===t,palette:this.palette(),action:()=>{this.batchTool=t;}})})
    }
    PlanPanel({plan:this.model.batchPlan,tool:this.batchTool,palette:this.palette(),batch:true,
      source:this.model.batchSources[0]?.size??new Size(1200,900),edge:this.model.cap?.edge??4096,
      alpha:this.model.batchSources.some(s=>s.alpha),commit:(p:Plan)=>{this.model.batchPlan=p;}})
      }.alignItems(HorizontalAlign.Start).width(this.wide()?'53%':'100%').padding({top:this.wide()?0:18})
    }.width('100%')
  }
  @Builder footer(){
    if(this.model.screen===AppScreen.Pdf||this.model.screen===AppScreen.Batch){
      Button(this.model.screen===AppScreen.Pdf?'生成 PDF':'确认保存位置',{type:ButtonType.Normal})
        .height(50).width('92%').constraintSize({maxWidth:520}).borderRadius(10).margin({top:6,bottom:10})
        .backgroundColor(this.palette().accent).fontColor(Color.White)
        .enabled(!this.model.busy&&(this.model.screen===AppScreen.Pdf?this.model.pages.length>0:this.model.batchSources.length>0))
        .onClick(()=>{if(this.model.screen===AppScreen.Pdf)this.model.generatePdf();else this.prompt='folder';})
    }
  }
  @Builder queue(){
    Text(this.model.busy?'正在批量处理':'批量处理结果').fontSize(24).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
    Text('已保存 '+this.model.lines.filter(l=>!!l.saved).length+' · 失败 '+this.model.lines.filter(l=>l.outcome===2).length+
      ' · 未完成 '+this.model.lines.filter(l=>!l.saved&&l.outcome!==2).length).fontColor(this.palette().muted)
    if(this.model.batchSnapshot){
      Text(this.model.batchSnapshot.encoding.format.toUpperCase()+' · '+(this.model.batchSnapshot.watermark?'水印':'无水印')+' · '+
        (this.model.batchSnapshot.target?'≤ '+this.model.batchSnapshot.target.max_kb+' KB':'无体积限制')+' · 清理隐藏信息').fontColor(this.palette().muted)
    }
    if(this.model.busy){
      Progress({value:this.model.progress.done,total:Math.max(1,this.model.progress.total),type:ProgressType.Linear}).width('100%')
      Text(this.model.progress.done+' / '+this.model.progress.total+' · '+(this.model.progress.phase===2?'校验':'处理')).fontColor(this.palette().muted)
    }
    if(this.model.busy){this.action('取消任务',()=>{this.prompt='cancel';})}
    else if(this.model.lines.some(l=>l.outcome===2)){this.action('仅重试失败项',()=>this.model.batch('copies',true),true)}
    ForEach(this.model.lines,(l:BatchLine,i:number)=>{
      Column({space:5}){
        Text(l.source.name).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
        Text(l.saved?'已保存':l.outcome===2?errorText(l.error):l.outcome===3?'已取消':
          this.model.busy&&i===this.model.progress.done?'正在处理':'未完成').fontColor(l.saved?this.palette().positive:l.outcome===2?this.palette().negative:this.palette().muted)
        if(l.saved){
          Button('分享此副本',{type:ButtonType.Normal}).height(44).borderRadius(10)
            .backgroundColor(this.palette().surface).fontColor(this.palette().text)
            .border({width:1,color:this.palette().border}).enabled(!this.model.busy).onClick(()=>this.model.shareBatch(l))
        }
      }.width('100%').padding(12).borderRadius(14).backgroundColor(this.palette().surface).alignItems(HorizontalAlign.Start)
    },(l:BatchLine)=>l.source.path+'#'+l.outcome+'#'+l.error+'#'+l.saved)

  }
  @Builder navigationPages(){
    if(this.model.result?.format===5){
      Row({space:8}){
        Button('上一页',{type:ButtonType.Normal}).height(44).borderRadius(10)
          .backgroundColor(this.palette().surface).fontColor(this.palette().text)
          .border({width:1,color:this.palette().border}).enabled(this.model.resultPage>0&&!this.model.busy).onClick(()=>this.model.viewPage(this.model.resultPage-1))
        Text((this.model.resultPage+1)+' / '+(this.model.result?.pages??0))
        Button('下一页',{type:ButtonType.Normal}).height(44).borderRadius(10)
          .backgroundColor(this.palette().surface).fontColor(this.palette().text)
          .border({width:1,color:this.palette().border}).enabled(this.model.resultPage+1<(this.model.result?.pages??0)&&!this.model.busy).onClick(()=>this.model.viewPage(this.model.resultPage+1))
      }
    }
  }
  @Builder result(){
    Text(this.model.saved?'副本已保存':'请检查导出效果').fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
    if(this.model.result){
      Flex({direction:this.wide()?FlexDirection.Row:FlexDirection.Column,justifyContent:FlexAlign.SpaceBetween}){
        Column({space:8}){
      if(this.model.resultMap){
        Image(this.model.resultMap).width('100%').height(Math.max(160,Math.min(460,this.windowHeight*0.4))).objectFit(ImageFit.Contain)
          .onClick(()=>{this.full=true;}).accessibilityText('全屏查看结果')
      }
      this.navigationPages()
      Button('全屏查看结果',{type:ButtonType.Normal}).height(44).borderRadius(10)
        .backgroundColor(this.palette().surface).fontColor(this.palette().text)
        .border({width:1,color:this.palette().border}).enabled(!!this.model.resultMap).onClick(()=>{this.full=true;})
        }.width(this.wide()?'53%':'100%')
        Column({space:10}){
          Text('文件校验通过').fontColor(this.palette().positive).fontWeight(FontWeight.Bold)
      Column({space:5}){
        Text(this.model.result.extension().toUpperCase()+' · '+bytesLabel(this.model.result.bytes.byteLength)).fontColor(this.palette().text)
        if(this.model.result.format===5){Text(this.model.result.pages+' 页 · 等比排版 · 清理隐藏信息')}
        else{
          Text('最终尺寸 '+this.model.result.size.label())
          if(this.model.source&&this.model.source.original.label()!==this.model.source.size.label()){
            Text('来源 '+this.model.source.original.label()+' → 处理 '+this.model.source.size.label())
          }
          if(this.model.plan.target){Text('目标 ≤ '+this.model.plan.target.max_kb+' KB · 符合')}
          Text((this.model.plan.regions.length?'遮挡 · ':'')+(this.model.plan.watermark?'水印 · ':'')+'格式转换 · 清理隐藏信息')
        }
        Text('清理受支持的隐藏信息。请自行检查画面上的可见内容。').fontColor(this.palette().muted)
      }.padding(12).borderRadius(12).backgroundColor(this.palette().surface).width('100%').alignItems(HorizontalAlign.Start)
      if(!this.model.saved){Text('已生成，尚未保存').fontColor(this.palette().muted)}
      if(this.model.shared){Text('已调用系统分享，接收结果由接收应用管理。').fontColor(this.palette().muted)}
      Flex({wrap:FlexWrap.Wrap}){
        Button('保存副本',{type:ButtonType.Normal}).height(44).borderRadius(10)
          .backgroundColor(this.palette().accent).fontColor(Color.White)
          .border({width:1,color:this.palette().border}).enabled(!this.model.saved&&!this.model.busy).onClick(()=>this.model.save())
        Button('系统分享',{type:ButtonType.Normal}).height(44).borderRadius(10)
          .backgroundColor(this.palette().surface).fontColor(this.palette().text)
          .border({width:1,color:this.palette().border}).enabled(!this.model.busy).onClick(()=>this.model.share())
        this.action('返回修改',()=>this.model.go(this.model.origin))
        this.action('处理下一张',()=>{this.select(PickMode.Single);})
      }
      Text('原始图片未被修改。').fontColor(this.palette().muted)
        }.alignItems(HorizontalAlign.Start).width(this.wide()?'44%':'100%').padding({top:10})
      }.width('100%')
    }
  }
  @Builder privacy(){
    Text('政策版本 '+PRIVACY_POLICY_VERSION).fontColor(this.palette().muted)
    ForEach(PRIVACY_POLICY_SECTIONS,(section:PrivacyPolicySection)=>{
      Column({space:7}){
        Text(section.title).fontSize(17).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
        Text(section.content).fontColor(this.palette().text).lineSpacing(LengthMetrics.vp(6))
      }.width('100%').alignItems(HorizontalAlign.Start).padding(13).borderRadius(14)
        .backgroundColor(this.palette().surface).border({width:1,color:this.palette().border})
    },(section:PrivacyPolicySection)=>section.title)
    Text('线上隐私声明：anwaning.online/legal/apps/privatedocs').fontColor(this.palette().muted)
    Text('政策全文随应用提供，可在离线状态阅读。').fontColor(this.palette().muted)
    if(this.model.firstRunPrivacy){
      Text('仅在主动同意后记录本机政策版本。政策更新时会再次询问。').fontColor(this.palette().text)
    }
  }
  @Builder consentBar(){
    Row({space:10}){
      Button('不同意',{type:ButtonType.Normal}).layoutWeight(1).height(48).borderRadius(10)
        .backgroundColor(this.palette().accent).fontColor(Color.White).enabled(!this.model.busy)
        .onClick(()=>this.model.declinePrivacy())
      Button('同意',{type:ButtonType.Normal}).layoutWeight(1).height(48).borderRadius(10)
        .backgroundColor(this.palette().accent).fontColor(Color.White).enabled(!this.model.busy)
        .onClick(()=>this.model.acceptPrivacy())
    }.width('100%').constraintSize({maxWidth:620}).padding(10)
  }
  @Builder declinedPage(){
    Text('你选择了不同意').fontColor(this.palette().text).fontSize(22)
    Text('未记录同意，也不会读取图片。你可以退出，或重新查看政策。').fontColor(this.palette().text)
    this.action('退出应用',()=>this.exitPrivacy())
    this.action('重新查看隐私政策',()=>{this.model.declined=false;})
    this.action('离线许可证',()=>this.licenses())
  }
  @Builder about(){
    Image($rawfile('runtime/samples/brand.png')).width(64).height(64)
    Text('隐私文档').fontSize(23).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
    Text('鸿蒙版 0.1.4 · Rust 内核 0.1.0 · ABI 1.0').fontColor(this.palette().muted)
    this.action('隐私政策（离线全文）',()=>this.model.go(AppScreen.Privacy))
    this.action('开源内核与许可证（离线）',()=>this.licenses())
    Text('官网 anwaning.online').fontColor(this.palette().text).copyOption(CopyOptions.LocalDevice)
    Text('anwaning2027@gmail.com').fontColor(this.palette().accent).copyOption(CopyOptions.LocalDevice)
    this.action('反馈与建议',()=>{this.prompt='feedback';})
    Text('晚风轻起 · 宁静致远').fontColor(this.palette().warm)
  }
  @Builder promptCard(){
    Scroll(){
    Column({space:12}){
      if(this.prompt==='picker'){
        Text('选择图片').fontWeight(FontWeight.Bold)
        this.action('系统相册',()=>{this.prompt='';this.model.pick(true);},true)
        this.action('系统文件',()=>{this.prompt='';this.model.pick(false);})
        this.action('取消',()=>{this.prompt='';})
      }else if(this.prompt==='folder'){
        Text('确认批量保存位置').fontWeight(FontWeight.Bold)
        Text('每次创建独立目录。实际写入成功后才计为已保存。')
        this.action('应用副本 / 处理副本',()=>{this.prompt='';this.model.batch('copies');},true)
        this.action('应用副本 / 材料交付',()=>{this.prompt='';this.model.batch('delivery');})
        this.action('取消',()=>{this.prompt='';})
      }else if(this.prompt==='cancel'){
        Text('取消任务？已保存的副本保留。')
        this.action('取消任务',()=>{this.prompt='';this.model.cancel();},true)
        this.action('继续处理',()=>{this.prompt='';})
      }else if(this.prompt==='feedback'){
        Text('反馈与建议').fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
        Text('反馈邮箱（长按复制）').fontColor(this.palette().muted)
        Text('anwaning2027@gmail.com').fontColor(this.palette().accent).copyOption(CopyOptions.LocalDevice)
        Text('请勿上传真实证件或敏感资料。').fontColor(this.palette().muted)
        this.action('打开项目页',()=>this.feedback(),true)
        this.action('取消',()=>{this.prompt='';})
      }else if(this.prompt==='licenses'){
        Text('离线许可证').fontWeight(FontWeight.Bold)
        Text(this.licenseText).fontColor(this.palette().text)
        this.action('关闭',()=>{this.prompt='';})
      }else if(this.prompt==='preview'){
        Text('页面预览')
        if(this.preview){Image(this.preview).height(Math.min(330,this.windowHeight*0.44)).width('100%').objectFit(ImageFit.Contain)}
        this.action('关闭',()=>{this.prompt='';this.preview=undefined;})
      }else if(this.model.pending.length>0){
        Text('部分图片超出导入尺寸').fontWeight(FontWeight.Bold)
        ForEach(this.model.pending.filter(p=>!this.model.cap?.fits(p.original)),(p:Pending)=>{
          Text(p.name+' · '+p.original.label()+' → '+(this.model.cap?.legal(p.original).label()??'')).fontColor(this.palette().muted)
        },(p:Pending)=>p.path)
        Text('缩小可能影响清晰度，仅用于本次处理，原图不变。')
        this.action('缩小后导入',()=>this.model.approveImport(1),true)
        this.action('选择更小尺寸',()=>this.model.approveImport(.8))
        this.action('重新选择',()=>{this.model.pending=[];this.prompt='picker';})
        this.action('取消',()=>{this.model.pending=[];})
      }else if(this.model.ratioPending){
        Text('输出宽高会改变画面比例。确认后允许按新宽高拉伸。')
        this.action('确认按指定尺寸处理',()=>{this.model.ratioPending=false;this.model.exportImage(this.model.ratioCompare,true);},true)
        this.action('返回修改',()=>{this.model.ratioPending=false;})
      }else if(this.model.targetFailed){
        Text('无法达到目标大小。当前没有生成合格文件。')
        this.action('允许等比缩小后重试',()=>{this.model.targetFailed=false;this.model.recover(true);},true)
        this.action('修改目标大小',()=>{this.model.targetFailed=false;this.model.tool=Tool.Compress;})
        this.action('取消体积限制并导出',()=>{this.model.targetFailed=false;this.model.recover(false);})
      }else if(this.model.notice){
        Text('操作提示').fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.palette().text)
        Text(this.model.notice).fontColor(this.palette().text)
        this.action('知道了',()=>{this.model.notice='';},true)
      }
    }.padding(20).alignItems(HorizontalAlign.Start).width('100%')
    }.width('92%').constraintSize({maxWidth:520,maxHeight:'88%'})
      .backgroundColor(this.palette().surface).borderRadius(16).border({width:1,color:this.palette().border})
  }
  @Builder content(){
    if(this.model.screen===AppScreen.Editor){EditorScreen({store:this.model,palette:this.palette(),halfFold:this.halfFold})}
    else{
      Scroll(){
        Column({space:12}){
          if(this.model.screen===AppScreen.Home){this.home()}
          else if(this.model.firstRunPrivacy&&this.model.declined){this.declinedPage()}
          else if(this.model.screen===AppScreen.Privacy){this.privacy()}
          else if(this.model.screen===AppScreen.About){this.about()}
          else if(this.model.screen===AppScreen.Pdf){this.pdf()}
          else if(this.model.screen===AppScreen.Batch){this.batch()}
          else if(this.model.screen===AppScreen.Queue){this.queue()}
          else if(this.model.screen===AppScreen.Result){this.result()}
        }.alignItems(HorizontalAlign.Start).width('100%').padding(16)
      }.layoutWeight(1).width('100%')
    }
  }
  build(){
    Stack({alignContent:Alignment.Center}){
      Column(){
        this.header()
        Column(){this.content()}.layoutWeight(1).width('100%').constraintSize({maxWidth:this.model.screen===AppScreen.Editor?2048:1080})
          .enabled(!this.model.busy||this.model.screen===AppScreen.Queue)
        if(this.model.screen===AppScreen.Editor&&!this.model.busy&&!this.model.preview){
          this.action('重新生成预览',()=>this.model.retryPreview())
        }
        this.footer()
        if(this.model.firstRunPrivacy&&!this.model.declined){this.consentBar()}
        if(!this.model.firstRunPrivacy&&this.model.busy&&this.model.screen!==AppScreen.Queue){
          Row({space:8}){LoadingProgress().width(25).height(25)
            Text('处理中 '+this.model.progress.done+' / '+this.model.progress.total).fontColor(this.palette().text).layoutWeight(1)
            this.action('取消',()=>this.model.cancel())
          }.padding(9).width('100%')
        }
      }.width('100%').height('100%').alignItems(HorizontalAlign.Center)
        .visibility(this.foreground?Visibility.Visible:Visibility.Hidden)
      if(this.full){
        Column({space:9}){
          Row(){Text('结果预览').fontColor(this.palette().text).layoutWeight(1)
            this.action('关闭',()=>{this.full=false;})}.width('100%')
          if(this.model.resultMap){Image(this.model.resultMap).width('100%').layoutWeight(1).objectFit(ImageFit.Contain)}
          this.navigationPages()
        }.padding(14).width('100%').height('100%').backgroundColor(this.palette().surface)
          .visibility(this.foreground?Visibility.Visible:Visibility.Hidden)
      }
      if((this.prompt||this.model.pending.length||this.model.notice||this.model.ratioPending||this.model.targetFailed)){
        Stack({alignContent:Alignment.Center}){
          Column(){}.width('100%').height('100%').backgroundColor('#88151C24').onClick(()=>{})
          this.promptCard()
        }.width('100%').height('100%').visibility(this.foreground?Visibility.Visible:Visibility.Hidden)
      }
      if(!this.foreground){
        Column(){Text('预览已隐藏').fontColor(this.palette().muted)}.width('100%').height('100%')
          .justifyContent(FlexAlign.Center).backgroundColor(this.palette().background)
      }
    }.width('100%').height('100%').backgroundColor(this.palette().background)
      .onAreaChange((_previous:Area,area:Area)=>{
        if(Number(area.width)>0&&Number(area.height)>0){
          this.windowWidth=Number(area.width);this.windowHeight=Number(area.height);
        }
      })
  }
}
