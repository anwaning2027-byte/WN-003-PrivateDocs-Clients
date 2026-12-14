package online.anwaning.privatedocs

import java.io.InputStream
import java.io.OutputStream
import kotlin.math.min

internal enum class SourceFormat {
    JPEG, PNG, WEBP, HEIF;

    val mayHaveAlpha get() = this == PNG || this == WEBP
}

internal enum class ImportStage(val id: String, val detail: String) {
    ACCESS("I01", "无法取得系统授予的图片读取权限，请重新选择。"),
    READ("I02", "读取图片中断，请确认文件已下载后重试。"),
    LENGTH("I03", "读取的图片字节不完整，请重新选择。"),
    LIMIT("I04", "图片超出输入或解码资源上限，请选择较小的副本。"),
    FORMAT("I05", "不支持此图片格式，请选择静态 JPEG、PNG、WebP 或设备支持的 HEIC。"),
    HEADER("I06", "无法读取图片头，请确认图片能在系统图库打开。"),
    DECODE("I07", "系统解码器无法打开此图片，可尝试在系统图库另存副本。"),
    ORIENTATION("I08", "图片方向标记无法校验，可尝试在系统图库另存副本。"),
    COLOR("I09", "不能安全转换图片的色彩配置。"),
    CORE("I10", "Rust 内核无法导入此图片。"),
    CACHE("I11", "无法建立应用临时副本，请检查可用空间。"),
    BRIDGE("I12", "无法调用 Rust 内核，请确认安装包完整。")
}

internal class ImportFailure(val stage: ImportStage, val code: Int? = null) :
    Exception(stage.detail + "（" + stage.id + (code?.let { "/"+it } ?: "") + "）")

internal fun sourceFormat(bytes: ByteArray): SourceFormat {
    fun tag(at: Int, text: String) =
        at + text.length <= bytes.size && text.indices.all { bytes[at + it] == text[it].code.toByte() }

    val png = byteArrayOf(137.toByte(), 80, 78, 71, 13, 10, 26, 10)
    if (bytes.size >= png.size && png.indices.all { bytes[it] == png[it] }) return SourceFormat.PNG
    if (bytes.size >= 2 && bytes[0] == 0xff.toByte() && bytes[1] == 0xd8.toByte()) return SourceFormat.JPEG
    if (tag(0, "RIFF") && tag(8, "WEBP")) return SourceFormat.WEBP
    if (tag(4, "ftyp") && bytes.size >= 16) {
        // The major brand and compatible brands are stored in the first box.
        val boxSize = (0..3).fold(0L) { size, i -> (size shl 8) or (bytes[i].toLong() and 255) }
        val end = min(boxSize, bytes.size.toLong()).toInt()
        val brands = listOf(8) + (16 until end - 3 step 4)
        val unsupported = listOf("avif", "avis", "hevc", "hevx", "msf1", "hevs")
        if (boxSize >= 16 && brands.none { offset -> unsupported.any { tag(offset, it) } } &&
            brands.any { offset -> listOf("heic", "heix", "mif1").any { tag(offset, it) } }) {
            return SourceFormat.HEIF
        }
    }
    throw ImportFailure(ImportStage.FORMAT)
}

internal fun orientedBounds(width: Int, height: Int, orientation: Int): Size =
    if (orientation in 5..8) Size(height, width) else Size(width, height)

internal fun copyImageBytes(source: InputStream, target: OutputStream, expected: Long, limit: Int): Long {
    if (expected == 0L) throw ImportFailure(ImportStage.LENGTH)
    if (expected > limit) throw ImportFailure(ImportStage.LIMIT)
    val buffer = ByteArray(32 * 1024)
    var size = 0L
    while (true) {
        val count = try {
            val read = source.read(buffer)
            if (read != 0) read else {
                val value = source.read()
                if (value < 0) -1 else {
                    buffer[0] = value.toByte()
                    1
                }
            }
        } catch (_: java.io.IOException) {
            throw ImportFailure(ImportStage.READ)
        }
        if (count < 0) break
        size += count
        if (size > limit) throw ImportFailure(ImportStage.LIMIT)
        if (expected >= 0 && size > expected) throw ImportFailure(ImportStage.LENGTH)
        try {
            target.write(buffer, 0, count)
        } catch (_: java.io.IOException) {
            throw ImportFailure(ImportStage.CACHE)
        }
    }
    if (size == 0L || expected >= 0 && size != expected) throw ImportFailure(ImportStage.LENGTH)
    return size
}
