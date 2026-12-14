package online.anwaning.privatedocs

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.Bitmap
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Bundle
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.*
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.contentDescription
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.UUID

class MainActivity:ComponentActivity() {
    private val store:Store by viewModels()
    override fun onCreate(savedInstanceState:Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        setContent {
            val dark=isSystemInDarkTheme()
            val d=if(dark)Design.dark else Design.light
            val scheme=if(dark)darkColorScheme(primary=d.accent,onPrimary=Color.White,background=d.background,
                onBackground=d.text,surface=d.surface,onSurface=d.text,outline=d.border,error=d.negative)
                else lightColorScheme(primary=d.accent,onPrimary=Color.White,background=d.background,onBackground=d.text,
                    surface=d.surface,onSurface=d.text,outline=d.border,error=d.negative)
            MaterialTheme(colorScheme=scheme){Client(store,d)}
        }
    }
    override fun onStart(){super.onStart();store.pageState(true)}
    override fun onStop(){store.pageState(false);super.onStop()}
}

@Composable fun SnapshotArt(path:String,modifier:Modifier=Modifier,desc:String?=null) {
    val context=LocalContext.current
    val image=remember(path){runCatching{context.assets.open(path).use{BitmapFactory.decodeStream(it)}}.getOrNull()}
    if(image!=null)Image(image.asImageBitmap(),contentDescription=desc,modifier=modifier,contentScale=ContentScale.Fit)
}

@Composable fun SectionCard(modifier:Modifier=Modifier,content:@Composable ColumnScope.()->Unit){
    OutlinedCard(modifier.fillMaxWidth(),shape=RoundedCornerShape(18.dp)){
        Column(Modifier.fillMaxWidth().padding(14.dp),verticalArrangement=Arrangement.spacedBy(8.dp),content=content)
    }
}
@Composable fun ScrollPage(content:@Composable ColumnScope.()->Unit){
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement=Arrangement.spacedBy(12.dp),content=content)
}

