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
        val dst = IntArray(width * height)
        repeat(80) {
            pipeline.process(src, width, height, width, dst)
        }
        var minV = 255
        var maxV = 0
        var sum = 0L
        for (v in dst) {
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
        val base = IntArray(width * height) { 40 }
        val pipeline = NightPipeline()
        val dst = IntArray(width * height)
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
                raw[i] = FrameMath.clampByte(base[i] + noise)
                src[i] = raw[i].toByte()
            }
            pipeline.process(src, width, height, width, dst)
            if (frame >= 4 && prevRaw != null && prevOut != null) {
                rawDelta += meanAbs(prevRaw, raw)
                outDelta += meanAbs(prevOut, dst)
            }
            prevRaw = raw.copyOf()
            prevOut = dst.copyOf()
        }
        assertTrue(outDelta < rawDelta)
    }

    @Test
    fun movingBlockIsNotSmeared() {
        val width = 64
        val height = 48
        val pipeline = NightPipeline()
        val dst = IntArray(width * height)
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
            pipeline.process(frame(8), width, height, width, dst)
        }
        pipeline.process(frame(36), width, height, width, dst)
        val newCenter = dst[18 * width + 42]
        val oldCenter = dst[18 * width + 14]
        val background = dst[18 * width + 2]
        assertTrue(newCenter > 140)
        assertTrue(oldCenter < 90)
        assertTrue(newCenter > background + 50)
        assertTrue(dst.all { it in 0..255 })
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

    private fun meanAbs(a: IntArray, b: IntArray): Double {
        var sum = 0.0
        for (i in a.indices) {
            sum += abs(a[i] - b[i])
        }
        return sum / a.size
    }
}
