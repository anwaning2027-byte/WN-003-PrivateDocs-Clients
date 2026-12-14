import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import PDFKit

@main struct PrivateDocsApp:App {
    @StateObject private var store=Store()
    var body:some Scene {WindowGroup {ClientView(store:store)}}
}
struct FileCopy:FileDocument {
    static var readableContentTypes:[UTType] { [.data] }
    var data:Data
    init(data:Data){self.data=data}
    init(configuration:ReadConfiguration) throws {data=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper {FileWrapper(regularFileWithContents:data)}
}
struct Activity: UIViewControllerRepresentable {
    var items:[Any]
    func makeUIViewController(context:Context)->UIActivityViewController {
        UIActivityViewController(activityItems:items,applicationActivities:nil)
    }
    func updateUIViewController(_ uiViewController:UIActivityViewController,context:Context){}
}
struct ShareTarget:Identifiable { let id=UUID(); let url:URL }
struct PDFSurface:UIViewRepresentable {
    let data:Data
    func makeUIView(context:Context)->PDFView {
        let view=PDFView();view.autoScales=true;view.displayMode = .singlePageContinuous
        view.document=PDFDocument(data:data);return view
    }
    func updateUIView(_ view:PDFView,context:Context){}
}
func sample(_ name:String)->UIImage? {
    Bundle.main.url(forResource:name,withExtension:"png",subdirectory:"runtime/samples")
        .flatMap{UIImage(contentsOfFile:$0.path)}
}
struct CardStyle:ViewModifier {
    func body(content:Content)->some View {
        content.padding(14).frame(maxWidth:.infinity,alignment:.leading)
            .background(Design.surface,in:RoundedRectangle(cornerRadius:18))
            .overlay(RoundedRectangle(cornerRadius:18).stroke(Design.border))
    }
}
extension View {func card()->some View {modifier(CardStyle())}}
struct ClientView:View {
    @ObservedObject var store:Store
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var choice=false
    @State private var photos=false
    @State private var files=false
    @State private var photoItems:[PhotosPickerItem]=[]
    @State private var saving=false
    @State private var fileCopy:FileCopy?
    @State private var exportType:UTType = .data
    @State private var exportName=""
    @State private var shareTarget:ShareTarget?
    @State private var resultFull=false
    @State private var folder=false
    @State private var cancelBatch=false
    @State private var feedback=false
    @State private var license:String?
    @State private var ratio=false
    @State private var paperEdit:Page?
    @State private var dragPage:UUID?
    @State private var nowBatchScreen=false
    @State private var showAltConsent=false
    @State private var chosenBatchFolder="处理副本"

    var body:some View {
        withPreviewSheets
            .sheet(isPresented:Binding(get:{license != nil},set:{if !$0 {license=nil}})){
                licenseSheet
            }
    }

    private var scaffold:some View {
        VStack(spacing:0) {
            header
            routedScreen
            if store.busy && store.screen != .queue {
                progressBar
            }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Design.background)
        .foregroundStyle(Design.text)
        .task {await store.start()}
        .onChange(of:phase){_,p in store.privacyCurtain(p == .active)}
        .onChange(of:store.pendingRatio){_,_ in ratio=true}
    }

    @ViewBuilder private var routedScreen:some View {
        if phase != .active {
            Text("预览已隐藏").foregroundStyle(Design.muted).frame(maxWidth:.infinity,maxHeight:.infinity)
        } else {
            switch store.screen {
            case .home: scroll { home }
            case .editor: EditorScreen(store:store)
            case .result: scroll { result }
            case .pdf: scroll { pdf }
            case .batch: scroll { batch }
            case .queue: scroll { queue }
            case .privacy: scroll { privacy }
            case .about: scroll { about }
            }
        }
    }

    private var progressBar:some View {
        HStack {
            ProgressView()
            Text(store.progress.total > 0 ? "\(store.progress.completed) / \(store.progress.total)" : "处理中")
            Spacer()
            Button("取消"){store.cancel()}.frame(minHeight:44)
        }.padding(.horizontal,16).background(Design.surface)
    }