@Composable fun Client(store:Store,palette:Design.Palette){
    val context=LocalContext.current
    val scope=rememberCoroutineScope()
    var picker by remember{mutableStateOf(false)}
    var folder by remember{mutableStateOf(false)}
    var cancel by remember{mutableStateOf(false)}
    var feedback by remember{mutableStateOf(false)}
    var licenses by remember{mutableStateOf(false)}
    var full by remember{mutableStateOf(false)}
    var paperPreview by remember{mutableStateOf<Page?>(null)}
    var saveRequest by remember{mutableStateOf<Product?>(null)}
    val docs=rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()){store.fromUris(it)}
    val doc=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()){if(it!=null)store.fromUris(listOf(it))}
    val photos=rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()){if(it!=null)store.fromUris(listOf(it))}
    val photosMany=rememberLauncherForActivityResult(ActivityResultContracts.PickMultipleVisualMedia(64)){store.fromUris(it)}
    val legacyAlbum=rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()){ result ->
        if(result.resultCode==Activity.RESULT_OK)store.fromUris(AlbumPicker.selected(result.data))
    }
    fun launchLegacyAlbum(){
        try {
            val intent=AlbumPicker.legacyIntent(context,store.pick!=Pick.SINGLE)
            if(intent==null)store.notice="系统未提供可用的相册选择入口，可以改用“从文件选择”。（I13）"
            else legacyAlbum.launch(intent)
        }catch(_:ActivityNotFoundException){
            store.notice="系统相册选择入口不可用，可以改用“从文件选择”。（I13）"
        }catch(_:SecurityException){
            store.notice="系统拒绝打开相册选择入口，可以改用“从文件选择”。（I13）"
        }
    }
    fun launchAlbumPicker(){
        if(!ActivityResultContracts.PickVisualMedia.isPhotoPickerAvailable(context)){
            launchLegacyAlbum()
            return
        }
        val request=PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
        try {
            if(store.pick==Pick.SINGLE)photos.launch(request) else photosMany.launch(request)
        }catch(_:ActivityNotFoundException){
            launchLegacyAlbum()
        }catch(_:SecurityException){
            launchLegacyAlbum()
        }
    }
    val persist:(Uri?)->Unit={uri->
        val value=saveRequest
        saveRequest=null
        if(uri!=null&&value!=null)scope.launch{
            try {
                withContext(Dispatchers.IO) {
                    val resolver=context.contentResolver
                    try {
                        val out=resolver.openOutputStream(uri,"w") ?: throw java.io.IOException()
                        out.use{it.write(value.bytes);it.flush()}
                        if(value.format==5){
                            val input=resolver.openInputStream(uri) ?: throw java.io.IOException()
                            input.use { stream ->
                                val buffer=ByteArray(32*1024)
                                var offset=0
                                while(offset<value.bytes.size){
                                    val count=stream.read(buffer,0,minOf(buffer.size,value.bytes.size-offset))
                                    if(count<=0)throw java.io.IOException()
                                    for(i in 0 until count)if(buffer[i]!=value.bytes[offset+i])throw java.io.IOException()
                                    offset+=count
                                }
                                if(stream.read()!=-1)throw java.io.IOException()
                            }
                        }
                    } catch (error: Exception) {
                        // This URI comes only from ACTION_CREATE_DOCUMENT, which creates a new copy.
                        val removed=runCatching {DocumentsContract.deleteDocument(resolver,uri)}.getOrDefault(false)
                        val reason=if(error is SecurityException)"保存权限不足。"
                            else "副本写入或校验失败。"
                        val status=if(removed)"未成品已清理，可以重试。"
                            else "所选位置可能留有未成品，请检查后重试。"
                        throw java.io.IOException(reason+status,error)
                    }
                }
                store.saved=true
            } catch (error: java.io.IOException) {
                store.notice=error.message ?: "保存失败。已生成的副本仍可重试。"
            }
        }
    }
    val jpg=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("image/jpeg"),persist)
    val png=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("image/png"),persist)
    val webp=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("image/webp"),persist)
    val pdf=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/pdf"),persist)

    fun select(mode:Pick,scene:Scenario?=null){store.select(mode,scene);picker=true}
    fun back(){
        if(store.busy){if(store.screen==Screen.QUEUE)cancel=true else store.cancel();return}
        when(store.screen){
            Screen.RESULT->store.go(store.origin)
            Screen.EDITOR->{val page=store.pageKey != null;store.releaseEditor();store.go(if(page)Screen.PDF else Screen.HOME)}
            Screen.QUEUE->store.go(Screen.BATCH)
            else->store.go(Screen.HOME)
        }
    }
    fun shareFile(file:File,mime:String){
        try{
            val uri=FileProvider.getUriForFile(context,"online.anwaning.privatedocs.share",file)
            val intent=Intent(Intent.ACTION_SEND).setType(mime).putExtra(Intent.EXTRA_STREAM,uri)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            intent.clipData=android.content.ClipData.newRawUri("隐私文档",uri)
            context.startActivity(Intent.createChooser(intent,"分享副本"));store.shared=true
        }catch(_:Exception){store.notice="系统分享不可用，副本未被修改。"}
    }
    BackHandler(store.screen!=Screen.HOME){back()}
    Column(Modifier.fillMaxSize().background(palette.background).systemBarsPadding()) {
        Row(Modifier.fillMaxWidth().heightIn(min=56.dp).background(palette.surface).padding(horizontal=12.dp),
            verticalAlignment=Alignment.CenterVertically){
            if(store.screen!=Screen.HOME)TextButton(onClick={back()},modifier=Modifier.heightIn(min=44.dp)){Text("‹ 返回")}
            else SnapshotArt("samples/brand.png",Modifier.size(36.dp))
            Text(when(store.screen){
                Screen.HOME->"晚宁共创计划";Screen.EDITOR->"图片工作台";Screen.RESULT->"结果";Screen.PDF->"图片转 PDF"
                Screen.BATCH->"批量处理";Screen.QUEUE->"处理队列";Screen.PRIVACY->"隐私承诺";Screen.ABOUT->"关于"
            },Modifier.weight(1f).padding(start=5.dp),style=MaterialTheme.typography.titleMedium)
            if(store.screen==Screen.HOME)TextButton(onClick={store.go(Screen.ABOUT)}){Text("关于")}
            if(store.screen==Screen.EDITOR){
                TextButton(onClick={store.step(true)},enabled=store.canUndo&&!store.busy,
                    modifier=Modifier.semantics{contentDescription="撤销"}){Text("↶")}
                TextButton(onClick={store.step(false)},enabled=store.canRedo&&!store.busy,
                    modifier=Modifier.semantics{contentDescription="重做"}){Text("↷")}
                Button(onClick={if(store.pageKey==null)store.export(false)else store.donePage()},enabled=!store.busy){
                    Text(if(store.pageKey==null)"导出" else "完成本页")
                }
            }
        }
        Box(Modifier.weight(1f).fillMaxWidth()){
            when(store.screen){
                Screen.HOME->ScrollPage {
                    Text("隐私文档",style=MaterialTheme.typography.headlineLarge)
                    TextButton(onClick={store.go(Screen.PRIVACY)}){Text("离线处理 · 无广告 · 无需账号")}
                    Surface(onClick={select(Pick.SINGLE)},shape=RoundedCornerShape(23.dp),color=palette.accent,
                        contentColor=Color.White,modifier=Modifier.fillMaxWidth()){
                        Row(Modifier.padding(18.dp).heightIn(min=124.dp),verticalAlignment=Alignment.CenterVertically){
                            Column(Modifier.weight(1f)){
                                Text("选择图片",style=MaterialTheme.typography.headlineMedium)
                                Text("遮挡、水印、压缩、清除隐藏信息")
                            }
                            SnapshotArt("samples/document.png",Modifier.weight(.65f).padding(4.dp))
                        }
                    }
                    Row(horizontalArrangement=Arrangement.spacedBy(10.dp)){
                        HomeTile("图片转 PDF","多图合并与排序","pdf",Modifier.weight(1f)){
                            store.pages=emptyList();store.paper=Paper();store.go(Screen.PDF)
                        }
                        HomeTile("批量处理","多张图片统一处理","batch",Modifier.weight(1f)){
                            store.batchSources=emptyList();store.batchPlan=Plan();store.go(Screen.BATCH);select(Pick.BATCH)
                        }
                    }
                    Text("场景预设",style=MaterialTheme.typography.titleMedium)
                    Design.scenarios.chunked(2).forEach{items->Row(horizontalArrangement=Arrangement.spacedBy(10.dp)){
                        items.forEach{item->HomeTile(item.name,item.description,if(item.tool=="mask")"mask" else "person",Modifier.weight(1f)){select(Pick.SINGLE,item)}}
                    }}
                    Surface(onClick={store.example()},shape=RoundedCornerShape(18.dp),color=palette.surface,modifier=Modifier.fillMaxWidth()){
                        Row(Modifier.padding(12.dp),verticalAlignment=Alignment.CenterVertically){
                            SnapshotArt("samples/document.png",Modifier.size(56.dp));Spacer(Modifier.width(10.dp))
                            Column{Text("试试示例图片",style=MaterialTheme.typography.titleMedium);Text("使用虚构资料体验功能")}
                        }
                    }
                }
                Screen.EDITOR->EditorScreen(store,palette)
                Screen.PDF->ScrollPage {
                    Row(verticalAlignment=Alignment.CenterVertically){
                        Text("图片转 PDF",style=MaterialTheme.typography.headlineSmall,modifier=Modifier.weight(1f))
                        Button(onClick={select(Pick.PDF)},enabled=!store.busy){Text("添加图片")}
                    }
                    Text("每张图一页，等比居中，不裁切。")
                    if(store.pages.isEmpty())SectionCard{Text("没有页面。添加图片以预览版式。")}
                    store.pages.chunked(2).forEachIndexed{row,parts->
                        Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(8.dp)){
                            parts.forEachIndexed{col,p->
                                val index=row*2+col
                                SectionCard(Modifier.weight(1f)) {
                                    Box(Modifier.fillMaxWidth().aspectRatio(store.paper.ratio).background(Color.White),contentAlignment=Alignment.Center){
                                        p.thumbnail?.let{Image(it.asImageBitmap(),null,
                                            Modifier.fillMaxSize().padding(if(store.paper.margin==0)0.dp else 7.dp),contentScale=ContentScale.Fit)}
                                    }
                                    Text("第 ${index+1} 页 · ${p.source.name}")
                                    var dx by remember(p.source.key){mutableFloatStateOf(0f)}
                                    var dy by remember(p.source.key){mutableFloatStateOf(0f)}
                                    Text("☰ 拖动排序",Modifier.heightIn(min=44.dp).pointerInput(store.pages,index){
                                        detectDragGesturesAfterLongPress(onDragStart={dx=0f;dy=0f},onDragEnd={
                                            val rowStep=if(dy>70)2 else if(dy< -70)-2 else 0
                                            val colStep=if(dx>32)1 else if(dx< -32)-1 else 0
                                            store.movePage(index,(index+rowStep+colStep).coerceIn(0,store.pages.lastIndex))
                                        }){change,delta->change.consume();dx+=delta.x;dy+=delta.y}
                                    })
                                    Row {
                                        TextButton(onClick={store.movePage(index,index-1)},enabled=index>0){Text("前移")}
                                        TextButton(onClick={store.movePage(index,index+1)},enabled=index<store.pages.lastIndex){Text("后移")}
                                    }
                                    Row {TextButton(onClick={paperPreview=p}){Text("预览")}
                                        TextButton(onClick={store.editPage(p)}){Text("编辑")}}
                                    TextButton(onClick={store.dropPage(index)}){Text("删除该页")}
                                }
                            }
                            if(parts.size==1)Spacer(Modifier.weight(1f))
                        }
                    }
                    if(store.removeUndo!=null)TextButton(onClick={store.undoDrop()}){Text("撤销删除")}
                    SectionCard {
                        Choices("纸张",listOf("a4" to "A4","letter" to "Letter"),store.paper.paper){store.paper=store.paper.copy(paper=it)}
                        Choices("方向",listOf("portrait" to "纵向","landscape" to "横向"),store.paper.orientation){store.paper=store.paper.copy(orientation=it)}
                        Choices("边距",listOf("0" to "无边距","24" to "标准 24 pt"),store.paper.margin.toString()){store.paper=store.paper.copy(margin=it.toInt())}
                    }
                    Button(onClick={store.pdf()},enabled=!store.busy&&store.pages.isNotEmpty()){Text("生成 PDF")}
                }
                Screen.BATCH->ScrollPage{
                    Text("批量处理",style=MaterialTheme.typography.headlineSmall)
                    Text("统一参数，逐张处理及交付。")
                    Button(onClick={select(Pick.BATCH)}){Text("选择图片")}
                    if(store.batchSources.isEmpty())Text("还没有选图。")
                    store.batchSources.forEach{s->Row(verticalAlignment=Alignment.CenterVertically){
                        Text(s.name,Modifier.weight(1f));TextButton(onClick={store.batchSources=store.batchSources.filter{it.key!=s.key}}){Text("移除")}
                    }}
                    var active by remember{mutableStateOf(Tool.WATER)}
                    Tabs(listOf(Tool.WATER,Tool.COMPRESS,Tool.FORMAT,Tool.HIDDEN),active,store.batchPlan){active=it}
                    PlanPanel(active,store.batchPlan,{store.batchPlan=it},store.batchSources.firstOrNull()?.size,
                        store.batchSources.any{it.alpha},store.cap,true,null)
                    Button(onClick={folder=true},enabled=store.batchSources.isNotEmpty()&&!store.busy){Text("确认保存位置")}
                }
                Screen.QUEUE->ScrollPage {
                    Text(if(store.busy)"正在批量处理" else "批量处理结果",style=MaterialTheme.typography.headlineSmall)
                    val saved=store.batchLines.count{it.saved!=null}
                    val failed=store.batchLines.count{it.outcome==2}
                    Text("已保存 $saved · 失败 $failed · 未完成 ${store.batchLines.size-saved-failed}")
                    store.lastBatch?.let{Text("${it.encoding.format.uppercase()} · ${if(it.mark!=null)"水印" else "无水印"} · ${it.target?.let{t->"≤ ${t.kb} KB"}?:"无体积限制"} · 清理隐藏信息")}
                    if(store.busy){
                        LinearProgressIndicator(progress={store.progress.done.toFloat()/maxOf(1,store.progress.total)})
                        Text("${store.progress.done} / ${store.progress.total} · ${if(store.progress.phase==2)"校验" else "处理"}")
                    }
                    store.batchLines.forEach{line->SectionCard{
                        Text(line.source.name);Text(if(line.saved!=null)"已保存" else if(line.outcome==2)errorText(line.error) else if(line.outcome==3)"已取消" else "未完成")
                        line.saved?.let{file->TextButton(onClick={shareFile(file,when(file.extension){"jpg"->"image/jpeg";"png"->"image/png";else->"image/webp"})}){Text("分享此副本")}}
                    }}
                    if(store.busy)Button(onClick={cancel=true}){Text("取消任务")}
                    else Button(onClick={store.batch("处理副本",true)},enabled=failed>0){Text("仅重试失败项")}
                }
                Screen.RESULT->ScrollPage{
                    val r=store.result
                    Text("导出结果",style=MaterialTheme.typography.headlineSmall)
                    if(r!=null) {
                        Text("文件校验通过",color=palette.positive)
                        if(r.format==5) PdfPreview(r)
                        else remember(r){Kernel.bitmap(r)}?.let{img->Image(img.asImageBitmap(),"点击放大结果",
                            Modifier.fillMaxWidth().heightIn(max=290.dp).clickable(role=Role.Button){full=true},contentScale=ContentScale.Fit)}
                        TextButton(onClick={full=true}){Text("全屏查看结果")}
                        SectionCard{
                            Text("${r.extension.uppercase()} · ${bytesLabel(r.bytes.size)}")
                            if(r.format==5)Text("${r.pages} 页 · 等比排版 · 清理隐藏信息")
                            else {
                                Text("最终尺寸 ${r.size.label}")
                                store.source?.let{if(it.original!=it.size)Text("来源 ${it.original.label} → 处理 ${it.size.label}")}
                                store.prepared?.target?.let{Text("目标 ≤ ${it.kb} KB · 符合")}
                                store.prepared?.let{p->Text(listOfNotNull(if(p.regions.isNotEmpty())"遮挡"else null,if(p.mark!=null)"水印"else null,if(p.target!=null)"压缩"else null,"格式转换","清理隐藏信息").joinToString(" · "))}
                            }
                            Text("受支持的隐藏信息已按内核规则处理。请自行检查画面上的文字和二维码。")
                        }
                        Text(if(store.saved)"保存成功"else "已生成，尚未保存")
                        if(store.shared)Text("已调用系统分享，接收结果由接收应用管理。")
                        Row {
                            Button(onClick={saveRequest=r;val name="隐私文档.${r.extension}"
                                when(r.format){1->png.launch(name);2->jpg.launch(name);3->webp.launch(name);5->pdf.launch(name)}},enabled=!store.saved){Text("保存副本")}
                            TextButton(onClick={scope.launch{
                                try {
                                    val file=withContext(Dispatchers.IO){val dir=File(context.cacheDir,"privatedocs-share").apply{mkdirs()}
                                        File(dir,UUID.randomUUID().toString()+".${r.extension}").apply{writeBytes(r.bytes)}}
                                    shareFile(file,r.mime)
                                }catch(_:Exception){store.notice="无法准备分享副本，请检查储存空间。"}
                            }}){Text("系统分享")}
                        }
                        Text("原始图片未被修改。")
                        Row{TextButton(onClick={store.go(store.origin)}){Text("返回修改")}
                            TextButton(onClick={store.releaseEditor();select(Pick.SINGLE)}){Text("处理下一张")}}
                    }
                }
                Screen.PRIVACY->ScrollPage {
                    Text("隐私承诺",style=MaterialTheme.typography.headlineSmall)
                    SectionCard{Text("处理在设备内完成。无账号、广告、内购或遥测。用户主动决定保存及分享副本。云端文件下载由系统管理。")}
                    SectionCard{Text("色块替换选区像素。马赛克及模糊只弱化可见信息。")}
                    HiddenInfo()
                }
                Screen.ABOUT->ScrollPage{
                    Text("关于隐私文档",style=MaterialTheme.typography.headlineSmall)
                    Text("晚宁共创计划 #003 · 客户端候选 0.1.2 · 内核 0.1.0 · ABI 1.0")
                    TextButton(onClick={store.go(Screen.PRIVACY)}){Text("隐私声明（离线）")}
                    TextButton(onClick={licenses=true}){Text("开源内核与许可证（离线）")}
                    TextButton(onClick={feedback=true}){Text("反馈与建议")}
                    Text("晚风轻起 · 宁静致远")
                }
            }
        }
        if(store.busy&&store.screen!=Screen.QUEUE)Row(Modifier.fillMaxWidth().padding(10.dp),verticalAlignment=Alignment.CenterVertically){
            CircularProgressIndicator(Modifier.size(26.dp));Text(" 处理中",Modifier.weight(1f));TextButton(onClick={store.cancel()}){Text("取消")}
        }
    }
    if(picker)AlertDialog(onDismissRequest={picker=false},title={Text("选择图片")},text={
        Column {
            TextButton(onClick={picker=false;launchAlbumPicker()}){Text("从相册选择")}
            TextButton(onClick={
                picker=false
                try {
                    if(store.pick==Pick.SINGLE)doc.launch(arrayOf("image/*")) else docs.launch(arrayOf("image/*"))
                }catch(_:ActivityNotFoundException){
                    store.notice="系统未提供文件选择入口。（I14）"
                }catch(_:SecurityException){
                    store.notice="系统拒绝打开文件选择入口。（I14）"
                }
            }){Text("从文件选择")}
        }
    },confirmButton={TextButton(onClick={picker=false}){Text("取消")}})
    val cap=store.cap
    if(store.pending.isNotEmpty()&&cap!=null)AlertDialog(onDismissRequest={store.pending=emptyList()},title={Text("部分图片超出导入尺寸")},text={
        Column(Modifier.verticalScroll(rememberScrollState())){
            store.pending.filter{!cap.fits(it.original)}.forEach{Text("${it.name}：${it.original.label} → ${cap.legal(it.original).label}")}
            Text("缩小仅用于本次导入，可能影响文字清晰度。原图不变。")
            TextButton(onClick={store.confirmImport(.8)}){Text("选择更小尺寸")}
        }
    },confirmButton={TextButton(onClick={store.confirmImport(1.0)}){Text("缩小后导入")}},
        dismissButton={TextButton(onClick={store.pending=emptyList();picker=true}){Text("重新选择")}})
    if(folder)AlertDialog(onDismissRequest={folder=false},title={Text("确认批量保存位置")},text={
        Column{Text("每次建立独立目录，实际写入才计为已保存。")
            TextButton(onClick={folder=false;store.batch("处理副本")}){Text("应用副本 / 处理副本")}
            TextButton(onClick={folder=false;store.batch("材料交付")}){Text("应用副本 / 材料交付")}}
    },confirmButton={TextButton(onClick={folder=false}){Text("取消")}})
    if(cancel)AlertDialog(onDismissRequest={cancel=false},title={Text("确认取消任务？")},text={Text("已经保存的副本将保留。")},
        confirmButton={TextButton(onClick={cancel=false;store.cancel()}){Text("取消任务")}},
        dismissButton={TextButton(onClick={cancel=false}){Text("继续处理")}})
    store.ratioConfirm?.let { compare ->AlertDialog(onDismissRequest={store.ratioConfirm=null},
        title={Text("输出宽高会改变画面比例")},text={Text("确认后允许按新宽高拉伸。也可锁定比例后重新设置。")},
        confirmButton={TextButton(onClick={store.ratioConfirm=null;store.export(compare,true)}){Text("确认按指定尺寸处理")}},
        dismissButton={TextButton(onClick={store.ratioConfirm=null}){Text("返回修改")}}) }
    if(store.targetFailed)AlertDialog(onDismissRequest={store.targetFailed=false},title={Text("无法达到目标大小")},text={
        Column {
            Text("没有生成符合要求的副本。")
            TextButton(onClick={store.targetFailed=false;store.tool=Tool.COMPRESS}){Text("修改目标大小")}
            TextButton(onClick={store.targetFailed=false;store.recover(true)}){Text("允许等比缩小后重试")}
            TextButton(onClick={store.targetFailed=false;store.recover(false)}){Text("取消体积限制并导出")}
        }
    },confirmButton={TextButton(onClick={store.targetFailed=false}){Text("关闭")}})
    store.notice?.let{message->AlertDialog(onDismissRequest={store.notice=null},title={Text("处理状态")},text={Text(message)},confirmButton={TextButton(onClick={store.notice=null}){Text("知道了")}})}
    if(feedback)AlertDialog(onDismissRequest={feedback=false},title={Text("反馈与建议")},text={Text("请勿上传真实证件或敏感资料。")},
        confirmButton={TextButton(onClick={feedback=false;context.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse("https://anwaning.online/projects/privatedocs")))}){Text("打开项目页")}},
        dismissButton={TextButton(onClick={feedback=false}){Text("取消")}})
    if(licenses)AlertDialog(onDismissRequest={licenses=false},title={Text("许可证")},text={
        val contents=remember{listOf("MIT.txt","OFL-NotoSansSC.txt","LICENSE-ICC.txt","DEPENDENCIES.txt").joinToString("\n\n"){name->
            context.assets.open("licenses/$name").bufferedReader().use{it.readText()}
        }}
        Text(contents,Modifier.heightIn(max=450.dp).verticalScroll(rememberScrollState()))
    },confirmButton={TextButton(onClick={licenses=false}){Text("关闭")}})
    if(full)store.result?.let { r -> androidx.compose.ui.window.Dialog(onDismissRequest={full=false},
        properties=androidx.compose.ui.window.DialogProperties(usePlatformDefaultWidth=false)) {
        Surface(Modifier.fillMaxSize()) {Column(Modifier.systemBarsPadding().padding(12.dp)){
            TextButton(onClick={full=false}){Text("关闭预览")}
            if(r.format==5)PdfPreview(r) else remember(r){Kernel.bitmap(r)}?.let{
                Image(it.asImageBitmap(),"编码结果",Modifier.fillMaxWidth().weight(1f),contentScale=ContentScale.Fit)
            }
        }}
    }}
    paperPreview?.let{p->AlertDialog(onDismissRequest={paperPreview=null},title={Text("页面预览")},text={
        p.thumbnail?.let{Image(it.asImageBitmap(),"处理后的页面",Modifier.fillMaxWidth(),contentScale=ContentScale.Fit)}
    },confirmButton={TextButton(onClick={paperPreview=null}){Text("关闭")}})}
}

