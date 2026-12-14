import SwiftUI

enum Screen: String { case home, editor, result, pdf, batch, queue, privacy, about }
enum PickMode { case single, pdf, batch }
enum EditorTool: String, CaseIterable { case mask="遮挡", water="水印", compress="压缩", format="格式", hidden="隐藏信息" }
struct Notice: Identifiable { var id=UUID(); var title:String; var message:String }

@MainActor final class Store: ObservableObject {
    @Published var screen:Screen = .home
    @Published var tool:EditorTool = .mask
    @Published var plan=Plan()
    @Published var batchPlan=Plan()
    @Published var caps:Caps?
    @Published var source:Source?
    @Published var original:UIImage?
    @Published var preview:UIImage?
    @Published var showingOriginal=false
    @Published var result:Payload?
    @Published var comparison:[UIImage]=[]
    @Published var saved=false
    @Published var shared=false
    @Published var progress=ProgressState()
    @Published var busy=false
    @Published var notice:Notice?
    @Published var pending:[PendingImage]=[]
    @Published var chosenMode:PickMode = .single
    @Published var scenario=""
    @Published var pages:[Page]=[]
    @Published var paper=Paper()
    @Published var batchSources:[Source]=[]
    @Published var batchLines:[BatchLine]=[]
    @Published var canUndo=false
    @Published var canRedo=false
    @Published var pendingRatio:UInt64=0
    @Published var sizeFailed=false
    @Published var foreground=true
    var removed:(Int,Page)?
    var editedPage:UUID?
    var session:UInt64=0
    var activeJob:UInt64=0
    var cancelOnStart=false
    var past:[Plan]=[]
    var future:[Plan]=[]
    var cachedPlan:Plan?
    var lastBatchPlan:Plan?
    var resultOrigin:Screen = .editor
    var ratioOK:Plan?
    var targetAction:Bool=false

