package dev.amrdarwish.nunu_native

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AsyncWebRtcCameraTest {
    @Test
    fun identifiesVideoOnlyRequests() {
        assertTrue(isVideoOnlyRequest(mapOf("audio" to false, "video" to true)))
        assertTrue(
            isVideoOnlyRequest(
                mapOf(
                    "audio" to false,
                    "video" to mapOf("facingMode" to "environment"),
                ),
            ),
        )
        assertTrue(isVideoOnlyRequest(mapOf("video" to mapOf("width" to 1280))))
        assertFalse(isVideoOnlyRequest(null))
        assertFalse(isVideoOnlyRequest(mapOf("audio" to true, "video" to true)))
        assertFalse(isVideoOnlyRequest(mapOf("audio" to mapOf("autoGainControl" to true), "video" to false)))
        assertFalse(isVideoOnlyRequest(mapOf("audio" to false, "video" to false)))
        assertFalse(isVideoOnlyRequest(mapOf("audio" to false)))
    }

    @Test
    fun parsesBabyVideoConstraints() {
        val parsed = parseVideoRequest(
            mapOf(
                "audio" to false,
                "video" to mapOf(
                    "facingMode" to "environment",
                    "width" to 1280,
                    "height" to 720,
                    "frameRate" to 24,
                ),
            ),
        )
        assertFalse(parsed.front)
        assertEquals("environment", parsed.facingMode)
        assertNull(parsed.deviceId)
        assertEquals(1280, parsed.width)
        assertEquals(720, parsed.height)
        assertEquals(24, parsed.fps)
    }

    @Test
    fun parsesIdealMandatoryAndSourceIdFallbacks() {
        val parsed = parseVideoRequest(
            mapOf(
                "video" to mapOf(
                    "facingMode" to mapOf("ideal" to "user"),
                    "width" to mapOf("ideal" to "640"),
                    "mandatory" to mapOf("minHeight" to 480, "minFrameRate" to 15),
                    "optional" to listOf(mapOf("sourceId" to "cam-2")),
                ),
            ),
        )
        assertTrue(parsed.front)
        assertEquals("user", parsed.facingMode)
        assertEquals("cam-2", parsed.deviceId)
        assertEquals(640, parsed.width)
        assertEquals(480, parsed.height)
        assertEquals(15, parsed.fps)
    }

    @Test
    fun usesDefaultsForBooleanVideoConstraint() {
        val parsed = parseVideoRequest(mapOf("video" to true))
        assertTrue(parsed.front)
        assertNull(parsed.facingMode)
        assertNull(parsed.deviceId)
        assertEquals(1280, parsed.width)
        assertEquals(720, parsed.height)
        assertEquals(30, parsed.fps)
    }
}
