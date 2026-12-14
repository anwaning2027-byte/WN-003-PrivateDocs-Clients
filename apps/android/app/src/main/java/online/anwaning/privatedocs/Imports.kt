package online.anwaning.privatedocs

import android.content.ContentResolver
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.media.ExifInterface
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.io.IOException
import java.util.UUID

internal data class Pending(val name: String, val file: File, val original: Size, val format: SourceFormat)

internal object Imports {
    private fun folder(context: Context) = File(context.cacheDir, "privatedocs-session").apply { mkdirs() }

    fun clean(context: Context) {
        folder(context).listFiles()?.filter(File::isFile)?.forEach(File::delete)
        File(context.cacheDir, "privatedocs-share").listFiles()?.filter(File::isFile)?.forEach(File::delete)
    }

    fun snapshot(context: Context, uri: Uri, caps: Caps): Pending {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) throw ImportFailure(ImportStage.ACCESS)
        val resolver = context.contentResolver
        val file = File(folder(context), UUID.randomUUID().toString())
        try {
            val descriptor = try {
                resolver.openAssetFileDescriptor(uri, "r")
            } catch (_: SecurityException) {
                throw ImportFailure(ImportStage.ACCESS)
            } catch (_: IOException) {
                throw ImportFailure(ImportStage.READ)
            } catch (_: IllegalArgumentException) {
                throw ImportFailure(ImportStage.ACCESS)
            } ?: throw ImportFailure(ImportStage.READ)
            val copied = try {
                descriptor.use { asset ->
                    val expected = asset.declaredLength
                    asset.createInputStream().use { input ->
                        val output = try { file.outputStream() } catch (_: IOException) {
                            throw ImportFailure(ImportStage.CACHE)
                        }
                        output.use { copyImageBytes(input, it, expected, caps.input) }
                    }
                }
            } catch (_: SecurityException) {
                throw ImportFailure(ImportStage.ACCESS)
            } catch (_: IOException) {
                throw ImportFailure(ImportStage.READ)
            }
            if (file.length() != copied) throw ImportFailure(ImportStage.CACHE)
            // Display name is optional. A provider need only grant access to the chosen bytes.
            val name = try {
                resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                    if (it.moveToFirst()) it.getString(0) else null
                }
            } catch (_: RuntimeException) { null }
            return inspect(file, name?.takeIf(String::isNotBlank) ?: "所选图片")
        } catch (error: Exception) {
            file.delete()
            throw error
        }
    }

    fun sample(context: Context, key: String, caps: Caps): Pending {
        if (key !in setOf("document", "employment", "rental", "chat")) throw ImportFailure(ImportStage.FORMAT)
        val file = File(folder(context), UUID.randomUUID().toString())
        try {
            context.assets.open("samples/$key.png").use { input ->
                file.outputStream().use { copyImageBytes(input, it, -1, caps.input) }
            }
            return inspect(file, "虚构资料示例")
        } catch (error: Exception) {
            file.delete()
            throw error
        }
    }

    private fun inspect(file: File, name: String): Pending {
        val format = try {
            file.inputStream().use { input ->
                val prefix = ByteArray(256)
                var used = 0
                while (used < prefix.size) {
                    val count = input.read(prefix, used, prefix.size - used)
                    if (count <= 0) break
                    used += count
                }
                sourceFormat(prefix.copyOf(used))
            }
        } catch (_: IOException) {
            throw ImportFailure(ImportStage.CACHE)
        }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        try {
            file.inputStream().use { BitmapFactory.decodeStream(it, null, bounds) }
        } catch (_: IOException) {
            throw ImportFailure(ImportStage.CACHE)
        }
        val dimensions = if (format == SourceFormat.HEIF || bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            decodedBounds(file)
        } else {
            val orientation = try {
                ExifInterface(file.path).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_UNDEFINED)
            } catch (_: IOException) {
                ExifInterface.ORIENTATION_UNDEFINED
            } catch (_: RuntimeException) {
                ExifInterface.ORIENTATION_UNDEFINED
            }
            // Only the displayed source dimensions are estimated here. Rust rotates encoded input.
            orientedBounds(bounds.outWidth, bounds.outHeight, orientation)
        }
        return Pending(name, file, dimensions, format)
    }

    private class BoundsRead(val size: Size) : RuntimeException()

    private fun decodedBounds(file: File): Size {
        try {
            ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { _, info, _ ->
                if (info.isAnimated) throw ImportFailure(ImportStage.FORMAT)
                // Exit the header callback before allocating the bitmap.
                throw BoundsRead(Size(info.size.width, info.size.height))
            }.recycle()
        } catch (header: BoundsRead) {
            if (header.size.width > 0 && header.size.height > 0) return header.size
        } catch (error: ImageDecoder.DecodeException) {
            throw ImportFailure(ImportStage.HEADER, error.error)
        } catch (_: IOException) {
            throw ImportFailure(ImportStage.HEADER)
        } catch (_: IllegalArgumentException) {
            throw ImportFailure(ImportStage.HEADER)
        }
        throw ImportFailure(ImportStage.HEADER)
    }

    fun ingest(pending: Pending, allowed: Size?, caps: Caps, forMulti: Boolean): Triple<Source, Long, Bitmap> {
        if (!caps.fits(allowed ?: pending.original)) throw ImportFailure(ImportStage.LIMIT)
        val adapted = pending.format == SourceFormat.HEIF || allowed != null
        var session = 0L
        var snapshot = pending.file
        try {
            val alpha = if (adapted) {
                val pixels = decodePixels(pending.file, allowed, caps)
                // Bitmap.getPixels yields straight sRGB ARGB. Repacking gives tight RGBA, already oriented.
                session = coreImport { Kernel.open(pixels.data, pixels.size) }
                if (forMulti) snapshot = normalizedSnapshot(pending.file, session, caps)
                pixels.alpha
            } else {
                val length = pending.file.length()
                if (length <= 0) throw ImportFailure(ImportStage.LENGTH)
                if (length > caps.input) throw ImportFailure(ImportStage.LIMIT)
                val bytes = try { pending.file.readBytes() } catch (_: IOException) {
                    throw ImportFailure(ImportStage.CACHE)
                }
                if (bytes.size.toLong() != length || pending.file.length() != length)
                    throw ImportFailure(ImportStage.LENGTH)
                if (bytes.size > caps.input) throw ImportFailure(ImportStage.LIMIT)
                session = coreImport { Kernel.open(bytes) }
                // Keep lossless alpha-capable sources safe by default, including alpha lost in a thumbnail.
                pending.format.mayHaveAlpha
            }
            val dimensions = coreImport { Kernel.info(session) }
            val original = if (adapted) pending.original else dimensions
            return Triple(Source(pending.name, snapshot, original, dimensions, alpha), session,
                coreImport { Kernel.original(session) })
        } catch (error: Exception) {
            if (session != 0L) Kernel.release(session)
            if (snapshot != pending.file) snapshot.delete()
            pending.file.delete()
            throw error
        }
    }

    private data class Pixels(val data: ByteArray, val size: Size, val alpha: Boolean)

    private fun decodePixels(file: File, allowed: Size?, caps: Caps): Pixels {
        val image = try {
            ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, info, _ ->
                if (info.isAnimated) throw ImportFailure(ImportStage.FORMAT)
                val requested = allowed ?: Size(info.size.width, info.size.height)
                if (!caps.fits(requested) || requested.area * 4 > caps.raw) throw ImportFailure(ImportStage.LIMIT)
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
                decoder.setOnPartialImageListener { false }
                if (allowed != null) decoder.setTargetSize(allowed.width, allowed.height)
            }
        } catch (error: ImageDecoder.DecodeException) {
            throw ImportFailure(ImportStage.DECODE, error.error)
        } catch (_: IOException) {
            throw ImportFailure(ImportStage.DECODE)
        } catch (_: IllegalArgumentException) {
            throw ImportFailure(ImportStage.DECODE)
        }
        try {
            val size = Size(image.width, image.height)
            if (image.colorSpace?.isSrgb != true) throw ImportFailure(ImportStage.COLOR)
            if (!caps.fits(size) || size.area * 4 > caps.raw) throw ImportFailure(ImportStage.LIMIT)
            val row = IntArray(image.width)
            val data = ByteArray((size.area * 4).toInt())
            var alpha = false
            var i = 0
            for (y in 0 until image.height) {
                image.getPixels(row, 0, row.size, 0, y, image.width, 1)
                for (pixel in row) {
                    if ((pixel ushr 24) != 255) alpha = true
                    data[i++] = (pixel ushr 16).toByte()
                    data[i++] = (pixel ushr 8).toByte()
                    data[i++] = pixel.toByte()
                    data[i++] = (pixel ushr 24).toByte()
                }
            }
            return Pixels(data, size, alpha)
        } finally { image.recycle() }
    }

    private fun normalizedSnapshot(file: File, session: Long, caps: Caps): File {
        val png = coreImport {
            val data = Plan(encoding=Encoding("png")).json().toString().encodeToByteArray()
            val job = Kernel.checked(Kernel.call(18, session, a=1, data=data))[1]
            try {
                Kernel.checked(Kernel.call(10, job))
                Kernel.read(job).bytes
            } finally { Kernel.release(job) }
        }
        if (png.size > caps.input) throw ImportFailure(ImportStage.LIMIT)
        val snapshot = File(file.parentFile, UUID.randomUUID().toString()+".png")
        try {
            snapshot.writeBytes(png)
            if (snapshot.length() != png.size.toLong()) throw ImportFailure(ImportStage.CACHE)
            return snapshot
        } catch (_: IOException) {
            snapshot.delete()
            throw ImportFailure(ImportStage.CACHE)
        } catch (error: ImportFailure) {
            snapshot.delete()
            throw error
        }
    }

    private inline fun <T> coreImport(run: () -> T): T = try {
        run()
    } catch (error: CoreError) {
        val stage = when (error.code) {
            16, 17 -> ImportStage.FORMAT
            19 -> ImportStage.ORIENTATION
            20, 21 -> ImportStage.COLOR
            22, 35, 36 -> ImportStage.LIMIT
            else -> ImportStage.CORE
        }
        throw ImportFailure(stage, error.code)
    } catch (_: LinkageError) {
        throw ImportFailure(ImportStage.BRIDGE)
    }
}
