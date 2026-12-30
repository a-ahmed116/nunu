package dev.amrdarwish.nunu_native

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SampleGapTest {
    @Test
    fun lateWatcherGivesNoAlarm() {
        val gap = SampleGap(AnalysisNumbers.FRAMES_STOPPED_MS)
        gap.restart(0)
        assertFalse(gap.stopped(500, 0))
        assertFalse(gap.stopped(500 + 7000, 0))
    }

    @Test
    fun deadCameraGivesExactlyOneAlarm() {
        val gap = SampleGap(AnalysisNumbers.FRAMES_STOPPED_MS)
        gap.restart(0)
        var alarms = 0
        var sent = false
        var now = 0L
        while (now < 8000L) {
            now += 500L
            if (gap.stopped(now, 0) && !sent) {
                sent = true
                alarms += 1
            }
        }
        assertEquals(1, alarms)
        assertTrue(sent)
    }
}
