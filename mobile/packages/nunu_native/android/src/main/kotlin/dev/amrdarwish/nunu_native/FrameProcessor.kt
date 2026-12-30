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
    @Volatile private var nightWanted = false
    @Volatile private var resetNight = false
    @Volatile private var running = false
    @Volatile private var stoppedSent = false
    @Volatile var skipTemporalVisible: Boolean = false
        private set
    @Volatile var frameErrors: Int = 0
        private set
    @Volatile private var lastNightMs = 0L
    private var track: LocalVideoTrack? = null
    private var videoTrack: VideoTrack? = null
    private val reader = VideoSink { frame -> readFrame(frame) }
    private val watch = object : Runnable {
        override fun run() {
            if (!running) return
            val last = lastFrameAt
            if (last > 0L && SystemClock.elapsedRealtime() - last >= AnalysisNumbers.FRAMES_STOPPED_MS) {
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
        stoppedSent = false
        hasMotion = false
        attach(found)
        main.removeCallbacks(watch)
        main.postDelayed(watch, 500)
        return true
    }

    fun moveTo(videoTrackId: String): Boolean {
        if (!running) return false
        val found = localVideoTrack(videoTrackId) ?: return false
        detach()
        track = found
        lastFrameAt = SystemClock.elapsedRealtime()
        stoppedSent = false
        hasMotion = false
        attach(found)
        main.removeCallbacks(watch)
        main.postDelayed(watch, 500)
        return true
    }

    fun setNight(enabled: Boolean) {
        nightWanted = enabled
        if (!enabled) resetNight = true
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
        if (!night) return frame
        val src = frame.buffer.toI420() ?: return frame
        try {
            val width = src.width
            val height = src.height
            val chromaWidth = (width + 1) / 2
            val chromaHeight = (height + 1) / 2
            ensure(width, height, chromaWidth)
            copyY(src.dataY, src.strideY, width, height, yCopy)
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

    private fun attach(found: LocalVideoTrack) {
        track = found
        val outgoing = found.track as VideoTrack
        videoTrack = outgoing
        found.addProcessor(this)
        outgoing.addSink(reader)
    }

    private fun readFrame(frame: VideoFrame) {
        if (!running) return
        lastFrameAt = SystemClock.elapsedRealtime()
        stoppedSent = false
        val now = lastFrameAt
        val lumaDue = now - lastLumaAt >= AnalysisNumbers.LUMA_INTERVAL_MS
        val motionDue = now - lastMotionAt >= AnalysisNumbers.MOTION_INTERVAL_MS
        if (!lumaDue && !motionDue) return
        val src = frame.buffer.toI420() ?: return
        try {
            val width = src.width
            val height = src.height
            ensure(width, height, (width + 1) / 2)
            copyY(src.dataY, src.strideY, width, height, yCopy)
            measure(width, height, now, lumaDue, motionDue, nightWanted)
        } finally {
            src.release()
        }
    }

    private fun detach() {
        track?.removeProcessor(this)
        videoTrack?.removeSink(reader)
        track = null
        videoTrack = null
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
