package ai.chutki.chutki_beti

import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import java.io.ByteArrayOutputStream

/** Shape Indic scripts with Android's installed fonts. No network or intermediate file. */
internal object InvoiceRenderer {
    fun render(lines: List<String>): ByteArray {
        require(lines.size in 7..14)
        val document = PdfDocument()
        val output = ByteArrayOutputStream()
        var number = 0
        fun nextPage() = document.startPage(PdfDocument.PageInfo.Builder(595,842,++number).create())
        var page = nextPage()
        var y = 46
        try {
            for ((index,text) in lines.withIndex()) {
                require(text.length in 1..200 && text.none { it.isISOControl() || it.category==CharCategory.FORMAT })
                val emphasis = index==0 || index==lines.lastIndex
                val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                    textSize = if(emphasis) 18f else 13f
                    typeface = if(emphasis) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                    color = if(emphasis) 0xff803452.toInt() else 0xff212121.toInt()
                }
                for (ch in text) {
                    if(ch.isLetterOrDigit())require(paint.hasGlyph(ch.toString()))
                }
                val layout = StaticLayout.Builder.obtain(text,0,text.length,paint,503)
                    .setAlignment(Layout.Alignment.ALIGN_NORMAL).setIncludePad(true).build()
                require(layout.height < 744)
                if(y+layout.height>796) {
                    document.finishPage(page)
                    page=nextPage()
                    y=46
                }
                val canvas = page.canvas
                canvas.save()
                canvas.translate(46f,y.toFloat())
                layout.draw(canvas)
                canvas.restore()
                y+=layout.height+14
            }
        } catch (e:Exception) {
            document.finishPage(page)
            document.close()
            throw e
        }
        document.finishPage(page)
        try {
            document.writeTo(output)
            return output.toByteArray()
        } finally { document.close() }
    }
}
