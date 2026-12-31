package dev.amrdarwish.nunu_native

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import com.cloudwebrtc.webrtc.video.LocalVideoTrack
import org.webrtc.JavaI420Buffer
import org.webrtc.VideoFrame
import org.webrtc.VideoSink
import org.webrtc.VideoTrack
import java.nio.ByteBuffer

class FrameProcessor(
    private val emitEvent: (Map<String, Any?>) -> Unit,
) : LocalVideoTrack.ExternalVideoFrameProcessing {
    private fun emit(payload: Map<String, Any?>) {
        main.post { emitEvent(payload) }
    }

    private val main = Handler(Looper.getMainLooper())
    private val pipeline = NightPipeline()
    private val motion = IntArray(AnalysisNumbers.MOTION_PIXELS)
    private val prevMotion = IntArray(AnalysisNumbers.MOTION_PIXELS)
    private var yCopy = ByteArray(0)
    private var yOut = ByteArray(0)
    private var chromaRow = ByteArray(0)
    private var hasMotion = false
    private var lastLumaAt = 0L
    private var lastMotionAt = 0L
    @Volatile private var lastFrameAt = 0L
    private val gap = SampleGap(AnalysisNumbers.FRAMES_STOPPED_MS)
    @Volatile private var nightWanted = false
    @Volatile private var resetNight = false
    @Volatile private var running = false
    @Volatile private var stoppedSent = false
    @Volatile var skipTemporalVisible: Boolean = false
        private set
    @Volatile var frameErrors: Int = 0
        private set
    @Volatile private var lastNightMs = 0L
    @Volatile private var untouched = 0
    private var track: LocalVideoTrack? = null
    private var held: VideoTrack? = null
    private val keepFrames = VideoSink { }
    private val watch = object : Runnable {
        override fun run() {
            if (!running) return
            val now = SystemClock.elapsedRealtime()
            if (gap.stopped(now, lastFrameAt)) {
                if (!stoppedSent) {
                    stoppedSent = true
                    emit(mapOf("type" to "cameraStopped"))
                }
            }
            main.postDelayed(this, 500)
        }
    }

    fun start(videoTrackId: String): Boolean {
        val found = localVideoTrack(videoTrackId) ?: return false
        detach()
        track = found
        running = true
        lastFrameAt = SystemClock.elapsedRealtime()
        gap.restart(lastFrameAt)
        stoppedSent = false
        hasMotion = false
        found.addProcessor(this)
        val video = found.track as? VideoTrack
        if (video != null) {
            video.addSink(keepFrames)
            held = video
        }
        main.removeCallbacks(watch)
        main.postDelayed(watch, 500)
        return true
    }

    fun setNight(enabled: Boolean) {
        nightWanted = enabled
        if (!enabled) resetNight = true
    }

    fun restartWatch() {
        if (!running) return
        val now = SystemClock.elapsedRealtime()
        lastFrameAt = now
        gap.restart(now)
        stoppedSent = false
    }

    fun stopKeepingNight() {
        running = false
        main.removeCallbacks(watch)
        detach()
        pipeline.reset()
        hasMotion = false
        skipTemporalVisible = false
        lastFrameAt = 0L
        stoppedSent = false
    }

    fun stop() {
        stopKeepingNight()
        nightWanted = false
        resetNight = false
    }

    override fun onFrame(frame: VideoFrame): VideoFrame {
        return try {
            processFrame(frame)
        } catch (_: Throwable) {
            frameErrors += 1
            emit(mapOf("type" to "frameError", "count" to frameErrors))
            frame
        }
    }

    private fun processFrame(frame: VideoFrame): VideoFrame {
        if (!running) return frame
        lastFrameAt = SystemClock.elapsedRealtime()
        stoppedSent = false
        if (resetNight) {
            pipeline.reset()
            skipTemporalVisible = false
            resetNight = false
        }
        val night = nightWanted
        val now = lastFrameAt
        val lumaDue = now - lastLumaAt >= AnalysisNumbers.LUMA_INTERVAL_MS
        val motionDue = now - lastMotionAt >= AnalysisNumbers.MOTION_INTERVAL_MS
        if (!night && !lumaDue && !motionDue) return frame
        val src = frame.buffer.toI420()
        if (src == null) {
            untouched += 1
            if (untouched == 1 || untouched % 30 == 0) {
                emit(mapOf("type" to "pipNote", "line" to "night untouched $untouched"))
            }
            return frame
        }
        try {
            val width = src.width
            val height = src.height
            val chromaWidth = (width + 1) / 2
            val chromaHeight = (height + 1) / 2
            ensure(width, height, chromaWidth)
            copyY(src.dataY, src.strideY, width, height, yCopy)
            measure(width, height, now, lumaDue, motionDue, night)
            if (!night) return frame
            val started = SystemClock.elapsedRealtime()
            pipeline.process(yCopy, width, height, width, yOut, width)
            lastNightMs = SystemClock.elapsedRealtime() - started
            pipeline.noteDuration(lastNightMs)
            skipTemporalVisible = pipeline.skipTemporal
            val dst = JavaI420Buffer.allocate(width, height)
            writeY(yOut, width, height, dst.dataY, dst.strideY)
            fillChroma(dst.dataU, dst.strideU, chromaWidth, chromaHeight)
            fillChroma(dst.dataV, dst.strideV, chromaWidth, chromaHeight)
            return VideoFrame(dst, frame.rotation, frame.timestampNs)
        } finally {
            src.release()
        }
    }

    private fun measure(
        width: Int,
        height: Int,
        now: Long,
        lumaDue: Boolean,
        motionDue: Boolean,
        night: Boolean,
    ) {
        if (lumaDue) {
            lastLumaAt = now
            val mean = FrameMath.meanLuma(yCopy, width, height, width)
            emit(
                mapOf(
                    "type" to "luma",
                    "mean" to mean,
                    "seen" to mean,
                    "skipTemporal" to skipTemporalVisible,
                    "frameErrors" to frameErrors,
                    "frameMs" to if (night) lastNightMs else null,
                ),
            )
        }
        if (motionDue) {
            lastMotionAt = now
            FrameMath.downscaleGray(yCopy, width, height, width, motion)
            if (hasMotion) {
                val share = FrameMath.motionShare(prevMotion, motion)
                emit(mapOf("type" to "motion", "share" to share))
            }
            motion.copyInto(prevMotion)
            hasMotion = true
        }
    }

    private fun ensure(width: Int, height: Int, chromaWidth: Int) {
        val ySize = width * height
        if (yCopy.size != ySize) yCopy = ByteArray(ySize)
        if (yOut.size != ySize) yOut = ByteArray(ySize)
        if (chromaRow.size != chromaWidth) {
            chromaRow = ByteArray(chromaWidth) { AnalysisNumbers.CHROMA_NEUTRAL.toByte() }
        }
    }

    private fun detach() {
        held?.removeSink(keepFrames)
        held = null
        track?.removeProcessor(this)
        track = null
    }

    companion object {
        fun localVideoTrack(trackId: String): LocalVideoTrack? {
            val plugin = FlutterWebRTCPlugin.sharedSingleton ?: return null
            val track = plugin.getLocalTrack(trackId) ?: return null
            return track as? LocalVideoTrack
        }

        private fun copyY(
            src: ByteBuffer,
            stride: Int,
            width: Int,
            height: Int,
            dst: ByteArray,
        ) {
            val view = src.duplicate()
            var i = 0
            for (y in 0 until height) {
                view.position(y * stride)
                view.get(dst, i, width)
                i += width
            }
        }

        private fun writeY(
            src: ByteArray,
            width: Int,
            height: Int,
            dst: ByteBuffer,
            stride: Int,
        ) {
            val view = dst.duplicate()
            var i = 0
            for (y in 0 until height) {
                view.position(y * stride)
                view.put(src, i, width)
                i += width
            }
        }

        private fun fillChroma(
            dst: ByteBuffer,
            stride: Int,
            width: Int,
            height: Int,
            row: ByteArray,
        ) {
            val view = dst.duplicate()
            for (y in 0 until height) {
                view.position(y * stride)
                view.put(row, 0, width)
            }
        }
    }

    private fun fillChroma(
        dst: ByteBuffer,
        stride: Int,
        width: Int,
        height: Int,
    ) {
        fillChroma(dst, stride, width, height, chromaRow)
    }
}
