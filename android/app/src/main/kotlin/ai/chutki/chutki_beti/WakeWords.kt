package ai.chutki.chutki_beti

object WakeWords {
    fun parse(heard: String, name: String, awake: Boolean): String? {
        val names = setOf(name,"hey $name","hey chutki","hey chutki beti","मेरी प्यारी चुटकी","चुटकी","चुटकी बेटी","chutki","chutki beti","ଚୁଟକି","চুটকি","சுட்கி","చుట్కీ")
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
        if(called || awake || rest.lowercase() in setOf("माइक बंद करो","stop microphone","सो जाओ","stop","cancel","sleep")) return rest
        return null
    }
}
