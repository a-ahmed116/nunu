package dev.amrdarwish.nunu_native

class CryWindow {
    private val buf = FloatArray(AnalysisNumbers.CRY_WINDOW)
    private var filled = 0
    private var hopFilled = 0
    private var skipNext = false

    fun push(samples: FloatArray, count: Int, onWindow: (FloatArray) -> Unit) {
        var i = 0
        while (i < count) {
            val take = minOf(AnalysisNumbers.CRY_WINDOW - filled, count - i)
            for (k in 0 until take) buf[filled + k] = samples[i + k]
            filled += take
            hopFilled += take
            i += take
            if (filled == AnalysisNumbers.CRY_WINDOW && hopFilled >= AnalysisNumbers.CRY_HOP) {
                if (skipNext) {
                    skipNext = false
                } else {
                    onWindow(buf.copyOf())
                }
                hopFilled = 0
                val keep = AnalysisNumbers.CRY_WINDOW - AnalysisNumbers.CRY_HOP
                for (k in 0 until keep) buf[k] = buf[k + AnalysisNumbers.CRY_HOP]
                filled = keep
            }
        }
    }

    fun noteScoreMs(ms: Long) {
        if (ms > AnalysisNumbers.SCORE_BUDGET_MS) skipNext = true
    }
}
