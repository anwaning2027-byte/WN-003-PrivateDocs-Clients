package online.anwaning.privatedocs

import androidx.compose.ui.geometry.Offset
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class MaskGeometryTest {
    private val image = Size(300, 200)
    private val view = MaskViewport(image, 300f, 200f)
    private val rect = RectPx(60, 40, 180, 140)

    @Test fun hitUsesOffsetFromTheViewportAndGivesPriorityToSelectedHandles() {
        val a = Region(RectPx(0, 30, 100, 110))
        val other = Region(RectPx(93, 39, 155, 96))
        val fit = MaskViewport(image, 300f, 320f)
        assertEquals(MaskHit(0, MaskHandle.RIGHT), fit.hit(listOf(a, other), 0, Offset(103f, 139f), 22f))
        assertEquals(MaskHit(0), fit.hit(listOf(a, other), 0, Offset(50f, 130f), 22f))
        assertEquals(MaskHit(1), fit.hit(listOf(a, other), -1, Offset(103f, 139f), 22f))
        assertNull(fit.hit(listOf(a, other), -1, Offset(103f, 32f), 22f))
    }

    @Test fun smallMaskKeepsAMovableCentreAndEverySelectedAnchorRemainsHittable() {
        val region = Region(RectPx(100, 60, 120, 76))
        val active = view.bounds(region.rect)
        assertEquals(MaskHit(0), view.hit(listOf(region), 0, active.center, 22f))
        for (handle in MaskHandle.entries) {
            assertEquals(MaskHit(0, handle), view.hit(listOf(region), 0, handle.anchor(active), 22f))
        }
    }

    @Test fun pannedAndZoomedDragConvertsViewportPixelsToImagePixelsOnce() {
        val zoom = MaskViewport(Size(400, 200), 400f, 400f, CanvasPose(2f, Offset(-40f, 75f)))
        assertEquals(Offset(160f, 175f), zoom.toCanvas(200f, 50f))
        assertEquals(RectPx(110, 35, 210, 85), zoom.drag(RectPx(100, 40, 200, 90), null, Offset(20f, -10f)))
        assertEquals(RectPx(180, 0, 300, 100), view.drag(rect, null, Offset(500f, -500f)))
    }

    @Test fun eightHandlesMoveOnlyTheirOwnEdgesAndCannotInvertTheRectangle() {
        val delta = Offset(10f, 20f)
        val expected = mapOf(
            MaskHandle.TOP_LEFT to RectPx(70, 60, 180, 140),
            MaskHandle.TOP to RectPx(60, 60, 180, 140),
            MaskHandle.TOP_RIGHT to RectPx(60, 60, 190, 140),
            MaskHandle.LEFT to RectPx(70, 40, 180, 140),
            MaskHandle.RIGHT to RectPx(60, 40, 190, 140),
            MaskHandle.BOTTOM_LEFT to RectPx(70, 40, 180, 160),
            MaskHandle.BOTTOM to RectPx(60, 40, 180, 160),
            MaskHandle.BOTTOM_RIGHT to RectPx(60, 40, 190, 160)
        )
        expected.forEach { (handle, next) -> assertEquals(handle.name, next, view.drag(rect, handle, delta)) }
        assertEquals(RectPx(179, 139, 180, 140), view.drag(rect, MaskHandle.TOP_LEFT, Offset(400f, 400f)))
        assertEquals(RectPx(60, 40, 300, 200), view.drag(rect, MaskHandle.BOTTOM_RIGHT, Offset(400f, 400f)))
    }

    @Test fun pinchTakesOverMaskAndDoesNotResumeItAfterASecondFingerLifts() {
        val waiting = CanvasGesture.WAITING
        assertEquals(waiting, waiting.advance(1, false, true, true))
        assertEquals(waiting, waiting.advance(1, true, false, false))
        assertEquals(CanvasGesture.PAN, waiting.advance(1, true, false, true))
        val mask = waiting.advance(1, true, true, true)
        assertEquals(CanvasGesture.MASK, mask)
        val pinch = mask.advance(2, true, true, true)
        assertEquals(CanvasGesture.PINCH, pinch)
        assertEquals(CanvasGesture.PINCH, pinch.advance(1, true, true, true))
    }

    @Test fun pinchKeepsTheImagePointUnderTheFingersUntilFitResetsPan() {
        val pose = CanvasPose(2f, Offset(20f, -10f))
        val oldView = MaskViewport(image, 300f, 200f, pose)
        val anchor = oldView.toCanvas(130f, 80f)
        val translation = Offset(24f, -12f)
        val next = pose.pinch(oldView.centre, anchor, translation, 1.5f)
        val newView = MaskViewport(image, 300f, 200f, next)
        assertEquals(anchor + translation, newView.toCanvas(130f, 80f))
        assertEquals(CanvasPose(), next.pinch(oldView.centre, anchor, Offset.Zero, 0.01f))
    }

    @Test fun onlyAValidChangedRectangleUpdatesItsOwnRegionInThePlan() {
        val target = Region(rect, "blur")
        val other = Region(RectPx(0, 0, 12, 12))
        val plan = Plan(regions = listOf(other, target), target = Target(125), mark = Mark())
        val moved = RectPx(70, 50, 190, 150)
        assertEquals(plan.copy(regions = listOf(other, target.copy(rect = moved))), plan.withMaskBounds(1, moved, image))
        assertNull(plan.withMaskBounds(1, rect, image))
        assertNull(plan.withMaskBounds(1, RectPx(60, 40, 301, 140), image))
        assertNull(plan.withMaskBounds(1, RectPx(60, 140, 180, 140), image))
        assertNull(plan.withMaskBounds(3, moved, image))
    }
}
