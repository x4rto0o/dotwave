package dev.ritm

/** Only pinned habits persist. Recompute the other slots from the launcher bounds in dp. */
internal object WidgetGrid {
    fun periodStart(cursor:Long, period:Int, from:Long):Long {
        val date=java.time.LocalDate.ofEpochDay(cursor)
        return maxOf(from,when(period){
            1 -> cursor-date.dayOfWeek.value+1
            2 -> date.withDayOfMonth(1).toEpochDay()
            else -> cursor
        })
    }

    // Reserve the entire pitch of every cell, including the space around each circle.
    fun cells(dp:Int, density:Float, pitch:Int, cap:Int):Int =
        ((dp * density).toInt() / pitch).coerceIn(1,cap)

    fun arrange(width: Int, height: Int, square: Boolean, pinned: List<Long>, active: List<Long>, auto: Boolean = true): List<List<Long>> {
        val first = pinned.distinct().filter { it in active }
        if (first.isEmpty() && pinned.isNotEmpty()) return emptyList()
        val ordered = if(auto) (first + active).distinct() else first
        if (ordered.isEmpty()) return emptyList()

        // Allow for launcher padding and non-square launcher cells.
        val columns = if (square) ((width + 36) / 126).coerceIn(1, 4)
                      else ((width + 12) / 198).coerceIn(1, 4)
        val rows = if (square) (height / 116).coerceIn(1, 5)
                   else ((height + 12) / 90).coerceIn(1, 6)
        val count = minOf(ordered.size, (columns * rows).coerceAtMost(12))
        val lines = minOf(rows, count)
        var start = 0
        return List(lines) { i ->
            // Balance partial rows, letting the final card span the free space.
            val size = count / lines + if (i < count % lines) 1 else 0
            ordered.subList(start, start + size).also { start += size }
        }
    }
}

internal data class WidgetStyle(
    val theme:String="app", val background:String="plain", val opacity:Int=100,
    val auto:Boolean=true, val accent:Boolean=false, val history:Boolean=true, val streak:Boolean=false
) {
    fun values()=mapOf("theme" to theme,"background" to background,"opacity" to opacity,
        "auto" to auto,"accent" to accent,"history" to history,"streak" to streak)
    companion object {
        fun read(values:Map<*,*>)=WidgetStyle(
            (values["theme"] as? String)?.takeIf{it in listOf("light","dark","system")}?:"app",
            if(values["background"]=="tint") "tint" else "plain",
            (values["opacity"] as? Number)?.toInt()?.coerceIn(75,100)?:100,
            values["auto"]!=false,values["accent"]==true,values["history"]!=false,values["streak"]==true)
        fun keys(id:Int)=listOf("$id","page$id","habits$id","shown$id","style$id","frame$id")
    }
}
