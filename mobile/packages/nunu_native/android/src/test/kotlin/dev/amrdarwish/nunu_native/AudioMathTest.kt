package dev.amrdarwish.nunu_native

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin

class AudioMathTest {
    @Test
    fun resampleKeeps440HzTone() {
        val inRate = 48000
        val outRate = 16000
        val seconds = 1
        val input = FloatArray(inRate * seconds) { i ->
            sin(2.0 * PI * 440.0 * i / inRate).toFloat()
        }
        val output = AudioMath.resampleLinear(input, inRate, outRate)
        val hz = estimateHz(output, outRate)
        assertEquals(440.0, hz, 8.0)
        val energy440 = goertzel(output, outRate, 440.0)
        val energy880 = goertzel(output, outRate, 880.0)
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
        var s0 = 0.0
        var s1 = 0.0
        var s2 = 0.0
        for (sample in samples) {
            s0 = sample + coeff * s1 - s2
            s2 = s1
            s1 = s0
        }
        val real = s1 - s2 * kotlin.math.cos(w)
        val imag = s2 * kotlin.math.sin(w)
        return abs(real * real + imag * imag)
    }
}
