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
import android.util.Log
import android.util.Range
import android.view.Surface
import com.cloudwebrtc.webrtc.FlutterWebRTCPlugin
import kotlin.math.roundToInt
import org.webrtc.CameraEnumerationAndroid
import org.webrtc.VideoCapturer

fun torchStrengthLevel(level: Double, maxLevel: Int): Int {
    val max = maxLevel.coerceAtLeast(1)
    val share = ((level - 0.05) / 0.95).coerceIn(0.0, 1.0)
    val mapped = 1 + (share * (max - 1)).roundToInt()
    return mapped.coerceIn(1, max)
}

object Torch {
    private const val TAG = "Torch"
    @Volatile private var wished = 0.0
    @Volatile private var context: Context? = null
    private val main = Handler(Looper.getMainLooper())
    private var restoreUntil = 0L
    private val retry = Runnable { retryRestore() }

    fun attach(context: Context) {
        this.context = context.applicationContext
    }

    fun detach() {
        main.removeCallbacks(retry)
        context = null
    }

    fun adjustable(): Boolean {
        return try {
            val manager = context?.getSystemService(CameraManager::class.java) ?: return false
            val id = cameraId(manager) ?: return false
            strengthMax(id) > 1
        } catch (_: Throwable) {
            false
        }
    }

    fun set(level: Double): Boolean {
        main.removeCallbacks(retry)
        wished = level.coerceIn(0.0, 1.0)
        val ok = apply(wished > 0.0)
        if (!ok) wished = 0.0
        return ok
    }

    fun restore(): Boolean {
        if (wished <= 0.0) return true
        main.removeCallbacks(retry)
        if (apply(true)) return true
        restoreUntil = SystemClock.uptimeMillis() + 2000
        main.postDelayed(retry, 50)
        return false
    }

    fun closed() {
        main.removeCallbacks(retry)
        wished = 0.0
    }

    private fun retryRestore() {
        if (wished <= 0.0) return
        if (apply(true)) return
        if (SystemClock.uptimeMillis() < restoreUntil) {
            main.postDelayed(retry, 50)
        } else {
            wished = 0.0
        }
    }

    private fun strengthMax(id: String): Int {
        if (Build.VERSION.SDK_INT < 35) return 1
        val manager = context?.getSystemService(CameraManager::class.java) ?: return 1
        val characteristics = manager.getCameraCharacteristics(id)
        if (characteristics.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) != true) return 1
        return characteristics.get(CameraCharacteristics.FLASH_TORCH_STRENGTH_MAX_LEVEL) ?: 1
    }

    private fun apply(on: Boolean): Boolean {
        return try {
            val capturer = capturer() ?: return fail("capturer")
            val session = field(capturer, "currentSession") ?: return fail("currentSession")
            val captureSession = field(session, "captureSession") as? CameraCaptureSession
                ?: return fail("captureSession")
            val device = field(session, "cameraDevice") as? CameraDevice ?: return fail("cameraDevice")
            val format = field(session, "captureFormat") as? CameraEnumerationAndroid.CaptureFormat
                ?: return fail("captureFormat")
            val fpsFactor = (field(session, "fpsUnitFactor") as? Number)?.toInt()
                ?: return fail("fpsUnitFactor")
            val surface = field(session, "surface") as? Surface ?: return fail("surface")
            val handler = field(session, "cameraThreadHandler") as? Handler
                ?: return fail("cameraThreadHandler")
            val rate = format.framerate ?: return fail("framerate")
            if (fpsFactor == 0) return fail("fpsUnitFactor")
            val request = device.createCaptureRequest(CameraDevice.TEMPLATE_RECORD)
            request.set(
                CaptureRequest.FLASH_MODE,
                if (on) CaptureRequest.FLASH_MODE_TORCH else CaptureRequest.FLASH_MODE_OFF,
            )
            if (on) {
                val maxLevel = strengthMax(device.id)
                if (maxLevel > 1) {
                    request.set(CaptureRequest.FLASH_STRENGTH_LEVEL, torchStrengthLevel(wished, maxLevel))
                }
            }
            request.set(
                CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE,
                Range(rate.min / fpsFactor, rate.max / fpsFactor),
            )
            request.set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)
            request.set(CaptureRequest.CONTROL_AE_LOCK, false)
            request.addTarget(surface)
            captureSession.setRepeatingRequest(request.build(), null, handler)
            true
        } catch (error: Throwable) {
            Log.w(TAG, error.javaClass.name)
            false
        }
    }

    private fun fail(name: String): Boolean {
        Log.w(TAG, name)
        return false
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
