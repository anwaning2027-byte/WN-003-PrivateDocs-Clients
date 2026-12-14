package online.anwaning.privatedocs

import android.app.Application
import android.graphics.Bitmap
import android.net.Uri
import androidx.compose.runtime.*
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.*
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.Locale
import kotlin.math.abs

class Store(app:Application):AndroidViewModel(app) {
    private val context=app
    var screen by mutableStateOf(Screen.HOME)
    var tool by mutableStateOf(Tool.MASK)
    var cap by mutableStateOf<Caps?>(null)
    var plan by mutableStateOf(Plan())
    var batchPlan by mutableStateOf(Plan())
    var source by mutableStateOf<Source?>(null)
    var original by mutableStateOf<Bitmap?>(null)
    var preview by mutableStateOf<Bitmap?>(null)
    var originalVisible by mutableStateOf(false)
    var result by mutableStateOf<Product?>(null)
    var comparison by mutableStateOf<List<Bitmap>>(emptyList())
    var saved by mutableStateOf(false)
    var shared by mutableStateOf(false)
    var busy by mutableStateOf(false)
    var progress by mutableStateOf(Progress())
    var notice by mutableStateOf<String?>(null)
    var targetFailed by mutableStateOf(false)
    var ratioConfirm by mutableStateOf<Boolean?>(null)
    internal var pending by mutableStateOf<List<Pending>>(emptyList())
    var pick=Pick.SINGLE
    var scenario:Scenario?=null
    var paper by mutableStateOf(Paper())
    var pages by mutableStateOf<List<Page>>(emptyList())
    var removeUndo by mutableStateOf<Pair<Int,Page>?>(null)
    var batchSources by mutableStateOf<List<Source>>(emptyList())
    var batchLines by mutableStateOf<List<BatchLine>>(emptyList())
    var pageKey by mutableStateOf<String?>(null)
    var origin=Screen.EDITOR
    var editable=true
    var prepared by mutableStateOf<Plan?>(null)
    var lastBatch by mutableStateOf<Plan?>(null)
    var canUndo by mutableStateOf(false)
    var canRedo by mutableStateOf(false)
    private var ratioPlan:Plan?=null
    private var session=0L
    private var job=0L
    private var cancelEarly=false
    private var visible=true
    private val past=ArrayDeque<Plan>()
    private val future=ArrayDeque<Plan>()

