package dev.amrdarwish.nunu_native

import android.content.Context
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Range
import android.view.Surface
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import kotlin.math.roundToInt
import org.webrtc.VideoCapturer

fun torchStrengthLevel(level: Double, maxLevel: Int): Int {
    val max = maxLevel.coerceAtLeast(1)
    val share = ((level - 0.05) / 0.95).coerceIn(0.0, 1.0)
    val mapped = 1 + (share * (max - 1)).roundToInt()
    return mapped.coerceIn(1, max)
}

object Torch {
    @Volatile private var wished = 0.0
    @Volatile private var context: Context? = null
    private val main = Handler(Looper.getMainLooper())
    private var restoreUntil = 0L

    fun attach(context: Context) {
        this.context = context.applicationContext
    }

    fun detach() {
        main.removeCallbacks(::retryRestore)
        context = null
    }

    fun adjustable(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT < 35) return false
            val manager = context?.getSystemService(CameraManager::class.java) ?: return false
            val id = cameraId(manager) ?: return false
            val characteristics = manager.getCameraCharacteristics(id)
            if (characteristics.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) != true) return false
            val max = characteristics.get(CameraCharacteristics.FLASH_TORCH_STRENGTH_MAX_LEVEL) ?: return false
            max > 1
        } catch (_: Throwable) {
            false
        }
    }

    fun set(level: Double): Boolean {
        wished = level.coerceIn(0.0, 1.0)
        val ok = apply(wished > 0.0)
        if (!ok) wished = 0.0
        return ok
    }

    fun restore(): Boolean {
        if (wished <= 0.0) return true
        val ok = apply(true)
        if (ok) return true
        if (adjustable()) {
            restoreUntil = SystemClock.uptimeMillis() + 2000
            main.postDelayed(::retryRestore, 50)
            return false
        }
        wished = 0.0
        return false
    }

    fun closed() {
        main.removeCallbacks(::retryRestore)
        wished = 0.0
    }

    private fun retryRestore() {
        if (wished <= 0.0) return
        if (apply(true)) return
        if (SystemClock.uptimeMillis() < restoreUntil) {
            main.postDelayed(::retryRestore, 50)
        } else {
            wished = 0.0
        }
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
            if (on && adjustable()) {
                val manager = context?.getSystemService(CameraManager::class.java) ?: return false
                val strengthMax = manager
                    .getCameraCharacteristics(device.id)
                    .get(CameraCharacteristics.FLASH_TORCH_STRENGTH_MAX_LEVEL) ?: return false
                request.set(CaptureRequest.FLASH_STRENGTH_LEVEL, torchStrengthLevel(wished, strengthMax))
            }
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

    private fun cameraId(manager: CameraManager): String? {
        val device = openDevice()
        if (device != null) return device.id
        for (id in manager.cameraIdList) {
            val facing = manager.getCameraCharacteristics(id).get(CameraCharacteristics.LENS_FACING)
            if (facing == CameraCharacteristics.LENS_FACING_BACK) return id
        }
        return null
    }

    private fun openDevice(): CameraDevice? {
        val capturer = capturer() ?: return null
        val session = field(capturer, "currentSession") ?: return null
        return field(session, "cameraDevice") as? CameraDevice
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
