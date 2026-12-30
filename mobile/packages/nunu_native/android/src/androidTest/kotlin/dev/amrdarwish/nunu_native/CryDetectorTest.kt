package dev.amrdarwish.nunu_native

import android.os.SystemClock
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import java.nio.ByteBuffer
import java.nio.ByteOrder

@RunWith(AndroidJUnit4::class)
class CryDetectorTest {
    @Test
    fun recordingsThroughMicSessionAt16kAnd48k() {
        val cry16 = feed("baby_cry.wav", rate = 16000, stereo = false)
        val speech16 = feed("speech.wav", rate = 16000, stereo = false)
        val cry48 = feed("baby_cry.wav", rate = 48000, stereo = true)
        val speech48 = feed("speech.wav", rate = 48000, stereo = true)
        assertTrue("cry 16 kHz max ${cry16.max}", cry16.max > 0.40f)
        assertTrue("speech 16 kHz max ${speech16.max}", speech16.max < 0.40f)
        assertTrue("cry 48 kHz max ${cry48.max}", cry48.max > 0.40f)
        assertTrue("speech 48 kHz max ${speech48.max}", speech48.max < 0.40f)
    }

    private fun feed(name: String, rate: Int, stereo: Boolean): Result {
        val mono = loadMono16(name)
        val pcm = if (rate == 16000) {
            if (stereo) toStereo(mono) else mono
        } else {
            upsampleStereo(mono, rate / 16000)
        }
        val channels = if (stereo || rate != 16000) 2 else 1
        val scores = ArrayList<Float>()
        val times = ArrayList<Long>()
        val wavs = InstrumentationRegistry.getInstrumentation().context
        val modelContext = InstrumentationRegistry.getInstrumentation().targetContext
        val session = MicSession(
            openModel = {
                val detector = CryDetector(modelContext)
                object : CryModel {
                    override fun score(window: FloatArray): Float {
                        val started = SystemClock.elapsedRealtime()
                        val value = detector.score(window)
                        val ms = SystemClock.elapsedRealtime() - started
                        times.add(ms)
                        scores.add(value)
                        println("$name $rate Hz score $value in $ms ms")
                        return value
                    }

                    override fun close() {
                        detector.close()
                    }
                }
            },
            emit = {},
            nowMs = { SystemClock.elapsedRealtime() },
        )
        session.start()
        val frames = rate / 100
        var offset = 0
        while (offset < pcm.size / channels) {
            val take = minOf(frames, pcm.size / channels - offset)
            val chunk = ShortArray(take * channels)
            for (i in 0 until take * channels) chunk[i] = pcm[offset * channels + i]
            session.offer(chunk, rate, channels)
            offset += take
            Thread.sleep(2)
        }
        val deadline = System.currentTimeMillis() + 8000
        while (System.currentTimeMillis() < deadline && scores.size < 8) {
            Thread.sleep(20)
        }
        session.stop()
        Thread.sleep(200)
        println("$name $rate Hz scores $scores times $times")
        val max = scores.maxOrNull() ?: 0f
        val one = times.firstOrNull() ?: -1L
        println("$name $rate Hz max $max one score $one ms")
        return Result(max)
    }

    private fun loadMono16(name: String): ShortArray {
        val bytes = InstrumentationRegistry.getInstrumentation().context.assets.open(name).use { it.readBytes() }
        val buf = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        val dataOffset = findData(bytes)
        buf.position(dataOffset)
        val samples = ShortArray((bytes.size - dataOffset) / 2)
        for (i in samples.indices) samples[i] = buf.short
        return samples
    }

    private fun findData(bytes: ByteArray): Int {
        var i = 12
        while (i + 8 <= bytes.size) {
            val id = String(bytes, i, 4, Charsets.US_ASCII)
            val size = ByteBuffer.wrap(bytes, i + 4, 4).order(ByteOrder.LITTLE_ENDIAN).int
            if (id == "data") return i + 8
            i += 8 + size
        }
        return 44
    }

    private fun toStereo(mono: ShortArray): ShortArray {
        val out = ShortArray(mono.size * 2)
        for (i in mono.indices) {
            out[i * 2] = mono[i]
            out[i * 2 + 1] = mono[i]
        }
        return out
    }

    private fun upsampleStereo(mono: ShortArray, factor: Int): ShortArray {
        val out = ShortArray(mono.size * factor * 2)
        var o = 0
        for (sample in mono) {
            repeat(factor) {
                out[o++] = sample
                out[o++] = sample
            }
        }
        return out
    }

    private data class Result(val max: Float)
}