@Composable private fun HomeTile(title:String,desc:String,icon:String,modifier:Modifier,action:()->Unit) {
    Surface(onClick=action,shape=RoundedCornerShape(18.dp),color=MaterialTheme.colorScheme.surface,modifier=modifier){
        Column(Modifier.padding(12.dp).heightIn(min=80.dp),verticalArrangement=Arrangement.spacedBy(5.dp)){
            SnapshotArt("icons/$icon.png",Modifier.size(25.dp).background(MaterialTheme.colorScheme.primary,RoundedCornerShape(6.dp)).padding(4.dp))
            Text(title,style=MaterialTheme.typography.titleMedium);Text(desc,style=MaterialTheme.typography.bodySmall)
        }
    }
}

@Composable private fun PdfPreview(product:Product){
    val context=LocalContext.current
    var page by remember(product){mutableIntStateOf(0)}
    var frame by remember(product){mutableStateOf<Bitmap?>(null)}
    var error by remember(product){mutableStateOf(false)}
    LaunchedEffect(product,page){
        frame=null;error=false
        try{frame=withContext(Dispatchers.IO){
            val temp=File.createTempFile("pdv-", ".pdf",Imports.folder(context))
            try {
                temp.writeBytes(product.bytes)
                ParcelFileDescriptor.open(temp,ParcelFileDescriptor.MODE_READ_ONLY).use{fd->
                    PdfRenderer(fd).use{renderer->renderer.openPage(page).use{p->
                        val width=850
                        val bitmap=Bitmap.createBitmap(width,maxOf(1,p.height*width/p.width),Bitmap.Config.ARGB_8888)
                        bitmap.eraseColor(android.graphics.Color.WHITE)
                        p.render(bitmap,null,null,PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        bitmap
                    }}
                }
            }finally{temp.delete()}
        }} catch (failure: java.io.IOException) {
            error = true
        } catch (failure: IllegalArgumentException) {
            error = true
        }
    }
    Column{
        frame?.let{Image(it.asImageBitmap(),"第 ${page+1} 页",Modifier.fillMaxWidth().heightIn(max=380.dp),contentScale=ContentScale.Fit)}
        if(error)Text("当前页无法显示，已生成的 PDF 可另行保存。")
        Row(verticalAlignment=Alignment.CenterVertically){TextButton(onClick={page--},enabled=page>0){Text("上一页")}
            Text("${page+1} / ${product.pages}")
            TextButton(onClick={page++},enabled=page+1<product.pages){Text("下一页")}}
    }
}