    private var withImporters:some View {
        scaffold
        .onChange(of:photoItems){_,items in
            if !items.isEmpty { Task { await importPhotos(items) } }
        }
        .photosPicker(isPresented:$photos,selection:$photoItems,maxSelectionCount:store.chosenMode == .single ? 1 : (store.caps?.items ?? 1),matching:.images,preferredItemEncoding:.current)
        .fileImporter(isPresented:$files,allowedContentTypes:[.image],allowsMultipleSelection:store.chosenMode != .single) { response in
            if case .success(let urls)=response {Task{await store.inspect(urls)}}
            if case .failure=response {store.notice=Notice(title:"无法取得文件",message:"请检查授权或等待系统提供文件。")}
        }
    }

    private func importPhotos(_ items:[PhotosPickerItem]) async {
        var urls:[URL]=[], names:[String]=[], unavailable=0
        for (index,item) in items.enumerated() {
            do {
                guard let photo=try await item.loadTransferable(type:PickedPhoto.self) else {throw CoreFailure(code:33)}
                urls.append(photo.url)
                names.append("所选图片 \(index+1)")
            } catch {
                unavailable+=1
            }
        }
        await store.inspect(urls,names:names,staged:true)
        if unavailable>0, store.notice==nil {
            store.notice=Notice(title:"\(unavailable) 张图片暂未取得",message:"可等待系统下载，或重新选择文件。")
        }
        photoItems=[]
    }

    private var withFileDialogs:some View {
        withImporters
        .fileExporter(isPresented:$saving,document:fileCopy,contentType:exportType,defaultFilename:exportName) { response in
            if case .success=response {store.saved=true}
            else {store.notice=Notice(title:"保存未完成",message:"请检查权限或可用空间。生成的副本仍可再次尝试。")}
        }
        .confirmationDialog("从哪里选择图片",isPresented:$choice,titleVisibility:.visible){
            Button("系统相册"){photos=true};Button("系统文件"){files=true}
        }
        .confirmationDialog("确认批量保存位置",isPresented:$folder,titleVisibility:.visible){
            Button("本应用文档 / 处理副本"){Task{await store.launchBatch(folder:"处理副本")}}
            Button("本应用文档 / 材料交付"){Task{await store.launchBatch(folder:"材料交付")}}
        } message: {Text("每次建立独立目录。真正写入成功后才计为已保存。")}
    }

    private var withTaskAlerts:some View {
        withFileDialogs
        .alert("确认取消任务？",isPresented:$cancelBatch){
            Button("继续处理",role:.cancel){}
            Button("取消任务",role:.destructive){store.cancel()}
        } message:{Text("已经保存的副本保留。")}
        .alert("输出比例将改变",isPresented:$ratio){
            Button("返回修改",role:.cancel){}
            Button("确认按指定宽高处理"){Task{await store.export(compare:store.targetAction,approveRatio:true)}}
        } message:{Text("画面会按新宽高拉伸。也可锁定比例后重新设置。")}
        .confirmationDialog("无法达到目标大小",isPresented:$store.sizeFailed,titleVisibility:.visible){
            Button("允许等比缩小后重试"){Task{
                var p=store.plan;p.output_size=nil;p.target?.allow_resize=true
                await store.edit(p);await store.export(compare:false)
            }}
            Button("修改目标大小"){store.tool = .compress}
            Button("取消体积限制并导出"){Task{var p=store.plan;p.target=nil;await store.edit(p);await store.export(compare:false)}}
        } message:{Text("当前没有生成符合要求的文件。")}
    }

    private var withNotices:some View {
        withTaskAlerts
        .alert(item:$store.notice){notice in Alert(title:Text(notice.title),message:Text(notice.message),dismissButton:.default(Text("知道了")))}
        .alert("提交反馈前",isPresented:$feedback){
            Button("取消",role:.cancel){}
            Button("打开项目页"){if let u=URL(string:"https://anwaning.online/projects/privatedocs"){openURL(u)}}
        } message:{Text("不要上传真实证件或敏感资料。")}
    }

    private var withPreviewSheets:some View {
        withNotices
        .sheet(isPresented:Binding(get:{!store.pending.isEmpty},set:{if !$0 {store.pending=[]}})){
            resizeSheet
        }
        .sheet(item:$shareTarget){value in Activity(items:[value.url])}
        .sheet(isPresented:$resultFull){resultPreviewSheet}
        .sheet(item:$paperEdit){page in pagePreviewSheet(page)}
    }