    init { perform { cap=Kernel.work { Imports.clean(context);Kernel.caps() } } }
    private fun perform(work:suspend ()->Unit) {
        if(busy)return
        busy=true;cancelEarly=false;progress=Progress()
        viewModelScope.launch {
            val ticker=launch {
                while(isActive){
                    if(job!=0L)progress=Kernel.poll(job)
                    delay(140)
                }
            }
            try {
                work()
            } catch (error: ImportFailure) {
                notice = error.message
            } catch (error: CoreError) {
                if (error.code in 31..32) targetFailed = true else notice = error.message
            } catch (error: UnsupportedOperationException) {
                notice = error.message ?: "此文件操作无法完成。"
            } catch (error: SecurityException) {
                notice = "系统授权不足，文件操作未完成。"
            } catch (error: java.io.IOException) {
                notice = "文件操作未完成，请检查系统授权、下载状态或可用空间。"
            } catch (error: IllegalArgumentException) {
                notice = "系统无法读取该图片或参数。"
            } catch (error: LinkageError) {
                notice = "Rust 内核无法加载，处理功能不可用。"
            } finally {
                ticker.cancel()
                job = 0
                busy = false
            }
        }
    }
    fun go(next:Screen){originalVisible=false;screen=next}
    fun select(mode:Pick,selected:Scenario?=null){pick=mode;scenario=selected}
    fun pageState(visible:Boolean){
        this.visible=visible;originalVisible=false
        if(!visible && busy && job!=0L)cancel()
    }
    fun cancel(){cancelEarly=true;if(job!=0L)Kernel.cancel(job)}
    private fun bind(handle:Long){job=handle;if(cancelEarly||!visible)Kernel.cancel(handle)}
    fun fromUris(uris:List<Uri>){
        val budget=cap ?: return
        val limit=if(pick==Pick.SINGLE)1 else budget.items - when(pick){Pick.PDF->pages.size;Pick.BATCH->batchSources.size;else->0}
        if(uris.isEmpty())return
        if(uris.size>limit){notice="选择的图片数量超过上限，请减少后重试。";return}
        perform {
            val (all,rejected)=Kernel.work {
                val images=mutableListOf<Pending>()
                val rejected=mutableListOf<String>()
                for((index,uri) in uris.withIndex()){
                    try{images+=Imports.snapshot(context,uri,budget)}
                    catch(e:Exception){
                        if(pick==Pick.SINGLE || e is CancellationException)throw e
                        rejected+="第 "+(index+1)+" 项："+importReason(e)
                    }
                }
                images to rejected
            }
            if(all.any{!budget.fits(it.original)}){
                pending=all
                if(rejected.isNotEmpty())reportRejected(rejected)
            }else if(all.isNotEmpty()){
                accept(all,budget,0.0,rejected)
            }else if(rejected.isNotEmpty())reportRejected(rejected)
        }
    }
    fun example(key:String="document"){
        val caps=cap ?: return
        select(Pick.SINGLE)
        perform {accept(listOf(Kernel.work{Imports.sample(context,key,caps)}),caps,0.0)}
    }
    fun confirmImport(factor:Double){
        val budget=cap ?: return;val list=pending;pending=emptyList()
        perform{accept(list,budget,factor)}
    }
    private suspend fun accept(all:List<Pending>,caps:Caps,factor:Double,earlierRejections:List<String> = emptyList()){
        releaseEditor()
        val rejected=earlierRejections.toMutableList()
        for((index,p) in all.withIndex()){
            if(cancelEarly)throw CoreError(28)
            val a=if(caps.fits(p.original))null else caps.legal(p.original,factor)
            val (s,handle,thumb)=try{Kernel.work{Imports.ingest(p,a,caps,pick!=Pick.SINGLE)}}
            catch(e:Exception){
                if(pick==Pick.SINGLE || e is CancellationException || e is CoreError && e.code==28)throw e
                p.file.delete()
                rejected+="第 "+(index+1)+" 项："+importReason(e)
                continue
            }
            when(pick){
                Pick.SINGLE -> {
                    val v=scenario
                    val first=Plan(mark=v?.text?.let { Mark(it,dateNow()) },
                        encoding=Encoding(v?.format ?: if(s.alpha)"png" else "jpeg"))
                    install(s,handle,thumb,first)
                }
                Pick.PDF -> {Kernel.release(handle);pages=pages+Page(s,thumbnail=thumb);go(Screen.PDF)}
                Pick.BATCH -> {Kernel.release(handle);batchSources=batchSources+s;go(Screen.BATCH)}
            }
        }
        if(rejected.isNotEmpty())reportRejected(rejected)
    }
    private fun importReason(error:Exception)=when(error){
        is ImportFailure -> error.message ?: "图片导入未完成。"
        is CoreError -> errorText(error.code)
        else -> "无法读取文件。"
    }
    private fun reportRejected(rejected:List<String>){
        notice="有 "+rejected.size+" 张图片未导入。\n"+rejected.take(3).joinToString("\n")
    }
    private suspend fun install(s:Source,handle:Long,thumb:Bitmap,p:Plan){
        try{Kernel.work{Kernel.edit(handle,p,true)}}catch(e:Exception){Kernel.release(handle);throw e}
        session=handle;source=s;plan=p;preview=thumb;original=thumb;cachedClear();past.clear();future.clear()
        canUndo=false;canRedo=false;tool=if(p.mark!=null)Tool.WATER else Tool.MASK
        if(visible){go(Screen.EDITOR);refresh()}
    }
    internal fun adjustMask(sourceKey: String, expected: Plan, index: Int, bounds: RectPx) {
        val image = source ?: return
        if (image.key != sourceKey || plan != expected || busy || tool != Tool.MASK || originalVisible) return
        plan.withMaskBounds(index, bounds, image.size)?.let(::draft)
    }

