package online.anwaning.privatedocs

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.lifecycle.ViewModelProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class AndroidMaskGestureTest {
    @get:Rule val compose = createAndroidComposeRule<MainActivity>()

    private fun openMask(): Store {
        lateinit var store: Store
        compose.activityRule.scenario.onActivity { store = ViewModelProvider(it)[Store::class.java] }
        compose.waitUntil(10_000) { store.cap != null && !store.busy }
        compose.onNodeWithText("试试示例图片").performScrollTo().performClick()
        compose.waitUntil(10_000) { store.screen == Screen.EDITOR && !store.busy && store.preview != null }
        compose.onNodeWithText("添加遮挡").performScrollTo().performClick()
        compose.waitUntil(10_000) { !store.busy && store.plan.regions.size == 1 && store.preview != null }
        return store
    }

    @Test fun draggingMaskCommitsPreviewAndBothHistoryDirections() {
        val store = openMask()
        val start = store.plan.regions.single().rect
        val image = checkNotNull(store.source).size
        compose.onNodeWithContentDescription("内核处理预览").performScrollTo().performTouchInput {
            val view = MaskViewport(image, width.toFloat(), height.toFloat())
            val centre = view.bounds(start).center
            swipe(centre, centre + Offset(width * 0.12f, 0f), durationMillis = 400)
        }
        compose.waitUntil(10_000) { !store.busy && store.plan.regions.single().rect != start && store.preview != null }
        val moved = store.plan.regions.single().rect
        assertTrue(moved.left > start.left)
        assertEquals(start.top, moved.top)
        assertEquals(start.right - start.left, moved.right - moved.left)
        compose.onNodeWithContentDescription("撤销").performClick()
        compose.waitUntil(10_000) { !store.busy && store.plan.regions.single().rect == start && store.preview != null }
        compose.onNodeWithContentDescription("重做").performClick()
        compose.waitUntil(10_000) { !store.busy && store.plan.regions.single().rect == moved && store.preview != null }
    }

    @Test fun draggingAnEdgeResizesAndLaterPinchNeverCommitsAMask() {
        val store = openMask()
        val start = store.plan.regions.single().rect
        val image = checkNotNull(store.source).size
        val node = compose.onNodeWithContentDescription("内核处理预览").performScrollTo()
        node.performTouchInput {
            val view = MaskViewport(image, width.toFloat(), height.toFloat())
            val handle = MaskHandle.RIGHT.anchor(view.bounds(start))
            swipe(handle, handle + Offset(width * 0.13f, 0f), durationMillis = 400)
        }
        compose.waitUntil(10_000) { !store.busy && store.plan.regions.single().rect.right > start.right }
        val resized = store.plan
        assertEquals(start.left, resized.regions.single().rect.left)
        node.performTouchInput {
            val view = MaskViewport(image, width.toFloat(), height.toFloat())
            val centre = view.bounds(resized.regions.single().rect).center
            down(0, centre)
            updatePointerTo(0, centre + Offset(width * 0.07f, 0f))
            move()
            down(1, centre - Offset(width * 0.12f, 0f))
            updatePointerTo(0, centre + Offset(width * 0.18f, 0f))
            updatePointerTo(1, centre - Offset(width * 0.21f, 0f))
            move()
            up(1)
            updatePointerTo(0, centre + Offset(width * 0.20f, 0f))
            move()
            up(0)
        }
        compose.waitForIdle()
        assertEquals(resized, store.plan)
    }
}
