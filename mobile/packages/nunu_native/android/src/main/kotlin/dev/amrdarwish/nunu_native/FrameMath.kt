package dev.amrdarwish.nunu_native

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt

object FrameMath {
    fun luma(value: Byte): Int = value.toInt() and 0xFF

    fun clampByte(value: Int): Int = min(255, max(0, value))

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

    fun meanInts(data: IntArray, count: Int): Double {
        if (count <= 0) return 0.0
        var sum = 0L
        for (i in 0 until count) {
            sum += data[i]
        }
        return sum.toDouble() / count.toDouble()
    }

    fun copyPlane(
        src: ByteArray,
        srcStride: Int,
        dst: IntArray,
        width: Int,
        height: Int,
    ) {
        var i = 0
        for (y in 0 until height) {
            val row = y * srcStride
            for (x in 0 until width) {
                dst[i] = luma(src[row + x])
                i += 1
            }
        }
    }

    fun writePlane(
        src: IntArray,
        dst: ByteArray,
        dstStride: Int,
        width: Int,
        height: Int,
    ) {
        var i = 0
        for (y in 0 until height) {
            val row = y * dstStride
            for (x in 0 until width) {
                dst[row + x] = clampByte(src[i]).toByte()
                i += 1
            }
        }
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

    fun temporalSmooth(prev: IntArray, cur: IntArray, out: IntArray, count: Int) {
        for (i in 0 until count) {
            val a = temporalAlpha(cur[i] - prev[i])
            val mixed = prev[i] + a * (cur[i] - prev[i])
            out[i] = clampByte(mixed.roundToInt())
        }
    }

    fun histogram(data: IntArray, count: Int, hist: IntArray) {
        hist.fill(0)
        for (i in 0 until count) {
            hist[clampByte(data[i])] += 1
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

    fun subtractBlack(data: IntArray, count: Int, black: Int) {
        for (i in 0 until count) {
            data[i] = max(0, data[i] - black)
        }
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

    fun applyGain(data: IntArray, count: Int, gain: Double) {
        for (i in 0 until count) {
            data[i] = clampByte((data[i] * gain).roundToInt())
        }
    }

    fun gammaValue(value: Int): Int {
        val n = clampByte(value) / 255.0
        return clampByte((n.pow(AnalysisNumbers.GAMMA) * 255.0).roundToInt())
    }

    fun applyGamma(data: IntArray, count: Int) {
        for (i in 0 until count) {
            data[i] = gammaValue(data[i])
        }
    }

    fun applyLevels(data: IntArray, count: Int, hist: IntArray, gain: Double): Double {
        histogram(data, count, hist)
        val black = percentile(hist, count, AnalysisNumbers.BLACK_PERCENTILE)
        subtractBlack(data, count, black)
        val mean = meanInts(data, count)
        val next = nextGain(gain, mean)
        applyGain(data, count, next)
        applyGamma(data, count)
        return next
    }
}

class NightPipeline {
    var prev: IntArray = IntArray(0)
    var work: IntArray = IntArray(0)
    var smooth: IntArray = IntArray(0)
    var hist: IntArray = IntArray(256)
    var gain: Double = 1.0
    var overBudget: Int = 0
    var skipTemporal: Boolean = false
    var width: Int = 0
    var height: Int = 0
    var hasPrev: Boolean = false

    fun reset() {
        prev = IntArray(0)
        work = IntArray(0)
        smooth = IntArray(0)
        gain = 1.0
        overBudget = 0
        skipTemporal = false
        width = 0
        height = 0
        hasPrev = false
    }

    fun ensure(width: Int, height: Int) {
        val count = width * height
        if (this.width == width && this.height == height && prev.size == count) return
        this.width = width
        this.height = height
        prev = IntArray(count)
        work = IntArray(count)
        smooth = IntArray(count)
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

    fun process(src: ByteArray, width: Int, height: Int, stride: Int, dst: IntArray) {
        ensure(width, height)
        val count = width * height
        FrameMath.copyPlane(src, stride, work, width, height)
        if (!hasPrev || skipTemporal) {
            work.copyInto(smooth, endIndex = count)
        } else {
            FrameMath.temporalSmooth(prev, work, smooth, count)
        }
        smooth.copyInto(prev, endIndex = count)
        hasPrev = true
        smooth.copyInto(dst, endIndex = count)
        gain = FrameMath.applyLevels(dst, count, hist, gain)
    }
}
