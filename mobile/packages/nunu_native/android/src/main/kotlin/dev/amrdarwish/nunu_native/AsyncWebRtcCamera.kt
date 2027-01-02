package dev.amrdarwish.nunu_native

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.camera2.CameraManager
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import com.cloudwebrtc.webrtc.GetUserMediaImpl
import com.cloudwebrtc.webrtc.MethodCallHandlerImpl
import com.cloudwebrtc.webrtc.utils.EglUtils
import com.cloudwebrtc.webrtc.video.LocalVideoTrack
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.webrtc.Camera1Capturer
import org.webrtc.Camera1Enumerator
import org.webrtc.Camera1Helper
import org.webrtc.Camera2Capturer
import org.webrtc.Camera2Enumerator
import org.webrtc.Camera2Helper
import org.webrtc.CameraEnumerator
import org.webrtc.CameraVideoCapturer
import org.webrtc.HighSpeedCamera2Capturer
import org.webrtc.MediaStream
import org.webrtc.PeerConnectionFactory
import org.webrtc.Size
import org.webrtc.SurfaceTextureHelper
import org.webrtc.VideoCapturer
import org.webrtc.VideoSource
import org.webrtc.VideoTrack
import java.lang.reflect.Field
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.roundToInt

data class VideoOpenRequest(
    val front: Boolean,
    val facingMode: String?,
    val deviceId: String?,
    val width: Int,
    val height: Int,
    val fps: Int,
)

fun isVideoOnlyRequest(constraints: Map<*, *>?): Boolean {
    if (constraints == null) return false
    val audio = constraints["audio"]
    if (audio != null && audio != false) return false
    val video = constraints["video"] ?: return false
    return video == true || video is Map<*, *>
}

fun parseVideoRequest(constraints: Map<*, *>): VideoOpenRequest {
    val videoMap = constraints["video"] as? Map<*, *>
    val mandatory = videoMap?.get("mandatory") as? Map<*, *>
    val facingMode = constrainString(videoMap, "facingMode")
    val front = facingMode == null || facingMode != "environment"
    val deviceId = sourceIdConstraint(videoMap)
    val width = constrainInt(videoMap, "width")
        ?: constrainInt(mandatory, "minWidth")
        ?: 1280
    val height = constrainInt(videoMap, "height")
        ?: constrainInt(mandatory, "minHeight")
        ?: 720
    val fps = constrainInt(videoMap, "frameRate")
        ?: constrainInt(mandatory, "minFrameRate")
        ?: 30
    return VideoOpenRequest(
        front = front,
        facingMode = facingMode,
        deviceId = deviceId,
        width = width,
        height = height,
        fps = fps,
    )
}

private fun constrainString(map: Map<*, *>?, key: String): String? {
    val value = map?.get(key) ?: return null
    if (value is String) return value
    if (value is Map<*, *>) {
        val exact = value["exact"] as? String
        if (exact != null) return exact
        return value["ideal"] as? String
    }
    return null
}

private fun constrainInt(map: Map<*, *>?, key: String): Int? {
    val value = map?.get(key) ?: return null
    return when (value) {
        is Int -> value
        is Number -> value.toDouble().roundToInt()
        is String -> value.toIntOrNull() ?: value.toDoubleOrNull()?.roundToInt()
        is Map<*, *> -> constrainInt(value, "ideal")
        else -> null
    }
}

private fun sourceIdConstraint(map: Map<*, *>?): String? {
    val deviceId = constrainString(map, "deviceId")
    if (deviceId != null) return deviceId
    val optional = map?.get("optional") as? List<*> ?: return null
    for (entry in optional) {
        val item = entry as? Map<*, *> ?: continue
        val sourceId = item["sourceId"] as? String
        if (sourceId != null) return sourceId
    }
    return null
}

