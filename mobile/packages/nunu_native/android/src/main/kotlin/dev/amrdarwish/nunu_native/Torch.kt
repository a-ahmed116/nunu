package dev.amrdarwish.nunu_native

import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CaptureRequest
import android.os.Handler
import android.util.Range
import android.view.Surface
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import org.webrtc.VideoCapturer

object Torch {
    @Volatile private var wished = 0.0

    fun adjustable(): Boolean = false

    fun set(level: Double): Boolean {
        wished = level.coerceIn(0.0, 1.0)
        val ok = apply(wished > 0.0)
        if (!ok) wished = 0.0
        return ok
    }

    fun restore(): Boolean {
        if (wished <= 0.0) return true
        val ok = apply(true)
        if (!ok) wished = 0.0
        return ok
    }

    fun closed() {
        wished = 0.0
    }

    private fun apply(on: Boolean): Boolean {
        return try {
            val capturer = capturer() ?: return false
            val session = field(capturer, "currentSession") ?: return false
            val captureSession = field(session, "captureSession") as? CameraCaptureSession ?: return false
            val device = field(session, "cameraDevice") as? CameraDevice ?: return false
            val format = field(session, "captureFormat") ?: return false
            val fpsFactor = (field(session, "fpsUnitFactor") as? Number)?.toInt() ?: return false
            val surface = field(session, "surface") as? Surface ?: return false
            val handler = field(session, "cameraThreadHandler") as? Handler ?: return false
            val rate = field(format, "framerate") as? Range<*> ?: return false
            val min = (rate.lower as? Number)?.toInt() ?: return false
            val max = (rate.upper as? Number)?.toInt() ?: return false
            if (fpsFactor == 0) return false
            val request = device.createCaptureRequest(CameraDevice.TEMPLATE_RECORD)
            request.set(
                CaptureRequest.FLASH_MODE,
                if (on) CaptureRequest.FLASH_MODE_TORCH else CaptureRequest.FLASH_MODE_OFF,
            )
            request.set(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, Range(min / fpsFactor, max / fpsFactor))
            request.set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)
            request.set(CaptureRequest.CONTROL_AE_LOCK, false)
            request.addTarget(surface)
            captureSession.setRepeatingRequest(request.build(), null, handler)
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun capturer(): VideoCapturer? {
        val plugin = FlutterWebRTCPlugin.sharedSingleton ?: return null
        val handler = field(plugin, "methodCallHandler") ?: return null
        val gum = field(handler, "getUserMediaImpl") ?: return null
        val capturers = field(gum, "mVideoCapturers") as? Map<*, *> ?: return null
        for (raw in capturers.values) {
            val info = raw ?: continue
            val capturer = field(info, "capturer") as? VideoCapturer ?: continue
            val screen = field(info, "isScreenCapture") as? Boolean ?: continue
            if (screen) continue
            return capturer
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
