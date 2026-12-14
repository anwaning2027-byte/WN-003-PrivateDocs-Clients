package online.anwaning.privatedocs

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class ImageInputTest {
    private fun fixture(name: String): ByteArray =
        checkNotNull(javaClass.getResourceAsStream("/import/$name")).use { it.readBytes() }

    @Test fun detectsActualPngWithoutExif() =
        assertEquals(SourceFormat.PNG, sourceFormat(fixture("plain.png")))

    @Test fun detectsActualJpegWithOrWithoutExif() {
        for (name in listOf("plain.jpg", "undefined-orientation.jpg", "orientation-six.jpg")) {
            assertEquals(SourceFormat.JPEG, sourceFormat(fixture(name)))
        }
    }

    @Test fun detectsActualHeicButRejectsAvifBrand() {
        val input = fixture("plain.heic")
        assertEquals(SourceFormat.HEIF, sourceFormat(input.take(256).toByteArray()))
        val avifBox = byteArrayOf(0, 0, 0, 24) + "ftypmif1".toByteArray() +
            byteArrayOf(0, 0, 0, 0) + "mif1avif".toByteArray()
        assertEquals(ImportStage.FORMAT,
            assertThrows(ImportFailure::class.java) { sourceFormat(avifBox) }.stage)
    }

    @Test fun undefinedOrientationDoesNotSwapDimensions() {
        assertEquals(Size(40, 24), orientedBounds(40, 24, 0))
        assertEquals(Size(40, 24), orientedBounds(40, 24, 1))
        assertEquals(Size(24, 40), orientedBounds(40, 24, 6))
    }

    @Test fun streamCopiesBytesWithoutADeclaredLength() {
        val input = fixture("plain.jpg")
        val output = ByteArrayOutputStream()
        assertEquals(input.size.toLong(), copyImageBytes(ByteArrayInputStream(input), output, -1, input.size))
        assertArrayEquals(input, output.toByteArray())
    }

    @Test fun distinguishesLengthLimitsAndReadFailure() {
        val input = fixture("plain.png")
        fun failure(expected: Long, cap: Int) =
            assertThrows(ImportFailure::class.java) {
                copyImageBytes(ByteArrayInputStream(input), ByteArrayOutputStream(), expected, cap)
            }.stage
        assertEquals(ImportStage.LENGTH, failure(input.size + 1L, input.size + 1))
        assertEquals(ImportStage.LENGTH, failure(input.size - 1L, input.size))
        assertEquals(ImportStage.LIMIT, failure(-1, input.size - 1))
        val broken = object : InputStream() {
            override fun read(): Int = throw IOException("content://provider/private/path")
        }
        val error = assertThrows(ImportFailure::class.java) {
            copyImageBytes(broken, ByteArrayOutputStream(), -1, input.size)
        }
        assertEquals(ImportStage.READ, error.stage)
        assertEquals(ImportFailure(ImportStage.READ).message, error.message)
    }
}
