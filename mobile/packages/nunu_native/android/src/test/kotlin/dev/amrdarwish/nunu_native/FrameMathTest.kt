package dev.amrdarwish.nunu_native

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs
import kotlin.random.Random

class FrameMathTest {
    @Test
    fun darkGradientEndsNearTargetMeanWithoutWrapping() {
        val width = 64
        val height = 48
        val src = ByteArray(width * height)
        for (y in 0 until height) {
            for (x in 0 until width) {
                src[y * width + x] = (4 + (x * 20) / (width - 1)).toByte()
            }
        }
        val pipeline = NightPipeline()
        val dst = ByteArray(width * height)
        repeat(80) {
            pipeline.process(src, width, height, width, dst, width)
        }
        var minV = 255
        var maxV = 0
        var sum = 0L
        for (b in dst) {
            val v = FrameMath.luma(b)
            assertTrue(v in 0..255)
            if (v < minV) minV = v
            if (v > maxV) maxV = v
            sum += v
        }
        val mean = sum.toDouble() / dst.size
        assertTrue(minV >= 0)
        assertTrue(maxV <= 255)
        assertTrue(mean > 70.0)
        assertTrue(mean < 170.0)
        assertTrue(mean > FrameMath.meanLuma(src, width, height, width) + 30.0)
    }

    @Test
    fun stillNoisyPictureGetsLessNoisy() {
        val width = 32
        val height = 24
        val pipeline = NightPipeline()
        val dst = ByteArray(width * height)
        val random = Random(7)
        var rawDelta = 0.0
        var outDelta = 0.0
        var prevRaw: IntArray? = null
        var prevOut: IntArray? = null
        repeat(24) { frame ->
            val src = ByteArray(width * height)
            val raw = IntArray(width * height)
            for (i in raw.indices) {
                val noise = random.nextInt(-8, 9)
                raw[i] = FrameMath.clampByte(40 + noise)
                src[i] = raw[i].toByte()
            }
            pipeline.process(src, width, height, width, dst, width)
            val out = IntArray(dst.size) { FrameMath.luma(dst[it]) }
            if (frame >= 4 && prevRaw != null && prevOut != null) {
                rawDelta += meanAbs(prevRaw, raw)
                outDelta += meanAbs(prevOut, out)
            }
            prevRaw = raw
            prevOut = out
        }
        assertTrue(outDelta < rawDelta)
    }

    @Test
    fun movingBlockIsNotSmeared() {
        val width = 64
        val height = 48
        val pipeline = NightPipeline()
        val dst = ByteArray(width * height)
        fun frame(blockX: Int): ByteArray {
            val src = ByteArray(width * height) { 30 }
            for (y in 10 until 26) {
                for (x in blockX until blockX + 12) {
                    src[y * width + x] = 200.toByte()
                }
            }
            return src
        }
        repeat(12) {
            pipeline.process(frame(8), width, height, width, dst, width)
        }
        pipeline.process(frame(36), width, height, width, dst, width)
        val newCenter = FrameMath.luma(dst[18 * width + 42])
        val oldCenter = FrameMath.luma(dst[18 * width + 14])
        val background = FrameMath.luma(dst[18 * width + 2])
        assertTrue(newCenter > 140)
        assertTrue(oldCenter < 90)
        assertTrue(newCenter > background + 50)
        assertTrue(dst.all { FrameMath.luma(it) in 0..255 })
    }

    @Test
    fun movementShareIsZeroForEqualFramesAndExactForKnownChange() {
        val prev = IntArray(AnalysisNumbers.MOTION_PIXELS) { 40 }
        val same = prev.copyOf()
        assertEquals(0.0, FrameMath.motionShare(prev, same), 0.0)
        val cur = prev.copyOf()
        val changed = 307
        for (i in 0 until changed) {
            cur[i] = 40 + AnalysisNumbers.MOTION_DIFF + 1
        }
        for (i in changed until 400) {
            cur[i] = 40 + AnalysisNumbers.MOTION_DIFF
        }
        val expected = changed.toDouble() / AnalysisNumbers.MOTION_PIXELS.toDouble()
        assertEquals(expected, FrameMath.motionShare(prev, cur), 0.0)
    }

    @Test
    fun aStepOfOneArrives() {
        val width = 8
        val height = 8
        val state = ShortArray(width * height)
        val hist = IntArray(256)
        val start = ByteArray(width * height) { 40 }
        FrameMath.fillFixed(state, start, width, height, width)
        val next = ByteArray(width * height) { 41 }
        var arrived = false
        repeat(16) {
            FrameMath.smoothFixed(state, next, width, height, width, hist)
            if (state.all { FrameMath.rounded(it.toInt()) == 41 }) {
                arrived = true
            }
        }
        assertTrue(arrived)
        assertEquals(41, FrameMath.rounded(state[0].toInt()))
    }

    @Test
    fun nightPipelineStaysUnderFifteenMs() {
        val width = 1280
        val height = 720
        val src = ByteArray(width * height) { i -> (i % 251).toByte() }
        val dst = ByteArray(width * height)
        val pipeline = NightPipeline()
        repeat(20) {
            pipeline.process(src, width, height, width, dst, width)
        }
        var fastest = Double.POSITIVE_INFINITY
        repeat(10) {
            val started = System.nanoTime()
            repeat(10) {
                pipeline.process(src, width, height, width, dst, width)
            }
            val groupMs = (System.nanoTime() - started) / 1_000_000.0 / 10.0
            if (groupMs < fastest) fastest = groupMs
        }
        println("night pipeline fastest group ms: $fastest")
        assertTrue("fastest $fastest ms", fastest <= 15.0)
    }

    private fun meanAbs(a: IntArray, b: IntArray): Double {
        var sum = 0.0
        for (i in a.indices) {
            sum += abs(a[i] - b[i])
        }
        return sum / a.size
    }
}