    private var resizeSheet:some View {
        NavigationStack {
            scroll {
                Text("部分图片超出导入尺寸").font(.title2.bold())
                if let cap=store.caps {
                    ForEach(Array(store.pending.enumerated()),id:\.offset){_,p in
                        if !cap.fits(p.original){Text("\(p.name)：\(p.original.label) → \(cap.legal(p.original).label)")}
                    }
                }
                Text("缩小可能影响文字清晰度。缩小仅用于本次导入，原图不变。")
                Button("缩小后导入"){Task{await store.confirmResize(1)}}.buttonStyle(.borderedProminent)
                Button("选择更小尺寸"){Task{await store.confirmResize(0.8)}}
                Button("重新选择"){store.pending=[];choice=true}
                Button("取消"){store.pending=[]}
            }
        }
    }

    private var resultPreviewSheet:some View {
        NavigationStack {
            resultPreviewContent
                .navigationTitle("结果预览")
                .toolbar {Button("关闭"){resultFull=false}}
        }
    }

    @ViewBuilder private var resultPreviewContent:some View {
        if let result=store.result {
            if result.format==5 {
                PDFSurface(data:result.bytes)
            } else if let image=result.image {
                ScrollView([.horizontal,.vertical]) {ZoomableResult(image:image)}
            }
        } else {
            Text("暂无结果")
        }
    }

    private func pagePreviewSheet(_ page:Page)->some View {
        NavigationStack {
            scroll {
                if let image=page.thumbnail {Image(uiImage:image).resizable().scaledToFit()}
                Text("处理尺寸 \(page.source.processed.label)")
            }
            .navigationTitle("页面预览")
            .toolbar {Button("关闭"){paperEdit=nil}}
        }
    }

    private var licenseSheet:some View {
        NavigationStack {
            scroll {Text(license ?? "许可文本不可用。").textSelection(.enabled)}
                .navigationTitle("许可证")
                .toolbar {Button("关闭"){license=nil}}
        }
    }

