package ai.chutki.chutki_beti

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import com.k2fsa.sherpa.onnx.SpeakerEmbeddingExtractor
import com.k2fsa.sherpa.onnx.SpeakerEmbeddingExtractorConfig
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

class Voice(private val activity: Activity) {
    private val epoch = AtomicInteger()
    private val pending = AtomicBoolean()
    @Volatile private var recorder: AudioRecord? = null

    fun cancel() {
        epoch.incrementAndGet()
        runCatching { recorder?.stop() }
    }

    fun sample(reply: MethodChannel.Result) {
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 96)
            reply.error("permission","Grant microphone access, then retry",null)
            return
        }
        val generation = epoch.get()
        check(pending.compareAndSet(false,true))
        Thread {
            val pcm=ShortArray(64000)
            val wave=FloatArray(pcm.size)
            val result=runCatching {
                val size=AudioRecord.getMinBufferSize(16000,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT)
                check(size>0)
                val mic=AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,16000,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT,maxOf(size,8192))
                try {
                    recorder=mic
                    check(generation==epoch.get())
                    mic.startRecording()
                    var n=0
                    while(n<pcm.size){
                        check(generation==epoch.get())
                        val got=mic.read(pcm,n,minOf(1600,pcm.size-n))
                        check(got>0)
                        n+=got
                    }
                } finally {
                    recorder=null
                    mic.release()
                }
                check(generation==epoch.get() && !activity.getSystemService(KeyguardManager::class.java).isDeviceLocked)
                val digest=MessageDigest.getInstance("SHA-256")
                var voiced=0
                for(i in pcm.indices){
                    val s=pcm[i].toInt()
                    digest.update(s.toByte())
                    digest.update((s shr 8).toByte())
                    wave[i]=s/32768f
                    if(kotlin.math.abs(s)>350) voiced++
                }
                check(voiced>2000)
                val model=SpeakerEmbeddingExtractor(activity.assets,SpeakerEmbeddingExtractorConfig("speaker.onnx",2,false,"cpu"))
                try{
                    val stream=model.createStream()
                    try {
                        stream.acceptWaveform(wave,16000)
                        stream.inputFinished()
                        check(model.isReady(stream))
                        val vec=model.compute(stream)
                        check(vec.size==256 && vec.all{it.isFinite()})
                        mapOf("vector" to vec.map{it.toDouble()},"digest" to android.util.Base64.encodeToString(digest.digest(),2))
                    } finally {stream.release()}
                } finally {model.release()}
            }
            pcm.fill(0)
            wave.fill(0f)
            activity.runOnUiThread {
                pending.set(false)
                if(generation==epoch.get() && result.isSuccess) reply.success(result.getOrNull())
                else reply.error("sample","Canceled or unclear audio",null)
            }
        }.start()
    }
}
