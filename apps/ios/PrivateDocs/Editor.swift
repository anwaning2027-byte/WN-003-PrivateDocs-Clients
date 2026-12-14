import SwiftUI

struct HiddenInfo:View {
    var body:some View {
        VStack(alignment:.leading,spacing:9){
            Text("正式副本会清理受支持的隐藏信息。").bold()
            Text("清理范围：受支持的位置、设备、拍摄日期、EXIF、XMP、注释、缩略图及未获准的容器扩展。")
            Text("所选格式的必要文件结构和固定色彩配置可能保留。")
            Text("画面上可见的文字、号码、头像或二维码需要手动遮挡。")
        }.card()
    }
}
struct CommitSlider:View {
    let title:String;let range:ClosedRange<Int>;let suffix:String
    @Binding var value:Int
    @State private var draft:Double?
    var body:some View {
        VStack(alignment:.leading,spacing:2) {
            HStack{Text(title);Spacer();Text("\(Int(draft ?? Double(value)))\(suffix)").monospacedDigit()}
            Slider(value:Binding(get:{draft ?? Double(value)},set:{draft=$0}),in:Double(range.lowerBound)...Double(range.upperBound),step:1){editing in
                if !editing, let final=draft {value=Int(final);draft=nil}
            }.accessibilityLabel(title).frame(minHeight:44)
        }
    }
}
struct PlanField:View {
    let title:String; let bounds:ClosedRange<Int>; let current:Int;let commit:(Int)->Void
    @State private var draft=""
    var body:some View {
        HStack {
            Text(title);Spacer()
            TextField(title,text:$draft).keyboardType(bounds.lowerBound<0 ? .numbersAndPunctuation:.numberPad)
                .multilineTextAlignment(.trailing).textFieldStyle(.roundedBorder).frame(maxWidth:92)
                .onAppear{draft=String(current)}.onChange(of:current){_,v in draft=String(v)}
            Button("应用"){
                if let v=Int(draft),bounds.contains(v){commit(v)}else{draft=String(current)}
            }.frame(minHeight:44).accessibilityLabel("应用"+title)
        }
    }
}
struct PlanTools:View {
    @Binding var plan:Plan
    var tool:EditorTool
    var batch=false
    var source:Size?=nil
    var alpha=false
    var caps:Caps?=nil
    var tryEncoding:(()->Void)?=nil
    @State private var batchTab:EditorTool = .water
    @State private var lockRatio=true
    @State private var approveResize=false
    @State private var more=false
    @State private var custom=false
    @State private var person=""
    @State private var purpose=""
    let tones=[[38,55,71],[255,255,255],[148,97,46],[56,86,112],[172,71,71]]
    var active:EditorTool {batch ? batchTab:tool}
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            if batch {
                Picker("批量处理方案",selection:$batchTab) {ForEach([EditorTool.water,.compress,.format,.hidden],id:\.self){Text($0.rawValue)}}.pickerStyle(.segmented)
            }
            switch active {
            case .water:water
            case .compress:compress
            case .format:formats
            case .hidden:HiddenInfo()
            case .mask:EmptyView()
            }
        }
        .alert("允许为体积目标等比缩小？",isPresented:$approveResize){
            Button("保持尺寸",role:.cancel){}
            Button("允许缩小"){var p=plan;p.output_size=nil;p.target=Target(max_kb:p.target?.max_kb ?? 200,allow_resize:true);plan=p}
        } message:{Text("先试算当前尺寸，达不到目标才尝试等比缩小。原图不变。")}
        .alert("自定义用途",isPresented:$custom){
            TextField("提交对象",text:$person);TextField("用途",text:$purpose)
            Button("取消",role:.cancel){}
            Button("填入水印"){if !person.isEmpty && !purpose.isEmpty {mark(\.text,"仅限\(person) \(purpose)")}}
        }
    }
    func mark<T>(_ key:WritableKeyPath<Mark,T>,_ value:T){
        var p=plan;var w=p.watermark ?? Mark();w[keyPath:key]=value;p.watermark=w;plan=p
    }
    func m<T>(_ key:WritableKeyPath<Mark,T>,_ fallback:T)->Binding<T>{
        Binding(get:{plan.watermark?[keyPath:key] ?? fallback},set:{mark(key,$0)})
    }
    var water:some View {
        VStack(alignment:.leading,spacing:6){
            Toggle("启用水印",isOn:Binding(get:{plan.watermark != nil},set:{v in var p=plan;p.watermark=v ? Mark():nil;plan=p}))
            if let mark=plan.watermark{
                DeferredText(initial:mark.text,commit:{change in self.mark(\.text,change)})
                Menu("快捷用途"){
                    ForEach(["仅限租房使用","仅限入职办理","仅限业务核验"],id:\.self){t in Button(t){self.mark(\.text,t)}}
                    Button("自定义模板"){custom=true}
                }.frame(minHeight:44)
                Toggle("附加日期",isOn:Binding(get:{mark.date != nil},set:{self.mark(\.date,$0 ? civilDate():nil)}))
                if mark.date != nil {
                    DatePicker("水印日期",selection:Binding(get:{parseDay(mark.date) ?? Date()},set:{self.mark(\.date,formatDay($0))}),displayedComponents:.date)
                }
                Picker("排列",selection:Binding(get:{mark.placement},set:{placement in
                    var p=plan;var w=p.watermark ?? Mark();w.placement=placement;w.gap_px=placement=="tile" ? 42:nil;p.watermark=w;plan=p
                })){
                    Text("平铺").tag("tile");Text("居中").tag("center");Text("左上角").tag("corner")
                }.pickerStyle(.segmented)
                CommitSlider(title:"不透明度",range:1...100,suffix:"%",value:Binding(get:{Int(Double(mark.opacity)*100/255)},set:{self.mark(\.opacity,Int(Double($0)*255/100))}))
                DisclosureGroup("更多样式",isExpanded:$more){
                    PlanField(title:"字号",bounds:8...96,current:mark.size_px){self.mark(\.size_px,$0)}
                    Picker("颜色",selection:m(\.color,[56,86,112])){
                        ForEach(Array(tones.enumerated()),id:\.offset){i,t in Text(["深灰","白色","暖棕","蓝灰","红色"][i]).tag(t)}
                    }
                    Picker("字重",selection:m(\.style,"regular")){Text("常规").tag("regular");Text("加重").tag("emphasis")}.pickerStyle(.segmented)
                    CommitSlider(title:"旋转角度",range:-90...90,suffix:"°",value:m(\.angle_degrees,-30))
                    if mark.placement=="tile" {PlanField(title:"平铺间距",bounds:8...512,current:mark.gap_px ?? 42){self.mark(\.gap_px,$0)}}
                }.frame(minHeight:44)
            }
        }.card()
    }
    func parseDay(_ string:String?)->Date? {
        guard let string else {return nil};let f=DateFormatter();f.calendar=Calendar(identifier:.gregorian)
        f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="yyyy-MM-dd";return f.date(from:string)
    }
    func formatDay(_ date:Date)->String {
        let f=DateFormatter();f.calendar=Calendar(identifier:.gregorian);f.locale=Locale(identifier:"en_US_POSIX")
        f.dateFormat="yyyy-MM-dd";return f.string(from:date)
    }
    var compress:some View {
        VStack(alignment:.leading,spacing:8){
            Toggle("启用体积限制",isOn:Binding(get:{plan.target != nil},set:{var p=plan;p.target=$0 ? Target():nil;plan=p}))
            if let t=plan.target {
                PlanField(title:"目标大小（KB）",bounds:1...24000,current:t.max_kb){v in var p=plan;p.target?.max_kb=v;plan=p}
                HStack {
                    ForEach([100,200,500,1000],id:\.self){v in Button(v==1000 ? "1 MB":"\(v) KB"){var p=plan;p.target?.max_kb=v;plan=p}.frame(minHeight:44)}
                }
                Text("最终文件不超过目标大小。1 KB = 1000 字节。").font(.footnote)
            }
            Menu("输出尺寸 · \(plan.output_size?.label ?? (plan.target?.allow_resize==true ? "允许等比缩小":"保持尺寸"))"){
                Button("保持当前处理尺寸"){var p=plan;p.output_size=nil;p.target?.allow_resize=false;plan=p}
                Button("指定宽高"){var p=plan;p.output_size=source ?? Size(width:1200,height:900);p.target?.allow_resize=false;plan=p}
                Button("允许等比缩小"){approveResize=true}
            }.frame(minHeight:44)
            if let selected=plan.output_size {
                Toggle("锁定比例",isOn:$lockRatio)
                PlanField(title:"宽度",bounds:1...(caps?.edge ?? 4096),current:selected.width){v in
                    var s=selected;s.width=v;if lockRatio,let source{s.height=max(1,Int((Double(v)*Double(source.height)/Double(source.width)).rounded()))};var p=plan;p.output_size=s;plan=p
                }
                PlanField(title:"高度",bounds:1...(caps?.edge ?? 4096),current:selected.height){v in
                    var s=selected;s.height=v;if lockRatio,let source{s.width=max(1,Int((Double(v)*Double(source.width)/Double(source.height)).rounded()))};var p=plan;p.output_size=s;plan=p
                }
                Text(batch ? "批量统一宽高可能改变不同来源的比例，请先核对。":"改变宽高比时须在导出前确认。").font(.footnote)
            }
            formatChoice
            if plan.encoding.format=="jpeg"{quality}
            if let test=tryEncoding{Button("试算",action:test).frame(minHeight:44)}
        }.card()
    }
    var formatChoice:some View {
        Picker("输出格式",selection:Binding(get:{plan.encoding.format},set:{var p=plan;p.encoding = .make($0);plan=p})){
            Text("JPG").tag("jpeg");Text("PNG").tag("png");Text("WebP").tag("webp")
        }.pickerStyle(.segmented)
    }
    var quality:some View {
        CommitSlider(title:plan.target==nil ? "编码质量":"编码质量上限",range:1...100,suffix:"",
                     value:Binding(get:{plan.encoding.quality ?? 85},set:{var p=plan;p.encoding.quality=$0;plan=p}))
    }
    var formats:some View {
        VStack(alignment:.leading,spacing:6){
            formatChoice
            if plan.encoding.format=="jpeg" {
                quality
                if alpha{Picker("透明区域底色",selection:Binding(get:{plan.encoding.matte ?? [255,255,255]},set:{var p=plan;p.encoding.matte=$0;plan=p})){
                    Text("白").tag([255,255,255]);Text("深灰").tag([38,55,71])
                }}
            }else if plan.encoding.format=="png"{
                Text("无损编码，保留透明区域。")
                Picker("无损压缩档位",selection:Binding(get:{plan.encoding.effort ?? "balanced"},set:{var p=plan;p.encoding.effort=$0;plan=p})){
                    Text("速度优先").tag("fast");Text("均衡").tag("balanced");Text("压缩优先").tag("best")
                }
            }else{Text("WebP 采用无损输出并保留透明区域。")}
            if plan.target != nil && plan.encoding.format != "jpeg" {Text("无损编码在严格的体积上限下可能无法达标。").font(.footnote)}
        }.card()
    }
}
struct DeferredText:View {
    let initial:String;let commit:(String)->Void
    @State private var draft=""
    var body:some View {
        HStack{
            TextField("自定义水印文字",text:$draft).textFieldStyle(.roundedBorder).onAppear{draft=initial}
                .onChange(of:initial){_,v in draft=v}
            Button("应用"){commit(String(draft.prefix(48)))}.frame(minHeight:44)
        }
    }
}

