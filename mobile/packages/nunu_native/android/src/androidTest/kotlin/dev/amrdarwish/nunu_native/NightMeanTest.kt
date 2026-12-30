package dev.amrdarwish.nunu_native

import android.os.SystemClock
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.webrtc.JavaI420Buffer
import org.webrtc.PeerConnectionFactory
import org.webrtc.VideoFrame
import java.util.concurrent.CopyOnWriteArrayList

@RunWith(AndroidJUnit4::class)
class NightMeanTest {
    @Before
    fun loadWebrtc() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        PeerConnectionFactory.initialize(
            PeerConnectionFactory.InitializationOptions.builder(context).createInitializationOptions(),
        )
    }

    @Test
    fun darkFrameWithNightOnReportsRawMean() {
        val events = CopyOnWriteArrayList<Map<String, Any?>>()
        val processor = FrameProcessor { events.add(it) }
        setFlag(processor, "running", true)
        processor.setNight(true)

        var lastProcessed: VideoFrame? = null
        val end = SystemClock.elapsedRealtime() + 2500
        while (SystemClock.elapsedRealtime() < end) {
            val buffer = JavaI420Buffer.allocate(64, 48)
            fillDark(buffer.dataY, buffer.strideY, 64, 48)
            fill(buffer.dataU, buffer.strideU, 32, 24, 128)
            fill(buffer.dataV, buffer.strideV, 32, 24, 128)
            val frame = VideoFrame(buffer, 0, 0)
            val processed = processor.onFrame(frame)
            invokeReadFrame(processor, processed)
            if (processed !== frame) frame.release()
            lastProcessed?.let { if (it !== processed) it.release() }
            lastProcessed = processed
            Thread.sleep(40)
        }

        val deadline = System.currentTimeMillis() + 2000
        while (System.currentTimeMillis() < deadline && events.none { it["type"] == "luma" }) {
            Thread.sleep(20)
        }
        val luma = events.last { it["type"] == "luma" }
        val mean = (luma["mean"] as Number).toDouble()
        val outgoing = lastProcessed ?: throw AssertionError("no processed frame")
        try {
            assertEquals(20.0, mean, 0.5)
            assertTrue("night must brighten the outgoing frame", meanOf(outgoing) > 40.0)
        } finally {
            outgoing.release()
        }
    }

    private fun invokeReadFrame(processor: FrameProcessor, frame: VideoFrame) {
        try {
            val method = FrameProcessor::class.java.getDeclaredMethod("readFrame", VideoFrame::class.java)
            method.isAccessible = true
            method.invoke(processor, frame)
        } catch (_: NoSuchMethodException) {
        }
    }

    private fun setFlag(target: Any, name: String, value: Boolean) {
        val field = target.javaClass.getDeclaredField(name)
        field.isAccessible = true
        field.setBoolean(target, value)
    }

    private fun fillDark(buffer: java.nio.ByteBuffer, stride: Int, width: Int, height: Int) {
        for (y in 0 until height) {
            for (x in 0 until width) {
                val value = 10 + (x * 20) / (width - 1)
                buffer.put(y * stride + x, value.toByte())
            }
        }
    }

    private fun fill(buffer: java.nio.ByteBuffer, stride: Int, width: Int, height: Int, value: Int) {
        for (y in 0 until height) {
            for (x in 0 until width) {
                buffer.put(y * stride + x, value.toByte())
            }
        }
    }

    private fun meanOf(frame: VideoFrame): Double {
        val src = frame.buffer.toI420() ?: return 0.0
        try {
            var sum = 0L
            val y = src.dataY
            for (row in 0 until src.height) {
                for (col in 0 until src.width) {
                    sum += y.get(row * src.strideY + col).toInt() and 0xFF
                }
            }
            return sum.toDouble() / (src.width * src.height)
        } finally {
            src.release()
        }
    }
}
