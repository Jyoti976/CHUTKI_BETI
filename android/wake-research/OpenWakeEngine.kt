package ai.chutki.chutki_beti

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import java.io.Closeable
import java.nio.FloatBuffer
import java.security.MessageDigest

/** Only accepts mono signed PCM16 at 16 kHz. Events never authorize commands. */
interface WakeWordEngine : Closeable {
    fun accept(frame: ShortArray): Boolean
    fun reset()
}

// Research module only. Keep separate from sherpa's bundled native ORT until ABI validation.
class OpenWakeEngine(load: (String) -> ByteArray) : WakeWordEngine {
    private val env = OrtEnvironment.getEnvironment()
    private val sessions = mutableListOf<OrtSession>()
    private val window = ShortArray(32000)
    private var filled = 0
    private var hits = 0
    private var cooldown = 0
    init {
        val pins = mapOf(
            "melspectrogram" to "ba2b0e0f8b7b875369a2c89cb13360ff53bac436f2895cced9f479fa65eb176f",
            "embedding_model" to "70d164290c1d095d1d4ee149bc5e00543250a7316b59f31d056cff7bd3075c1f",
            "research" to "ab1abb3ff584611364c86c3dcfec14e1a7d916dc443469a6eead85ced09f33ff"
        )
        try {
            OrtSession.SessionOptions().use { options ->
                options.setIntraOpNumThreads(1)
                for ((name, expected) in pins) {
                    val bytes = load("$name.onnx")
                    val sha = MessageDigest.getInstance("SHA-256").digest(bytes)
                    require(sha.joinToString("") { "%02x".format(it) } == expected)
                    sessions.add(env.createSession(bytes, options))
                }
            }
        } catch (e: Throwable) {
            close()
            throw e
        }
    }
    private fun infer(index: Int, input: FloatArray, vararg dims: Long): FloatArray {
        val session = sessions[index]
        try {
            OnnxTensor.createTensor(env, FloatBuffer.wrap(input), dims).use { tensor ->
                session.run(mapOf(session.inputNames.single() to tensor)).use { result ->
                    val data = (result.get(0) as OnnxTensor).floatBuffer
                    return FloatArray(data.remaining()).also { data.get(it) }
                }
            }
        } finally { input.fill(0f) }
    }
    internal fun score(pcm: ShortArray): Float {
        require(pcm.size == 32000)
        val mel = infer(0, FloatArray(pcm.size) { pcm[it].toFloat() }, 1, 32000)
        check(mel.size == 197*32)
        val stride = 76*32
        val slices = FloatArray(16*stride) { mel[(it/stride)*8*32 + it%stride]/10f + 2f }
        mel.fill(0f)
        val embeddings = infer(1, slices, 16, 76, 32, 1)
        check(embeddings.size == 16*96)
        val mean = FloatArray(96)
        for (i in embeddings.indices) mean[i%96] += embeddings[i]/16f
        embeddings.fill(0f)
        return infer(2, mean, 1, 96).single().also { check(it in 0f..1f) }
    }
    override fun accept(frame: ShortArray): Boolean {
        check(sessions.size == 3)
        require(frame.size == 1280)
        if (cooldown > 0) { cooldown--; return false }
        window.copyInto(window, 0, frame.size)
        frame.copyInto(window, window.size-frame.size)
        filled = minOf(window.size,filled+frame.size)
        if (filled < window.size) return false
        // Simple energy floor, not a speech or speaker classifier.
        if (window.count { kotlin.math.abs(it.toInt()) > 500 } < 800 || score(window) < .5f) {
            hits = 0
            return false
        }
        if (++hits < 2) return false
        reset()
        cooldown = 20
        return true
    }
    override fun reset() {
        window.fill(0)
        hits = 0
        filled = 0
        cooldown = 0
    }
    override fun close() {
        reset()
        sessions.forEach { it.close() }
        sessions.clear()
    }
}
