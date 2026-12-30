package dev.amrdarwish.nunu_native

import android.content.Context
import org.tensorflow.lite.Interpreter
import java.io.FileInputStream
import java.nio.MappedByteBuffer
import java.nio.channels.FileChannel

interface CryModel {
    fun score(window: FloatArray): Float
    fun close()
}

class CryDetector(context: Context) : CryModel {
    private val mapped: MappedByteBuffer
    private val interpreter: Interpreter
    private val input = FloatArray(AnalysisNumbers.CRY_WINDOW)
    private val output = Array(1) { FloatArray(LABELS) }

    init {
        mapped = load(context)
        interpreter = Interpreter(mapped)
    }

    override fun score(window: FloatArray): Float {
        val n = minOf(window.size, input.size)
        for (i in 0 until n) input[i] = window[i]
        for (i in n until input.size) input[i] = 0f
        interpreter.run(input, output)
        return output[0][AnalysisNumbers.CRY_LABEL]
    }

    override fun close() {
        interpreter.close()
    }

    companion object {
        private const val LABELS = 521

        fun load(context: Context): MappedByteBuffer {
            context.assets.openFd("yamnet.tflite").use { afd ->
                FileInputStream(afd.fileDescriptor).channel.use { channel ->
                    return channel.map(
                        FileChannel.MapMode.READ_ONLY,
                        afd.startOffset,
                        afd.declaredLength,
                    )
                }
            }
        }
    }
}
