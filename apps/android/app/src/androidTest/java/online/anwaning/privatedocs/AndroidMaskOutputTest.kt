package online.anwaning.privatedocs

import android.graphics.Color
import androidx.compose.ui.geometry.Offset
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class AndroidMaskOutputTest {
    @Test fun committedPlanMovesTheActualMaskInPreviewExportUndoAndRedo() {
        val size = Size(120, 80)
        val session = Kernel.open(ByteArray((size.area * 4).toInt()) { 255.toByte() }, size)
        val color = Color.rgb(38, 55, 71)
        try {
            val rect = RectPx(12, 16, 36, 36)
            val before = Plan(regions = listOf(Region(rect)), encoding = Encoding("png"))
            val view = MaskViewport(size, 120f, 80f)
            val moved = view.drag(rect, null, Offset(52f, 0f))
            val after = checkNotNull(before.withMaskBounds(0, moved, size))

            fun verify(maskMoved: Boolean) {
                for (mode in listOf(2, 1)) {
                    val job = Kernel.prepare(session, mode)
                    try {
                        Kernel.checked(Kernel.call(10, job))
                        val bitmap = checkNotNull(Kernel.bitmap(Kernel.read(job)))
                        try {
                            assertEquals(if (maskMoved) Color.WHITE else color, bitmap.getPixel(20, 24))
                            assertEquals(if (maskMoved) color else Color.WHITE, bitmap.getPixel(70, 24))
                        } finally { bitmap.recycle() }
                    } finally { Kernel.release(job) }
                }
            }

            Kernel.edit(session, before, reset = true)
            verify(false)
            Kernel.edit(session, after)
            verify(true)
            Kernel.checked(Kernel.call(5, session, a = 1))
            verify(false)
            Kernel.checked(Kernel.call(5, session, a = 2))
            verify(true)
        } finally { Kernel.release(session) }
    }
}
