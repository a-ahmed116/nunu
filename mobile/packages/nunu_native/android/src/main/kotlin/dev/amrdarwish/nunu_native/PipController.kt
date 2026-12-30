package dev.amrdarwish.nunu_native

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.graphics.Rect
import android.os.Build
import android.util.Rational
import android.view.View

object PipController {
    private const val MIN_RATIO = 0.42
    private const val MAX_RATIO = 2.39

    var listener: ((Boolean) -> Unit)? = null

    private var enabled = false
    private var ratio = Rational(9, 16)
    private var inPip = false
    private var activity: Activity? = null
    private var layoutView: View? = null
    private var layoutListener: View.OnLayoutChangeListener? = null

    fun isSupported(activity: Activity): Boolean =
        activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    fun configure(activity: Activity, autoEnter: Boolean, width: Int, height: Int) {
        enabled = autoEnter
        ratio = clampedRatio(width, height)
        update(activity)
    }

    fun setAutoEnter(activity: Activity, autoEnter: Boolean) {
        enabled = autoEnter
        update(activity)
    }

    fun refresh(activity: Activity) {
        update(activity)
    }

    fun detach() {
        layoutListener?.let { listener ->
            layoutView?.removeOnLayoutChangeListener(listener)
        }
        layoutListener = null
        layoutView = null
        activity = null
        inPip = false
    }

    fun enter(activity: Activity): Boolean =
        isSupported(activity) && activity.enterPictureInPictureMode(params(activity))

    fun onUserLeaveHint(activity: Activity) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && enabled) enter(activity)
    }

    fun onModeChanged(active: Boolean) {
        inPip = active
        listener?.invoke(active)
    }

    private fun update(activity: Activity) {
        this.activity = activity
        watchLayout(activity)
        apply(activity)
    }

    private fun apply(activity: Activity) {
        if (isSupported(activity)) activity.setPictureInPictureParams(params(activity))
    }

    private fun params(activity: Activity): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder().setAspectRatio(ratio)
        if (!inPip) sourceRect(activity)?.let { builder.setSourceRectHint(it) }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(enabled).setSeamlessResizeEnabled(true)
        }
        return builder.build()
    }

    private fun sourceRect(activity: Activity): Rect? {
        val content = activity.findViewById<View>(android.R.id.content) ?: return null
        val width = content.width
        val height = content.height
        if (width <= 0 || height <= 0) return null
        val target = ratio.numerator.toDouble() / ratio.denominator.toDouble()
        val viewRatio = width.toDouble() / height.toDouble()
        val rectWidth: Int
        val rectHeight: Int
        if (viewRatio > target) {
            rectHeight = height
            rectWidth = (height * target).toInt().coerceAtLeast(1)
        } else {
            rectWidth = width
            rectHeight = (width / target).toInt().coerceAtLeast(1)
        }
        val location = IntArray(2)
        content.getLocationInWindow(location)
        val left = location[0] + (width - rectWidth) / 2
        val top = location[1] + (height - rectHeight) / 2
        return Rect(left, top, left + rectWidth, top + rectHeight)
    }

    private fun watchLayout(activity: Activity) {
        val content = activity.findViewById<View>(android.R.id.content) ?: return
        layoutListener?.let { listener ->
            layoutView?.removeOnLayoutChangeListener(listener)
        }
        val listener = View.OnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            val current = this.activity ?: return@OnLayoutChangeListener
            if (!inPip) apply(current)
        }
        layoutListener = listener
        layoutView = content
        content.addOnLayoutChangeListener(listener)
    }

    private fun clampedRatio(width: Int, height: Int): Rational {
        if (width <= 0 || height <= 0) return Rational(9, 16)
        val value = (width.toDouble() / height).coerceIn(MIN_RATIO, MAX_RATIO)
        return Rational((value * 1000).toInt(), 1000)
    }
}