object AsyncWebRtcCamera {
    private val main = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "nunu-camera-open").apply { isDaemon = true }
    }
    private val generation = AtomicInteger(0)
    private var appContext: Context? = null
    private var inFlight = false

    fun install(context: Context) {
        appContext = context.applicationContext
        generation.incrementAndGet()
        inFlight = false
        val plugin = FlutterWebRTCPlugin.sharedSingleton ?: return
        val methodChannel = readField(plugin, "methodChannel") as? MethodChannel ?: return
        val handler = readField(plugin, "methodCallHandler") as? MethodCallHandlerImpl ?: return
        methodChannel.setMethodCallHandler { call, result ->
            if (!tryHandle(call, result, handler)) {
                handler.onMethodCall(call, result)
            }
        }
    }

    fun uninstall() {
        generation.incrementAndGet()
        inFlight = false
        appContext = null
    }

    private fun tryHandle(
        call: MethodCall,
        result: MethodChannel.Result,
        handler: MethodCallHandlerImpl,
    ): Boolean {
        if (call.method != "getUserMedia" || inFlight) return false
        val context = appContext ?: return false
        val constraints = call.argument<Map<*, *>>("constraints")
        if (!isVideoOnlyRequest(constraints)) return false
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val factory = handler.peerConnectionFactory ?: return false
        val gum = readField(handler, "getUserMediaImpl") as? GetUserMediaImpl ?: return false
        val capturers = videoCapturers(gum) ?: return false
        val helpers = surfaceTextureHelpers(gum) ?: return false
        if (capturers.isNotEmpty()) return false

        val request = parseVideoRequest(constraints!!)
        val streamId = handler.nextStreamUUID
        val trackId = handler.nextTrackUUID
        val mediaStream = factory.createLocalMediaStream(streamId) ?: return false
        val gen = generation.get()
        inFlight = true

        executor.execute {
            openOnWorker(
                context = context,
                handler = handler,
                gum = gum,
                factory = factory,
                capturers = capturers,
                helpers = helpers,
                mediaStream = mediaStream,
                streamId = streamId,
                trackId = trackId,
                request = request,
                gen = gen,
                result = result,
            )
        }
        return true
    }

    private fun openOnWorker(
        context: Context,
        handler: MethodCallHandlerImpl,
        gum: GetUserMediaImpl,
        factory: PeerConnectionFactory,
        capturers: MutableMap<String, GetUserMediaImpl.VideoCapturerInfoEx>,
        helpers: MutableMap<String, SurfaceTextureHelper>,
        mediaStream: MediaStream,
        streamId: String,
        trackId: String,
        request: VideoOpenRequest,
        gen: Int,
        result: MethodChannel.Result,
    ) {
        var capturer: VideoCapturer? = null
        var helper: SurfaceTextureHelper? = null
        var videoSource: VideoSource? = null
        var track: VideoTrack? = null
        try {
            val enumerator: CameraEnumerator =
                if (Camera2Enumerator.isSupported(context)) {
                    Camera2Enumerator(context)
                } else {
                    Camera1Enumerator(false)
                }
            val selected = selectCapturer(enumerator, request.front, request.deviceId)
            if (selected == null) {
                disposePartial(capturer, helper, track, videoSource, mediaStream)
                failOnMain(gen, result)
                return
            }
            val chosenId = selected.first
            capturer = selected.second
            val resolvedFacing = request.facingMode ?: when {
                enumerator.isFrontFacing(chosenId) -> "user"
                enumerator.isBackFacing(chosenId) -> "environment"
                else -> null
            }
            videoSource = factory.createVideoSource(false)
            helper = SurfaceTextureHelper.create(
                "nunu_texture_camera_thread",
                EglUtils.getRootEglBaseContext(),
            )
            if (helper == null) {
                disposePartial(capturer, helper, track, videoSource, mediaStream)
                failOnMain(gen, result)
                return
            }
            if (capturer is Camera2Capturer &&
                HighSpeedCamera2Capturer.isSupported(
                    context,
                    chosenId,
                    request.width,
                    request.height,
                    request.fps,
                )
            ) {
                capturer = HighSpeedCamera2Capturer(context, chosenId, noOpEvents)
            }
            capturer.initialize(helper, context, videoSource.capturerObserver)
            val actualSize = actualCaptureSize(context, capturer, chosenId, request.width, request.height)
            val actualWidth = actualSize?.width ?: request.width
            val actualHeight = actualSize?.height ?: request.height
            capturer.startCapture(request.width, request.height, request.fps)

            track = factory.createVideoTrack(trackId, videoSource)
            mediaStream.addTrack(track)
            val localTrack = LocalVideoTrack(track)
            videoSource.setVideoProcessor(localTrack)

            val info = GetUserMediaImpl.VideoCapturerInfoEx().apply {
                width = actualWidth
                height = actualHeight
                fps = request.fps
                this.capturer = capturer
                cameraName = chosenId
                this.videoSource = videoSource
                facingMode = resolvedFacing
                isScreenCapture = false
            }

            val settings = HashMap<String, Any>()
            settings["deviceId"] = chosenId
            settings["kind"] = "videoinput"
            settings["width"] = actualWidth
            settings["height"] = actualHeight
            settings["frameRate"] = request.fps
            if (resolvedFacing != null) settings["facingMode"] = resolvedFacing

            val trackMap = HashMap<String, Any>()
            trackMap["enabled"] = track.enabled()
            trackMap["id"] = track.id()
            trackMap["kind"] = "video"
            trackMap["label"] = track.id()
            trackMap["readyState"] = track.state().toString()
            trackMap["remote"] = false
            trackMap["settings"] = settings

            val payload = HashMap<String, Any>()
            payload["streamId"] = streamId
            payload["audioTracks"] = ArrayList<Any>()
            payload["videoTracks"] = arrayListOf(trackMap)

            val openedCapturer = capturer
            val openedHelper = helper
            val openedSource = videoSource
            val openedTrack = track
            main.post {
                if (generation.get() != gen) {
                    executor.execute {
                        disposePartial(openedCapturer, openedHelper, openedTrack, openedSource, mediaStream)
                    }
                    return@post
                }
                inFlight = false
                setField(gum, "isFacing", request.front)
                capturers[trackId] = info
                helpers[trackId] = openedHelper
                handler.putLocalTrack(trackId, localTrack)
                handler.putLocalStream(streamId, mediaStream)
                result.success(payload)
            }
        } catch (_: Throwable) {
            disposePartial(capturer, helper, track, videoSource, mediaStream)
            failOnMain(gen, result)
        }
    }

    private fun failOnMain(gen: Int, result: MethodChannel.Result) {
        main.post {
            if (generation.get() == gen) {
                inFlight = false
            }
            result.error("getUserMedia", "getUserMedia(): Failed to create new track.", null)
        }
    }

    private fun selectCapturer(
        enumerator: CameraEnumerator,
        front: Boolean,
        sourceId: String?,
    ): Pair<String, VideoCapturer>? {
        val names = enumerator.deviceNames
        if (!sourceId.isNullOrEmpty()) {
            for (name in names) {
                if (name == sourceId) {
                    val found = enumerator.createCapturer(name, noOpEvents)
                    if (found != null) return name to found
                    break
                }
            }
        }
        for (name in names) {
            if (enumerator.isFrontFacing(name) == front) {
                val found = enumerator.createCapturer(name, noOpEvents)
                if (found != null) return name to found
            }
        }
        if (names.isNotEmpty()) {
            val found = enumerator.createCapturer(names[0], noOpEvents)
            if (found != null) return names[0] to found
        }
        return null
    }

    private fun actualCaptureSize(
        context: Context,
        capturer: VideoCapturer,
        deviceId: String,
        width: Int,
        height: Int,
    ): Size? {
        return when (capturer) {
            is Camera1Capturer -> {
                val index = Camera1Helper.getCameraId(deviceId)
                Camera1Helper.findClosestCaptureFormat(index, width, height)
            }
            is Camera2Capturer -> {
                val manager = context.getSystemService(Context.CAMERA_SERVICE) as? CameraManager
                    ?: return null
                Camera2Helper.findClosestCaptureFormat(manager, deviceId, width, height)
            }
            else -> null
        }
    }

    private fun disposePartial(
        capturer: VideoCapturer?,
        helper: SurfaceTextureHelper?,
        track: VideoTrack?,
        videoSource: VideoSource?,
        mediaStream: MediaStream,
    ) {
        try {
            if (track != null) mediaStream.removeTrack(track)
        } catch (_: Throwable) {
        }
        try {
            capturer?.stopCapture()
        } catch (_: Throwable) {
        }
        try {
            capturer?.dispose()
        } catch (_: Throwable) {
        }
        try {
            helper?.stopListening()
            helper?.dispose()
        } catch (_: Throwable) {
        }
        try {
            track?.dispose()
        } catch (_: Throwable) {
        }
        try {
            videoSource?.dispose()
        } catch (_: Throwable) {
        }
        try {
            mediaStream.dispose()
        } catch (_: Throwable) {
        }
    }

    @Suppress("UNCHECKED_CAST")
    private fun videoCapturers(gum: GetUserMediaImpl): MutableMap<String, GetUserMediaImpl.VideoCapturerInfoEx>? {
        return readField(gum, "mVideoCapturers") as? MutableMap<String, GetUserMediaImpl.VideoCapturerInfoEx>
    }

    @Suppress("UNCHECKED_CAST")
    private fun surfaceTextureHelpers(gum: GetUserMediaImpl): MutableMap<String, SurfaceTextureHelper>? {
        return readField(gum, "mSurfaceTextureHelpers") as? MutableMap<String, SurfaceTextureHelper>
    }

    private fun readField(target: Any, name: String): Any? {
        return findField(target.javaClass, name)?.get(target)
    }

    private fun setField(target: Any, name: String, value: Any?) {
        try {
            findField(target.javaClass, name)?.set(target, value)
        } catch (_: Throwable) {
        }
    }

    private fun findField(start: Class<*>, name: String): Field? {
        var type: Class<*>? = start
        while (type != null) {
            try {
                val field = type.getDeclaredField(name)
                field.isAccessible = true
                return field
            } catch (_: NoSuchFieldException) {
                type = type.superclass
            }
        }
        return null
    }

    private val noOpEvents = object : CameraVideoCapturer.CameraEventsHandler {
        override fun onCameraError(errorDescription: String?) {}
        override fun onCameraDisconnected() {}
        override fun onCameraFreezed(errorDescription: String?) {}
        override fun onCameraOpening(cameraName: String?) {}
        override fun onFirstFrameAvailable() {}
        override fun onCameraClosed() {}
    }
}
