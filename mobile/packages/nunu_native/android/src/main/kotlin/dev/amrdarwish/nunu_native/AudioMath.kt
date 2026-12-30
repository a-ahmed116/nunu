package dev.amrdarwish.nunu_native

import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.log10
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

object AudioMath {
    fun pcm16ToFloat(sample: Short): Float = sample / AnalysisNumbers.PCM_FULL_SCALE.toFloat()

    fun mixToMono(interleaved: ShortArray, channels: Int, frames: Int, out: FloatArray) {
        if (channels <= 1) {
            val n = min(frames, min(interleaved.size, out.size))
            for (i in 0 until n) {
                out[i] = pcm16ToFloat(interleaved[i])
            }
            return
        }
        val n = min(frames, out.size)
        for (i in 0 until n) {
            var sum = 0.0
            for (c in 0 until channels) {
                val index = i * channels + c
                if (index < interleaved.size) {
                    sum += pcm16ToFloat(interleaved[index])
                }
            }
            out[i] = (sum / channels).toFloat()
        }
    }

    fun rms(samples: FloatArray, count: Int = samples.size): Double {
        if (count <= 0) return 0.0
        var sum = 0.0
        val n = min(count, samples.size)
        for (i in 0 until n) {
            val v = samples[i].toDouble()
            sum += v * v
        }
        return sqrt(sum / n.toDouble())
    }

    fun loudness(rms: Double): Double {
        if (rms <= 0.0) return 0.0
        val db = 20.0 * log10(rms)
        val span = AnalysisNumbers.LOUDNESS_MAX_DB - AnalysisNumbers.LOUDNESS_MIN_DB
        val mapped = (db - AnalysisNumbers.LOUDNESS_MIN_DB) / span
        return mapped.coerceIn(0.0, 1.0)
    }

    fun loudnessOf(samples: FloatArray, count: Int = samples.size): Double {
        return loudness(rms(samples, count))
    }

    fun lowPassTaps(sampleRate: Int, cutoffHz: Double = 7000.0, length: Int = 63): FloatArray {
        val n = if (length % 2 == 0) length + 1 else length
        val mid = n / 2
        val taps = FloatArray(n)
        val fc = cutoffHz / sampleRate.toDouble()
        var sum = 0.0
        for (i in 0 until n) {
            val x = i - mid
            val sinc = if (x == 0) {
                2.0 * fc
            } else {
                sin(2.0 * PI * fc * x) / (PI * x)
            }
            val window = 0.54 - 0.46 * cos(2.0 * PI * i / (n - 1))
            val value = sinc * window
            taps[i] = value.toFloat()
            sum += value
        }
        if (sum != 0.0) {
            for (i in 0 until n) {
                taps[i] = (taps[i] / sum).toFloat()
            }
        }
        return taps
    }
}

class FirLowPass(private val taps: FloatArray) {
    private val history = FloatArray(taps.size)
    private var filled = 0
    private var index = 0

    fun reset() {
        history.fill(0f)
        filled = 0
        index = 0
    }

    fun push(input: FloatArray, count: Int, out: FloatArray): Int {
        val n = min(count, min(input.size, out.size))
        val tapCount = taps.size
        for (i in 0 until n) {
            history[index] = input[i]
            var sum = 0.0
            var tapIndex = index
            for (t in 0 until tapCount) {
                sum += history[tapIndex] * taps[t]
                tapIndex -= 1
                if (tapIndex < 0) tapIndex = tapCount - 1
            }
            out[i] = sum.toFloat()
            index += 1
            if (index == tapCount) index = 0
            if (filled < tapCount) filled += 1
        }
        return n
    }
}

class Resampler(private val inRate: Int, private val outRate: Int) {
    private var position = 0.0
    private var last = 0f
    private var hasLast = false

    fun reset() {
        position = 0.0
        last = 0f
        hasLast = false
    }

    fun push(input: FloatArray, count: Int, out: FloatArray): Int {
        if (inRate <= 0 || outRate <= 0 || count <= 0) return 0
        if (inRate == outRate) {
            val n = min(count, min(input.size, out.size))
            for (i in 0 until n) out[i] = input[i]
            if (n > 0) {
                last = input[n - 1]
                hasLast = true
            }
            return n
        }
        val step = inRate.toDouble() / outRate.toDouble()
        var written = 0
        while (written < out.size) {
            val src = position
            val i0 = kotlin.math.floor(src).toInt()
            val i1 = i0 + 1
            if (i1 >= count) break
            val a = sampleAt(input, count, i0)
            val b = sampleAt(input, count, i1)
            val frac = (src - i0).toFloat()
            out[written] = a * (1f - frac) + b * frac
            written += 1
            position += step
        }
        if (count > 0) {
            last = input[count - 1]
            hasLast = true
        }
        position -= count.toDouble()
        return written
    }

    private fun sampleAt(input: FloatArray, count: Int, index: Int): Float {
        if (index < 0) return if (hasLast) last else input[0]
        if (index >= count) return input[count - 1]
        return input[index]
    }
}
