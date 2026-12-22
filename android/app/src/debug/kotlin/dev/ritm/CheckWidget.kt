package dev.ritm

import android.app.Instrumentation
import android.os.Bundle
import android.appwidget.AppWidgetManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView

class CheckWidget : Instrumentation() {
    private var layoutsOnly = false
    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        layoutsOnly = arguments?.getString("layoutsOnly") == "true"
        start()
    }
    override fun onStart() {
        val c = targetContext
        check(c.packageName == "dev.ritm.releasecheck")
        if (layoutsOnly) {
            runOnMainSync { checkLayouts(Item(1L,"Тест",0xff6844ac.toInt(),3,2,1,"□■■□■◧".repeat(12))) }
            finish(-1, Bundle().apply { putString("layouts","OK") })
            return
        }
        val item = WidgetData.items(c).single()
        check(item.period == 1 && item.value == 1 && item.goal == 3)
        val updated = WidgetData.items(c, item.id,item.value).single()
        check(WidgetData.items(c,item.id,item.value).single().value==2)
        check(updated.value == 2)
        // Exercise the same content-URI decoder as the gallery on a private fixture.
        val dir=java.io.File(c.cacheDir,"cards").apply { mkdirs() }
        val file=java.io.File(dir,"qa.jpg")
        try {
            val bitmap=android.graphics.Bitmap.createBitmap(2400,1200,android.graphics.Bitmap.Config.ARGB_8888)
            file.outputStream().use { out -> check(bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG,90,out)) }
            bitmap.recycle()
            android.media.ExifInterface(file).apply {
                setAttribute(android.media.ExifInterface.TAG_ORIENTATION,"6")
                setAttribute(android.media.ExifInterface.TAG_GPS_LATITUDE_REF,"N")
                saveAttributes()
            }
            val uri=androidx.core.content.FileProvider.getUriForFile(c,"${c.packageName}.cards",file)
            val photo=ProfilePhoto.read(c.contentResolver,uri)
            val fixed=android.graphics.BitmapFactory.decodeByteArray(photo,0,photo.size)
            check(fixed.height>fixed.width && fixed.height<=1600)
            fixed.recycle()
            check(android.media.ExifInterface(photo.inputStream()).getAttribute(android.media.ExifInterface.TAG_GPS_LATITUDE_REF)==null)
            file.writeText("damaged")
            check(runCatching { ProfilePhoto.read(c.contentResolver,uri) }.isFailure)
        } finally { file.delete() }
        runOnMainSync { checkLayouts(updated) }
        finish(-1, Bundle().apply {
            putString("widget", "OK")
            putString("photo", "OK")
            putString("layouts", "OK")
        })
    }

    // Apply real RemoteViews twice to the same host, as launchers do on resize.
    private fun checkLayouts(sample: Item) {
        val c = targetContext
        val density = c.resources.displayMetrics.density
        val prefs = WidgetData.prefs(c)
        val items = listOf(
            sample.copy(id=101L, title="Чтение", icon="📚", color=0xff6844ac.toInt()),
            sample.copy(id=102L, title="Вода", period=0, value=4, goal=8, icon="💧",
                color=0xff2856ad.toInt(), trail="□■◧■□■".repeat(12)),
            sample.copy(id=103L, title="Прогулка по набережной после завтрака")
        )
        val primary = 9101
        val secondary = 9102
        val restored = 9103
        val parent = FrameLayout(c)
        val pins = items.map { it.id }
        prefs.edit().putString("habits$primary", pins.joinToString(","))
            .putLong(secondary.toString(), 103L)
            .putString("style$primary", """{"theme":"dark","auto":false}""")
            .putString("style$secondary", """{"theme":"light","auto":false}""").commit()
        val hosts = mutableMapOf<Int,View>()
        fun render(id: Int, height: Int, data: List<Item> = items): ViewGroup {
            val options = Bundle().apply {
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 320)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 320)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, height)
                putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, height)
            }
            val remote = WidgetData.render(c, id, data, options, square=false)
            val root = hosts[id]?.also { remote.reapply(c, it) }
                ?: remote.apply(c, parent).also { hosts[id] = it }
            fun spec(dp: Int) = View.MeasureSpec.makeMeasureSpec((dp*density).toInt(), View.MeasureSpec.EXACTLY)
            // TextView auto-sizing can invalidate the layout on its first pass.
            repeat(3) {
                root.measure(spec(320), spec(height))
                root.layout(0, 0, root.measuredWidth, root.measuredHeight)
                if (!root.isLayoutRequested) return root.findViewById(R.id.rows)
            }
            return root.findViewById(R.id.rows)
        }
        fun label(view: View) = view.findViewById<TextView>(R.id.habit_title)
        val wide = render(primary, 184)
        check(wide.childCount == 2 && WidgetData.shown(c,primary) == pins.take(2))
        val actions = (0..1).map { wide.getChildAt(it).findViewById<View>(R.id.mark) }
        check(actions.all { it.hasOnClickListeners() && it.height >= density*48 })
        check(actions[0].contentDescription != actions[1].contentDescription)
        listOf("2/3","4/8").forEachIndexed { index, expected ->
            val status = wide.getChildAt(index).findViewById<TextView>(R.id.habit_status)
            check(status.text.toString() == expected && status.visibility == View.VISIBLE)
            check(status.width > 0 && status.height > 0 && status.layout != null)
        }
        check(wide.getChildAt(1).findViewById<TextView>(R.id.period).text.contains("Ещё 1"))
        val bmp = Bitmap.createBitmap(wide.width,wide.height,Bitmap.Config.ARGB_8888)
        wide.draw(Canvas(bmp))
        c.openFileOutput("overview.png", 0).use { check(bmp.compress(Bitmap.CompressFormat.PNG,100,it)) }
        bmp.recycle()
        val second = render(secondary,184)
        check(label(second).text == items.last().title)
        check(label(second).currentTextColor != label(wide).currentTextColor)
        check(render(primary,84).childCount == 1 && WidgetData.shown(c,primary) == pins.take(1))
        check(render(primary,184).childCount == 2 && WidgetData.selection(c,primary) == pins)
        check(label(render(secondary,84,items.take(2))).text == "Выбрать заново")
        check(label(render(secondary,84,emptyList())).text == "Добавить привычку")
        WidgetData.move(c,secondary)
        check(WidgetData.selection(c,secondary).isEmpty() && WidgetData.selection(c,primary) == pins)
        WidgetData.move(c,primary,restored)
        check(WidgetData.selection(c,restored) == pins && WidgetData.style(c,restored).theme == "dark")
        check(WidgetData.selection(c,primary).isEmpty())
        WidgetData.move(c,restored)
    }
}