    var header:some View {
        HStack{
            if store.screen != .home { Button(action:back){Image(systemName:"chevron.left").frame(minWidth:44,minHeight:44)}.accessibilityLabel("返回") }
            else if let brand=sample("brand"){Image(uiImage:brand).resizable().frame(width:38,height:38).accessibilityHidden(true)}
            Text(title).font(.headline)
            Spacer(minLength:2)
            if store.screen == .home {Button("关于"){store.go(.about)}.frame(minHeight:44)}
            if store.screen == .editor {
                Button{Task{await store.history(true)}}label:{Image(systemName:"arrow.uturn.backward").frame(minWidth:44,minHeight:44)}
                    .accessibilityLabel("撤销").disabled(!store.canUndo||store.busy)
                Button{Task{await store.history(false)}}label:{Image(systemName:"arrow.uturn.forward").frame(minWidth:44,minHeight:44)}
                    .accessibilityLabel("重做").disabled(!store.canRedo||store.busy)
                Button(store.editedPage != nil ? "完成本页":"导出"){
                    if store.editedPage != nil{store.donePage()}else{Task{await store.export(compare:false)}}
                }.buttonStyle(.borderedProminent).disabled(store.busy)
            }
        }.padding(.horizontal,12).frame(minHeight:55).background(Design.surface)
    }
    var title:String {
        switch store.screen {
        case .home:"晚宁共创计划";case .editor:"图片工作台";case .pdf:"图片转 PDF";case .batch:"批量处理"
        case .queue:"处理队列";case .privacy:"隐私承诺";case .about:"关于";case .result:"结果"
        }
    }
    func scroll<Content:View>(@ViewBuilder content:()->Content)->some View {
        ScrollView{VStack(alignment:.leading,spacing:12,content:content).padding(16).frame(maxWidth:650)}
    }
    func enter(_ mode:PickMode, preset:String=""){store.configure(mode,scenario:preset);choice=true}
    func back(){
        if store.busy {
            if store.screen == .queue {cancelBatch=true}
            else {store.cancel()}
            return
        }
        if store.screen == .result {store.go(store.resultOrigin);return}
        if store.screen == .editor {let page=store.editedPage != nil;store.releaseEditor();store.go(page ? .pdf:.home);return}
        if store.screen == .queue {store.go(.batch);return}
        store.go(.home)
    }
    func demo(_ key:String="document"){
        guard let url=Bundle.main.url(forResource:key,withExtension:"png",subdirectory:"runtime/samples") else{return}
        store.configure(.single)
        Task{await store.inspect([url],names:["虚构资料卡"])}
    }
    var home:some View {
        VStack(alignment:.leading,spacing:13){
            Text("隐私文档").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Button("离线处理 · 无广告 · 无需账号"){store.go(.privacy)}.foregroundStyle(Design.muted).frame(minHeight:44)
            Button{enter(.single)}label:{
                HStack(spacing:8){
                    VStack(alignment:.leading,spacing:7){
                        Image(systemName:"photo").padding(8).background(.white.opacity(0.12),in:RoundedRectangle(cornerRadius:8))
                        Text("选择图片").font(.title.bold())
                        Text("遮挡、水印、压缩、清除隐藏信息").font(.subheadline)
                    }
                    Spacer()
                    if let art=sample("document"){Image(uiImage:art).resizable().scaledToFit().frame(maxWidth:134).clipShape(RoundedRectangle(cornerRadius:12)).rotationEffect(.degrees(4)).accessibilityHidden(true)}
                }.padding(18).frame(maxWidth:.infinity,minHeight:152).foregroundStyle(.white)
                    .background(Design.accent,in:RoundedRectangle(cornerRadius:23))
            }.buttonStyle(.plain)
            HStack{
                tile("图片转 PDF","多图合并与排序","doc"){store.pages=[];store.paper=Paper();store.go(.pdf)}
                tile("批量处理","多张图片统一处理","square.stack"){store.batchSources=[];store.batchPlan=Plan();store.go(.batch);enter(.batch)}
            }
            Text("场景预设").font(.headline).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10){
                ForEach(Design.scenarios){s in tile(s.name,s.description,s.tool=="mask" ? "viewfinder":"doc.text"){enter(.single,preset:s.id)}}
            }
            Button{demo()}label:{
                HStack{
                    if let art=sample("document"){Image(uiImage:art).resizable().scaledToFit().frame(width:56,height:46).accessibilityHidden(true)}
                    VStack(alignment:.leading){ Text("试试示例图片").bold();Text("使用虚构资料体验功能").font(.subheadline).foregroundStyle(Design.muted) }
                    Spacer();Image(systemName:"chevron.right")
                }.card()
            }.buttonStyle(.plain)
        }
    }
    func tile(_ title:String,_ detail:String,_ icon:String,action:@escaping()->Void)->some View {
        Button(action:action){
            VStack(alignment:.leading,spacing:5) {
                Image(systemName:icon).foregroundStyle(Design.accent).frame(width:36,height:36).background(Design.selected,in:RoundedRectangle(cornerRadius:9))
                Text(title).bold();Text(detail).font(.subheadline).foregroundStyle(Design.muted)
            }.frame(minHeight:74,alignment:.topLeading).card()
        }.buttonStyle(.plain)
    }
    var pdf:some View {
        VStack(spacing:11){
            HStack{Text("图片转 PDF").font(.title2.bold());Spacer();Button("添加图片"){enter(.pdf)}.frame(minHeight:44)}
            Text("每张图一页，等比居中，不裁切。").foregroundStyle(Design.muted)
            if store.pages.isEmpty{Text("还没有选择图片。").card()}
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:9) {
                ForEach(Array(store.pages.enumerated()),id:\.element.id){index,p in
                    VStack(alignment:.leading,spacing:5){
                        Rectangle().fill(.white).aspectRatio(store.paper.proportion,contentMode:.fit)
                            .overlay(GeometryReader{g in if let image=p.thumbnail {
                                let padding=CGFloat(store.paper.margin_points)/595*g.size.width
                                Image(uiImage:image).resizable().scaledToFit().padding(padding)
                                    .frame(width:g.size.width,height:g.size.height)
                            }})
                        Text("第 \(index+1) 页 · \(p.source.name)").font(.subheadline)
                        HStack(spacing:4) {
                            Button("前移"){move(index,index-1)}.disabled(index==0)
                            Button("后移"){move(index,index+1)}.disabled(index+1==store.pages.count)
                        }.frame(minHeight:44)
                        HStack(spacing:4){
                            Button("预览"){paperEdit=p}
                            Button("编辑"){Task{await store.editPage(p)}}
                            Button(role:.destructive){store.removed=(index,p);store.pages.remove(at:index)}label:{Image(systemName:"trash").frame(minWidth:44,minHeight:44)}.accessibilityLabel("删除第 \(index+1) 页")
                        }
                    }.card()
                    .draggable(p.id.uuidString)
                    .dropDestination(for:String.self) { values,_ in
                        guard let id=values.first.flatMap(UUID.init(uuidString:)),let from=store.pages.firstIndex(where:{$0.id==id}) else{return false}
                        move(from,index);return true
                    }
                }
            }
            if store.removed != nil {Button("撤销删除"){if let (idx,p)=store.removed{store.pages.insert(p,at:min(idx,store.pages.count));store.removed=nil}}}
            VStack {
                Picker("纸张",selection:$store.paper.paper){Text("A4").tag("a4");Text("Letter").tag("letter")}.pickerStyle(.segmented)
                Picker("方向",selection:$store.paper.orientation){Text("纵向").tag("portrait");Text("横向").tag("landscape")}.pickerStyle(.segmented)
                Picker("边距",selection:$store.paper.margin_points){Text("无边距").tag(0);Text("标准边距 24 pt").tag(24)}.pickerStyle(.segmented)
            }.card()
            Button("生成 PDF"){Task{await store.exportPDF()}}.buttonStyle(.borderedProminent).disabled(store.pages.isEmpty||store.busy)
        }
    }
    func move(_ from:Int,_ to:Int){guard store.pages.indices.contains(to),from != to else{return};let p=store.pages.remove(at:from);store.pages.insert(p,at:to)}
    var batch:some View {
        VStack(alignment:.leading,spacing:10){
            HStack{Text("批量处理").font(.title2.bold());Spacer();Button("选择图片"){enter(.batch)}}
            Text("为多张图片设置统一方案。各项独立处理。")
            if store.batchSources.isEmpty{Text("还没有选择图片。").card()}
            ForEach(store.batchSources){s in HStack{Text(s.name);Spacer();Button("移除"){store.batchSources.removeAll{$0.id==s.id}}}.card()}
            PlanTools(plan:$store.batchPlan,tool:EditorTool.water,batch:true,source:store.batchSources.first?.processed)
            if store.batchSources.contains(where:{$0.alpha}){Text("透明 PNG/WebP 转 JPG 使用所选底色。").font(.footnote)}
            Button("确认保存位置"){folder=true}.buttonStyle(.borderedProminent).disabled(store.batchSources.isEmpty||store.busy)
        }
    }
    var queue:some View {
        VStack(alignment:.leading,spacing:10){
            Text(store.busy ? "正在批量处理":"批量处理结果").font(.title2.bold())
            let saved=store.batchLines.filter{$0.saved != nil}.count
            let failed=store.batchLines.filter{$0.outcome==2}.count
            Text("已保存 \(saved) · 失败 \(failed) · 未完成 \(store.batchLines.count-saved-failed)")
            if let plan=store.lastBatchPlan{Text("\(plan.encoding.format.uppercased()) · \(plan.watermark == nil ? "无水印":"水印") · \(plan.target.map{"≤ \($0.max_kb) KB"} ?? "不限制体积") · 清理隐藏信息").font(.footnote)}
            if store.busy {ProgressView(value:Double(store.progress.completed),total:Double(max(1,store.progress.total)));Text("\(store.progress.completed) / \(store.progress.total) · \(store.progress.phase==2 ? "校验":"处理")")}
            ForEach(store.batchLines){l in
                VStack(alignment:.leading){Text(l.source.name).bold();Text(l.saved != nil ? "已保存":l.outcome==2 ? CoreFailure(code:l.error).localizedDescription:l.outcome==3 ? "已取消":"未完成")
                    if let url=l.saved{Button("分享此副本"){shareTarget=ShareTarget(url:url)}}
                }.card()
            }
            if store.busy {Button("取消任务"){cancelBatch=true}}
            else {Button("仅重试失败项"){Task{await store.launchBatch(folder:"处理副本",retry:true)}}.disabled(failed==0)}
        }
    }
    var result:some View {
        VStack(alignment:.leading,spacing:10){
            Text("导出结果").font(.title2.bold())
            if let r=store.result {
                Text("文件校验通过").foregroundStyle(Design.positive)
                Button{resultFull=true}label:{
                    if let image=r.image {Image(uiImage:image).resizable().scaledToFit().frame(maxHeight:290)}
                    else {Label("\(r.pages) 页 PDF · 查看结果",systemImage:"doc")}
                }.buttonStyle(.plain).accessibilityLabel("全屏查看结果")
                VStack(alignment:.leading,spacing:4){
                    Text("\(r.ext.uppercased()) · \(decimalBytes(r.count))").monospacedDigit()
                    if r.format != 5 { Text("最终尺寸 \(r.size.label)").monospacedDigit()
                        if let s=store.source, s.original != s.processed {Text("来源 \(s.original.label) → 处理 \(s.processed.label)")}
                        if let t=store.cachedPlan?.target {Text("目标 ≤ \(t.max_kb) KB · 符合")}
                        if let p=store.cachedPlan {Text([p.regions.isEmpty ? nil:"遮挡",p.watermark == nil ? nil:"水印",p.target == nil ? nil:"压缩","格式转换","清理隐藏信息"].compactMap{$0}.joined(separator:" · "))}
                    } else {Text("\(r.pages) 页 · 等比排版 · 清理隐藏信息")}
                    Text("清理文件中受支持的隐藏信息。请自行确认画面上的可见内容。").font(.footnote)
                }.card()
                Text(store.saved ? "保存成功":"已生成，尚未保存")
                if store.shared {Text("已调用系统分享，接收结果由接收应用管理。").font(.footnote)}
                HStack{
                    Button("保存副本"){prepareSave(r)}.disabled(store.saved)
                    Button("系统分享"){share(r)}
                }.buttonStyle(.borderedProminent)
                HStack{
                    Button("返回修改"){store.go(store.resultOrigin)}
                    Button("处理下一张"){store.releaseEditor();enter(.single)}
                }
                Text("原始图片未被修改。").font(.footnote)
            }
        }
    }
    func prepareSave(_ p:Payload){
        fileCopy=FileCopy(data:p.bytes);exportType=UTType(filenameExtension:p.ext) ?? .data
        exportName="隐私文档";saving=true
    }
    func share(_ p:Payload){
        do{let url=try AppFiles.newFile(p.ext);try p.bytes.write(to:url,options:.atomic);shareTarget=ShareTarget(url:url);store.shared=true}
        catch {store.notice=Notice(title:"分享准备失败",message:"无法创建临时副本，请检查储存空间。")}
    }
    var privacy:some View {
        VStack(alignment:.leading,spacing:10){
            Text("隐私承诺").font(.title2.bold())
            Text("图片处理在设备内进行。无账号、广告、内购或遥测。你决定是否保存或分享；系统可能先下载云端文件。").card()
            Text("不透明色块会覆盖选区。马赛克及模糊只弱化视觉信息。隐藏信息清理不会改变画面中可见的文字和二维码。").card()
            HiddenInfo()
        }
    }
    var about:some View {
        VStack(alignment:.leading,spacing:10){
            Text("关于隐私文档").font(.title2.bold())
            Text("客户端版本 \(Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "未标记") · 内核候选 0.1.0 · ABI 1.0").card()
            Button("隐私声明（离线）"){store.go(.privacy)}
            Button("开源内核与许可证（离线）"){
                let base=Bundle.main.resourceURL?.appendingPathComponent("runtime/licenses")
                let names=["MIT.txt","OFL-NotoSansSC.txt","LICENSE-ICC.txt","DEPENDENCIES.txt"]
                license=names.compactMap { n in base.flatMap{try? String(contentsOf:$0.appendingPathComponent(n),encoding:.utf8)} }.joined(separator:"\n\n")
            }
            Button("反馈与建议"){feedback=true}
            Text("晚风轻起 · 宁静致远").foregroundStyle(Design.warm)
        }
    }
}
struct ZoomableResult:View {
    let image:UIImage
    @State private var scale=1.0
    var body:some View {
        Image(uiImage:image).resizable().scaledToFit().scaleEffect(scale)
            .gesture(MagnificationGesture().onChanged{scale=min(4,max(1,$0))})
            .accessibilityLabel("导出结果")
    }
}
