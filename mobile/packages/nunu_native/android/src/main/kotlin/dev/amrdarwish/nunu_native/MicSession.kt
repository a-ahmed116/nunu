package dev.amrdarwish.nunu_native

import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

class MicSession(
    private val openModel: () -> CryModel?,
    private val emit: (Map<String, Any?>) -> Unit,
    private val nowMs: () -> Long = { System.currentTimeMillis() },
) {
    private val queue = ArrayBlockingQueue<Chunk>(QUEUE)
    @Volatile var running = false
        private set
    @Volatile var lastProcessedAt = 0L
        private set
    @Volatile var silenced = false
    private var thread: Thread? = null
    private var captureRate = 0
    private var filter: FirLowPass? = null
    private var resampler: Resampler? = null
    private var loudness: LoudnessWindow? = null
    private val cry = CryWindow()
    private var rebuilt = false
    private var cryUnavailableSent = false

    fun start() {
        if (running) return
        running = true
        lastProcessedAt = nowMs()
        live.incrementAndGet()
        thread = Thread({ runLoop() }, "nunu-mic").also { it.start() }
    }

    fun stop() {
        running = false
        thread?.interrupt()
        thread = null
        queue.clear()
    }

    fun offer(pcm: ShortArray, rate: Int, channels: Int) {
        if (!running) return
        val chunk = Chunk(pcm, rate, channels)
        if (!queue.offer(chunk)) {
            queue.poll()
            queue.offer(chunk)
        }
    }

    private fun runLoop() {
        var model: CryModel? = null
        try {
            model = try {
                openModel()
            } catch (_: Throwable) {
                null
            }
            if (model == null) markUnavailable()
            while (running) {
                val chunk = try {
                    queue.poll(200, TimeUnit.MILLISECONDS)
                } catch (_: InterruptedException) {
                    null
                } ?: continue
                handle(chunk, model)
            }
        } finally {
            model?.close()
            live.decrementAndGet()
        }
    }

    private fun handle(chunk: Chunk, model: CryModel?) {
        try {
            process(chunk, model)
            lastProcessedAt = nowMs()
            rebuilt = false
        } catch (_: Throwable) {
            if (!rebuilt) {
                rebuilt = true
                resetSound()
                try {
                    process(chunk, model)
                    lastProcessedAt = nowMs()
                } catch (_: Throwable) {
                    emit(mapOf("type" to "micStopped"))
                    running = false
                }
            } else {
                emit(mapOf("type" to "micStopped"))
                running = false
            }
        }
    }

    private fun process(chunk: Chunk, model: CryModel?) {
        if (chunk.rate <= 0 || chunk.channels <= 0) return
        if (chunk.rate != captureRate) {
            captureRate = chunk.rate
            resetSound()
            if (captureRate != AnalysisNumbers.CRY_SAMPLE_RATE) {
                filter = FirLowPass(AudioMath.lowPassTaps(captureRate))
            }
            resampler = Resampler(captureRate, AnalysisNumbers.CRY_SAMPLE_RATE)
            loudness = LoudnessWindow(captureRate)
        }
        val frames = chunk.pcm.size / chunk.channels
        val mono = FloatArray(frames)
        AudioMath.mixToMono(chunk.pcm, chunk.channels, frames, mono)
        if (!silenced) loudness?.push(mono, frames) { level ->
            emit(mapOf("type" to "loudness", "level" to level))
        }
        val filtered = if (filter == null) {
            mono
        } else {
            val out = FloatArray(frames)
            filter!!.push(mono, frames, out)
            out
        }
        val resampled = FloatArray(frames * AnalysisNumbers.CRY_SAMPLE_RATE / captureRate + 8)
        val written = resampler!!.push(filtered, frames, resampled)
        cry.push(resampled, written) { window ->
            val active = model ?: return@push
            val started = nowMs()
            try {
                val score = active.score(window)
                emit(mapOf("type" to "cry", "score" to score.toDouble()))
            } catch (_: Throwable) {
                markUnavailable()
            } finally {
                cry.noteScoreMs(nowMs() - started)
            }
        }
    }

    private fun resetSound() {
        filter = null
        resampler = null
        loudness = null
        captureRate = 0
    }

    private fun markUnavailable() {
        if (cryUnavailableSent) return
        cryUnavailableSent = true
        emit(mapOf("type" to "cryUnavailable"))
    }

    data class Chunk(val pcm: ShortArray, val rate: Int, val channels: Int)

    companion object {
        const val QUEUE = 100
        val live = AtomicInteger(0)
    }
}
