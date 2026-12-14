package online.anwaning.privatedocs

import androidx.compose.ui.graphics.Color
data class Scenario(val id:String,val name:String,val description:String,val format:String,val tool:String,val text:String?)
object Design {
    data class Palette(val background:Color, val surface:Color, val accent:Color, val text:Color, val muted:Color, val warm:Color, val selected:Color, val border:Color, val positive:Color, val negative:Color)
    val light = Palette(Color(0xFFF4F6F8), Color(0xFFFFFFFF), Color(0xFF385670), Color(0xFF263747), Color(0xFF536678), Color(0xFF94612E), Color(0xFFDDE7EF), Color(0xFFE1E7ED), Color(0xFF3E7954), Color(0xFFAC4747))
    val dark = Palette(Color(0xFF151C24), Color(0xFF222D38), Color(0xFF416481), Color(0xFFEFF3F7), Color(0xFFB8C6D3), Color(0xFFE4BE89), Color(0xFF35434F), Color(0xFF35434F), Color(0xFF8DC6A3), Color(0xFFF2ABAB))
    val canvas = Color(0xFF30353C)
    val scenarios = listOf(
        Scenario("id", "证件提交", "用途水印 · JPG", "jpeg", "watermark", "仅限证件提交"),
        Scenario("job", "求职入职", "用途水印 · 体积选项", "jpeg", "watermark", "仅限入职办理"),
        Scenario("rental", "租房材料", "租房水印 · JPG", "jpeg", "watermark", "仅限租房使用"),
        Scenario("shot", "截图分享", "优先遮挡 · PNG", "png", "mask", null),
    )
}
