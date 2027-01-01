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

    private var player: android.media.AudioTrack? = null

    fun play(encoded: String) {
        check(!activity.getSystemService(KeyguardManager::class.java).isDeviceLocked)
        cancel()
        val data = android.util.Base64.decode(encoded, android.util.Base64.NO_WRAP)
        try {
            require(data.size == 128000)
            val track = android.media.AudioTrack.Builder()
                .setAudioAttributes(android.media.AudioAttributes.Builder()
                    .setUsage(android.media.AudioAttributes.USAGE_MEDIA)
                    .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SPEECH).build())
                .setAudioFormat(AudioFormat.Builder().setSampleRate(16000)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT).build())
                .setBufferSizeInBytes(data.size)
                .setTransferMode(android.media.AudioTrack.MODE_STATIC).build()
            player=track
            check(track.write(data,0,data.size)==data.size)
            track.play()
            activity.window.decorView.postDelayed({
                if(player===track) cancel()
            },4200)
        } finally { data.fill(0) }
    }

    private var command: CommandSpeech? = null

    fun cancel() {
        player?.release()
        player=null
        epoch.incrementAndGet()
        if (android.os.Build.VERSION.SDK_INT >= 33) command?.close(null)
        runCatching { recorder?.stop() }
    }

    fun sample(reply: MethodChannel.Result, enrolling: Boolean, language: String? = null) {
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 96)
            reply.error("permission","Grant microphone access, then retry",null)
            return
        }
        val generation = epoch.get()
        check(pending.compareAndSet(false,true))
        Thread {
            // Enrollment remains exactly four seconds. Commands can end after a pause.
            val pcm=ShortArray(if(language==null) 64000 else 16000*15)
            var recorded=0
            var wave=FloatArray(0)
            val result=runCatching {
                val size=AudioRecord.getMinBufferSize(16000,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT)
                check(size>0)
                val mic=AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,16000,AudioFormat.CHANNEL_IN_MONO,AudioFormat.ENCODING_PCM_16BIT,maxOf(size,8192))
                try {
                    recorder=mic
                    check(generation==epoch.get())
                    mic.startRecording()
                    var n=0
                    var lastSpeech=0
                    var activeFrames=0
                    while(n<pcm.size){
                        check(generation==epoch.get())
                        val got=mic.read(pcm,n,minOf(1600,pcm.size-n))
                        check(got>0)
                        if(language!=null){
                            var energy=0.0
                            for(i in n until n+got) energy+=pcm[i].toDouble()*pcm[i]
                            if(energy/got>180.0*180.0){
                                lastSpeech=n+got
                                activeFrames+=got
                            }
                        }
                        n+=got
                        if(language!=null && activeFrames>=6400 && n>=32000 && n-lastSpeech>=24000) break
                    }
                    recorded=n
                    if(language!=null && n==pcm.size && n-lastSpeech<8000){
                        throw IllegalArgumentException("utterance_too_long")
                    }
                    wave=FloatArray(n)

                } finally {
                    recorder=null
                    mic.release()
                }
                check(generation==epoch.get() && !activity.getSystemService(KeyguardManager::class.java).isDeviceLocked)
                val digest=MessageDigest.getInstance("SHA-256")
                var voiced=0
                var clipped=0
                val peaks=IntArray(32)
                for(i in 0 until recorded){
                    val s=pcm[i].toInt()
                    digest.update(s.toByte())
                    digest.update((s shr 8).toByte())
                    wave[i]=s/32768f
                    val magnitude=kotlin.math.abs(s)
                    if(magnitude>350) voiced++
                    if(magnitude>=32760) clipped++
                    val bin=i*32/recorded
                    peaks[bin]=maxOf(peaks[bin],magnitude)
                }
                check(voiced>2000 && clipped<640)
                val model=SpeakerEmbeddingExtractor(activity.assets,SpeakerEmbeddingExtractorConfig("speaker.onnx",2,false,"cpu"))
                try{
                    val stream=model.createStream()
                    try {
                        stream.acceptWaveform(wave,16000)
                        stream.inputFinished()
                        check(model.isReady(stream))
                        val vec=model.compute(stream)
                        check(vec.size==256 && vec.all{it.isFinite()})
                        val sample = mutableMapOf<String,Any>("levels" to peaks.map { it*100/32768 },
                            "vector" to vec.map{it.toDouble()},
                            "model" to "wespeaker-resnet34-LM-f0c48c29",
                            "digest" to android.util.Base64.encodeToString(digest.digest(),2))
                        vec.fill(0f)
                        if(enrolling){
                        val raw = java.nio.ByteBuffer.allocate(recorded*2).order(java.nio.ByteOrder.LITTLE_ENDIAN)
                        raw.asShortBuffer().put(pcm,0,recorded)
                        sample["audio"] = android.util.Base64.encodeToString(raw.array(),2)
                        raw.array().fill(0)
                        }
                        sample
                    } finally {stream.release()}
                } finally {model.release()}
            }
            val audio = if (language != null && result.isSuccess && android.os.Build.VERSION.SDK_INT >= 33) {
                java.nio.ByteBuffer.allocate(recorded*2).order(java.nio.ByteOrder.LITTLE_ENDIAN)
                    .apply { asShortBuffer().put(pcm,0,recorded) }.array()
            } else null
            pcm.fill(0)
            wave.fill(0f)
            activity.runOnUiThread {
                fun complete(text: String?) {
                    pending.set(false)
                    val sample = result.getOrNull()
                    if (generation!=epoch.get() || sample==null ||
                        activity.getSystemService(KeyguardManager::class.java).isDeviceLocked ||
                        activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO)!=PackageManager.PERMISSION_GRANTED) {
                        reply.error(if(result.exceptionOrNull()?.message=="utterance_too_long") "too_long" else "sample","Canceled or unclear audio",null)
                    } else {
                        if(text!=null) sample["transcript"]=text
                        reply.success(sample)
                    }
                }
                if(android.os.Build.VERSION.SDK_INT >= 33 && generation==epoch.get() &&
                    language!=null && audio!=null && !activity.getSystemService(KeyguardManager::class.java).isDeviceLocked) {
                    val session = CommandSpeech(activity) { text -> command=null; complete(text) }
                    command=session
                    session.start(audio,language)
                } else {
                    audio?.fill(0)
                    complete(null)
                }
            }
        }.start()
    }
}
