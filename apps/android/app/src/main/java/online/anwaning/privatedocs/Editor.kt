package online.anwaning.privatedocs

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.rememberTransformableState
import androidx.compose.foundation.gestures.transformable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import kotlin.math.min
import kotlin.math.roundToInt

@OptIn(ExperimentalLayoutApi::class)
@Composable fun Choices(title:String,options:List<Pair<String,String>>,value:String,choose:(String)->Unit) {
    Column{
        if(title.isNotEmpty())Text(title,style=MaterialTheme.typography.labelLarge)
        FlowRow(horizontalArrangement=Arrangement.spacedBy(5.dp)){
            options.forEach { (key,label) -> FilterChip(selected=value==key,onClick={choose(key)},label={Text(label)},
                modifier=Modifier.heightIn(min=44.dp)) }
        }
    }
}
@Composable fun Tabs(tools:List<Tool>,tool:Tool,plan:Plan,choose:(Tool)->Unit){
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(3.dp)){
        tools.forEach{t->
            val active=when(t){Tool.MASK->plan.regions.isNotEmpty();Tool.WATER->plan.mark!=null
                Tool.COMPRESS->plan.target!=null||plan.output!=null;Tool.FORMAT->false;Tool.HIDDEN->true}
            Surface(onClick={choose(t)},shape=RoundedCornerShape(8.dp),
                color=if(t==tool)MaterialTheme.colorScheme.secondaryContainer else MaterialTheme.colorScheme.surface,
                modifier=Modifier.weight(1f).heightIn(min=48.dp).semantics{selected=tool==t}){
                Box(Modifier.padding(4.dp),contentAlignment=Alignment.Center){
                    Text(t.label+if(active)" ·" else "",style=MaterialTheme.typography.labelMedium)
                }
            }
        }
    }
}
@Composable fun HiddenInfo()=SectionCard{
    Text("正式副本始终执行受支持的隐藏信息清理。")
    Text("范围：位置、设备、拍摄日期、EXIF、XMP、注释、缩略图及未经允许的容器扩展。必要结构和规定色彩配置可保留。")
    Text("画面上可见的文字、证件号码、二维码和头像需要手动遮挡。")
}
@Composable fun NumberField(label:String,value:Int,range:IntRange,onCommit:(Int)->Unit){
    var input by remember(value){mutableStateOf(value.toString())}
    Row(verticalAlignment=Alignment.CenterVertically){
        OutlinedTextField(input,{input=it},label={Text(label)},singleLine=true,modifier=Modifier.weight(1f))
        TextButton(onClick={input.toIntOrNull()?.takeIf{it in range}?.let(onCommit) ?: run{input=value.toString()}},
            modifier=Modifier.heightIn(min=44.dp)){Text("应用")}
    }
}
@Composable fun SliderField(label:String,value:Int,range:IntRange,onCommit:(Int)->Unit){
    var draft by remember(value){mutableFloatStateOf(value.toFloat())}
    Column{
        Text("$label · ${draft.roundToInt()}")
        Slider(draft,{draft=it},valueRange=range.first.toFloat()..range.last.toFloat(),
               onValueChangeFinished={onCommit(draft.roundToInt())})
    }
}
@Composable fun PlanPanel(tool:Tool,plan:Plan,patch:(Plan)->Unit,source:Size?,alpha:Boolean,caps:Caps?,batch:Boolean,trial:(()->Unit)?) {
    var allow by remember{mutableStateOf(false)}
    var lock by remember{mutableStateOf(true)}
    var more by remember{mutableStateOf(false)}
    var custom by remember{mutableStateOf(false)}
    fun format(v:String){patch(plan.copy(encoding=if(v==plan.encoding.format)plan.encoding else Encoding(v)))}
    when(tool){
        Tool.HIDDEN->HiddenInfo()
        Tool.MASK->Unit
        Tool.WATER->SectionCard{
            Row(verticalAlignment=Alignment.CenterVertically){Text("启用水印",Modifier.weight(1f));Switch(plan.mark!=null,{patch(plan.copy(mark=if(it)Mark()else null))})}
            plan.mark?.let{m->
                var draft by remember(m.text){mutableStateOf(m.text)}
                Row(verticalAlignment=Alignment.CenterVertically){OutlinedTextField(draft,{draft=it.take(48)},label={Text("自定义文字")},modifier=Modifier.weight(1f))
                    TextButton(onClick={patch(plan.copy(mark=m.copy(text=draft)))}){Text("应用")}}
                Choices("快捷用途",listOf("仅限租房使用" to "租房","仅限入职办理" to "入职","仅限业务核验" to "核验","custom" to "自定义模板"),m.text){
                    if(it=="custom")custom=true else patch(plan.copy(mark=m.copy(text=it)))
                }
                Row(verticalAlignment=Alignment.CenterVertically){Text("附加日期",Modifier.weight(1f));Switch(m.date!=null,{patch(plan.copy(mark=m.copy(date=if(it)dateNow()else null)))})}
                m.date?.let{day->
                    var date by remember(day){mutableStateOf(day)}
                    Row{OutlinedTextField(date,{date=it.take(10)},label={Text("日期 YYYY-MM-DD")},modifier=Modifier.weight(1f))
                        TextButton(onClick={val v=runCatching{java.time.LocalDate.parse(date)}.getOrNull();if(v!=null)patch(plan.copy(mark=m.copy(date=v.toString())))}){Text("应用")}}
                }
                Choices("排列方式",listOf("tile" to "平铺","center" to "居中","corner" to "左上角"),m.placement){patch(plan.copy(mark=m.copy(placement=it)))}
                SliderField("不透明度 %",(m.alpha*100/255),1..100){patch(plan.copy(mark=m.copy(alpha=it*255/100)))}
                TextButton(onClick={more=!more}){Text(if(more)"收起更多样式" else "更多样式")}
                if(more){
                    NumberField("字号",m.size,8..96){patch(plan.copy(mark=m.copy(size=it)))}
                    Choices("颜色",listOf("blue" to "蓝灰","white" to "白色","warm" to "暖棕"), colorKey(m.color)){
                        patch(plan.copy(mark=m.copy(color=if(it=="white")listOf(255,255,255) else if(it=="warm")listOf(148,97,46)else listOf(56,86,112))))
                    }
                    Choices("字重",listOf("regular" to "常规","emphasis" to "加重"),m.style){patch(plan.copy(mark=m.copy(style=it)))}
                    SliderField("旋转角度",m.angle,-90..90){patch(plan.copy(mark=m.copy(angle=it)))}
                    if(m.placement=="tile")NumberField("平铺间距",m.gap,8..512){patch(plan.copy(mark=m.copy(gap=it)))}
                }
            }
        }
        Tool.COMPRESS->SectionCard {
            Row(verticalAlignment=Alignment.CenterVertically){Text("启用体积限制",Modifier.weight(1f));Switch(plan.target!=null,{patch(plan.copy(target=if(it)Target()else null))})}
            plan.target?.let{t->
                NumberField("目标大小（KB）",t.kb,1..24000){patch(plan.copy(target=t.copy(kb=it)))}
                Choices("常见上限",listOf("100" to "100 KB","200" to "200 KB","500" to "500 KB","1000" to "1 MB"),t.kb.toString()){patch(plan.copy(target=t.copy(kb=it.toInt())))}
                Text("最终文件不超过目标大小。1 KB = 1000 字节。")
            }
            Choices("输出尺寸",listOf("keep" to "保持尺寸","strict" to "指定宽高","allow" to "允许等比缩小"),
                if(plan.output!=null)"strict" else if(plan.target?.resize==true)"allow" else "keep"){
                when(it){
                    "keep"->patch(plan.copy(output=null,target=plan.target?.copy(resize=false)))
                    "strict"->patch(plan.copy(output=source?:Size(1200,900),target=plan.target?.copy(resize=false)))
                    else->allow=true
                }
            }
            plan.output?.let {dims->
                Row(verticalAlignment=Alignment.CenterVertically){Text("锁定比例",Modifier.weight(1f));Switch(lock,{lock=it})}
                NumberField("宽度",dims.width,1..(caps?.edge?:4096)){w->
                    val h=if(lock&&source!=null)maxOf(1,(w.toDouble()*source.height/source.width).roundToInt())else dims.height
                    patch(plan.copy(output=Size(w,h)))
                }
                NumberField("高度",dims.height,1..(caps?.edge?:4096)){h->
                    val w=if(lock&&source!=null)maxOf(1,(h.toDouble()*source.width/source.height).roundToInt())else dims.width
                    patch(plan.copy(output=Size(w,h)))
                }
                Text(if(batch)"批量指定的比例若不适用于所有来源，任务会提示并暂停开始。" else "比例改变需要二次确认。")
            }
            FormatChoices(plan.encoding.format,::format)
            if(plan.encoding.format=="jpeg")SliderField(if(plan.target==null)"质量" else "质量上限",plan.encoding.quality,1..100){
                patch(plan.copy(encoding=plan.encoding.copy(quality=it)))
            }
            if(trial!=null)OutlinedButton(onClick=trial){Text("试算")}
        }
        Tool.FORMAT->SectionCard {
            FormatChoices(plan.encoding.format,::format)
            when(plan.encoding.format){
                "jpeg"->{SliderField(if(plan.target==null)"质量" else "质量上限",plan.encoding.quality,1..100){
                        patch(plan.copy(encoding=plan.encoding.copy(quality=it)))
                    }
                    if(alpha)Choices("透明区域底色",listOf("white" to "白色","dark" to "深灰"),if(plan.encoding.matte[0]==255)"white"else "dark"){
                        patch(plan.copy(encoding=plan.encoding.copy(matte=if(it=="white")listOf(255,255,255)else listOf(38,55,71))))
                    }
                }
                "png"->Choices("无损压缩档位",listOf("fast" to "速度优先","balanced" to "均衡","best" to "压缩优先"),plan.encoding.effort){
                    patch(plan.copy(encoding=plan.encoding.copy(effort=it)))
                }
                else->Text("WebP 仅无损输出，保留透明区域。")
            }
            if(plan.target!=null&&plan.encoding.format!="jpeg")Text("无损编码在较严格的体积上限下可能无法达标。")
        }
    }
    if(allow)AlertDialog(onDismissRequest={allow=false},title={Text("允许为体积限制等比缩小？")},
        text={Text("先尝试保持尺寸。缩小只用于本次处理，原图不变。")},
        confirmButton={TextButton(onClick={allow=false;patch(plan.copy(output=null,target=(plan.target?:Target()).copy(resize=true)))}){Text("允许等比缩小")}},
        dismissButton={TextButton(onClick={allow=false}){Text("保持尺寸")}})
    if(custom&&plan.mark!=null){
        var who by remember{mutableStateOf("")};var purpose by remember{mutableStateOf("")}
        AlertDialog(onDismissRequest={custom=false},title={Text("自定义用途")},text={Column{
            OutlinedTextField(who,{who=it.take(16)},label={Text("提交对象")});OutlinedTextField(purpose,{purpose=it.take(18)},label={Text("用途")})
        }},confirmButton={TextButton(onClick={custom=false;patch(plan.copy(mark=plan.mark.copy(text="仅限$who $purpose")))},enabled=who.isNotBlank()&&purpose.isNotBlank()){Text("填入水印")}})
    }
}
private fun colorKey(rgb:List<Int>)=if(rgb.first()==255)"white" else if(rgb.first()==148)"warm" else "blue"
@Composable private fun FormatChoices(format:String,onSet:(String)->Unit)=Choices("输出格式",
    listOf("jpeg" to "JPG","png" to "PNG","webp" to "WebP"),format,onSet)

