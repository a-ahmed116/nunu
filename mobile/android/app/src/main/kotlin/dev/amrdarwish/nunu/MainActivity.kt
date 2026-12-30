package dev.amrdarwish.nunu

import android.content.pm.ApplicationInfo
import android.content.res.Configuration
import dev.amrdarwish.nunu_native.CameraFormat
import dev.amrdarwish.nunu_native.PipController
import dev.amrdarwish.nunu_native.activityInPip
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) return
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nunu/capture-debug")
            .setMethodCallHandler { call, result ->
                if (call.method == "fps") {
                    result.success(CameraFormat.currentFps())
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onPause() {
        super.onPause()
        if (activityInPip(this)) PipController.onModeChanged(true)
        window.decorView.postDelayed({
            if (activityInPip(this)) PipController.onModeChanged(true)
        }, 400)
    }

    override fun onResume() {
        super.onResume()
        if (!activityInPip(this)) PipController.onModeChanged(false)
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        PipController.onModeChanged(isInPictureInPictureMode)
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        PipController.refresh(this)
    }
}
