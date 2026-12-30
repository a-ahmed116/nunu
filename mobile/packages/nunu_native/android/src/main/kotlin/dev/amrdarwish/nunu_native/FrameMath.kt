package dev.amrdarwish.nunu_native

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt

object FrameMath {
    const val FRAC_BITS = 4
    const val FRAC_SCALE = 1 shl FRAC_BITS
    const val FRAC_ROUND = 1 shl (FRAC_BITS - 1)
    const val ALPHA_ONE = 1024

    val gammaTable: ByteArray = ByteArray(256) { value ->
        val n = value / 255.0
        clampByte((n.pow(AnalysisNumbers.GAMMA) * 255.0).roundToInt()).toByte()
    }

    val alphaTable: IntArray = IntArray(256) { delta ->
        (temporalAlpha(delta) * ALPHA_ONE).roundToInt().coerceIn(0, ALPHA_ONE)
    }

    fun luma(value: Byte): Int = value.toInt() and 0xFF

    fun clampByte(value: Int): Int = min(255, max(0, value))

    fun rounded(state: Int): Int = clampByte((state + FRAC_ROUND) shr FRAC_BITS)

    fun meanLuma(data: ByteArray, width: Int, height: Int, stride: Int): Double {
        if (width <= 0 || height <= 0) return 0.0
        var sum = 0L
        val count = width * height
        for (y in 0 until height) {
            val row = y * stride
            for (x in 0 until width) {
                sum += luma(data[row + x])
            }
        }
        return sum.toDouble() / count.toDouble()
    }

    fun downscaleGray(
        src: ByteArray,
        width: Int,
        height: Int,
        stride: Int,
        out: IntArray,
    ) {
        val outW = AnalysisNumbers.MOTION_WIDTH
        val outH = AnalysisNumbers.MOTION_HEIGHT
        for (oy in 0 until outH) {
            val y0 = oy * height / outH
            val y1 = max(y0 + 1, (oy + 1) * height / outH)
            for (ox in 0 until outW) {
                val x0 = ox * width / outW
                val x1 = max(x0 + 1, (ox + 1) * width / outW)
                var sum = 0
                var count = 0
                for (y in y0 until y1) {
                    val row = y * stride
                    for (x in x0 until x1) {
                        sum += luma(src[row + x])
                        count += 1
                    }
                }
                out[oy * outW + ox] = if (count == 0) 0 else sum / count
            }
        }
    }

    fun motionShare(prev: IntArray, cur: IntArray): Double {
        val count = min(prev.size, cur.size)
        if (count == 0) return 0.0
        var changed = 0
        for (i in 0 until count) {
            if (abs(cur[i] - prev[i]) > AnalysisNumbers.MOTION_DIFF) {
                changed += 1
            }
        }
        return changed.toDouble() / count.toDouble()
    }

    fun temporalAlpha(delta: Int): Double {
        val d = abs(delta)
        if (d < AnalysisNumbers.TEMPORAL_DIFF_LOW) return AnalysisNumbers.TEMPORAL_A_MIN
        if (d >= AnalysisNumbers.TEMPORAL_DIFF_HIGH) return 1.0
        val span = (AnalysisNumbers.TEMPORAL_DIFF_HIGH - AnalysisNumbers.TEMPORAL_DIFF_LOW).toDouble()
        val t = (d - AnalysisNumbers.TEMPORAL_DIFF_LOW).toDouble() / span
        return AnalysisNumbers.TEMPORAL_A_MIN + t * (1.0 - AnalysisNumbers.TEMPORAL_A_MIN)
    }

    fun fillFixed(state: ShortArray, src: ByteArray, width: Int, height: Int, stride: Int) {
        var i = 0
        for (y in 0 until height) {
            val row = y * stride
            for (x in 0 until width) {
                state[i] = (luma(src[row + x]) shl FRAC_BITS).toShort()
                i += 1
            }
        }
    }

    fun smoothFixed(
        state: ShortArray,
        src: ByteArray,
        width: Int,
        height: Int,
        stride: Int,
        hist: IntArray,
    ) {
        hist.fill(0)
        var i = 0
        for (y in 0 until height) {
            val row = y * stride
            for (x in 0 until width) {
                val cur = luma(src[row + x])
                val prev = state[i].toInt()
                val prevY = rounded(prev)
                val a = alphaTable[abs(cur - prevY)]
                val target = cur shl FRAC_BITS
                val next = prev + ((a * (target - prev)) shr 10)
                state[i] = next.toShort()
                hist[rounded(next)] += 1
                i += 1
            }
        }
    }

