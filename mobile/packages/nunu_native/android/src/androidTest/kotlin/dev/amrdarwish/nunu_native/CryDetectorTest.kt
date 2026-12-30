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
        val cry16 = feed("baby_cry.wav", rate = 16000)
        val speech16 = feed("speech.wav", rate = 16000)
        val cry48 = feed("baby_cry.wav", rate = 48000)
        val speech48 = feed("speech.wav", rate = 48000)
        assertTrue("cry 16 kHz max ${cry16.max}", cry16.max > 0.40f)
        assertTrue("speech 16 kHz max ${speech16.max}", speech16.max < 0.40f)
        assertTrue("cry 48 kHz max ${cry48.max}", cry48.max > 0.40f)
        assertTrue("speech 48 kHz max ${speech48.max}", speech48.max < 0.40f)
    }

    private fun feed(name: String, rate: Int): Result {
        val mono = loadMono16(name)
        val pcm = if (rate == 16000) mono else upsampleStereo(mono)
        val channels = if (rate == 16000) 1 else 2
        val scores = ArrayList<Float>()
        val times = ArrayList<Long>()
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
        check(bytes.size >= 44 && String(bytes, 36, 4) == "data") { "$name header is not 44 bytes" }
        val buf = ByteBuffer.wrap(bytes, 44, bytes.size - 44).order(ByteOrder.LITTLE_ENDIAN)
        val samples = ShortArray((bytes.size - 44) / 2)
        for (i in samples.indices) samples[i] = buf.short
        return samples
    }

    private fun upsampleStereo(mono: ShortArray): ShortArray {
        val out = ShortArray(mono.size * 6)
        var o = 0
        for (sample in mono) {
            repeat(3) {
                out[o++] = sample
                out[o++] = sample
            }
        }
        return out
    }

    private data class Result(val max: Float)
}
