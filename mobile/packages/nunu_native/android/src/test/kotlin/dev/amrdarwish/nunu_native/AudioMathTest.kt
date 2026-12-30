package dev.amrdarwish.nunu_native

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.log10
import kotlin.math.sin

class AudioMathTest {
    @Test
    fun resampleKeeps440HzTone() {
        val output = resampleTone(48000, 440.0, 1.0)
        val hz = estimateHz(output, 16000)
        assertEquals(440.0, hz, 8.0)
        val energy440 = goertzel(output, 16000, 440.0)
        val energy880 = goertzel(output, 16000, 880.0)
        assertTrue(energy440 > energy880 * 8)
    }

    @Test
    fun silenceMapsToZeroAndFullScaleToOne() {
        val silence = FloatArray(3200) { 0f }
        assertEquals(0.0, AudioMath.loudnessOf(silence), 0.0)
        val full = FloatArray(3200) { 1f }
        assertEquals(1.0, AudioMath.loudnessOf(full), 0.0)
        val pcmFull = ShortArray(3200) { Short.MAX_VALUE }
        val floats = FloatArray(3200)
        AudioMath.mixToMono(pcmFull, 1, 3200, floats)
        assertTrue(AudioMath.loudnessOf(floats) > 0.99)
        assertEquals(0.0, AudioMath.loudness(0.0), 0.0)
    }

    @Test
    fun chunkedResampleMatchesWholeToneAt48000And44100() {
        assertChunkedEqualsWhole(48000)
        assertChunkedEqualsWhole(44100)
    }

    @Test
    fun lowPassKeeps440AndDrops15k() {
        val rate = 48000
        val taps = AudioMath.lowPassTaps(rate)
        val keep = filteredRms(rate, 440.0, taps)
        val drop = filteredRms(rate, 15000.0, taps)
        val dry = toneRms(rate, 440.0)
        val keepDb = 20.0 * log10(keep / dry)
        val dropDb = 20.0 * log10(drop / dry)
        assertTrue("440 Hz change $keepDb dB", abs(keepDb) <= 1.0)
        assertTrue("15 kHz change $dropDb dB", dropDb <= -30.0)
    }

    private fun assertChunkedEqualsWhole(inRate: Int) {
        val samples = FloatArray(inRate) { i ->
            sin(2.0 * PI * 440.0 * i / inRate).toFloat()
        }
        val whole = resampleAll(samples, inRate, 16000, samples.size)
        val chunk = inRate / 100
        val chunked = resampleAll(samples, inRate, 16000, chunk)
        val n = minOf(whole.size, chunked.size)
        assertTrue(n > 1000)
        var maxDiff = 0.0
        for (i in 0 until n) {
            maxDiff = maxOf(maxDiff, abs(whole[i] - chunked[i]).toDouble())
        }
        assertTrue("chunk mismatch $maxDiff at $inRate", maxDiff < 1e-5)
        assertEquals(whole.size, chunked.size)
    }

    private fun resampleTone(inRate: Int, hz: Double, seconds: Double): FloatArray {
        val input = FloatArray((inRate * seconds).toInt()) { i ->
            sin(2.0 * PI * hz * i / inRate).toFloat()
        }
        return resampleAll(input, inRate, 16000, input.size)
    }

    private fun resampleAll(
        input: FloatArray,
        inRate: Int,
        outRate: Int,
        chunk: Int,
    ): FloatArray {
        val resampler = Resampler(inRate, outRate)
        val collected = ArrayList<Float>(input.size * outRate / inRate + 8)
        val out = FloatArray(chunk * outRate / inRate + 8)
        var offset = 0
        while (offset < input.size) {
            val n = minOf(chunk, input.size - offset)
            val piece = input.copyOfRange(offset, offset + n)
            val written = resampler.push(piece, n, out)
            for (i in 0 until written) collected.add(out[i])
            offset += n
        }
        return collected.toFloatArray()
    }

    private fun filteredRms(rate: Int, hz: Double, taps: FloatArray): Double {
        val input = FloatArray(rate) { i -> sin(2.0 * PI * hz * i / rate).toFloat() }
        val filter = FirLowPass(taps)
        val out = FloatArray(input.size)
        filter.push(input, input.size, out)
        val skip = taps.size * 4
        return AudioMath.rms(out.copyOfRange(skip, out.size))
    }

    private fun toneRms(rate: Int, hz: Double): Double {
        val input = FloatArray(rate) { i -> sin(2.0 * PI * hz * i / rate).toFloat() }
        return AudioMath.rms(input.copyOfRange(256, input.size))
    }

    private fun estimateHz(samples: FloatArray, rate: Int): Double {
        var crossings = 0
        for (i in 1 until samples.size) {
            if (samples[i - 1] <= 0f && samples[i] > 0f) crossings += 1
        }
        val duration = samples.size.toDouble() / rate.toDouble()
        return crossings / duration
    }

    private fun goertzel(samples: FloatArray, rate: Int, freq: Double): Double {
        val w = 2.0 * PI * freq / rate
        val coeff = 2.0 * kotlin.math.cos(w)
        var s1 = 0.0
        var s2 = 0.0
        for (sample in samples) {
            val s0 = sample + coeff * s1 - s2
            s2 = s1
            s1 = s0
        }
        val real = s1 - s2 * kotlin.math.cos(w)
        val imag = s2 * kotlin.math.sin(w)
        return abs(real * real + imag * imag)
    }
}
