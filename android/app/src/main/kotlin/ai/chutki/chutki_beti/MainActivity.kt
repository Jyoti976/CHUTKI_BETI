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
    private val voice by lazy { Voice(this) }
    override fun onPause() { voice.cancel(); super.onPause() }
    private var pending: MethodChannel.Result? = null
    private var pdf: ByteArray? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        MethodChannel(engine.dartExecutor.binaryMessenger, "chutki/actions").setMethodCallHandler { call, result ->
            if(call.method=="cancelVoice"){voice.cancel();result.success(true);return@setMethodCallHandler}
            val arg = call.argument<String>("text").orEmpty()
            try {
                check(!getSystemService(KeyguardManager::class.java).isDeviceLocked)
                if(call.method=="sampleVoice"){voice.sample(result);return@setMethodCallHandler}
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
                val intent = when (call.method) {
                    "settings" -> Intent(Settings.ACTION_SETTINGS)
                    "permissions" -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    "home" -> Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
                    "contacts" -> Intent(Intent.ACTION_VIEW, ContactsContract.Contacts.CONTENT_URI)
                    "dial" -> {
                        require(Regex("[+]?[0-9]{3,15}").matches(arg))
                        Intent(Intent.ACTION_DIAL, Uri.fromParts("tel",arg,null))
                    }
                    "calendar" -> Intent(Intent.ACTION_VIEW,CalendarContract.CONTENT_URI.buildUpon().appendPath("time").build())
                    "reminder" -> Intent(Intent.ACTION_INSERT,CalendarContract.Events.CONTENT_URI).apply {
                        putExtra(CalendarContract.Events.TITLE,arg)
                        putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME,call.argument<Long>("when")!!)
                    }
                    "research" -> Intent(Intent.ACTION_VIEW,Uri.parse("market://search?q="+Uri.encode(arg)+"&c=apps")).setPackage("com.android.vending")
                    "navigate" -> Intent(Intent.ACTION_VIEW,Uri.parse("google.navigation:q="+Uri.encode(arg))).setPackage("com.google.android.apps.maps")
                    "maps" -> Intent(Intent.ACTION_VIEW, Uri.parse("geo:0,0?q="+Uri.encode(arg))).setPackage("com.google.android.apps.maps")
                    "music" -> Intent(Intent.ACTION_VIEW, Uri.parse("spotify:search:"+Uri.encode(arg))).setPackage("com.spotify.music")
                    "facebook","instagram" -> packageManager.getLaunchIntentForPackage(
                        if (call.method=="facebook") "com.facebook.katana" else "com.instagram.android")!!
                    "whatsapp" -> Intent(Intent.ACTION_SEND).setType("text/plain").setPackage("com.whatsapp").putExtra(Intent.EXTRA_TEXT,arg)
                    "sms" -> Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:")).putExtra("sms_body",arg)
                    "email" -> Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:?body="+Uri.encode(arg)))
                    "files" -> Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
                    "save" -> {
                        check(pending==null)
                        pdf=call.argument<ByteArray>("bytes")!!
                        Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                    }
                    else -> throw IllegalArgumentException()
                }
                // Never pass a private draft to an arbitrary URI handler.
                val approved = when(call.method) {
                    "contacts" -> listOf("com.google.android.contacts","com.android.contacts","com.samsung.android.app.contacts")
                    "calendar","reminder" -> listOf("com.google.android.calendar","com.android.calendar","com.samsung.android.calendar")
                    "dial" -> listOf("com.google.android.dialer","com.android.dialer","com.samsung.android.dialer")
                    "sms" -> listOf("com.google.android.apps.messaging","com.android.mms","com.samsung.android.messaging")
                    "email" -> listOf("com.google.android.gm","com.microsoft.office.outlook","com.samsung.android.email.provider")
                    else -> emptyList()
                }
                if(approved.isNotEmpty()){
                    val selected=approved.firstOrNull { pkg ->
                        Intent(intent).setPackage(pkg).resolveActivity(packageManager)!=null
                    } ?: throw IllegalStateException()
                    intent.setPackage(selected)
                }
                if (call.method=="files" || call.method=="save") {
                    check(pending==null)
                    startActivityForResult(intent, if(call.method=="save") 71 else 72)
                    pending=result
                    folder=arg
                } else {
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
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?) {
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode!=71 && requestCode!=72) return
        val reply=pending ?: return
        val bytes=pdf
        pdf=null
        pending=null
        val uri=data?.data
        if(resultCode!=RESULT_OK || uri==null) { reply.success(null); return }
        if(requestCode==72) {
            reply.success(uri.lastPathSegment?.substringAfterLast('/') ?: "File")
            return
        }
        val name=folder
        Thread {
            try {
                require(name.isNotBlank() && !name.contains('/') && name!="." && name!="..")
                val root=androidx.documentfile.provider.DocumentFile.fromTreeUri(this,uri)!!
                val base=root.findFile(name) ?: root.createDirectory(name)!!
                val dir=base.findFile("Invoices") ?: base.createDirectory("Invoices")!!
                val file=dir.createFile("application/pdf","Invoice-${System.currentTimeMillis()}.pdf")!!
                contentResolver.openOutputStream(file.uri)!!.use { it.write(bytes!!) }
                runOnUiThread { reply.success(true) }
            } catch (_:Exception) { runOnUiThread { reply.error("save","Could not save",null) } }
        }.start()
    }
}
