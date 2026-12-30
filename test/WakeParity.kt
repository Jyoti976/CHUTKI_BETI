package ai.chutki.chutki_beti

import java.io.File

fun main(args: Array<String>) {
    val base = File(args[0])
    check(runCatching { OpenWakeEngine { byteArrayOf(1) } }.isFailure)
    OpenWakeEngine { File(base,it).readBytes() }.use { engine ->
        check(runCatching { engine.accept(ShortArray(42)) }.isFailure)
        repeat(50) {
            repeat(26) { check(!engine.accept(ShortArray(1280))) }
            engine.reset()
        }
        listOf("noise","positive","negative").forEachIndexed { i, name ->
            val bytes = File(base,"$name.pcm").readBytes()
            val pcm = ShortArray(32000)
            java.nio.ByteBuffer.wrap(bytes).order(java.nio.ByteOrder.LITTLE_ENDIAN)
                .asShortBuffer().get(pcm)
            val score = engine.score(pcm)
            check(kotlin.math.abs(score-args[i+1].toFloat()) < 0.00001)
            println("$name parity passed: $score")
            engine.reset()
            repeat(25) { check(!engine.accept(pcm.copyOfRange(it*1280,(it+1)*1280))) }
            val detected=engine.accept(ShortArray(1280))
            check(detected == (name=="positive"))
            check(!engine.accept(ShortArray(1280)))
        }
    }
}
