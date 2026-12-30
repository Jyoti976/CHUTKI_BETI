package ai.chutki.chutki_beti

import java.text.Normalizer
import java.util.Locale

object ToolPolicy {
    private val packages = mapOf(
        "navigate" to setOf("com.google.android.apps.maps"),
        "maps" to setOf("com.google.android.apps.maps"),
        "music" to setOf("com.spotify.music"),
        "facebook" to setOf("com.facebook.katana"),
        "instagram" to setOf("com.instagram.android"),
        "contacts" to setOf("com.google.android.contacts","com.android.contacts","com.samsung.android.app.contacts"),
        "calendar" to setOf("com.google.android.calendar","com.android.calendar","com.samsung.android.calendar")
    )
    private val blocked = Regex("scanqr|payqr|qrcodepayment|paylink|sendcash|sendrupees|netbanking|stockmarket|पैसेभेजो|पैसाभेज|रुपयेभेज|रुपएभेज|पैसाट्रांसफर|पैसेट्रांसफर|क्यूआरकोड|पेकरो|ପଇସାପଠା|টাকাপাঠান|பணம்அனுப்ப|డబ్బులుపంప|upi|payment|phonepe|paytm|gpay|googlepay|bank|wallet|transfer|invest|broker|trade|trading|crypto|bitcoin|sendmoney|crypto|यूपीआई|फोनपे|गूगलपे|ପେମେଣ୍ଟ|ଟଙ୍କାପଠା|টাকাপাঠাও|பணம்அனுப்பு|డబ్బుపంపు|भुगतान|बैंक|पैसेभेज|पेमेंट|ବ୍ୟାଙ୍କ|ব্যাংক|வங்கி|బ్యాంకు")
    fun allowed(method:String, text:String):Boolean {
        if(method !in packages && method !in setOf("settings","permissions","reminder","files","save"))return false
        if(method=="save")return true // Local SAF folder, never used to construct a URI.
        if(text.length>500)return false
        return safeDraft(text)
    }
    fun safeDraft(text:String):Boolean {
        val value=Normalizer.normalize(text,Normalizer.Form.NFKC).lowercase(Locale.ROOT)
        if(value.any { it.isISOControl() || it.category==CharCategory.FORMAT || it in ":/%@" })return false
        if (Regex("""\b(pay|trade)\b""").containsMatchIn(value)) return false
        return !blocked.containsMatchIn(value.replace(Regex("""[^\p{L}\p{M}\p{N}]"""),""))
    }
    fun handlers(method:String) = packages[if(method=="reminder") "calendar" else method].orEmpty()
}