    fun draft(next:Plan) {
        if(next==plan)return
        perform{
            val handle=session
            Kernel.work{Kernel.edit(handle,next)}
            past.addLast(plan);if(past.size>31)past.removeFirst()
            future.clear();canUndo=true;canRedo=false
            plan=next;cachedClear();refresh()
        }
    }
    fun step(undo:Boolean) {
        if(undo&&past.isEmpty()||!undo&&future.isEmpty())return
        perform {
            val id=session
            Kernel.work{Kernel.checked(Kernel.call(5,id,a=if(undo)1 else 2))}
            if(undo){future.addLast(plan);plan=past.removeLast()}else{past.addLast(plan);plan=future.removeLast()}
            canUndo=past.isNotEmpty();canRedo=future.isNotEmpty();cachedClear();refresh()
        }
    }
    private fun cachedClear(){prepared=null;ratioPlan=null;comparison=emptyList()}
    private suspend fun refresh(){
        val handle=session
        preview=null
        val draft=plan.copy(target=null,output=null,encoding=Encoding("png"))
        val newJob=Kernel.work{Kernel.checked(Kernel.call(18,handle,a=2,b=960,data=draft.json().toString().encodeToByteArray()))[1]}
        bind(newJob)
        try{preview=Kernel.work{Kernel.checked(Kernel.call(10,newJob));Kernel.bitmap(Kernel.read(newJob))}}
        finally{Kernel.release(newJob);job=0}
    }
    fun editPage(p:Page) {
        perform {
            releaseEditor()
            val pair=Kernel.work{
                val handle=Kernel.open(p.source.file.readBytes())
                try {Pair(handle,Kernel.original(handle))}catch(e:Exception){Kernel.release(handle);throw e}
            }
            pageKey=p.source.key
            install(p.source,pair.first,pair.second,p.plan)
        }
    }
    fun donePage(){val key=pageKey;pages=pages.map{if(it.source.key==key)it.copy(plan=plan,thumbnail=preview)else it};releaseEditor();go(Screen.PDF)}
    fun releaseEditor(){
        if(session!=0L){Kernel.release(session);session=0}
        source=null;preview=null;original=null;pageKey=null;result=null;originalVisible=false;cachedClear()
    }
    fun movePage(from:Int,to:Int){
        if(from !in pages.indices||to !in pages.indices||from==to)return
        pages=pages.toMutableList().apply{val p=removeAt(from);add(to,p)}
    }
    fun dropPage(i:Int){if(i in pages.indices){removeUndo=i to pages[i];pages=pages.filterIndexed{a,_->a!=i}}}
    fun undoDrop(){removeUndo?.let{(i,p)->pages=pages.toMutableList().apply{add(i.coerceAtMost(size),p)}};removeUndo=null}
    fun export(compare:Boolean,approve:Boolean=false){
        val s=source ?: return
        val dims=plan.output
        if(dims!=null&&abs((dims.width.toDouble()/dims.height)/(s.size.width.toDouble()/s.size.height)-1)>.012&&ratioPlan!=plan&&!approve){
            ratioConfirm=compare;return
        }
        if(approve)ratioPlan=plan
        if(prepared==plan&&result!=null){if(!compare)go(Screen.RESULT);return}
        perform {
            val handle=session
            val id=Kernel.work{Kernel.prepare(handle,if(compare)3 else 1)}
            bind(id)
            try {
                val value=Kernel.work{
                    Kernel.checked(Kernel.call(10,id))
                    val p=Kernel.read(id)
                    p to if(compare)listOfNotNull(Kernel.bitmap(Kernel.read(id,1)),Kernel.bitmap(Kernel.read(id,2)))else emptyList()
                }
                result=value.first;comparison=value.second;prepared=plan;saved=false;shared=false;origin=Screen.EDITOR
                if(!compare&&visible)go(Screen.RESULT)
            }finally{Kernel.release(id);job=0}
        }
    }
    fun recover(resize:Boolean) {
        if(busy)return
        val next=if(resize)plan.copy(output=null,target=(plan.target?:Target()).copy(resize=true))else plan.copy(target=null)
        draft(next)
        viewModelScope.launch {
            while(busy)delay(60)
            if(plan==next)export(false)
        }
    }
    fun pdf(){
        perform {
            val list=pages
            if(list.isEmpty())return@perform
            val schema=JSONObject().put("version",1).put("layout",paper.json()).put("pages",JSONArray(list.mapIndexed{i,p->
                JSONObject().put("input_index",i).put("edit",p.plan.json())
            }))
            val id=Kernel.work{Kernel.checked(Kernel.call(8,data=schema.toString().encodeToByteArray()))[1]}
            bind(id)
            try {
                result=Kernel.work{
                    val code=Kernel.call(11,id,paths=list.map{it.source.file.path}.toTypedArray())[0].toInt()
                    if(code!=0) {
                        val p=Kernel.poll(id)
                        val at=if(p.done<list.size&&code !in listOf(28,30,36))"第 ${p.done+1} 页：" else ""
                        throw UnsupportedOperationException(at+errorText(code)+" 整份 PDF 未交付。")
                    }
                    Kernel.read(id)
                }
                saved=false;shared=false;origin=Screen.PDF
                if(visible)go(Screen.RESULT)
            }finally{Kernel.release(id);job=0}
        }
    }
    fun batch(label:String,retry:Boolean=false){
        perform{
            val inputs=if(retry)batchLines.filter{it.outcome==2&&it.saved==null}.map{it.source}else batchSources
            if(inputs.isEmpty())return@perform
            val selected=if(retry)lastBatch?:batchPlan else batchPlan
            val target=selected.output
            if(target!=null&&inputs.any{abs((target.width.toDouble()/target.height)/(it.size.width.toDouble()/it.size.height)-1)>.012}){
                notice="指定宽高会改变部分图片的比例。本次批次未开始，请改用保持尺寸或允许等比缩小。";return@perform
            }
            lastBatch=selected
            if(!retry)batchLines=inputs.map{BatchLine(it)}
            val output=File(context.filesDir,"privatedocs-copies/$label/${UUID.randomUUID()}")
            if(!output.mkdirs())throw CoreError(34)
            val id=Kernel.work{Kernel.checked(Kernel.call(9,a=inputs.size,data=selected.json().toString().encodeToByteArray()))[1]}
            go(Screen.QUEUE);bind(id)
            try {
                val outcomes=Kernel.work {
                    val rc=Kernel.call(12,id,paths=inputs.map{it.file.path}.toTypedArray(),directory=output.path)[0]
                    val lines=inputs.indices.map{Kernel.call(16,id,a=it)}
                    if(rc!=0L&&rc!=28L&&lines.none{it[0]==0L})throw CoreError(rc.toInt())
                    lines
                }
                progress=Kernel.poll(id)
                val mapped=inputs.mapIndexed { index,s ->
                    val row=outcomes[index]
                    val completed=row[0]==0L&&row[1]==1L
                    val name=if(completed)String.format(Locale.ROOT,"%03d.%s",index+1,when(row[3]){1L->"png";2L->"jpg";else->"webp"})else null
                    s.key to BatchLine(s,if(row[0]==0L)row[1].toInt() else 4,row[2].toInt(),name?.let{File(output,it)})
                }.toMap()
                batchLines=batchLines.map{mapped[it.source.key]?:it}
            }finally{Kernel.release(id);job=0}
        }
    }
    override fun onCleared(){cancel();if(!busy)releaseEditor();super.onCleared()}
}
