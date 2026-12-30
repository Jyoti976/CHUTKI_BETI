package ai.chutki.chutki_beti

import java.security.MessageDigest
import java.util.UUID

/** Internal native policy. No MethodChannel entry point, intent or queue.
 * A trusted same-audio verifier must consume a unique turn for each challenge.
 * No production verifier is registered while speaker assurance is uncalibrated.
 */
internal class DraftGate(
    private val elapsed: () -> Long,
    private val owner: () -> String?,
    private val unlockedForeground: () -> Boolean,
    private val verifier: Verifier,
    private val consumeDeviceAuth: (String) -> Boolean
) {
    enum class Destination { SMS, EMAIL, WHATSAPP }
    data class Draft(val channel: Destination, val recipient: String, val text: String)
    class Review(val id: String, val draft: Draft, val binding: String)
    interface Verifier {
        // Must authenticate the speaker AND the exact utterance, never an STT flag.
        fun consumeCommand(account: String, draft: Draft): Boolean
        fun consumeConfirmation(account: String, challenge: String, after: Long): String?
    }
    private class Pending(val account: String, val review: Review, val created: Long,
                          val phrase: Set<String>, var readAt: Long? = null)
    private var pending: Pending? = null
    @Synchronized fun cancel() { pending = null }

    @Synchronized fun begin(draft: Draft, locale: String): Review? {
        cancel()
        val phrase = when(locale) {
            "hi-IN" -> setOf("हाँ, भेजो","हाँ भेजो","हाँ भेज दीजिए")
            "en-IN" -> setOf("yes, send it","Yes, send it")
            else -> return null
        }
        val account = owner()?.takeIf { it.isNotBlank() } ?: return null
        if (!unlockedForeground() || draft.text.isBlank() || draft.text.length > 1500 ||
            draft.recipient.length !in 3..254 ||
            draft.text.any { it.category == CharCategory.FORMAT || (it.isISOControl() && it!='\n') }) return null
        val valid = when(draft.channel) {
            Destination.EMAIL -> Regex("[a-zA-Z0-9._+-]+@[a-zA-Z0-9.-]+[.][a-zA-Z]{2,}")
            else -> Regex("[+][1-9][0-9]{7,14}")
        }
        if (!ToolPolicy.safeDraft(draft.text) || !valid.matches(draft.recipient) || !verifier.consumeCommand(account,draft)) return null
        val id = UUID.randomUUID().toString()
        val digest = MessageDigest.getInstance("SHA-256")
        for (part in listOf(id,account,locale,draft.channel.name,draft.recipient,draft.text)) {
            val bytes = part.toByteArray(Charsets.UTF_8)
            digest.update(java.nio.ByteBuffer.allocate(4).putInt(bytes.size).array())
            digest.update(bytes)
        }
        val review = Review(id,draft,digest.digest().joinToString("") { "%02x".format(it) })
        pending = Pending(account,review,elapsed(),phrase)
        return review
    }

    private fun current(p: Pending, shown: Review): Boolean =
        shown === p.review && owner()==p.account && unlockedForeground() &&
            elapsed()-p.created in 0L..60000L

    // Called only after the native reviewer displays and reads the complete draft.
    @Synchronized fun readBackCompleted(shown: Review): Boolean {
        val p = pending ?: return false
        if (!current(p,shown) || p.readAt != null) { cancel(); return false }
        p.readAt = elapsed()
        return true
    }

    // Consume on every attempt, including exceptions. Never expose a reusable permit.
    @Synchronized fun finish(shown: Review, handoff: (Draft) -> Boolean): Boolean {
        val p = pending ?: return false
        cancel()
        val after = p.readAt ?: return false
        if (!current(p,shown) || elapsed()-after !in 0L..20000L) return false
        val spoken = verifier.consumeConfirmation(p.account, shown.binding, after)
        if (spoken==null || spoken !in p.phrase || !consumeDeviceAuth(shown.binding)) return false
        if (elapsed()-after !in 0L..20000L || !current(p,shown)) return false
        return handoff(p.review.draft)
    }
}
