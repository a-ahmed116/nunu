package dev.amrdarwish.nunu_native

import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import org.webrtc.VideoCapturer

object CameraFormat {
    private const val DAY_FPS = 24

    fun setNight(enabled: Boolean): Boolean {
        return setFps(if (enabled) AnalysisNumbers.NIGHT_FPS else DAY_FPS)
    }

    fun currentFps(): Int? {
        return try {
            val info = cameraInfo() ?: return null
            (field(info, "fps") as? Number)?.toInt()
        } catch (_: Throwable) {
            null
        }
    }

    private fun setFps(fps: Int): Boolean {
        return try {
            val info = cameraInfo() ?: return false
            val current = (field(info, "fps") as? Number)?.toInt() ?: return false
            if (current == fps) return true
            val capturer = field(info, "capturer") as? VideoCapturer ?: return false
            val width = (field(info, "width") as? Number)?.toInt() ?: return false
            val height = (field(info, "height") as? Number)?.toInt() ?: return false
            capturer.changeCaptureFormat(width, height, fps)
            info.javaClass.getField("fps").setInt(info, fps)
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun cameraInfo(): Any? {
        val plugin = FlutterWebRTCPlugin.sharedSingleton ?: return null
        val handler = field(plugin, "methodCallHandler") ?: return null
        val gum = field(handler, "getUserMediaImpl") ?: return null
        val capturers = field(gum, "mVideoCapturers") as? Map<*, *> ?: return null
        for (raw in capturers.values) {
            val info = raw ?: continue
            field(info, "capturer") as? VideoCapturer ?: continue
            val screen = field(info, "isScreenCapture") as? Boolean ?: continue
            if (screen) continue
            return info
        }
        return null
    }

    private fun field(target: Any, name: String): Any? {
        var type: Class<*>? = target.javaClass
        while (type != null) {
            try {
                val declared = type.getDeclaredField(name)
                declared.isAccessible = true
                return declared.get(target)
            } catch (_: NoSuchFieldException) {
                type = type.superclass
            }
        }
        return null
    }
}