    func start() async {
        await execute {
            self.caps=try await Kernel.onWorker {AppFiles.start();return try Kernel.caps()}
        }
    }
    func execute(_ work:() async throws -> Void) async {
        guard !busy else {return}
        busy=true;cancelOnStart=false;progress=ProgressState()
        let reader=Task { @MainActor in
            while !Task.isCancelled {
                if self.activeJob != 0 {
                    self.progress=Kernel.progress(self.activeJob)
                }
                try? await Task.sleep(nanoseconds:140_000_000)
            }
        }
        defer {busy=false;activeJob=0;reader.cancel()}
        do {try await work()}
        catch let e as CoreFailure {
            if e.code==31 || e.code==32 {sizeFailed=true}
            else {notice=Notice(title:"处理状态",message:e.localizedDescription)}
        }
        catch let e as PDFFailure { notice=Notice(title:"PDF 未交付",message:e.localizedDescription) }
        catch {
            let code=(error as NSError).code
            let text = code==NSFileWriteOutOfSpaceError ? "储存空间不足，操作未完成。" :
                "无法读取或写入该文件。请检查系统授权、可用空间及云端文件状态。"
            notice=Notice(title:"文件操作未完成",message:text)
        }
    }
    func go(_ next:Screen) {showingOriginal=false;screen=next}
    func configure(_ mode:PickMode, scenario:String="") {
        self.chosenMode=mode;self.scenario=scenario
    }
    func inspect(_ urls:[URL],names:[String]?=nil,staged:Bool=false) async {
        guard let cap=caps else{return}
        let mode=chosenMode
        let limit=cap.items-(mode == .pdf ? pages.count : mode == .batch ? batchSources.count : 0)
        guard !urls.isEmpty else{return}
        guard urls.count<=limit else {notice=Notice(title:"图片数量超过上限",message:"请减少本次选择的图片数量。");return}
        await execute {
            let (ready,rejected)=try await Kernel.onWorker {
                var ready:[PendingImage]=[], rejected:[String]=[]
                for (index,url) in urls.enumerated() {
                    let name=names.flatMap{$0.indices.contains(index) ? $0[index]:nil}
                        ?? url.deletingPathExtension().lastPathComponent
                    do {
                        let local=try (staged ? url : AppFiles.snapshot(url,caps:cap))
                        do {ready.append(try Imports.inspect(local,name:name))}
                        catch {try? FileManager.default.removeItem(at:local);throw error}
                    } catch {
                        if mode == .single {throw error}
                        let reason=(error as? CoreFailure)?.localizedDescription ?? "无法读取文件。"
                        rejected.append("第 \(index+1) 项：\(reason)")
                    }
                }
                return (ready,rejected)
            }
            if ready.contains(where:{!cap.fits($0.original)}) { pending=ready }
            else if !ready.isEmpty {try await self.accept(ready,cap:cap,resize:0)}
            if !rejected.isEmpty {reportRejected(rejected)}
        }
    }
    func confirmResize(_ fraction:Double) async {
        guard let cap=caps else{return}
        let selected=pending;pending=[]
        await execute {try await self.accept(selected,cap:cap,resize:fraction)}
    }
    private func accept(_ selected:[PendingImage],cap:Caps,resize:Double) async throws {
        let mode=chosenMode
        if session != 0 {Kernel.release(session);session=0}
        var rejected:[String]=[]
        for (index,item) in selected.enumerated() {
            if cancelOnStart {throw CoreFailure(code:28)}
            let resized = cap.fits(item.original) ? nil : cap.legal(item.original,factor:resize)
            let entry:(Source,UInt64,UIImage?)
            do {entry=try await Kernel.onWorker {try Imports.ingest(item,wanted:resized,forMulti:mode != .single)}}
            catch {
                if mode == .single || (error as? CoreFailure)?.code == 28 {throw error}
                try? FileManager.default.removeItem(at:item.url)
                let reason=(error as? CoreFailure)?.localizedDescription ?? "无法读取文件。"
                rejected.append("第 \(index+1) 项：\(reason)")
                continue
            }
            switch mode {
            case .single:
                try await install(entry.0,id:entry.1,thumb:entry.2)
            case .pdf:
                Kernel.release(entry.1)
                pages.append(Page(id:entry.0.id,source:entry.0,plan:Plan(encoding:.make("png")),thumbnail:entry.2))
                if foreground { go(.pdf) }
            case .batch:
                Kernel.release(entry.1)
                batchSources.append(entry.0)
                if foreground { go(.batch) }
            }
        }
        if !rejected.isEmpty {reportRejected(rejected)}
    }
    private func reportRejected(_ rejected:[String]) {
        let detail=rejected.prefix(3).joined(separator:"\n")
        notice=Notice(title:"有 \(rejected.count) 张图片未导入",message:detail)
    }
    func install(_ source:Source,id:UInt64,thumb:UIImage?,override:Plan?=nil) async throws {
        let initial:Plan
        if let override {initial=override}
        else {
            var value=Plan(encoding:.make(scenario=="shot"||source.alpha ? "png":"jpeg"))
            if let preset=Design.scenarios.first(where:{$0.id==scenario}),let text=preset.watermark {
                value.watermark=Mark(text:text,date:civilDate())
            }
            initial=value
        }
        do {try await Kernel.onWorker {try Kernel.edit(id,initial,reset:true)}}
        catch {Kernel.release(id);throw error}
        session=id;self.source=source;original=thumb;preview=thumb
        plan=initial;past=[];future=[];canUndo=false;canRedo=false
        ratioOK=nil;cachedPlan=nil
        tool=initial.watermark == nil ? .mask:.water
        if foreground { go(.editor);try await refreshPreview() }
    }
    func editPage(_ page:Page) async {
        await execute {
            if self.session != 0 {Kernel.release(self.session);self.session=0}
            let id=try await Kernel.onWorker {try Kernel.open(try Data(contentsOf:page.source.url,options:.mappedIfSafe))}
            self.editedPage=page.id
            try await self.install(page.source,id:id,thumb:page.thumbnail,override:page.plan)
        }
    }
    func donePage() {
        if let at=pages.firstIndex(where:{$0.id==editedPage}) {
            pages[at].plan=plan;pages[at].thumbnail=preview
        }
        releaseEditor();go(.pdf)
    }
    func releaseEditor() {
        Kernel.release(session); session=0; showingOriginal=false
        source=nil; preview=nil; original=nil; editedPage=nil;result=nil;comparison=[];cachedPlan=nil
    }
    func edit(_ next:Plan) async {
        guard next != plan else{return}
        await execute {
            let id=self.session
            try await Kernel.onWorker {try Kernel.edit(id,next)}
            self.past.append(self.plan);if self.past.count>31 {self.past.removeFirst()}
            self.plan=next;self.future=[];self.canUndo=true;self.canRedo=false
            self.cachedPlan=nil;self.ratioOK=nil;try await self.refreshPreview()
        }
    }
    func history(_ undo:Bool) async {
        guard undo ? canUndo:canRedo else{return}
        await execute {
            let id=self.session
            try await Kernel.onWorker {try Kernel.history(id,undo)}
            if undo, let previous=self.past.popLast(){self.future.append(self.plan);self.plan=previous}
            if !undo, let next=self.future.popLast(){self.past.append(self.plan);self.plan=next}
            self.canUndo = !self.past.isEmpty;self.canRedo = !self.future.isEmpty
            self.cachedPlan=nil;self.ratioOK=nil;try await self.refreshPreview()
        }
    }
    private func register(_ job:UInt64) {
        activeJob=job
        if cancelOnStart || !foreground {Kernel.cancel(job)}
    }
    func refreshPreview() async throws {
        guard session != 0 else{return}
        let sid=session
        preview=nil
        var draft=plan
        draft.target=nil;draft.output_size=nil;draft.encoding = .make("png")
        let viewPlan=draft
        let job=try await Kernel.onWorker {
            c1_value(try Kernel.checked(Kernel.call(18,sid,a:2,b:960,data:try Kernel.json(viewPlan))),1)
        }
        register(job);defer{Kernel.release(job);activeJob=0}
        let image=try await Kernel.onWorker {try Kernel.checked(Kernel.call(10,job));return try Kernel.read(job).image}
        preview=image
    }
    func export(compare:Bool,approveRatio:Bool=false) async {
        guard let src=source else{return}
        if let size=plan.output_size, abs(Double(size.width)/Double(size.height) / (Double(src.processed.width)/Double(src.processed.height))-1)>0.012,
           ratioOK != plan && !approveRatio {targetAction=compare;pendingRatio += 1;return}
        if approveRatio {ratioOK=plan}
        if cachedPlan==plan && result != nil {if !compare{go(.result)};return}
        await execute {
            let id=self.session, mode=compare ? 3:1
            let job=try await Kernel.onWorker {try Kernel.current(id,mode)}
            self.register(job);defer{Kernel.release(job);self.activeJob=0}
            let output=try await Kernel.onWorker {
                try Kernel.checked(Kernel.call(10,job))
                let data=try Kernel.read(job)
                let images=compare ? [try Kernel.read(job,slot:1).image,try Kernel.read(job,slot:2).image].compactMap{$0}:[]
                return (data,images)
            }
            self.result=output.0;self.comparison=output.1;self.saved=false;self.shared=false;self.cachedPlan=self.plan
            self.resultOrigin = .editor
            if !compare && self.foreground {self.go(.result)}
        }
    }
    func exportPDF() async {
        await execute {
            let specs=PDFPlan(layout:self.paper,pages:self.pages.enumerated().map{.init(input_index:$0.offset,edit:$0.element.plan)})
            let paths=self.pages.map{$0.source.url.path}
            let job=try await Kernel.onWorker {c1_value(try Kernel.checked(Kernel.call(8,data:try Kernel.json(specs))),1)}
            self.register(job);defer{Kernel.release(job);self.activeJob=0}
            self.result=try await Kernel.onWorker {
                let status=Kernel.call(11,job,paths:paths)
                let code=Kernel.value(status,0)
                if code != 0 {
                    let p=Kernel.progress(job)
                    throw PDFFailure(code:code, page:p.completed<paths.count && ![28,30,36].contains(code) ? p.completed+1:nil)
                }
                return try Kernel.read(job)
            }
            self.saved=false;self.shared=false;self.resultOrigin = .pdf
            if self.foreground {self.go(.result)}
        }
    }
    func launchBatch(folder:String,retry:Bool=false) async {
        await execute {
            let source=retry ? self.batchLines.filter{$0.outcome==2&&$0.saved==nil}.map(\.source):self.batchSources
            guard !source.isEmpty else{return}
            let selected=retry ? self.lastBatchPlan ?? self.batchPlan:self.batchPlan
            if let size=selected.output_size, source.contains(where:{abs(Double(size.width)/Double(size.height)/(Double($0.processed.width)/Double($0.processed.height))-1)>0.012}) {
                self.notice=Notice(title:"指定尺寸会改变比例",message:"批量统一宽高不适用于部分来源，任务未开始。可调整为保持尺寸或允许等比缩小。")
                return
            }
            self.lastBatchPlan=selected
            if !retry {self.batchLines=source.map{BatchLine(source:$0)}}
            let destination=try AppFiles.outputFolder(folder)
            let job=try await Kernel.onWorker {c1_value(try Kernel.checked(Kernel.call(9,a:source.count,data:try Kernel.json(selected))),1)}
            self.go(.queue);self.register(job)
            defer{Kernel.release(job);self.activeJob=0}
            let urls=source.map{$0.url.path}
            let reply=try await Kernel.onWorker {
                let code=Kernel.value(Kernel.call(12,job,paths:urls,folder:destination.path),0)
                let rows=source.indices.map {Kernel.call(16,job,a:$0)}
                if code != 0 && code != 28 && !rows.contains(where:{Kernel.value($0,0)==0}) {
                    throw CoreFailure(code:code)
                }
                return rows
            }
            self.progress=Kernel.progress(job)
            for (index,row) in reply.enumerated() where Kernel.value(row,0)==0 {
                guard let at=self.batchLines.firstIndex(where:{$0.id==source[index].id}) else{continue}
                self.batchLines[at].outcome=Kernel.value(row,1);self.batchLines[at].error=Kernel.value(row,2)
                if Kernel.value(row,1)==1, let ext=[1:"png",2:"jpg",3:"webp"][Kernel.value(row,3)]{
                    self.batchLines[at].saved=destination.appendingPathComponent(String(format:"%03d.%@",index+1,ext))
                }
            }
        }
    }
    func cancel(){cancelOnStart=true;Kernel.cancel(activeJob)}
    func privacyCurtain(_ visible:Bool){foreground=visible;showingOriginal=false;if !visible && busy {cancel()}}
}
struct PDFFailure: LocalizedError {
    let code:Int;let page:Int?
    var errorDescription:String? {
        let detail=CoreFailure(code:code).localizedDescription
        return page.map{"第 \($0) 页：\(detail) 整份 PDF 未交付。"} ?? "整份 PDF 未交付。\n\(detail)"
    }
}
