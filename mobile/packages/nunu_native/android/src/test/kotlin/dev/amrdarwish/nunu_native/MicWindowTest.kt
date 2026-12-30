package dev.amrdarwish.nunu_native

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MicWindowTest {
    @Test
    fun cryWindowHopsAndSkipsAfterSlowScore() {
        val window = CryWindow()
        val seen = ArrayList<Float>()
        val first = FloatArray(AnalysisNumbers.CRY_WINDOW) { it.toFloat() }
        window.push(first, first.size) { seen.add(it[0]); window.noteScoreMs(10) }
        assertEquals(1, seen.size)
        assertEquals(0f, seen[0], 0f)
        fun hopAt(start: Int) = FloatArray(AnalysisNumbers.CRY_HOP) { (start + it).toFloat() }
        window.push(hopAt(AnalysisNumbers.CRY_WINDOW), AnalysisNumbers.CRY_HOP) {
            seen.add(it[0]); window.noteScoreMs(150)
        }
        assertEquals(2, seen.size)
        assertEquals(AnalysisNumbers.CRY_HOP.toFloat(), seen[1], 0f)
        window.push(hopAt(AnalysisNumbers.CRY_WINDOW + AnalysisNumbers.CRY_HOP), AnalysisNumbers.CRY_HOP) {
            seen.add(it[0]); window.noteScoreMs(10)
        }
        assertEquals(2, seen.size)
        window.push(hopAt(AnalysisNumbers.CRY_WINDOW + AnalysisNumbers.CRY_HOP * 2), AnalysisNumbers.CRY_HOP) {
            seen.add(it[0]); window.noteScoreMs(10)
        }
        assertEquals(3, seen.size)
        assertEquals((AnalysisNumbers.CRY_HOP * 3).toFloat(), seen[2], 0f)
    }

    @Test
    fun loudnessWindowGivesFiveValuesASecond() {
        assertLoudnessRate(48000)
        assertLoudnessRate(16000)
    }

    @Test
    fun stopThenStartFiftyTimesLeavesOneWorkerAndClosesDetectors() {
        val opened = ArrayList<FakeModel>()
        var current: MicSession? = null
        repeat(50) {
            current?.stop()
            val session = MicSession(
                openModel = {
                    FakeModel().also { opened.add(it) }
                },
                emit = {},
            )
            session.start()
            current = session
            waitUntil { MicSession.live.get() == 1 && opened.isNotEmpty() && opened.last().opened }
        }
        assertEquals(1, MicSession.live.get())
        current?.stop()
        waitUntil { MicSession.live.get() == 0 && opened.all { it.closed } }
        assertEquals(50, opened.size)
        assertTrue(opened.all { it.closed })
        assertEquals(0, MicSession.live.get())
    }

    private fun assertLoudnessRate(rate: Int) {
        val window = LoudnessWindow(rate)
        var values = 0
        val samples = FloatArray(rate) { 0f }
        window.push(samples, samples.size) { values += 1 }
        assertEquals(5, values)
    }

    private fun waitUntil(ok: () -> Boolean) {
        val deadline = System.currentTimeMillis() + 2000
        while (System.currentTimeMillis() < deadline) {
            if (ok()) return
            Thread.sleep(10)
        }
        assertTrue(ok())
    }

    private class FakeModel : CryModel {
        @Volatile var opened = false
        @Volatile var closed = false
        init {
            opened = true
        }
        override fun score(window: FloatArray): Float = 0f
        override fun close() {
            closed = true
        }
    }
}
