package dev.amrdarwish.nunu_native

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.os.Build
import android.util.Rational

object PipController {
    private const val MIN_RATIO = 0.42
    private const val MAX_RATIO = 2.39

    var listener: ((Boolean) -> Unit)? = null

    private var enabled = false
    private var ratio = Rational(9, 16)

    fun isSupported(activity: Activity): Boolean =
        activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    fun configure(activity: Activity, autoEnter: Boolean, width: Int, height: Int) {
        enabled = autoEnter
        ratio = clampedRatio(width, height)
        if (isSupported(activity)) activity.setPictureInPictureParams(params())
    }

    fun setAutoEnter(activity: Activity, autoEnter: Boolean) {
        enabled = autoEnter
        if (isSupported(activity)) activity.setPictureInPictureParams(params())
    }

    fun enter(activity: Activity): Boolean =
        isSupported(activity) && activity.enterPictureInPictureMode(params())

    fun onUserLeaveHint(activity: Activity) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && enabled) enter(activity)
    }

    fun onModeChanged(active: Boolean) {
        listener?.invoke(active)
    }

    private fun params(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder().setAspectRatio(ratio)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(enabled).setSeamlessResizeEnabled(true)
        }
        return builder.build()
    }

    private fun clampedRatio(width: Int, height: Int): Rational {
        if (width <= 0 || height <= 0) return Rational(9, 16)
        val value = (width.toDouble() / height).coerceIn(MIN_RATIO, MAX_RATIO)
        return Rational((value * 1000).toInt(), 1000)
    }
}