struct EditorScreen:View {
    @ObservedObject var store:Store
    @State private var selected:Int?
    @State private var shape="solid"
    @State private var collapsed=false
    @State private var zoom=1.0
    @State private var baseZoom=1.0
    @State private var offset=CGSize.zero
    @State private var baseOffset=CGSize.zero
    @State private var ghost:Region.Rect?
    var tools:[EditorTool] {store.editedPage == nil ? EditorTool.allCases : [.mask,.water,.hidden]}
    var body:some View {
        ScrollView{
            VStack(spacing:9){
                if let src=store.source {
                    HStack{Text(src.original==src.processed ? "处理 \(src.processed.label)":
                        "来源 \(src.original.label) · 处理 \(src.processed.label)").monospacedDigit()
                        Spacer();Text(store.showingOriginal ? "原图":"处理预览")
                    }.font(.footnote)
                    GeometryReader{g in board(g.size,src:src)}.frame(height:310).background(Design.canvas,in:RoundedRectangle(cornerRadius:16)).clipped()
                    HStack{
                        Text("按住看原图").frame(minHeight:44).onLongPressGesture(minimumDuration:0,maximumDistance:40,perform:{},onPressingChanged:{store.showingOriginal=$0})
                            .accessibilityHidden(true)
                        Button(store.showingOriginal ? "退出原图":"切换原图"){store.showingOriginal.toggle()}.frame(minHeight:44)
                        Spacer()
                        Button("适配"){zoom=1;baseZoom=1;offset = .zero;baseOffset = .zero}.frame(minHeight:44)
                    }
                    HStack(spacing:2) {
                        ForEach(tools,id:\.self){t in
                            Button {
                                store.showingOriginal=false;store.tool=t
                            } label: {
                                let active=t == .mask ? !store.plan.regions.isEmpty : t == .water ? store.plan.watermark != nil : t == .compress ? store.plan.target != nil || store.plan.output_size != nil : t == .hidden
                                Text(t.rawValue+(active ? " ·":"")).frame(maxWidth:.infinity,minHeight:46)
                                    .background(store.tool==t ? Design.selected:.clear,in:RoundedRectangle(cornerRadius:8))
                            }.buttonStyle(.plain).accessibilityAddTraits(store.tool==t ? .isSelected:[])
                        }
                    }
                    Button(collapsed ? "展开工具托盘":"收起工具托盘"){collapsed.toggle()}.frame(minHeight:44)
                    if !collapsed {
                        if store.tool == .mask {maskTools(src)}
                        else {PlanTools(plan:Binding(get:{store.plan},set:{v in Task{await store.edit(v)}}),
                            tool:store.tool,source:src.processed,alpha:src.alpha,caps:store.caps,tryEncoding:{Task{await store.export(compare:true)}})}
                    }
                    if let output=store.result,store.cachedPlan==store.plan,!store.comparison.isEmpty{
                        Text("经内核编码与校验：\(decimalBytes(output.count)) · \(output.size.label)").monospacedDigit()
                        HStack{ForEach(Array(store.comparison.enumerated()),id:\.offset){idx,im in
                            VStack{Image(uiImage:im).resizable().scaledToFit();Text(idx==0 ? "处理前":"编码结果")}
                        }}
                        Button("使用这份结果"){store.go(.result);store.resultOrigin = .editor}
                    }
                }
            }.padding(12)
        }.onDisappear{store.showingOriginal=false}
    }
    func board(_ dim:CGSize,src:Source)->some View {
        let factor=min(dim.width/Double(src.processed.width),dim.height/Double(src.processed.height))
        let w=Double(src.processed.width)*factor,h=Double(src.processed.height)*factor
        return ZStack{
            Color.clear.contentShape(Rectangle()).gesture(DragGesture().onChanged{v in
                if zoom>1{offset=CGSize(width:baseOffset.width+v.translation.width,height:baseOffset.height+v.translation.height)}
            }.onEnded{_ in baseOffset=offset})
            ZStack(alignment:.topLeading){
                if let image=store.showingOriginal ? store.original:store.preview {
                    Image(uiImage:image).resizable().interpolation(.high).frame(width:w,height:h)
                }
                if store.tool == .mask && !store.showingOriginal {
                    ForEach(Array(store.plan.regions.enumerated()),id:\.offset){i,region in
                        let r=(selected==i ? ghost:nil) ?? region.rect
                        let rw=Double(r.right-r.left)*factor,rh=Double(r.bottom-r.top)*factor
                        Rectangle().fill(.clear).contentShape(Rectangle())
                            .overlay(Rectangle().stroke(selected==i ? Color.orange:.white,style:StrokeStyle(lineWidth:2,dash:selected==i ? []:[4,3])))
                            .frame(width:rw,height:rh).offset(x:Double(r.left)*factor,y:Double(r.top)*factor)
                            .onTapGesture{selected=i;shape=region.effect.kind}
                            .gesture(rectDrag(i,"move",factor:factor,src:src.processed))
                        if selected==i {
                            ForEach(["nw","n","ne","w","e","sw","s","se"],id:\.self){edge in
                                let x=edge.contains("w") ? Double(r.left)*factor:edge.contains("e") ? Double(r.right)*factor:Double(r.left+r.right)/2*factor
                                let y=edge.contains("n") ? Double(r.top)*factor:edge.contains("s") ? Double(r.bottom)*factor:Double(r.top+r.bottom)/2*factor
                                Circle().fill(.orange).frame(width:10,height:10).frame(width:30,height:30)
                                    .contentShape(Rectangle()).offset(x:x-15,y:y-15)
                                    .gesture(rectDrag(i,edge,factor:factor,src:src.processed)).accessibilityHidden(true)
                            }
                        }
                    }
                }
            }.frame(width:w,height:h).scaleEffect(zoom).offset(offset)
        }.simultaneousGesture(MagnificationGesture().onChanged { factor in zoom = min(5, max(1, baseZoom * factor)) }.onEnded{_ in baseZoom=zoom})
            .frame(width:dim.width,height:dim.height).clipped().accessibilityLabel(store.showingOriginal ? "原图":"内核处理预览")
    }
    func rectDrag(_ i:Int,_ edge:String,factor:Double,src:Size)->some Gesture {
        DragGesture().onChanged{v in
            guard store.plan.regions.indices.contains(i),!store.busy else{return}
            selected=i
            let dx=Int(v.translation.width/factor/zoom),dy=Int(v.translation.height/factor/zoom)
            let r=store.plan.regions[i].rect
            var n=r
            if edge=="move" {
                n.left=min(src.width-(r.right-r.left),max(0,r.left+dx));n.right=n.left+r.right-r.left
                n.top=min(src.height-(r.bottom-r.top),max(0,r.top+dy));n.bottom=n.top+r.bottom-r.top
            }else{
                if edge.contains("w"){n.left=max(0,min(r.right-1,r.left+dx))}
                if edge.contains("e"){n.right=min(src.width,max(r.left+1,r.right+dx))}
                if edge.contains("n"){n.top=max(0,min(r.bottom-1,r.top+dy))}
                if edge.contains("s"){n.bottom=min(src.height,max(r.top+1,r.bottom+dy))}
            }
            ghost=n
        }.onEnded{_ in
            if let r=ghost,store.plan.regions.indices.contains(i){var p=store.plan;p.regions[i].rect=r;Task{await store.edit(p)}}
            ghost=nil
        }
    }
    func maskTools(_ src:Source)->some View {
        VStack(alignment:.leading,spacing:6){
            Picker("遮挡方式",selection:$shape){
                Text("不透明色块").tag("solid");Text("马赛克").tag("mosaic");Text("模糊").tag("blur")
            }.pickerStyle(.segmented).onChange(of:shape){_,v in
                if let i=selected,store.plan.regions.indices.contains(i),store.plan.regions[i].effect.kind != v{
                    var p=store.plan;p.regions[i].effect = .make(v);Task{await store.edit(p)}
                }
            }
            if shape != "solid"{Text("马赛克和模糊仅能弱化视觉信息，不建议用于必须移除的敏感文字、证件号码及二维码。").font(.footnote).foregroundStyle(Design.warm)}
            HStack {
                Button("添加遮挡"){
                    let s=src.processed;var p=store.plan
                    p.regions.append(.init(rect:.init(left:s.width/4,top:s.height/3,right:max(s.width/4+1,s.width*3/4),bottom:max(s.height/3+1,s.height*2/3)),effect:.make(shape)))
                    selected=p.regions.count-1;Task{await store.edit(p)}
                }.disabled(store.plan.regions.count>=32 || store.busy)
                Button("删除选区",role:.destructive){
                    guard let i=selected,store.plan.regions.indices.contains(i) else{return}
                    var p=store.plan;p.regions.remove(at:i);selected=nil;Task{await store.edit(p)}
                }.disabled(selected == nil || store.busy)
                Text("\(store.plan.regions.count) / 32").monospacedDigit()
            }.frame(minHeight:44)
            if !store.plan.regions.isEmpty{
                Picker("选区",selection:$selected){Text("未选择").tag(nil as Int?);ForEach(store.plan.regions.indices,id:\.self){i in Text("选区 \(i+1)").tag(i as Int?)}}
            }
            if let i=selected,store.plan.regions.indices.contains(i){
                let r=store.plan.regions[i].rect
                DisclosureGroup("精确调整选区位置与尺寸"){
                    PlanField(title:"左侧",bounds:0...max(0,src.processed.width-(r.right-r.left)),current:r.left){v in var p=store.plan;p.regions[i].rect.left=v;p.regions[i].rect.right=v+r.right-r.left;Task{await store.edit(p)}}
                    PlanField(title:"顶部",bounds:0...max(0,src.processed.height-(r.bottom-r.top)),current:r.top){v in var p=store.plan;p.regions[i].rect.top=v;p.regions[i].rect.bottom=v+r.bottom-r.top;Task{await store.edit(p)}}
                    PlanField(title:"宽度",bounds:1...max(1,src.processed.width-r.left),current:r.right-r.left){v in var p=store.plan;p.regions[i].rect.right=r.left+v;Task{await store.edit(p)}}
                    PlanField(title:"高度",bounds:1...max(1,src.processed.height-r.top),current:r.bottom-r.top){v in var p=store.plan;p.regions[i].rect.bottom=r.top+v;Task{await store.edit(p)}}
                }
            }
        }.card()
    }
}
