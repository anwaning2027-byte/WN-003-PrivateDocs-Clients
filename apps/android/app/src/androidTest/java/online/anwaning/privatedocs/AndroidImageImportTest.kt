package online.anwaning.privatedocs

import android.graphics.Bitmap
import androidx.core.content.FileProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import java.util.UUID
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class AndroidImageImportTest {
    private val test = InstrumentationRegistry.getInstrumentation()
    private val app = test.targetContext

    private fun withSnapshot(name: String, check: (Pending, Caps) -> Unit) {
        val picks = File(app.cacheDir, "privatedocs-share").apply { mkdirs() }
        val selected = File(picks, UUID.randomUUID().toString())
        try {
            test.context.assets.open("import/$name").use { input ->
                selected.outputStream().use { input.copyTo(it) }
            }
            val picked = FileProvider.getUriForFile(app, "online.anwaning.privatedocs.share", selected)
            val caps = Kernel.caps()
            val pending = Imports.snapshot(app, picked, caps)
            try { check(pending, caps) } finally { pending.file.delete() }
        } finally { selected.delete() }
    }

    private fun withImage(name: String, check: (Source, Bitmap) -> Unit) {
        withSnapshot(name) { pending, caps ->
            val (source, session, preview) = Imports.ingest(pending, null, caps, false)
            try { check(source, preview) } finally {
                preview.recycle()
                Kernel.release(session)
            }
        }
    }

    @Test fun noExifPngAndJpegThroughContentUriAndRust() {
        for (name in listOf("plain.png", "plain.jpg", "undefined-orientation.jpg")) {
            withImage(name) { source, preview ->
                assertEquals(Size(40, 24), source.processed)
                assertEquals(40, preview.width)
            }
        }
    }

    @Test fun jpegOrientationAppliedExactlyOnce() {
        withImage("orientation-six.jpg") { source, preview ->
            assertEquals(Size(24, 40), source.processed)
            assertEquals(24, preview.width)
            assertEquals(40, preview.height)
            val topRight = preview.getPixel(preview.width - 5, 5)
            assertTrue(android.graphics.Color.red(topRight) > 175)
            assertTrue(android.graphics.Color.green(topRight) < 80)
        }
    }

    @Test fun heicUsesPlatformRgbaAndReusablePngForPdfOrBatch() {
        withSnapshot("plain.heic") { pending, caps ->
            val (source, session, preview) = Imports.ingest(pending, null, caps, true)
            try {
                assertEquals(Size(40, 24), source.processed)
                assertEquals(SourceFormat.PNG, sourceFormat(source.file.readBytes()))
                val reopened = Kernel.open(source.file.readBytes())
                try { assertEquals(source.processed, Kernel.info(reopened)) } finally { Kernel.release(reopened) }
            } finally {
                source.file.delete()
                preview.recycle()
                Kernel.release(session)
            }
        }
    }

    @Test fun malformedOrientationHasSanitizedRustStatus() {
        withSnapshot("invalid-orientation.jpg") { pending, caps ->
            val error = assertThrows(ImportFailure::class.java) { Imports.ingest(pending, null, caps, false) }
            assertEquals(ImportStage.ORIENTATION, error.stage)
            assertEquals(19, error.code)
            assertNotNull(error.message)
        }
    }
}
