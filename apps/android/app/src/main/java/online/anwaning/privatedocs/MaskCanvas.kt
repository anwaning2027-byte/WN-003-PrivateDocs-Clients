package online.anwaning.privatedocs

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculateCentroid
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size as DrawSize
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp

private data class MaskInput(val plan: Plan, val selected: Int, val enabled: Boolean)
private data class MaskDrag(val index: Int, val bounds: RectPx)

@Composable
internal fun MaskCanvas(
    image: ImageBitmap?,
    source: Source,
    plan: Plan,
    showMasks: Boolean,
    canEdit: Boolean,
    originalVisible: Boolean,
    selected: Int,
    pose: CanvasPose,
    warm: Color,
    select: (Int) -> Unit,
    changePose: (CanvasPose) -> Unit,
    commit: (Plan, Int, RectPx) -> Unit
) {
    val input by rememberUpdatedState(MaskInput(plan, selected, showMasks && canEdit))
    val currentPose by rememberUpdatedState(pose)
    val onSelect by rememberUpdatedState(select)
    val onPose by rememberUpdatedState(changePose)
    val onCommit by rememberUpdatedState(commit)
    var drag by remember(source.key) { mutableStateOf<MaskDrag?>(null) }

    Canvas(
        Modifier.fillMaxWidth().height(310.dp)
            .clip(RoundedCornerShape(16.dp)).background(Design.canvas)
            .semantics { contentDescription = if (originalVisible) "原图" else "内核处理预览" }
            .pointerInput(source.key) {
                awaitEachGesture {
                    val down = awaitFirstDown()
                    val startingInput = input
                    val startingPose = currentPose
                    var gesturePose = startingPose
                    val view = MaskViewport(source.size, size.width.toFloat(), size.height.toFloat(), startingPose)
                    if (view.scale <= 0f) return@awaitEachGesture
                    val hit = if (startingInput.enabled) {
                        view.hit(startingInput.plan.regions, startingInput.selected, down.position, 22.dp.toPx())
                    } else null
                    val startRect = hit?.let { startingInput.plan.regions[it.index].rect }
                    var gesture = CanvasGesture.WAITING
                    var pastSlop = false
                    try {
                        while (true) {
                            val event = awaitPointerEvent()
                            if (event.changes.any { it.isConsumed }) break
                            val primary = event.changes.firstOrNull { it.id == down.id }
                            val offset = primary?.position?.minus(down.position) ?: Offset.Zero
                            pastSlop = pastSlop || offset.getDistance() > viewConfiguration.touchSlop
                            val fingers = event.changes.count { it.pressed }
                            gesture = gesture.advance(fingers, pastSlop, hit != null, startingPose.zoom > 1f)

                            if (gesture == CanvasGesture.PINCH) {
                                drag = null
                                if (event.changes.count { it.pressed && it.previousPressed } >= 2) {
                                    gesturePose = gesturePose.pinch(
                                        view.centre, event.calculateCentroid(useCurrent = false),
                                        event.calculatePan(), event.calculateZoom()
                                    )
                                    onPose(gesturePose)
                                }
                                event.changes.forEach { it.consume() }
                                if (fingers == 0) break
                                continue
                            }

                            if (primary == null) break
                            when (gesture) {
                                CanvasGesture.MASK -> {
                                    if (!input.enabled || input.plan != startingInput.plan) break
                                    if (hit == null || startRect == null) break
                                    if (drag == null) onSelect(hit.index)
                                    val next = view.drag(startRect, hit.handle, offset)
                                    primary.consume()
                                    if (!primary.pressed) {
                                        onCommit(startingInput.plan, hit.index, next)
                                        break
                                    }
                                    drag = MaskDrag(hit.index, next)
                                }
                                CanvasGesture.PAN -> {
                                    onPose(startingPose.copy(pan = startingPose.pan + offset))
                                    primary.consume()
                                    if (!primary.pressed) break
                                }
                                CanvasGesture.WAITING -> {
                                    if (!primary.pressed) {
                                        if (!pastSlop && hit != null && input.enabled && input.plan == startingInput.plan) {
                                            onSelect(hit.index)
                                            primary.consume()
                                        }
                                        break
                                    }
                                    // A fit-scale swipe on blank space remains available to the outer scroll page.
                                    if (awaitPointerEvent(PointerEventPass.Final).changes.any { it.isConsumed }) break
                                }
                                CanvasGesture.PINCH -> Unit // handled above, including the last finger.
                            }
                        }
                    } finally {
                        drag = null
                    }
                }
            }
    ) {
        val view = MaskViewport(source.size, size.width, size.height, pose)
        if (view.scale <= 0f) return@Canvas
        image?.let { bitmap ->
            withTransform({
                translate(view.origin.x, view.origin.y)
                scale(
                    source.size.width * view.scale / bitmap.width,
                    source.size.height * view.scale / bitmap.height,
                    pivot = Offset.Zero
                )
            }) { drawImage(bitmap) }
        }
        if (showMasks) {
            plan.regions.forEachIndexed { index, region ->
                val activeDrag = drag?.takeIf { it.index == index }
                val bounds = view.bounds(activeDrag?.bounds ?: region.rect)
                val isSelected = selected == index
                drawRect(
                    if (isSelected) warm else Color.White, bounds.topLeft,
                    DrawSize(bounds.width, bounds.height), style = Stroke(2.dp.toPx())
                )
            }
            plan.regions.getOrNull(selected)?.let { region ->
                val activeDrag = drag?.takeIf { it.index == selected }
                val bounds = view.bounds(activeDrag?.bounds ?: region.rect)
                MaskHandle.entries.forEach { handle ->
                    drawCircle(warm, 4.5.dp.toPx(), handle.anchor(bounds))
                }
            }
        }
    }
}