@Composable fun EditorScreen(store:Store,palette:Design.Palette){
    val source=store.source ?: return
    var selected by remember(source.key){mutableIntStateOf(-1)}
    var shape by remember(source.key){mutableStateOf("solid")}
    var collapsed by remember{mutableStateOf(false)}
    var scale by remember(source.key){mutableFloatStateOf(1f)}
    var pan by remember(source.key){mutableStateOf(Offset.Zero)}
    var draft by remember(source.key){mutableStateOf<RectPx?>(null)}
    val trans=rememberTransformableState { zoomChange,panChange,_->scale=(scale*zoomChange).coerceIn(1f,5f)
        pan=if(scale>1f)pan+panChange else Offset.Zero }
    val allowed=if(store.pageKey==null)Tool.entries else listOf(Tool.MASK,Tool.WATER,Tool.HIDDEN)
    ScrollPage{
        Text(if(source.original==source.size)"处理 ${source.size.label}" else "来源 ${source.original.label} · 处理 ${source.size.label}")
        BoxWithConstraints(Modifier.fillMaxWidth().height(310.dp).clip(RoundedCornerShape(16.dp)).background(Design.canvas),
            contentAlignment=Alignment.Center){
            val density=LocalDensity.current
            val factor=min(maxWidth.value/source.size.width,maxHeight.value/source.size.height)
            val units=with(density){factor.dp.toPx()}
            Box(Modifier.size((source.size.width*factor).dp,(source.size.height*factor).dp)
                .graphicsLayer{scaleX=scale;scaleY=scale;translationX=pan.x;translationY=pan.y}
                .transformable(trans)){
                (if(store.originalVisible)store.original else store.preview)?.let{
                    Image(it.asImageBitmap(),if(store.originalVisible)"原图"else "内核处理预览",Modifier.fillMaxSize(),contentScale=ContentScale.FillBounds)
                }
                if(store.tool==Tool.MASK && !store.originalVisible)store.plan.regions.forEachIndexed{i,region->
                    val rect=if(i==selected)draft?:region.rect else region.rect
                    fun control(edge:String):Modifier=Modifier.pointerInput(i,edge,region.rect,scale){
                        var dx=0f;var dy=0f
                        detectDragGestures(onDragStart={selected=i;shape=region.kind;dx=0f;dy=0f},onDragCancel={draft=null},
                            onDragEnd={
                                draft?.let { last ->
                                    if(i in store.plan.regions.indices){
                                        val list=store.plan.regions.toMutableList();list[i]=region.copy(rect=last);store.draft(store.plan.copy(regions=list))
                                    }
                                };draft=null
                            }){change,delta->
                            change.consume();dx+=delta.x;dy+=delta.y
                            draft=moveRegion(region.rect,edge,source.size,(dx/units).roundToInt(),(dy/units).roundToInt())
                        }
                    }
                    Box(control("move").offset((rect.left*factor).dp,(rect.top*factor).dp)
                        .size(((rect.right-rect.left)*factor).dp,((rect.bottom-rect.top)*factor).dp)
                        .border(2.dp,if(i==selected)palette.warm else Color.White)
                        .clickable{selected=i;shape=region.kind})
                    // Eight visible drag handles are paired with numeric controls below.
                    if(selected==i)listOf("nw","n","ne","w","e","sw","s","se").forEach{key->
                        val x=if(key.contains('w'))rect.left.toFloat() else if(key.contains('e'))rect.right.toFloat() else (rect.left+rect.right)/2f
                        val y=if(key.contains('n'))rect.top.toFloat() else if(key.contains('s'))rect.bottom.toFloat() else (rect.top+rect.bottom)/2f
                        Box(control(key).offset((x*factor-14).dp,(y*factor-14).dp).size(28.dp),contentAlignment=Alignment.Center){
                            Box(Modifier.size(9.dp).background(palette.warm,CircleShape))
                        }
                    }
                }
            }
        }
        Row(verticalAlignment=Alignment.CenterVertically){
            Text("按住看原图",Modifier.heightIn(min=44.dp).pointerInput(Unit){
                detectTapGestures(onPress={store.originalVisible=true;tryAwaitRelease();store.originalVisible=false})
            })
            TextButton(onClick={store.originalVisible=!store.originalVisible}){Text(if(store.originalVisible)"退出原图"else "切换原图")}
            Spacer(Modifier.weight(1f))
            TextButton(onClick={scale=1f;pan=Offset.Zero}){Text("适配")}
        }
        Tabs(allowed,store.tool,store.plan){store.originalVisible=false;store.tool=it}
        TextButton(onClick={collapsed=!collapsed}){Text(if(collapsed)"展开工具托盘"else "收起工具托盘")}
        if(!collapsed) {
            if(store.tool!=Tool.MASK)PlanPanel(store.tool,store.plan,store::draft,source.size,source.alpha,store.cap,false){store.export(true)}
            else SectionCard {
                Choices("遮挡方式",listOf("solid" to "不透明色块","mosaic" to "马赛克","blur" to "模糊"),shape){mode->
                    shape=mode
                    if(selected in store.plan.regions.indices){
                        val list=store.plan.regions.toMutableList();list[selected]=list[selected].copy(kind=mode);store.draft(store.plan.copy(regions=list))
                    }
                }
                if(shape!="solid")Text("马赛克和模糊仅能弱化视觉信息，不建议用于必须移除的敏感文字、证件号码及二维码。",color=palette.warm)
                Row {
                    Button(enabled=store.plan.regions.size<32&&!store.busy,onClick={
                        val s=source.size
                        val r=RectPx(s.width/4,s.height/3,maxOf(s.width/4+1,s.width*3/4),maxOf(s.height/3+1,s.height*2/3))
                        selected=store.plan.regions.size;store.draft(store.plan.copy(regions=store.plan.regions+Region(r,shape)))
                    }){Text("添加遮挡")}
                    TextButton(enabled=selected in store.plan.regions.indices&&!store.busy,onClick={
                        val removed=selected;selected=-1;store.draft(store.plan.copy(regions=store.plan.regions.filterIndexed{i,_->i!=removed}))
                    }){Text("删除选区")}
                }
                Text("${store.plan.regions.size} / 32 个选区")
                if(store.plan.regions.isNotEmpty())Choices("选区",store.plan.regions.indices.map{it.toString() to "选区 ${it+1}"},selected.toString()){selected=it.toInt();shape=store.plan.regions[selected].kind}
                if(selected in store.plan.regions.indices){
                    val i=selected;val region=store.plan.regions[i];val r=region.rect
                    fun update(new:RectPx){val list=store.plan.regions.toMutableList();list[i]=region.copy(rect=new);store.draft(store.plan.copy(regions=list))}
                    Text("精确调整位置与尺寸")
                    NumberField("左侧",r.left,0..(source.size.width-(r.right-r.left))){x->update(r.copy(left=x,right=x+r.right-r.left))}
                    NumberField("顶部",r.top,0..(source.size.height-(r.bottom-r.top))){y->update(r.copy(top=y,bottom=y+r.bottom-r.top))}
                    NumberField("宽度",r.right-r.left,1..(source.size.width-r.left)){w->update(r.copy(right=r.left+w))}
                    NumberField("高度",r.bottom-r.top,1..(source.size.height-r.top)){h->update(r.copy(bottom=r.top+h))}
                }
            }
        }
        if(store.comparison.isNotEmpty()&&store.prepared==store.plan){
            Text(store.result?.let{"经真实编码及校验：${bytesLabel(it.bytes.size)} · ${it.size.label}"} ?: "")
            Row(horizontalArrangement=Arrangement.spacedBy(4.dp)){
                store.comparison.forEachIndexed{i,img->Column(Modifier.weight(1f)){Image(img.asImageBitmap(),null,Modifier.fillMaxWidth());Text(if(i==0)"处理前" else "编码结果")}}
            }
            Button(onClick={store.go(Screen.RESULT)}){Text("使用这份结果")}
        }
    }
}
private fun moveRegion(r:RectPx,edge:String,s:Size,dx:Int,dy:Int):RectPx {
    if(edge=="move"){
        val x=(r.left+dx).coerceIn(0,s.width-(r.right-r.left))
        val y=(r.top+dy).coerceIn(0,s.height-(r.bottom-r.top))
        return RectPx(x,y,x+r.right-r.left,y+r.bottom-r.top)
    }
    return RectPx(if('w' in edge)(r.left+dx).coerceIn(0,r.right-1)else r.left,
        if('n' in edge)(r.top+dy).coerceIn(0,r.bottom-1)else r.top,
        if('e' in edge)(r.right+dx).coerceIn(r.left+1,s.width)else r.right,
        if('s' in edge)(r.bottom+dy).coerceIn(r.top+1,s.height)else r.bottom)
}
