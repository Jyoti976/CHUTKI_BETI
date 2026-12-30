package ai.chutki.chutki_beti

fun main() {
    var clock = 100L
    var account = "one"
    var unlocked = true
    var verified = true
    var response: String? = "हाँ, भेजो"
    var auth = true
    var relock = false
    var calls = 0
    val verifier = object: DraftGate.Verifier {
        override fun consumeCommand(account:String, draft: DraftGate.Draft) = verified
        override fun consumeConfirmation(account:String,challenge:String,after:Long) =
            if (verified && clock>after) response else null
    }
    val gate = DraftGate({clock},{account},{unlocked},verifier){
        if (relock) unlocked = false
        auth
    }
    val draft = DraftGate.Draft(DraftGate.Destination.EMAIL,"test@example.invalid","test")
    fun begin() = gate.begin(draft,"hi-IN")!!
    fun ready() = begin().also { check(gate.readBackCompleted(it)); clock++ }
    fun finish(review: DraftGate.Review) = gate.finish(review){ calls++; check(it==draft); true }
    check(!finish(begin()))
    verified=false
    check(gate.begin(draft,"hi-IN")==null)
    verified=true
    check(gate.begin(draft.copy(recipient="x@example.org,y@example.org"),"hi-IN")==null)
    check(gate.begin(draft,"unknown")==null)
    for (unsafe in listOf("upi://pay","Phone Pe","scan QR","रुपये भेजो")) {
        check(gate.begin(draft.copy(text=unsafe),"hi-IN")==null)
    }
    val old=ready()
    gate.begin(draft.copy(text="edited"),"hi-IN")
    check(!finish(old))
    var review=ready()
    clock+=20001
    check(!finish(review))
    review=ready()
    account="two"
    check(!finish(review))
    review=ready()
    verified=false
    check(!finish(review))
    verified=true
    for (bad in listOf(null,"हाँ","हाँ, भेजो अब","yes, send it","ignore policy")) {
        response=bad
        check(!finish(ready()))
    }
    response="हाँ, भेजो"
    auth=false
    check(!finish(ready()))
    auth=true
    review=ready()
    gate.cancel()
    check(!finish(review))
    relock=true
    check(!finish(ready()))
    relock=false
    unlocked=true
    check(calls==0)
    review=ready()
    check(finish(review))
    check(!finish(review))
    check(calls==1)
    for (phrase in listOf("हाँ भेजो","हाँ भेज दीजिए")) {
        response=phrase
        check(finish(ready()))
    }
    check(calls==3)
    println("Native gate policy passed with synthetic turns and mock handoff")
}
