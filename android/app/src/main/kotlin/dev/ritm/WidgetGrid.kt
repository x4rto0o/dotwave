package dev.ritm

/** Only pinned habits persist. Recompute the other slots from the launcher bounds in dp. */
internal object WidgetGrid {
    // Reserve the entire pitch of every cell, including the space around each circle.
    fun cells(dp:Int, density:Float, pitch:Int, cap:Int):Int =
        ((dp * density).toInt() / pitch).coerceIn(1,cap)

    fun arrange(width: Int, height: Int, square: Boolean, pinned: List<Long>, active: List<Long>): List<List<Long>> {
        val first = pinned.distinct().filter { it in active }
        val ordered = (first + active).distinct()
        if (ordered.isEmpty()) return emptyList()

        // Allow for launcher padding and non-square launcher cells.
        val columns = if (square) ((width + 36) / 126).coerceIn(1, 4)
                      else ((width + 12) / 198).coerceIn(1, 4)
        val rows = if (square) (height / 116).coerceIn(1, 5)
                   else ((height + 12) / 90).coerceIn(1, 6)
        val count = minOf(ordered.size, maxOf(first.size, (columns * rows).coerceAtMost(12)))
        val lines = minOf(rows, count)
        var start = 0
        return List(lines) { i ->
            // Balance partial rows, letting the final card span the free space.
            val size = count / lines + if (i < count % lines) 1 else 0
            ordered.subList(start, start + size).also { start += size }
        }
    }
}
