package ai.chutki.chutki_beti

import android.app.KeyguardManager
import android.content.Intent
import android.net.Uri
import android.provider.CalendarContract
import android.provider.ContactsContract
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun onStart() {
        super.onStart()
        WakeService.visible = true
        WakeService.active?.pause()
    }
    override fun onStop() {
        super.onStop()
        WakeService.visible = false
        WakeService.active?.refresh()
    }
    private var afterGrant: ((Boolean)->Unit)? = null
    private val wakePermissions = registerForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.RequestMultiplePermissions()
    ) { grants ->
        val callback = afterGrant
        afterGrant = null
        callback?.invoke(grants.isNotEmpty() && grants.values.all { it })
    }
    private fun setupWake(lang:String,name:String,result:MethodChannel.Result) {
        val needed = mutableListOf(android.Manifest.permission.RECORD_AUDIO)
        if(android.os.Build.VERSION.SDK_INT>=33) needed.add(android.Manifest.permission.POST_NOTIFICATIONS)
        val missing = needed.filter { checkSelfPermission(it) != android.content.pm.PackageManager.PERMISSION_GRANTED }
        if(missing.isEmpty() || android.os.Build.VERSION.SDK_INT<31){
            result.success(enableWake(lang,name))
            return
        }
        check(afterGrant==null)
        afterGrant = { ok ->
            if(!ok || isFinishing || !WakeService.visible) result.success("अनुमति नहीं मिली। सेवा बंद है।")
            else result.success(runCatching { enableWake(lang,name) }.getOrDefault("सेवा उपलब्ध नहीं है।"))
        }
        wakePermissions.launch(missing.toTypedArray())
    }
    private fun enableWake(lang:String, name:String):String {
        if(android.os.Build.VERSION.SDK_INT<31 || !android.speech.SpeechRecognizer.isOnDeviceRecognitionAvailable(this))
            return "इस फ़ोन पर ऑफलाइन पहचान उपलब्ध नहीं है।"
        check(!getSystemService(KeyguardManager::class.java).isDeviceLocked)
        val manager=getSystemService(android.app.NotificationManager::class.java)
        manager.createNotificationChannel(android.app.NotificationChannel(WakeService.channel,"Wake word microphone",android.app.NotificationManager.IMPORTANCE_LOW))
        if(!manager.areNotificationsEnabled() || manager.getNotificationChannel(WakeService.channel).importance==0)
            return "पहले नोटिफिकेशन चालू करें।"
        startForegroundService(Intent(this,WakeService::class.java).putExtra("lang",lang).putExtra("name",name))
        return "नोटिफिकेशन देखें। होम स्क्रीन पर जाकर नाम बोलें।"
    }
    private val voice by lazy { Voice(this) }
    override fun onPause() { voice.cancel(); super.onPause() }
    private var pending: MethodChannel.Result? = null
    private var pdf: ByteArray? = null
    private var diary: ByteArray? = null
    private var pendingCode = 0

    private val documentPicker = registerForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.StartActivityForResult()
    ) { result -> documentResult(result.resultCode,result.data) }

    private fun launchDocument(intent:Intent, code:Int, reply:MethodChannel.Result) {
        check(pending==null)
        val component=intent.resolveActivity(packageManager) ?: throw IllegalStateException()
        val app=packageManager.getApplicationInfo(component.packageName,0)
        check((app.flags and android.content.pm.ApplicationInfo.FLAG_SYSTEM)!=0)
        check(component.packageName in setOf("com.android.documentsui","com.google.android.documentsui"))
        intent.component=component
        pendingCode=code
        pending=reply
        try {
            documentPicker.launch(intent)
        } catch(e:Exception) {
            pending=null
            pendingCode=0
            diary=null
            throw e
        }
    }

    private fun diaryFile(export:Boolean, bytes:ByteArray?, result:MethodChannel.Result) {
        check(pending==null)
        if(export)require(bytes!=null && bytes.size in 29..4194304)
        val intent = Intent(if(export) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE).setType("application/octet-stream")
            .putExtra(Intent.EXTRA_LOCAL_ONLY,true)
        if(export)intent.putExtra(Intent.EXTRA_TITLE,"Diary-${System.currentTimeMillis()}.chutki")
        val code=if(export)73 else 74
        launchDocument(intent,code,result)
        diary=bytes
    }

    private fun transferDiary(uri:Uri,export:Boolean,bytes:ByteArray?,reply:MethodChannel.Result){
        Thread {
            try {
                require(uri.scheme=="content")
                check(!getSystemService(KeyguardManager::class.java).isDeviceLocked)
                val value:Any = if(export){
                    contentResolver.openOutputStream(uri,"w")!!.use { it.write(requireNotNull(bytes)) }
                    true
                }else{
                    contentResolver.openInputStream(uri)!!.use { stream ->
                        val buffer=ByteArray(8192)
                        val out=java.io.ByteArrayOutputStream()
                        while(true){
                            val n=stream.read(buffer)
                            if(n<0)break
                            require(n>0 && out.size()+n<=4194304)
                            out.write(buffer,0,n)
                        }
                        require(out.size()>=29)
                        out.toByteArray()
                    }
                }
                runOnUiThread {reply.success(value)}
            }catch(_:Exception){
                runOnUiThread {reply.error("diary","Document unavailable",null)}
            }finally{bytes?.fill(0)}
        }.start()
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        MethodChannel(engine.dartExecutor.binaryMessenger, "chutki/actions").setMethodCallHandler { call, result ->
            if(call.method=="cancelVoice"){voice.cancel();result.success(true);return@setMethodCallHandler}
            if(call.method=="wakeOff"){WakeService.active?.finishWake();result.success(true);return@setMethodCallHandler}
            val arg = call.argument<String>("text").orEmpty()
            try {
                check(!getSystemService(KeyguardManager::class.java).isDeviceLocked)
                if(call.method=="exportDiary"||call.method=="importDiary"){
                    diaryFile(call.method=="exportDiary",call.argument<ByteArray>("bytes"),result)
                    return@setMethodCallHandler
                }
                if(call.method=="invoicePdf"){
                    val lines=requireNotNull(call.argument<List<String>>("lines"))
                    Thread {
                        val bytes=runCatching { InvoiceRenderer.render(lines) }.getOrNull()
                        runOnUiThread {
                            if(bytes!=null && WakeService.visible && !getSystemService(KeyguardManager::class.java).isKeyguardLocked)
                                result.success(bytes)
                            else result.error("pdf","Cannot render document",null)
                        }
                    }.start()
                    return@setMethodCallHandler
                }
                if(call.method=="battery"){
                    val battery=getSystemService(android.os.BatteryManager::class.java)
                    result.success(battery.getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY))
                    return@setMethodCallHandler
                }
                if(call.method=="audioIdle"){
                    val audio=getSystemService(android.media.AudioManager::class.java)
                    result.success(!audio.isMusicActive && audio.mode==android.media.AudioManager.MODE_NORMAL)
                    return@setMethodCallHandler
                }
                if(call.method=="takeCommand"){result.success(WakeService.active?.takeCommand());return@setMethodCallHandler}
                if(call.method=="wakeStatus"){result.success(WakeService.active!=null);return@setMethodCallHandler}
                if(call.method=="wakeOn"){setupWake(arg,call.argument<String>("name").orEmpty(),result);return@setMethodCallHandler}
                if(call.method=="playVoice"){voice.play(arg);result.success(true);return@setMethodCallHandler}
                if(call.method=="commandVoice"){voice.sample(result,false,requireNotNull(call.argument<String>("language")));return@setMethodCallHandler}
                if(call.method=="sampleVoice"){voice.sample(result,call.argument<Boolean>("enrolling")==true);return@setMethodCallHandler}
                if(call.method=="mediaSupported") {
                    result.success(android.os.Build.VERSION.SDK_INT>=29)
                    return@setMethodCallHandler
                }
                if(call.method=="media") {
                    require(android.os.Build.VERSION.SDK_INT>=29)
                    val source=java.io.File(arg).canonicalFile
                    require(source.path.startsWith(cacheDir.canonicalPath + "/") && source.isFile)
                    val video=call.argument<Boolean>("video")==true
                    Thread {
                        try {
                            val target=if(video) android.provider.MediaStore.Video.Media.EXTERNAL_CONTENT_URI else android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                            val values=android.content.ContentValues().apply {
                                put("_display_name","Chutki-"+System.currentTimeMillis()+(if(video) ".mp4" else ".jpg"))
                                put("mime_type",if(video) "video/mp4" else "image/jpeg")
                                put("is_pending",1)
                            }
                            val uri=contentResolver.insert(target,values)!!
                            try {
                                contentResolver.openOutputStream(uri)!!.use { out -> source.inputStream().use { it.copyTo(out) } }
                                values.clear()
                                values.put("is_pending",0)
                                check(contentResolver.update(uri,values,null,null)==1)
                            } catch(e:Exception) { contentResolver.delete(uri,null,null); throw e }
                            runOnUiThread { result.success(true) }
                        } catch(_:Exception) { runOnUiThread { result.error("media","Save failed",null) } }
                    }.start()
                    return@setMethodCallHandler
                }
                require(ToolPolicy.allowed(call.method,arg))
                val intent = when (call.method) {
                    "settings" -> Intent(Settings.ACTION_SETTINGS)
                    "permissions" -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    "contacts" -> Intent(Intent.ACTION_VIEW, ContactsContract.Contacts.CONTENT_URI)
                    "calendar" -> Intent(Intent.ACTION_VIEW,CalendarContract.CONTENT_URI.buildUpon().appendPath("time").build())
                    "reminder" -> Intent(Intent.ACTION_INSERT,CalendarContract.Events.CONTENT_URI).apply {
                        putExtra(CalendarContract.Events.TITLE,arg)
                        putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME,call.argument<Long>("when")!!)
                    }
                    "navigate" -> Intent(Intent.ACTION_VIEW,Uri.parse("google.navigation:q="+Uri.encode(arg))).setPackage("com.google.android.apps.maps")
                    "maps" -> Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q="+Uri.encode(arg))).setPackage("com.google.android.apps.maps")
                    "music" -> Intent(Intent.ACTION_VIEW, Uri.parse("spotify:search:"+Uri.encode(arg))).setPackage("com.spotify.music")
                    "facebook","instagram" -> packageManager.getLaunchIntentForPackage(
                        if (call.method=="facebook") "com.facebook.katana" else "com.instagram.android")!!
                    "files" -> Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
                    "save" -> {
                        check(pending==null)
                        pdf=call.argument<ByteArray>("bytes")!!
                        Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                    }
                    else -> throw IllegalArgumentException()
                }
                val approved = ToolPolicy.handlers(call.method)
                if(approved.isNotEmpty()){
                    val selected=approved.firstOrNull { pkg ->
                        Intent(intent).setPackage(pkg).resolveActivity(packageManager)!=null
                    } ?: throw IllegalStateException()
                    intent.setPackage(selected)
                }
                if (call.method=="files" || call.method=="save") {
                    check(pending==null)
                    launchDocument(intent,if(call.method=="save")71 else 72,result)
                    folder=arg
                } else {
                    val target = intent.resolveActivity(packageManager) ?: throw IllegalStateException()
                    if(approved.isNotEmpty()) check(target.packageName in approved && target.packageName == intent.`package`)
                    else check(call.method in setOf("settings","permissions") &&
                        (packageManager.getApplicationInfo(target.packageName,0).flags and android.content.pm.ApplicationInfo.FLAG_SYSTEM) != 0)
                    intent.component = target
                    check(!getSystemService(KeyguardManager::class.java).isDeviceLocked)
                    startActivity(intent)
                    result.success(true)
                }
            } catch (_: Exception) {
                if (pending==null) pdf=null
                result.error("unavailable","Unavailable, invalid request or locked device",null)
            }
        }
    }

    private var folder=""
    private fun documentResult(resultCode:Int,data:Intent?) {
        val requestCode=pendingCode
        pendingCode=0
        val reply=pending ?: return
        val backup=diary
        diary=null
        val bytes=pdf
        pdf=null
        pending=null
        val uri=data?.data
        if(resultCode!=RESULT_OK || uri==null || uri.scheme!="content" ||
            getSystemService(KeyguardManager::class.java).isKeyguardLocked) {
            backup?.fill(0)
            bytes?.fill(0)
            reply.success(null)
            return
        }
        if(requestCode==73||requestCode==74){
            transferDiary(uri,requestCode==73,backup,reply)
            return
        }
        if(requestCode==72) {
            reply.success(uri.lastPathSegment?.substringAfterLast('/') ?: "File")
            return
        }
        val name=folder
        Thread {
            try {
                check(!getSystemService(KeyguardManager::class.java).isDeviceLocked)
                require(name.isNotBlank() && !name.contains('/') && name!="." && name!="..")
                val root=androidx.documentfile.provider.DocumentFile.fromTreeUri(this,uri)!!
                val base=root.findFile(name) ?: root.createDirectory(name)!!
                val dir=base.findFile("Invoices") ?: base.createDirectory("Invoices")!!
                val file=dir.createFile("application/pdf","Invoice-${System.currentTimeMillis()}.pdf")!!
                contentResolver.openOutputStream(file.uri)!!.use { it.write(bytes!!) }
                runOnUiThread { reply.success(true) }
            } catch (_:Exception) { runOnUiThread { reply.error("save","Could not save",null) } }
            finally { bytes?.fill(0) }
        }.start()
    }
}
