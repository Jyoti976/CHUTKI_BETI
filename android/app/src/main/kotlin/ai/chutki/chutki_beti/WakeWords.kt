package ai.chutki.chutki_beti

object WakeWords {
    fun isStop(text:String) = text.trim().lowercase() in setOf(
        "माइक बंद करो","माइक्रोफोन बंद करो","stop microphone","turn off microphone",
        "sleep","stop","cancel","सो जाओ","अभी आराम करो","चुप हो जाओ","बंद करो","रुको","रुक जाओ",
        "रद्द करो","থামো","বাতিল","থামুন","ରୁହ","ବନ୍ଦ କର","ବାତିଲ","ఆపు","రద్దు","நிறுத்து","ரத்து")
    fun parse(heard: String, name: String, awake: Boolean): String? {
        val names = setOf(name,"hey $name","hey chutki","hey chutki beti","हे चुटकी बेटी","हे चुटकी","मेरी प्यारी चुटकी","चुटकी","चुटकी बेटी","chutki","chutki beti","ଚୁଟକି","চুটকি","சுட்கி","చుట్కీ")
            .filter { it.isNotBlank() }.sortedByDescending { it.length }
        var rest = heard.trim()
        var called = false
        for (i in 1..3) {
            val alias = names.firstOrNull {
                rest.startsWith(it,ignoreCase=true) &&
                    (rest.length==it.length || rest[it.length] in " ,.!।?")
            } ?: break
            called = true
            rest = rest.substring(alias.length).trimStart(' ', ',', '.', '!', '।', '?')
        }
        if (isStop(rest) || called || awake) return rest
        return null
    }
}
