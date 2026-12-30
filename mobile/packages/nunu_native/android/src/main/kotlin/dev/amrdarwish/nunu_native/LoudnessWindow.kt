package dev.amrdarwish.nunu_native

class LoudnessWindow(sampleRate: Int) {
    private val need = sampleRate * AnalysisNumbers.LOUDNESS_WINDOW_MS / 1000
    private val buf = FloatArray(need.coerceAtLeast(1))
    private var filled = 0

    fun push(mono: FloatArray, count: Int, emit: (Double) -> Unit) {
        if (need <= 0) return
        var i = 0
        while (i < count) {
            val take = minOf(need - filled, count - i)
            for (k in 0 until take) buf[filled + k] = mono[i + k]
            filled += take
            i += take
            if (filled >= need) {
                emit(AudioMath.loudnessOf(buf, need))
                filled = 0
            }
        }
    }
}
