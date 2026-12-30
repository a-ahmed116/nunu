package dev.amrdarwish.nunu_native

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import com.cloudwebrtc.webrtc.audio.LocalAudioTrack
import org.webrtc.AudioTrackSink
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.min

class MicProcessor(
    private val context: Context,
    private val emitEvent: (Map<String, Any?>) -> Unit,
) : AudioTrackSink {
    private fun emit(payload: Map<String, Any?>) {
        main.post { emitEvent(payload) }
    }

    private val main = Handler(Looper.getMainLooper())
    private val lock = java.lang.Object()
    private val ring = ShortArray(RING)
    private var ringRead = 0
    private var ringWrite = 0
    private var ringCount = 0
    private var pendingRate = 0
    private var pendingChannels = 0
    @Volatile private var running = false
    @Volatile private var alive = false
    @Volatile private var lastSampleAt = 0L
    @Volatile private var stoppedSent = false
    @Volatile private var cryUnavailableSent = false
    @Volatile private var scoring = false
    @Volatile private var resetWanted = false
    private var detectorTried = false
    private var skipNextWindow = false
    private var track: LocalAudioTrack? = null
    private var worker: Thread? = null
    private var detector: CryDetector? = null
    private var captureRate = 0
    private var filter: FirLowPass? = null
    private var resampler: Resampler? = null
    private val loud = FloatArray(LOUD_MAX)
    private var loudCount = 0
    private val cry = FloatArray(AnalysisNumbers.CRY_WINDOW)
    private var cryFilled = 0
    private var hopFilled = 0
    private val watch = object : Runnable {
        override fun run() {
            if (!running) return
            val last = lastSampleAt
            if (last > 0L && SystemClock.elapsedRealtime() - last >= AnalysisNumbers.MIC_STOPPED_MS) {
                if (!stoppedSent) {
                    stoppedSent = true
                    emit(mapOf("type" to "micStopped"))
                }
            }
            main.postDelayed(this, 500)
        }
    }

    fun start(audioTrackId: String): Boolean {
        val found = localAudioTrack(audioTrackId) ?: return false
        stopSink()
        track = found
        running = true
        alive = true
        resetWanted = true
        lastSampleAt = SystemClock.elapsedRealtime()
        stoppedSent = false
        cryUnavailableSent = false
        scoring = false
        skipNextWindow = false
        found.addSink(this)
        startWorker()
        main.removeCallbacks(watch)
        main.postDelayed(watch, 500)
        return true
    }

    fun stop() {
        running = false
        alive = false
        main.removeCallbacks(watch)
        stopSink()
        synchronized(lock) { lock.notifyAll() }
        lastSampleAt = 0L
        stoppedSent = false
        cryUnavailableSent = false
        resetWanted = true
    }

    override fun onData(
        audioData: ByteBuffer,
        bitsPerSample: Int,
        sampleRate: Int,
        numberOfChannels: Int,
        numberOfFrames: Int,
        timestamp: Long,
    ) {
        if (!running) return
        lastSampleAt = SystemClock.elapsedRealtime()
        stoppedSent = false
        val samples = numberOfFrames * numberOfChannels
        if (samples <= 0 || bitsPerSample != 16) return
        val copy = ShortArray(samples)
        val view = audioData.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val n = min(samples, view.remaining() / 2)
        for (i in 0 until n) copy[i] = view.short
        synchronized(lock) {
            pendingRate = sampleRate
            pendingChannels = numberOfChannels
            var i = 0
            while (i < n) {
                if (ringCount == RING) {
                    ringRead = (ringRead + 1) % RING
                    ringCount -= 1
                }
                ring[ringWrite] = copy[i]
                ringWrite = (ringWrite + 1) % RING
                ringCount += 1
                i += 1
            }
            lock.notifyAll()
        }
    }

    private fun startWorker() {
        if (worker?.isAlive == true) return
        worker = Thread({
            while (alive) {
                if (!running) {
                    synchronized(lock) {
                        if (alive && !running) lock.wait(200)
                    }
                    continue
                }
                if (resetWanted) {
                    resetSound()
                    captureRate = 0
                    detectorTried = false
                    resetWanted = false
                }
                loadDetector()
                val chunk = drain() ?: continue
                try {
                    process(chunk)
                } catch (_: Throwable) {
                    markUnavailable()
                }
            }
            detector?.close()
            detector = null
        }, "nunu-mic").also { it.start() }
    }

    private fun loadDetector() {
        if (detectorTried) return
        detectorTried = true
        detector = try {
            CryDetector(context)
        } catch (_: Throwable) {
            markUnavailable()
            null
        }
    }

    private fun markUnavailable() {
        if (cryUnavailableSent) return
        cryUnavailableSent = true
        emit(mapOf("type" to "cryUnavailable"))
    }

    private fun drain(): Chunk? {
        synchronized(lock) {
            while (running && ringCount == 0) {
                lock.wait(200)
            }
            if (!running || ringCount == 0) return null
            val n = ringCount
            val out = ShortArray(n)
            var i = 0
            while (i < n) {
                out[i] = ring[ringRead]
                ringRead = (ringRead + 1) % RING
                i += 1
            }
            ringCount = 0
            return Chunk(out, pendingRate, pendingChannels)
        }
    }

    private fun process(chunk: Chunk) {
        if (chunk.rate <= 0 || chunk.channels <= 0) return
        if (chunk.rate != captureRate) {
            captureRate = chunk.rate
            resetSound()
            if (captureRate != AnalysisNumbers.CRY_SAMPLE_RATE) {
                filter = FirLowPass(AudioMath.lowPassTaps(captureRate))
            }
            resampler = Resampler(captureRate, AnalysisNumbers.CRY_SAMPLE_RATE)
        }
        val frames = chunk.pcm.size / chunk.channels
        val mono = FloatArray(frames)
        AudioMath.mixToMono(chunk.pcm, chunk.channels, frames, mono)
        addLoudness(mono, frames)
        val filtered = if (filter == null) {
            mono
        } else {
            val out = FloatArray(frames)
            filter!!.push(mono, frames, out)
            out
        }
        val resampled = FloatArray(frames * AnalysisNumbers.CRY_SAMPLE_RATE / captureRate + 8)
        val written = resampler!!.push(filtered, frames, resampled)
        addCry(resampled, written)
    }

    private fun addLoudness(mono: FloatArray, count: Int) {
        val need = captureRate * AnalysisNumbers.LOUDNESS_WINDOW_MS / 1000
        var i = 0
        while (i < count) {
            val take = min(need - loudCount, count - i)
            for (k in 0 until take) {
                if (loudCount < loud.size) loud[loudCount] = mono[i + k]
                loudCount += 1
            }
            i += take
            if (loudCount >= need) {
                emit(mapOf("type" to "loudness", "level" to AudioMath.loudnessOf(loud, need)))
                loudCount = 0
            }
        }
    }

    private fun addCry(samples: FloatArray, count: Int) {
        var i = 0
        while (i < count) {
            val room = AnalysisNumbers.CRY_WINDOW - cryFilled
            val take = min(room, count - i)
            for (k in 0 until take) cry[cryFilled + k] = samples[i + k]
            cryFilled += take
            hopFilled += take
            i += take
            if (cryFilled == AnalysisNumbers.CRY_WINDOW && hopFilled >= AnalysisNumbers.CRY_HOP) {
                scoreWindow()
                hopFilled = 0
                val keep = AnalysisNumbers.CRY_WINDOW - AnalysisNumbers.CRY_HOP
                for (k in 0 until keep) cry[k] = cry[k + AnalysisNumbers.CRY_HOP]
                cryFilled = keep
            }
        }
    }

    private fun scoreWindow() {
        val model = detector ?: return
        if (scoring || skipNextWindow) {
            skipNextWindow = false
            return
        }
        scoring = true
        val started = SystemClock.elapsedRealtime()
        try {
            val score = model.score(cry)
            emit(mapOf("type" to "cry", "score" to score.toDouble()))
        } catch (_: Throwable) {
            markUnavailable()
            model.close()
            detector = null
        } finally {
            scoring = false
            if (SystemClock.elapsedRealtime() - started > AnalysisNumbers.SCORE_BUDGET_MS) {
                skipNextWindow = true
            }
        }
    }

    private fun resetSound() {
        filter = null
        resampler = null
        loudCount = 0
        cryFilled = 0
        hopFilled = 0
        skipNextWindow = false
    }

    private fun stopSink() {
        track?.removeSink(this)
        track = null
    }

    private data class Chunk(
        val pcm: ShortArray,
        val rate: Int,
        val channels: Int,
    )

    companion object {
        private const val RING = 48000 * 2
        private const val LOUD_MAX = 48000

        fun localAudioTrack(trackId: String): LocalAudioTrack? {
            val plugin = FlutterWebRTCPlugin.sharedSingleton ?: return null
            val track = plugin.getLocalTrack(trackId) ?: return null
            return track as? LocalAudioTrack
        }
    }
}
