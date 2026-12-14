package online.anwaning.privatedocs

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.MediaStore

internal object AlbumPicker {
    fun legacyIntent(context: Context, allowMultiple: Boolean): Intent? {
        val request = Intent(Intent.ACTION_PICK).apply {
            setDataAndType(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, "image/*")
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, allowMultiple)
        }
        val mimeOnly = Intent(request).setType("image/*")
        val candidates = listOf(request, mimeOnly).flatMap { intent ->
            context.packageManager.queryIntentActivities(
                intent, PackageManager.MATCH_SYSTEM_ONLY or PackageManager.MATCH_DEFAULT_ONLY
            ).map { intent to it.activityInfo }
        }
        // Prefer the known Gallery package when the compatibility layer exposes it.
        val (intent, handler) = candidates.firstOrNull { it.second.packageName == "com.android.gallery3d" }
            ?: candidates.firstOrNull()
            ?: return null
        return intent.setComponent(ComponentName(handler.packageName, handler.name))
    }

    fun selected(result: Intent?): List<Uri> {
        if (result == null) return emptyList()
        val items = result.clipData
        return buildList {
            if (items != null) {
                for (index in 0 until items.itemCount) items.getItemAt(index).uri?.let(::add)
            }
            result.data?.let(::add)
        }.distinct()
    }
}
