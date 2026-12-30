package dev.amrdarwish.nunu_native

import kotlin.math.log10
import kotlin.math.min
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

    fun resampleLinear(input: FloatArray, inRate: Int, outRate: Int): FloatArray {
        if (input.isEmpty() || inRate <= 0 || outRate <= 0) return FloatArray(0)
        if (inRate == outRate) return input.copyOf()
        val outLen = ((input.size.toLong() * outRate) / inRate).toInt()
        if (outLen <= 0) return FloatArray(0)
        val out = FloatArray(outLen)
        val ratio = inRate.toDouble() / outRate.toDouble()
        val last = input.lastIndex
        for (i in 0 until outLen) {
            val src = i * ratio
            val i0 = src.toInt().coerceIn(0, last)
            val i1 = min(i0 + 1, last)
            val frac = (src - i0).toFloat()
            out[i] = input[i0] * (1f - frac) + input[i1] * frac
        }
        return out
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
}

class Resampler(private val inRate: Int, private val outRate: Int) {
    private var position = 0.0

    fun reset() {
        position = 0.0
    }

    fun push(input: FloatArray, count: Int, out: FloatArray): Int {
        if (inRate <= 0 || outRate <= 0 || count <= 0) return 0
        if (inRate == outRate) {
            val n = min(count, min(input.size, out.size))
            for (i in 0 until n) out[i] = input[i]
            return n
        }
        val step = inRate.toDouble() / outRate.toDouble()
        var written = 0
        while (written < out.size) {
            val src = position
            if (src >= count - 1 && count > 1) {
                position = src - count
                if (position < 0) position = 0.0
                break
            }
            if (count == 1) {
                out[written] = input[0]
                written += 1
                position += step
                if (position >= 1.0) {
                    position -= 1.0
                    break
                }
                continue
            }
            val i0 = src.toInt().coerceIn(0, count - 1)
            val i1 = min(i0 + 1, count - 1)
            val frac = (src - i0).toFloat()
            out[written] = input[i0] * (1f - frac) + input[i1] * frac
            written += 1
            position += step
        }
        return written
    }
}
