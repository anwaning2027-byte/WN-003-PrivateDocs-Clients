package online.anwaning.privatedocs

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import kotlin.math.roundToInt

internal enum class MaskHandle(val horizontal: Int, val vertical: Int) {
    TOP_LEFT(-1, -1), TOP(0, -1), TOP_RIGHT(1, -1),
    LEFT(-1, 0), RIGHT(1, 0), BOTTOM_LEFT(-1, 1), BOTTOM(0, 1), BOTTOM_RIGHT(1, 1);

    fun anchor(bounds: Rect): Offset = Offset(
        bounds.center.x + horizontal * bounds.width / 2,
        bounds.center.y + vertical * bounds.height / 2
    )
}

internal data class MaskHit(val index: Int, val handle: MaskHandle? = null)

internal data class CanvasPose(val zoom: Float = 1f, val pan: Offset = Offset.Zero) {
    fun pinch(centre: Offset, anchor: Offset, translation: Offset, zoomChange: Float): CanvasPose {
        val nextZoom = (zoom * zoomChange).coerceIn(1f, 5f)
        if (nextZoom == 1f) return CanvasPose()
        val nextPan = anchor + translation - centre - (anchor - centre - pan) * (nextZoom / zoom)
        return CanvasPose(nextZoom, nextPan)
    }
}

internal class MaskViewport(
    val image: Size,
    width: Float,
    height: Float,
    pose: CanvasPose = CanvasPose()
) {
    val centre = Offset(width / 2, height / 2)
    val scale = minOf(width / image.width, height / image.height) * pose.zoom
    val origin = centre + pose.pan - Offset(image.width * scale / 2, image.height * scale / 2)

    fun toCanvas(x: Float, y: Float) = origin + Offset(x * scale, y * scale)

    fun bounds(rect: RectPx): Rect =
        Rect(toCanvas(rect.left.toFloat(), rect.top.toFloat()), toCanvas(rect.right.toFloat(), rect.bottom.toFloat()))

    fun hit(regions: List<Region>, selected: Int, position: Offset, radius: Float): MaskHit? {
        val active = regions.getOrNull(selected)?.let { bounds(it.rect) }
        if (active != null) {
            // Reserve the centre of even a small box for movement. Else prefer the nearest handle.
            val body = Rect(
                active.left + active.width / 4, active.top + active.height / 4,
                active.right - active.width / 4, active.bottom - active.height / 4
            )
            if (body.contains(position)) return MaskHit(selected)
            val nearest = MaskHandle.entries.minBy { (it.anchor(active) - position).getDistanceSquared() }
            if ((nearest.anchor(active) - position).getDistanceSquared() <= radius * radius) {
                return MaskHit(selected, nearest)
            }
            if (active.contains(position)) return MaskHit(selected)
        }
        val index = regions.indexOfLast { bounds(it.rect).contains(position) }
        return index.takeIf { it >= 0 }?.let { MaskHit(it) }
    }

    fun drag(rect: RectPx, handle: MaskHandle?, displacement: Offset): RectPx {
        val dx = (displacement.x / scale).roundToInt()
        val dy = (displacement.y / scale).roundToInt()
        if (handle == null) {
            val left = (rect.left + dx).coerceIn(0, image.width - (rect.right - rect.left))
            val top = (rect.top + dy).coerceIn(0, image.height - (rect.bottom - rect.top))
            return RectPx(left, top, left + rect.right - rect.left, top + rect.bottom - rect.top)
        }
        return RectPx(
            if (handle.horizontal < 0) (rect.left + dx).coerceIn(0, rect.right - 1) else rect.left,
            if (handle.vertical < 0) (rect.top + dy).coerceIn(0, rect.bottom - 1) else rect.top,
            if (handle.horizontal > 0) (rect.right + dx).coerceIn(rect.left + 1, image.width) else rect.right,
            if (handle.vertical > 0) (rect.bottom + dy).coerceIn(rect.top + 1, image.height) else rect.bottom
        )
    }
}

internal enum class CanvasGesture {
    WAITING, MASK, PAN, PINCH;

    fun advance(fingers: Int, pastSlop: Boolean, hitsMask: Boolean, canPan: Boolean): CanvasGesture =
        when {
            fingers >= 2 -> PINCH
            this != WAITING || !pastSlop -> this
            hitsMask -> MASK
            canPan -> PAN
            else -> WAITING
        }
}

internal fun Plan.withMaskBounds(index: Int, bounds: RectPx, image: Size): Plan? {
    val region = regions.getOrNull(index) ?: return null
    if (region.rect == bounds ||
        bounds.left !in 0 until bounds.right || bounds.right > image.width ||
        bounds.top !in 0 until bounds.bottom || bounds.bottom > image.height) return null
    return copy(regions = regions.mapIndexed { at, item -> if (at == index) item.copy(rect = bounds) else item })
}
