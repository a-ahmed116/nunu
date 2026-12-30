package dev.amrdarwish.nunu_native

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import com.cloudwebrtc.webrtc.video.LocalVideoTrack
import org.webrtc.JavaI420Buffer
import org.webrtc.VideoFrame
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicBoolean

class FrameProcessor(
    private val emitEvent: (Map<String, Any?>) -> Unit,
) : LocalVideoTrack.ExternalVideoFrameProcessing {
    private fun emit(payload: Map<String, Any?>) {
        main.post { emitEvent(payload) }
    }

    private val main = Handler(Looper.getMainLooper())
    private val pipeline = NightPipeline()
    private val busy = AtomicBoolean(false)
    private val motion = IntArray(AnalysisNumbers.MOTION_PIXELS)
    private val prevMotion = IntArray(AnalysisNumbers.MOTION_PIXELS)
    private var yCopy = ByteArray(0)
    private var yOut = ByteArray(0)
    private var chroma = ByteArray(0)
    private var hasMotion = false
    private var lastLumaAt = 0L
    private var lastMotionAt = 0L
    @Volatile private var lastFrameAt = 0L
    @Volatile private var night = false
    @Volatile private var running = false
    @Volatile private var stoppedSent = false
    @Volatile var skipTemporalVisible: Boolean = false
        private set
    private var track: LocalVideoTrack? = null
    private var trackId: String? = null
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

    fun start(videoTrackId: String) {
        stop()
        val found = localVideoTrack(videoTrackId) ?: return
        track = found
        trackId = videoTrackId
        running = true
        lastFrameAt = SystemClock.elapsedRealtime()
        stoppedSent = false
        found.addProcessor(this)
        main.removeCallbacks(watch)
        main.postDelayed(watch, 500)
    }

    fun moveTo(videoTrackId: String) {
        val current = track
        if (current != null) {
            current.removeProcessor(this)
        }
        val found = localVideoTrack(videoTrackId) ?: return
        track = found
        trackId = videoTrackId
        running = true
        lastFrameAt = SystemClock.elapsedRealtime()
        stoppedSent = false
        found.addProcessor(this)
    }

    fun setNight(enabled: Boolean) {
        night = enabled
        if (!enabled) {
            waitIdle()
            pipeline.reset()
            skipTemporalVisible = false
        }
    }

    fun stop() {
        running = false
        night = false
        main.removeCallbacks(watch)
        track?.removeProcessor(this)
        track = null
        trackId = null
        waitIdle()
        pipeline.reset()
        hasMotion = false
        skipTemporalVisible = false
        lastFrameAt = 0L
        stoppedSent = false
    }

    override fun onFrame(frame: VideoFrame): VideoFrame {
        if (!running) return frame
        lastFrameAt = SystemClock.elapsedRealtime()
        stoppedSent = false
        if (!busy.compareAndSet(false, true)) return frame
        try {
            val src = frame.buffer.toI420() ?: return frame
            try {
                val width = src.width
                val height = src.height
                val chromaWidth = (width + 1) / 2
                val chromaHeight = (height + 1) / 2
                ensure(width, height, src.strideY, src.strideU, chromaHeight)
                copyY(src.dataY, src.strideY, width, height, yCopy)
                measure(width, height)
                if (!night) return frame
                val started = SystemClock.elapsedRealtime()
                pipeline.process(yCopy, width, height, width, yOut, width)
                pipeline.noteDuration(SystemClock.elapsedRealtime() - started)
                skipTemporalVisible = pipeline.skipTemporal
                val dst = JavaI420Buffer.allocate(width, height)
                writeY(yOut, width, height, dst.dataY, dst.strideY)
                fillChroma(dst.dataU, dst.strideU, chromaWidth, chromaHeight)
                fillChroma(dst.dataV, dst.strideV, chromaWidth, chromaHeight)
                return VideoFrame(dst, frame.rotation, frame.timestampNs)
            } finally {
                src.release()
            }
        } finally {
            busy.set(false)
        }
    }

    private fun measure(width: Int, height: Int) {
        val now = SystemClock.elapsedRealtime()
        if (now - lastLumaAt >= AnalysisNumbers.LUMA_INTERVAL_MS) {
            lastLumaAt = now
            val mean = FrameMath.meanLuma(yCopy, width, height, width)
            emit(
                mapOf(
                    "type" to "luma",
                    "mean" to mean,
                    "skipTemporal" to skipTemporalVisible,
                ),
            )
        }
        if (now - lastMotionAt >= AnalysisNumbers.MOTION_INTERVAL_MS) {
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

    private fun ensure(width: Int, height: Int, strideY: Int, strideU: Int, chromaHeight: Int) {
        val ySize = width * height
        if (yCopy.size != ySize) yCopy = ByteArray(ySize)
        if (yOut.size != ySize) yOut = ByteArray(ySize)
        val chromaSize = strideU * chromaHeight
        if (chroma.size != chromaSize) {
            chroma = ByteArray(chromaSize)
            chroma.fill(AnalysisNumbers.CHROMA_NEUTRAL.toByte())
        }
        if (strideY < width) {
            throw IllegalStateException("stride")
        }
    }

    private fun waitIdle() {
        val started = SystemClock.elapsedRealtime()
        while (busy.get() && SystemClock.elapsedRealtime() - started < 200) {
            Thread.sleep(2)
        }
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
        ) {
            val view = dst.duplicate()
            val row = ByteArray(width) { AnalysisNumbers.CHROMA_NEUTRAL.toByte() }
            for (y in 0 until height) {
                view.position(y * stride)
                view.put(row)
            }
        }
    }
}
