package ai.chutki.chutki_beti

import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import android.media.AudioFormat
import android.os.*
import android.speech.*
import java.util.concurrent.atomic.AtomicBoolean

// Transcribe the same short utterance locally. Android engines can ignore
// EXTRA_AUDIO_SOURCE, so the transcript is only a draft, never authority.
@androidx.annotation.RequiresApi(33)
class CommandSpeech(private val activity: Activity, private val finish: (String?) -> Unit) : RecognitionListener {
    private var engine: SpeechRecognizer? = null
    private var read: ParcelFileDescriptor? = null
    private var write: ParcelFileDescriptor? = null
    private var closed = false
    private val fed = AtomicBoolean()
    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { close(null) }

    fun start(pcm: ByteArray, language: String) {
        try {
            check(SpeechRecognizer.isOnDeviceRecognitionAvailable(activity))
            val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
            engine = recognizer
            recognizer.setRecognitionListener(this)
            val pipe = ParcelFileDescriptor.createPipe()
            read = pipe[0]
            write = pipe[1]
            val input = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE,language)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE,true)
                .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE,pipe[0])
                .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING,AudioFormat.ENCODING_PCM_16BIT)
                .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE,16000)
                .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT,1)
            handler.postDelayed(timeout,10000)
            recognizer.startListening(input)
            Thread {
                try {
                    ParcelFileDescriptor.AutoCloseOutputStream(pipe[1]).use {
                        it.write(pcm)
                        fed.set(true)
                    }
                } catch (_: Exception) {
                    handler.post { close(null) }
                } finally { pcm.fill(0) }
            }.start()
        } catch (_: Exception) {
            pcm.fill(0)
            close(null)
        }
    }

    fun close(text: String?) {
        if (closed) return
        closed = true
        handler.removeCallbacks(timeout)
        runCatching { engine?.cancel() }
        runCatching { engine?.destroy() }
        runCatching { read?.close() }
        runCatching { write?.close() }
        finish(text?.takeIf { fed.get() && it.length in 1..1500 &&
            !activity.getSystemService(KeyguardManager::class.java).isDeviceLocked })
    }
    override fun onResults(results: Bundle?) = close(results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull())
    override fun onError(error: Int) = close(null)
    override fun onReadyForSpeech(params: Bundle?) {}
    override fun onBeginningOfSpeech() {}
    override fun onRmsChanged(rmsdB: Float) {}
    override fun onBufferReceived(buffer: ByteArray?) {}
    override fun onEndOfSpeech() {}
    override fun onPartialResults(partialResults: Bundle?) {}
    override fun onEvent(eventType: Int, params: Bundle?) {}
}
