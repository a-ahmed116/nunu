package dev.amrdarwish.nunu_native

import android.content.Context
import android.media.AudioManager
import android.media.AudioRecordingConfiguration
import android.os.Build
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
    @Volatile private var session: MicSession? = null
    private var track: LocalAudioTrack? = null
    private var clientSilenced = false
    private var stoppedSent = false
    private val stallGap = SampleGap(AnalysisNumbers.MIC_STOPPED_MS)
    private val silenceGap = SampleGap(AnalysisNumbers.MIC_STOPPED_MS)
    private var recordingCallback: AudioManager.AudioRecordingCallback? = null
    private val watch = object : Runnable {
        override fun run() {
            val current = session ?: return
            if (!current.running) return
            val now = SystemClock.elapsedRealtime()
            val stalled = stallGap.stopped(now, current.lastProcessedAt)
            val zeros = current.zerosSince
            val silenceStopped = silenceGap.stopped(now, if (zeros > 0L) zeros else now)
            val silenced = clientSilenced && zeros > 0L && silenceStopped
            current.silenced = silenced
            if ((stalled || silenced) && !stoppedSent) {
                stoppedSent = true
                emit(mapOf("type" to "micStopped"))
            }
            if (!stalled && !silenced) stoppedSent = false
            main.postDelayed(this, 500)
        }
    }

    fun start(audioTrackId: String): Boolean {
        val found = localAudioTrack(audioTrackId) ?: return false
        stop()
        val created = MicSession(
            openModel = { CryDetector(context) },
            emit = { payload -> emit(payload) },
            nowMs = { SystemClock.elapsedRealtime() },
        )
        session = created
        track = found
        stoppedSent = false
        clientSilenced = false
        val now = SystemClock.elapsedRealtime()
        stallGap.restart(now)
        silenceGap.restart(now)
        created.start()
        found.addSink(this)
        listenRecording()
        main.removeCallbacks(watch)
        main.postDelayed(watch, 500)
        return true
    }

    fun stop() {
        main.removeCallbacks(watch)
        track?.removeSink(this)
        track = null
        session?.stop()
        session = null
        stopRecording()
        clientSilenced = false
        stoppedSent = false
    }

    override fun onData(
        audioData: ByteBuffer,
        bitsPerSample: Int,
        sampleRate: Int,
        numberOfChannels: Int,
        numberOfFrames: Int,
        timestamp: Long,
    ) {
        val current = session ?: return
        if (!current.running || bitsPerSample != 16) return
        val samples = numberOfFrames * numberOfChannels
        if (samples <= 0) return
        val copy = ShortArray(samples)
        val view = audioData.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val n = min(samples, view.remaining() / 2)
        for (i in 0 until n) copy[i] = view.short
        current.offer(copy, sampleRate, numberOfChannels)
    }

    private fun listenRecording() {
        if (Build.VERSION.SDK_INT < 29) return
        val audio = context.getSystemService(AudioManager::class.java) ?: return
        applyConfigs(audio.activeRecordingConfigurations)
        val callback = object : AudioManager.AudioRecordingCallback() {
            override fun onRecordingConfigChanged(configs: MutableList<AudioRecordingConfiguration>) {
                applyConfigs(configs)
            }
        }
        recordingCallback = callback
        audio.registerAudioRecordingCallback(callback, main)
    }

    private fun applyConfigs(configs: List<AudioRecordingConfiguration>) {
        clientSilenced = configs.any { it.isClientSilenced }
    }

    private fun stopRecording() {
        val callback = recordingCallback ?: return
        recordingCallback = null
        if (Build.VERSION.SDK_INT >= 29) {
            context.getSystemService(AudioManager::class.java)
                ?.unregisterAudioRecordingCallback(callback)
        }
    }

    companion object {
        fun localAudioTrack(trackId: String): LocalAudioTrack? {
            val plugin = FlutterWebRTCPlugin.sharedSingleton ?: return null
            val track = plugin.getLocalTrack(trackId) ?: return null
            return track as? LocalAudioTrack
        }
    }
}
