package ai.chutki.chutki_beti

import android.app.*
import android.content.*
import android.os.*
import android.speech.*
import android.speech.tts.TextToSpeech
import java.util.Locale

@android.annotation.TargetApi(31)
class WakeService : Service() {
    companion object {
        var active: WakeService? = null
            private set
        var visible = false
        const val channel = "wake_mic"
    }
    private val handler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var speaker: TextToSpeech? = null
    private var ready = false
    private var generation = 0
    private var until = 0L
    private var pending: String? = null
    private var expires = 0L
    fun takeCommand(): String? {
        val value = pending
        pending = null
        return value?.takeIf { SystemClock.elapsedRealtime() < expires &&
            !getSystemService(KeyguardManager::class.java).isKeyguardLocked }
    }
    private var failures = 0
    private var paused = true
    private var locale = Locale.forLanguageTag("hi-IN")
    private var name = ""
    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == Intent.ACTION_SCREEN_OFF) {
                pending = null
                pause()
            } else refresh()
        }
    }
    override fun onBind(intent: Intent?) = null
    override fun onCreate() {
        super.onCreate()
        active = this
        registerReceiver(screen, IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_USER_PRESENT)
            addAction(Intent.ACTION_SCREEN_ON)
        })
    }
    private fun allowed() = !visible && active === this &&
        getSystemService(PowerManager::class.java).isInteractive &&
        !getSystemService(KeyguardManager::class.java).isKeyguardLocked &&
        getSystemService(NotificationManager::class.java).areNotificationsEnabled() &&
        getSystemService(NotificationManager::class.java).getNotificationChannel(channel)?.importance != NotificationManager.IMPORTANCE_NONE

    private fun notification() : Notification {
        val stop = PendingIntent.getService(this, 1, Intent(this, WakeService::class.java).setAction("stop"),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        return Notification.Builder(this,channel)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle("Chutki Beti • Wake word")
            .setContentText(when {
                paused -> "माइक रुका है"
                pending != null -> "माइक चालू • आदेश देखने के लिए टैप करें"
                until > SystemClock.elapsedRealtime() -> "माइक चालू • अपना आदेश बोलें"
                else -> "माइक चालू • नाम सुन रही हूँ"
            })
            .setContentIntent(PendingIntent.getActivity(this, 2, Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
            .setOngoing(true).setOnlyAlertOnce(true)
            .addAction(Notification.Action.Builder(null as android.graphics.drawable.Icon?, "Stop • बंद करें",stop).build()).build()
    }
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if(intent == null || intent.action == "stop") {
            finishWake()
            return START_NOT_STICKY
        }
        try {
            startForeground(976,notification())
            name = intent.getStringExtra("name").orEmpty().trim().lowercase()
            locale = Locale.forLanguageTag(intent.getStringExtra("lang") ?: "hi-IN")
            if (speaker == null) {
                speaker = TextToSpeech(this) { result ->
                    handler.post {
                        if(active !== this) return@post
                        val engine = speaker ?: return@post
                        val voice = engine.voices?.firstOrNull {
                            it.locale.language == locale.language && !it.isNetworkConnectionRequired
                        }
                        if(result != TextToSpeech.SUCCESS || voice == null || engine.setVoice(voice) != TextToSpeech.SUCCESS) {
                            finishWake()
                        } else {
                            ready = true
                            refresh()
                        }
                    }
                }
            }
        } catch (_: Exception) { finishWake() }
        return START_NOT_STICKY
    }
    fun pause() {
        until = 0L
        generation++
        handler.removeCallbacksAndMessages(null)
        recognizer?.destroy()
        recognizer = null
        speaker?.stop()
        paused = true
        if(active === this) getSystemService(NotificationManager::class.java).notify(976,notification())
    }
    fun refresh() {
        if (!ready) return
        if(!allowed()) { pause(); return }
        if(!paused) return
        paused = false
        getSystemService(NotificationManager::class.java).notify(976,notification())
        schedule(500)
    }
    private fun audioIdle():Boolean {
        val audio=getSystemService(android.media.AudioManager::class.java)
        return !audio.isMusicActive && audio.mode==android.media.AudioManager.MODE_NORMAL
    }
    private fun schedule(delay: Long) {
        val id = ++generation
        handler.postDelayed({
            if(id != generation) return@postDelayed
            if(!allowed()) { pause(); return@postDelayed }
            if(!audioIdle()){ until=0L; pending=null; schedule(2000); return@postDelayed }
            if(speaker?.isSpeaking == true) { schedule(500); return@postDelayed }
            try {
                val sr = recognizer ?: SpeechRecognizer.createOnDeviceSpeechRecognizer(this).also { recognizer = it }
                sr.setRecognitionListener(object : RecognitionListener {
                    override fun onReadyForSpeech(params: Bundle?) {}
                    override fun onBeginningOfSpeech() {}
                    override fun onRmsChanged(rmsdB: Float) {}
                    override fun onBufferReceived(buffer: ByteArray?) {}
                    override fun onEndOfSpeech() {}
                    override fun onPartialResults(partialResults: Bundle?) {}
                    override fun onEvent(eventType: Int, params: Bundle?) {}
                    override fun onError(error: Int) {
                        if(id != generation) return
                        when(error) {
                            SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> schedule(900)
                            SpeechRecognizer.ERROR_RECOGNIZER_BUSY, SpeechRecognizer.ERROR_AUDIO ->
                                if(++failures<4) schedule(3000) else finishWake()
                            else -> finishWake()
                        }
                    }
                    override fun onResults(results: Bundle?) {
                        if(id != generation) return
                        if(!allowed()) { pause(); return }
                        failures = 0
                        val heard = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                            ?.firstOrNull()?.trim()?.trimEnd('.', '!', '?', '।').orEmpty()
                        handle(heard)
                        if(active !== this@WakeService) return
                        schedule(1000)
                    }
                })
                sr.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                    .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                    .putExtra(RecognizerIntent.EXTRA_LANGUAGE,locale.toLanguageTag())
                    .putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE,true))
            } catch (_:Exception) { finishWake() }
        },delay)
    }
    private fun say(text: String) {
        if(allowed() && audioIdle()) speaker?.speak(text,TextToSpeech.QUEUE_FLUSH,null,"wake")
    }
    private fun updateStatus() {
        getSystemService(NotificationManager::class.java).notify(976, notification())
    }
    private fun handle(heard: String) {
        if(heard.isBlank()) return
        val now = SystemClock.elapsedRealtime()
        val command = WakeWords.parse(heard,name,now < until)
        if(command==null) return
        until = 0L
        pending = null
        val hindi = locale.language=="hi"
        when {
            command.lowercase() in setOf("माइक बंद करो","माइक्रोफोन बंद करो","stop microphone","turn off microphone") -> {
                finishWake()
                return
            }
            WakeWords.isStop(command) -> {
                speaker?.stop()
                updateStatus()
            }
            command.lowercase() in setOf("","जाग जाओ","सुनो","wake up") -> {
                until=now+16000
                say(when(locale.language) {
                    "hi" -> "जी, बोलिए।"
                    "or" -> "ହଁ, କୁହନ୍ତୁ।"
                    "bn" -> "হ্যাঁ, বলুন।"
                    "ta" -> "சொல்லுங்கள்"
                    "te" -> "చెప్పండి"
                    else -> "Yes?"
                })
                handler.postDelayed({ if(!paused && until<=SystemClock.elapsedRealtime()) updateStatus() },16100)
            }
            command.lowercase() in setOf("समय बताओ","कितने बजे हैं","टाइम बताओ","what time is it","time") ->
                say(java.text.DateFormat.getTimeInstance(java.text.DateFormat.SHORT,locale).format(java.util.Date()))
            command.lowercase() in setOf("आज की तारीख बताओ","आज कौन सा दिन है","date","what is the date") ->
                say(java.text.DateFormat.getDateInstance(java.text.DateFormat.FULL,locale).format(java.util.Date()))
            command.lowercase() in setOf("बैटरी कितनी है","battery","battery level") -> {
                val percent=getSystemService(BatteryManager::class.java).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                if(percent in 0..100) say("$percent%")
            }
            else -> {
                pending=command.take(500)
                expires=now+60000
                say(if(hindi) "आदेश देखने के लिए चुटकी के नोटिफिकेशन पर टैप करें।" else "Tap the Chutki notification to review.")
                handler.postDelayed({
                    if(SystemClock.elapsedRealtime()>=expires && pending!=null){
                        pending=null
                        updateStatus()
                    }
                },60100)
            }
        }
        updateStatus()
    }
    fun finishWake() {
        active = null
        pause()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }
    override fun onDestroy() {
        active = null
        pause()
        speaker?.shutdown()
        unregisterReceiver(screen)
        super.onDestroy()
    }
}
