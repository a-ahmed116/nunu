package dev.amrdarwish.nunu_native

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

class NunuNativePlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler,
    ActivityAware,
    PluginRegistry.UserLeaveHintListener {
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private var appContext: Context? = null
    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var sink: EventChannel.EventSink? = null
    private var oneshot: MediaPlayer? = null
    private var batteryReceiver: BroadcastReceiver? = null
    private var frames: FrameProcessor? = null
    private var mic: MicProcessor? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        Torch.attach(binding.applicationContext)
        AsyncWebRtcCamera.install(binding.applicationContext)
        methods = MethodChannel(binding.binaryMessenger, "nunu/native")
        events = EventChannel(binding.binaryMessenger, "nunu/native/events")
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
        PipController.listener = { active ->
            sink?.success(mapOf("type" to "pipChanged", "active" to active))
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        stopSounds()
        stopBattery()
        frames?.stop()
        frames = null
        mic?.stop()
        mic = null
        Torch.closed()
        Torch.detach()
        AsyncWebRtcCamera.uninstall()
        PipController.listener = null
        appContext = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        activity = binding.activity
        binding.addOnUserLeaveHintListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding?.removeOnUserLeaveHintListener(this)
        activityBinding = null
        activity = null
        PipController.detach()
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
        PipController.refresh(binding.activity)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeOnUserLeaveHintListener(this)
        activityBinding = null
        activity = null
        PipController.detach()
    }

    override fun onUserLeaveHint() {
        val current = activity ?: return
        PipController.onUserLeaveHint(current)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isPipSupported" -> {
                val current = activity
                result.success(current != null && PipController.isSupported(current))
            }
            "attachPip" -> {
                val current = activity
                if (current == null) {
                    result.success(false)
                    return
                }
                val autoEnter = call.argument<Boolean>("autoEnter") ?: false
                PipController.configure(current, autoEnter)
                result.success(PipController.isSupported(current))
            }
            "setPipAutoEnter" -> {
                val current = activity
                val enabled = call.argument<Boolean>("enabled") ?: false
                if (current != null) {
                    PipController.setAutoEnter(current, enabled)
                }
                result.success(null)
            }
            "setPipRim" -> result.success(null)
            "detachPip" -> {
                val current = activity
                if (current != null) PipController.configure(current, false)
                result.success(null)
            }
            "startService" -> {
                val context = appContext
                if (context == null) {
                    result.success(null)
                    return
                }
                val role = call.argument<String>("role")
                val title = call.argument<String>("title").orEmpty()
                try {
                    MonitorService.start(context, title, role == "baby")
                    result.success(null)
                } catch (error: RuntimeException) {
                    result.error("service", error.message, null)
                }
            }
            "stopService" -> {
                appContext?.let { MonitorService.stop(it) }
                result.success(null)
            }
            "startAnalysis" -> {
                val videoTrackId = call.argument<String>("videoTrackId").orEmpty()
                val audioTrackId = call.argument<String>("audioTrackId").orEmpty()
                if (!processor().start(videoTrackId)) {
                    result.error("no_track", "local video track missing", null)
                    return
                }
                if (audioTrackId.isEmpty()) {
                    mic?.stop()
                } else if (!microphone().start(audioTrackId)) {
                    frames?.stopKeepingNight()
                    result.error("no_track", "local audio track missing", null)
                    return
                }
                result.success(null)
            }
            "stopAnalysis" -> {
                frames?.stop()
                mic?.stop()
                Torch.closed()
                result.success(null)
            }
            "setNightProcessing" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                processor().setNight(enabled)
                result.success(null)
            }
            "setNightExposure" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                val ok = CameraFormat.setNight(enabled)
                if (!ok) {
                    sink?.success(
                        mapOf(
                            "type" to "pipNote",
                            "line" to "night exposure failed ${CameraFormat.lastFailure ?: "format"}",
                        ),
                    )
                }
                frames?.restartWatch()
                Torch.restore()
                result.success(ok)
            }
            "isTorchAdjustable" -> result.success(Torch.adjustable())
            "setTorchLevel" -> {
                val level = call.argument<Double>("level") ?: 0.0
                result.success(Torch.set(level))
            }
            "play" -> {
                playSound(call.argument<String>("sound").orEmpty())
                result.success(null)
            }
            "setKeepScreenOn" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                val window = activity?.window
                if (window != null) {
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                }
                result.success(null)
            }
            "setScreenBrightness" -> {
                val window = activity?.window
                if (window != null) {
                    val params = window.attributes
                    val value = call.argument<Double>("value")
                    params.screenBrightness = when {
                        value == null -> WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                        value < 0.01 -> 0.01f
                        else -> value.toFloat()
                    }
                    window.attributes = params
                }
                result.success(null)
            }
            "watchBattery" -> {
                val enabled = call.argument<Boolean>("enabled") ?: false
                if (enabled) startBattery() else stopBattery()
                result.success(null)
            }
            "openAppSettings" -> {
                val current = activity
                val context = appContext
                if (current != null && context != null) {
                    val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    intent.data = Uri.fromParts("package", context.packageName, null)
                    current.startActivity(intent)
                }
                result.success(null)
            }
            "isLocalNetworkDenied" -> result.success(false)
            else -> result.notImplemented()
        }
    }

    private fun processor(): FrameProcessor {
        val existing = frames
        if (existing != null) return existing
        val created = FrameProcessor { payload ->
            sink?.success(payload)
        }
        frames = created
        return created
    }

    private fun microphone(): MicProcessor {
        val existing = mic
        if (existing != null) return existing
        val context = appContext ?: throw IllegalStateException("no context")
        val created = MicProcessor(context) { payload ->
            sink?.success(payload)
        }
        mic = created
        return created
    }

    private fun playSound(sound: String) {
        val context = appContext ?: return
        when (sound) {
            "chime" -> {
                oneshot?.release()
                oneshot = player(context, "chime.wav")
            }
            "battery" -> {
                oneshot?.release()
                oneshot = player(context, "battery.wav")
            }
        }
    }

    private fun player(context: Context, asset: String): MediaPlayer? {
        val player = MediaPlayer()
        return try {
            val fd = context.assets.openFd(asset)
            player.apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                setDataSource(fd.fileDescriptor, fd.startOffset, fd.length)
                prepare()
                start()
            }
        } catch (_: Exception) {
            player.release()
            null
        }
    }

    private fun stopSounds() {
        oneshot?.release()
        oneshot = null
    }

    private fun startBattery() {
        val context = appContext ?: return
        if (batteryReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(ctx: Context?, intent: Intent?) {
                emitBattery(intent)
            }
        }
        batteryReceiver = receiver
        val sticky = context.registerReceiver(receiver, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        emitBattery(sticky)
    }

    private fun stopBattery() {
        val context = appContext ?: return
        batteryReceiver?.let {
            try {
                context.unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        batteryReceiver = null
    }

    private fun emitBattery(intent: Intent?) {
        if (intent == null) return
        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
        val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL
        val value = if (level >= 0 && scale > 0) level.toDouble() / scale.toDouble() else null
        sink?.success(
            mapOf(
                "type" to "battery",
                "level" to value,
                "charging" to charging,
            ),
        )
    }
}
