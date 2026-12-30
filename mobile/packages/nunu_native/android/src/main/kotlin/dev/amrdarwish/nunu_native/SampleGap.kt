package dev.amrdarwish.nunu_native

class SampleGap(private val stoppedAfterMs: Long) {
    private var lastWatchAt = 0L
    private var floorAt = 0L
    private var armed = false

    fun restart(now: Long) {
        lastWatchAt = now
        floorAt = now
        armed = true
    }

    fun stopped(now: Long, lastSampleAt: Long): Boolean {
        if (!armed) return false
        val late = now - lastWatchAt > LATE_MS
        lastWatchAt = now
        if (late) {
            floorAt = now
            return false
        }
        val last = if (lastSampleAt > floorAt) lastSampleAt else floorAt
        return now - last >= stoppedAfterMs
    }

    companion object {
        const val LATE_MS = 1500L
    }
}