    fun histogramFixed(state: ShortArray, count: Int, hist: IntArray) {
        hist.fill(0)
        for (i in 0 until count) {
            hist[rounded(state[i].toInt())] += 1
        }
    }

    fun percentile(hist: IntArray, total: Int, fraction: Double): Int {
        if (total <= 0) return 0
        val target = max(1, (total * fraction).roundToInt())
        var acc = 0
        for (value in 0..255) {
            acc += hist[value]
            if (acc >= target) return value
        }
        return 255
    }

    fun meanAfterBlack(hist: IntArray, total: Int, black: Int): Double {
        if (total <= 0) return 0.0
        var sum = 0L
        for (value in 0..255) {
            val lifted = max(0, value - black)
            sum += lifted.toLong() * hist[value]
        }
        return sum.toDouble() / total.toDouble()
    }

    fun nextGain(previous: Double, mean: Double): Double {
        val safeMean = if (mean < 1.0) 1.0 else mean
        val target = (AnalysisNumbers.TARGET_MEAN / safeMean)
            .coerceIn(AnalysisNumbers.GAIN_MIN, AnalysisNumbers.GAIN_MAX)
        val low = previous * (1.0 - AnalysisNumbers.GAIN_STEP)
        val high = previous * (1.0 + AnalysisNumbers.GAIN_STEP)
        return target.coerceIn(low, high)
            .coerceIn(AnalysisNumbers.GAIN_MIN, AnalysisNumbers.GAIN_MAX)
    }

    fun buildLut(black: Int, gain: Double, lut: ByteArray) {
        for (value in 0..255) {
            val lifted = max(0, value - black)
            val gained = clampByte((lifted * gain).roundToInt())
            lut[value] = gammaTable[gained]
        }
    }

    fun applyLut(
        state: ShortArray,
        width: Int,
        height: Int,
        dst: ByteArray,
        dstStride: Int,
        lut: ByteArray,
    ) {
        var i = 0
        for (y in 0 until height) {
            val row = y * dstStride
            for (x in 0 until width) {
                dst[row + x] = lut[rounded(state[i].toInt())]
                i += 1
            }
        }
    }
}

class NightPipeline {
    var state: ShortArray = ShortArray(0)
    var hist: IntArray = IntArray(256)
    var lut: ByteArray = ByteArray(256)
    var gain: Double = 1.0
    var overBudget: Int = 0
    var skipTemporal: Boolean = false
    var width: Int = 0
    var height: Int = 0
    var hasPrev: Boolean = false

    fun reset() {
        state = ShortArray(0)
        gain = 1.0
        overBudget = 0
        skipTemporal = false
        width = 0
        height = 0
        hasPrev = false
    }

    fun ensure(width: Int, height: Int) {
        val count = width * height
        if (this.width == width && this.height == height && state.size == count) return
        this.width = width
        this.height = height
        state = ShortArray(count)
        gain = 1.0
        overBudget = 0
        skipTemporal = false
        hasPrev = false
    }

    fun noteDuration(elapsedMs: Long) {
        if (elapsedMs > AnalysisNumbers.BUDGET_MS) {
            overBudget += 1
            if (overBudget >= AnalysisNumbers.OVER_BUDGET_FRAMES) {
                skipTemporal = true
            }
        } else {
            overBudget = 0
        }
    }

    fun process(
        src: ByteArray,
        width: Int,
        height: Int,
        stride: Int,
        dst: ByteArray,
        dstStride: Int,
    ) {
        ensure(width, height)
        val count = width * height
        if (!hasPrev || skipTemporal) {
            FrameMath.fillFixed(state, src, width, height, stride)
            FrameMath.histogramFixed(state, count, hist)
        } else {
            FrameMath.smoothFixed(state, src, width, height, stride, hist)
        }
        hasPrev = true
        val black = FrameMath.percentile(hist, count, AnalysisNumbers.BLACK_PERCENTILE)
        val mean = FrameMath.meanAfterBlack(hist, count, black)
        gain = FrameMath.nextGain(gain, mean)
        FrameMath.buildLut(black, gain, lut)
        FrameMath.applyLut(state, width, height, dst, dstStride, lut)
    }
}
