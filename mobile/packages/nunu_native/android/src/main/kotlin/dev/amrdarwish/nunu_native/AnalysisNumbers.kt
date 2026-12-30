package dev.amrdarwish.nunu_native

object AnalysisNumbers {
    const val MOTION_WIDTH = 64
    const val MOTION_HEIGHT = 48
    const val MOTION_PIXELS = MOTION_WIDTH * MOTION_HEIGHT
    const val MOTION_DIFF = 24
    const val LUMA_INTERVAL_MS = 1000L
    const val MOTION_INTERVAL_MS = 250L
    const val FRAMES_STOPPED_MS = 5000L
    const val MIC_STOPPED_MS = 3000L
    const val TEMPORAL_A_MIN = 0.25
    const val TEMPORAL_DIFF_LOW = 12
    const val TEMPORAL_DIFF_HIGH = 40
    const val TARGET_MEAN = 90.0
    const val GAIN_MIN = 1.0
    const val GAIN_MAX = 6.0
    const val GAIN_STEP = 0.05
    const val GAMMA = 1.0 / 1.4
    const val BLACK_PERCENTILE = 0.02
    const val CHROMA_NEUTRAL = 128
    const val BUDGET_MS = 25L
    const val OVER_BUDGET_FRAMES = 20
    const val LOUDNESS_WINDOW_MS = 200
    const val LOUDNESS_MIN_DB = -60.0
    const val LOUDNESS_MAX_DB = -10.0
    const val CRY_SAMPLE_RATE = 16000
    const val CRY_WINDOW = 15600
    const val CRY_HOP = 7800
    const val CRY_LABEL = 20
    const val SCORE_BUDGET_MS = 100L
    const val NIGHT_FPS = 10
    const val PCM_FULL_SCALE = 32768.0
}
