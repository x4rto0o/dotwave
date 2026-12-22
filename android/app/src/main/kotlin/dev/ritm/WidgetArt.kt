package dev.ritm

import android.content.Context
import android.graphics.*
import java.time.LocalDate
import kotlin.math.roundToInt

internal object WidgetArt {
    private var material: Typeface? = null

    fun glyph(c:Context, key:String, tone:Int, dark:Boolean, black:Boolean):Bitmap {
        val bitmap = Bitmap.createBitmap(112,112,Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.color = when {
            black -> 0xff232326.toInt()
            dark -> 0xff414147.toInt()
            else -> 0xffe5e5ea.toInt()
        }
        canvas.drawCircle(56f,56f,56f,paint)
        val vector = key.startsWith("v:")
        if(vector && material == null) {
            material = runCatching {
                Typeface.createFromAsset(c.assets,"flutter_assets/fonts/MaterialIcons-Regular.otf")
            }.getOrNull()
        }
        val value = if(vector) key.drop(2).toIntOrNull(16)?.takeIf {
            material != null && Character.isValidCodePoint(it)
        }?.let { String(Character.toChars(it)) } ?: "●" else key
        if(vector) paint.typeface = material
        paint.textSize = if(vector) 74f else 56f
        paint.color = tone
        paint.textAlign = Paint.Align.CENTER
        canvas.drawText(value,56f,56f-(paint.ascent()+paint.descent())/2,paint)
        return bitmap
    }

    fun panel(width:Int,height:Int,dark:Boolean,black:Boolean,tone:Int,style:WidgetStyle):Bitmap {
        // Keep the RemoteViews bitmap budget bounded even on large launchers.
        val scale = minOf(1.6f,480f/maxOf(width,height))
        val bitmap = Bitmap.createBitmap((width*scale).roundToInt(),(height*scale).roundToInt(),Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.scale(scale,scale)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.color = when {
            black -> 0xff101012.toInt()
            dark -> 0xff1c1c1e.toInt()
            else -> Color.WHITE
        }
        if(style.background=="tint") paint.color=androidx.core.graphics.ColorUtils.blendARGB(paint.color,tone,.1f)
        paint.alpha=255*style.opacity/100
        val bounds = RectF(.55f,.55f,width-.55f,height-.55f)
        canvas.drawRoundRect(bounds,16f,16f,paint)
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = .85f
        val colors = intArrayOf(148,12,6,96).map { (tone and 0xffffff) or (it shl 24) }.toIntArray()
        paint.shader = LinearGradient(0f,0f,width.toFloat(),height.toFloat(),colors,
            floatArrayOf(0f,.38f,.66f,1f), Shader.TileMode.CLAMP)
        canvas.drawRoundRect(bounds,16f,16f,paint)
        return bitmap
    }

    fun ring(tone:Int,value:Int,goal:Int):Bitmap{
        val b=Bitmap.createBitmap(160,160,Bitmap.Config.ARGB_8888)
        val canvas=Canvas(b)
        val brush=Paint(Paint.ANTI_ALIAS_FLAG).apply{
            color=tone;style=Paint.Style.STROKE;strokeWidth=10f;strokeCap=Paint.Cap.ROUND;alpha=55
        }
        canvas.drawCircle(80f,80f,73f,brush)
        brush.alpha=255
        canvas.drawArc(7f,7f,153f,153f,-90f,360f*value/goal,false,brush)
        return b
    }

    fun history(c:Context,item:Item,width:Int,height:Int,color:Int):Bitmap {
        // Match the square card at every size. Never stretch the grid to fill a slot.
        val density = c.resources.displayMetrics.density
        val pitch = (12.5f*density).roundToInt()
        val rows = WidgetGrid.cells(height, density, pitch, 7)
        val cols = WidgetGrid.cells(width, density, pitch, 24)
        val bitmap = Bitmap.createBitmap(c.resources.displayMetrics,cols*pitch,rows*pitch,Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        canvas.scale(pitch/24f,pitch/24f)
        // The last column is the current week, with Monday at the top.
        val shift = if(rows==7 && item.period==0) 7-LocalDate.now().dayOfWeek.value else 0
        val size = rows*cols
        var trail = item.trail.takeLast(size-shift).padStart(size-shift,'·') + "·".repeat(shift)
        if(cols>1 && trail.all { it=='■' }) trail = trail.drop(rows)+"·".repeat(rows)
        trail.forEachIndexed { index, state ->
            paint.color=color
            paint.alpha=when(state){ '■' -> 255; '◧' -> 155; '□' -> 80; else -> 51 }
            val x=(index/rows)*24f+12
            val y=(index%rows)*24f+12
            canvas.drawCircle(x,y,9f,paint)
            if(index==trail.lastIndex-shift && (state=='□' || state=='◧')){
                paint.alpha=255
                paint.style=Paint.Style.STROKE
                paint.strokeWidth=2f
                canvas.drawCircle(x,y,9f,paint)
                paint.style=Paint.Style.FILL
            }
        }
        return bitmap
    }
}
