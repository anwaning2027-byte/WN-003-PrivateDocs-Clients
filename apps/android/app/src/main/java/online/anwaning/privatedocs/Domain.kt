package online.anwaning.privatedocs

import android.graphics.Bitmap
import java.io.File
import java.time.LocalDate
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.min
import kotlin.math.sqrt

data class Size(val width:Int,val height:Int) {
    val area get()=width.toLong()*height
    val label get()="$width × $height"
}
data class RectPx(val left:Int,val top:Int,val right:Int,val bottom:Int)
data class Region(val rect:RectPx,val kind:String="solid",val color:List<Int> = listOf(38,55,71)) {
    fun json()=JSONObject().put("rect",JSONObject().put("left",rect.left).put("top",rect.top)
        .put("right",rect.right).put("bottom",rect.bottom)).put("effect",JSONObject().put("kind",kind).apply {
        when(kind){"solid"->put("color",JSONArray(color));"mosaic"->put("block_px",18);else->put("radius_px",18)}
    })
}
data class Mark(val text:String="仅限业务核验",val date:String?=null,val size:Int=30,
                val color:List<Int> = listOf(56,86,112),val alpha:Int=102,val placement:String="tile",
                val style:String="regular",val angle:Int=-30,val gap:Int=42) {
    fun json()=JSONObject().put("text",text).put("date",date ?: JSONObject.NULL).put("size_px",size)
        .put("color",JSONArray(color)).put("opacity",alpha).put("placement",placement)
        .put("style",style).put("angle_degrees",angle).apply { if(placement=="tile")put("gap_px",gap) }
}
data class Target(val kb:Int=200,val resize:Boolean=false)
data class Encoding(val format:String="jpeg",val quality:Int=85,val matte:List<Int> = listOf(255,255,255),val effort:String="balanced") {
    fun json()=JSONObject().put("format",format).apply {
        if(format=="jpeg"){put("quality",quality);put("matte",JSONArray(matte))}
        if(format=="png")put("effort",effort)
    }
}
data class Plan(val regions:List<Region> = emptyList(),val mark:Mark?=null,val target:Target?=null,
                val output:Size?=null,val encoding:Encoding=Encoding()) {
    fun json()=JSONObject().put("version",2).put("regions",JSONArray(regions.map{it.json()}))
        .put("watermark",mark?.json() ?: JSONObject.NULL).put("encoding",encoding.json())
        .put("output_size",output?.let{ JSONObject().put("width",it.width).put("height",it.height) } ?: JSONObject.NULL)
        .put("target",target?.let{ JSONObject().put("max_kb",it.kb).put("allow_resize",it.resize) } ?: JSONObject.NULL)
}
data class Paper(val paper:String="a4",val orientation:String="portrait",val margin:Int=24) {
    val ratio get():Float {val p=if(paper=="a4") 595.28f/841.89f else 612f/792;return if(orientation=="portrait")p else 1/p}
    fun json()=JSONObject().put("paper",paper).put("orientation",orientation).put("margin_points",margin)
}
data class Source(val name:String,val file:File,val original:Size,val size:Size,val alpha:Boolean,val key:String=file.name)
data class Page(val source:Source,val plan:Plan=Plan(encoding=Encoding("png")),val thumbnail:Bitmap?=null)
data class BatchLine(val source:Source,val outcome:Int=0,val error:Int=0,val saved:File?=null)
data class Caps(val edge:Int,val pixels:Long,val input:Int,val raw:Int,val items:Int,val pdf:Int) {
    fun fits(s:Size)=s.width>0&&s.height>0&&maxOf(s.width,s.height)<=edge&&s.area<=pixels
    fun legal(s:Size,factor:Double=1.0):Size {
        val ratio=minOf(1.0,edge.toDouble()/maxOf(s.width,s.height),sqrt(pixels.toDouble()/s.area))*factor
        return Size(maxOf(1,(s.width*ratio).toInt()),maxOf(1,(s.height*ratio).toInt()))
    }
}
enum class Screen { HOME,EDITOR,RESULT,PDF,BATCH,QUEUE,PRIVACY,ABOUT }
enum class Pick { SINGLE,PDF,BATCH }
enum class Tool(val label:String) { MASK("遮挡"),WATER("水印"),COMPRESS("压缩"),FORMAT("格式"),HIDDEN("隐藏信息") }
data class Progress(val code:Int=0,val state:Int=0,val phase:Int=0,val done:Int=0,val total:Int=0,val failure:Int=0)
data class Product(val format:Int,val size:Size,val pages:Int,val bytes:ByteArray) {
    val extension get()=when(format){1->"png";2->"jpg";3->"webp";5->"pdf";else->"rgba"}
    val mime get()=when(format){1->"image/png";2->"image/jpeg";3->"image/webp";5->"application/pdf";else->"application/octet-stream"}
}
fun dateNow()=LocalDate.now().toString()
fun bytesLabel(n:Int)=if(n>=1_000_000)"%.2f MB".format(java.util.Locale.ROOT,n/1_000_000.0) else "%.1f KB".format(java.util.Locale.ROOT,n/1000.0)
fun errorText(code:Int)=when(code) {
    3->"有任务正在运行，请稍后重试。"
    16,17->"不支持此图片格式，请重新选择静态图片。"
    18,19->"图片损坏或方向无法读取，请重新选择。"
    20,21->"不支持此色彩配置，未生成副本。"
    22,35,36->"超过输入、内存或输出上限。未生成合格副本。"
    26->"水印包含缺字，请修改文字后重试。"
    27->"水印无法完整放入画面，请缩短文字或调小字号。"
    28->"任务已取消。"
    29,30->"生成或校验失败，未交付文件。"
    31,32->"无法达到目标大小。请修改目标或明确允许等比缩小。"
    33->"暂时无法读取图片，请等待系统下载或重新选择。"
    34->"保存失败。请检查目录权限及可用空间。"
    else->"处理未完成。请核对参数后重试。"
}
class CoreError(val code:Int):Exception(errorText(code))
