package dev.ritm

import java.time.LocalDate
import org.json.JSONArray
import android.app.*
import android.graphics.*
import android.appwidget.*
import android.content.*
import android.database.sqlite.SQLiteDatabase
import android.os.Bundle
import android.util.Log
import android.widget.RemoteViews
import java.util.TimeZone
import java.util.concurrent.Executors

private const val MARK = "dev.ritm.MARK"
private const val WID = AppWidgetManager.EXTRA_APPWIDGET_ID
private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT

internal data class Item(val id: Long, val title: String, val color: Int, val goal: Int, val value: Int, val period:Int=0, val trail:String="",val streak:Int=0, val alarm:String="", val icon:String="")

internal object WidgetData {
    fun ids(c:Context):IntArray {
        val manager=AppWidgetManager.getInstance(c)
        return manager.getAppWidgetIds(ComponentName(c,RitmWidget::class.java)) +
            manager.getAppWidgetIds(ComponentName(c,SquareRitmWidget::class.java))
    }
    val queue = Executors.newSingleThreadExecutor()
    fun prefs(c: Context):SharedPreferences {
        val db=Accounts.database(c)
        return c.getSharedPreferences(if(db=="ritm.db") "widget_choices" else "widget_choices_$db", Context.MODE_PRIVATE)
    }
    fun today(): Long {
        val now = System.currentTimeMillis()
        return (now + TimeZone.getDefault().getOffset(now)) / 86400000L
    }

    // Flutter owns creation and migration. Never create an empty database from the widget.
    fun items(c: Context, mark: Long? = null): List<Item> {
        val file = c.getDatabasePath(Accounts.database(c))
        if (!file.exists()) return emptyList()
        return SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            if (db.version !in 3..4) return emptyList()
            val day = today()
            db.beginTransactionNonExclusive()
            try {
                val list=mutableListOf<Item>()
                db.rawQuery("SELECT id,icon,name,color,rules,alarm FROM habit WHERE removed=0 AND archived=0 AND start<=? ORDER BY rank,id DESC",arrayOf(day.toString())).use { rows ->
                    while(rows.moveToNext()){
                        val id=rows.getLong(0)
                        val rules=JSONArray(rows.getString(4))
                        val counts=mutableMapOf<Long,Int>()
                        db.rawQuery("SELECT day,count(*) FROM log WHERE habit=? AND removed=0 GROUP BY day",arrayOf(id.toString())).use { events ->
                            while(events.moveToNext()) counts[events.getLong(0)]=events.getInt(1)
                        }
                        var cursor=day
                        var streak=0
                        var running=true
                        var period=0
                        var value=0
                        var goal=1
                        var index=rules.length()-1
                        val trail=StringBuilder()
                        while(cursor>=rules.getJSONArray(0).getLong(0) && (running || trail.length<1920)){
                            while(index>0 && rules.getJSONArray(index).getLong(0)>cursor) index--
                            val rule=rules.getJSONArray(index)
                            val p=rule.getInt(2)
                            val target=rule.getInt(1)
                            val date=LocalDate.ofEpochDay(cursor)
                            val begin=maxOf(rule.getLong(0),when(p){
                                1 -> cursor-date.dayOfWeek.value+1
                                2 -> date.withDayOfMonth(1).toEpochDay()
                                else -> cursor
                            })
                            var sum=(begin..cursor).sumOf { counts[it] ?: 0 }
                            if(cursor==day){
                                if(mark==id && sum<target){
                                    val now=java.time.LocalTime.now()
                                    db.execSQL("INSERT INTO log(id,habit,day,minute,changed) VALUES(lower(hex(randomblob(16))),?,?,?,?)",
                                        arrayOf<Any>(id,day,now.hour*60+now.minute,System.currentTimeMillis()))
                                    sum++
                                }
                                value=sum
                                period=p
                                goal=target
                            }
                            if(p!=period) break
                            if(trail.length<1920) trail.insert(0,when{ sum>=target -> "■";sum>0 -> "◧";else -> "□" })
                            if(sum>=target && running) streak++ else if(cursor!=day) running=false
                            cursor=begin-1
                        }
                        list.add(Item(id,rows.getString(2),rows.getLong(3).toInt(),
                            goal,value,period,trail.toString().padStart(210,'·'),streak,rows.getString(5),rows.getString(1)))
                    }
                }
                db.setTransactionSuccessful()
                list
            } finally {db.endTransaction()}
        }
    }

    private fun circleButton(color: Int, done: Boolean): Bitmap {
        val bitmap=Bitmap.createBitmap(120,120,Bitmap.Config.ARGB_8888)
        val canvas=Canvas(bitmap)
        val paint=Paint(Paint.ANTI_ALIAS_FLAG)
        paint.color=color
        canvas.drawCircle(60f,60f,59f,paint)
        paint.color=if(Color.luminance(color)>.179f) Color.BLACK else Color.WHITE
        paint.style=Paint.Style.STROKE
        paint.strokeWidth=8f
        paint.strokeCap=Paint.Cap.ROUND
        paint.strokeJoin=Paint.Join.ROUND
        if(done) canvas.drawPath(Path().apply { moveTo(32f,61f);lineTo(52f,81f);lineTo(88f,40f) },paint)
        else {
            canvas.drawLine(33f,60f,87f,60f,paint)
            canvas.drawLine(60f,33f,60f,87f,paint)
        }
        return bitmap
    }

    fun limit(c: Context, id: Int): Int {
        val provider = AppWidgetManager.getInstance(c).getAppWidgetInfo(id)?.provider
        return if (provider == ComponentName(c, SquareRitmWidget::class.java)) 1 else 3
    }

    fun selection(c: Context, id: Int): List<Long> {
        val data = prefs(c)
        val saved = data.getString("habits$id", null)
        val legacy = data.getLong(id.toString(), -1L)
        val ids = saved?.split(",")?.mapNotNull { it.toLongOrNull() }
            ?: listOf(legacy)
        return ids.filter { it > 0 }.distinct().take(limit(c,id))
    }

    fun shown(c:Context,id:Int):List<Long> =
        prefs(c).getString("shown$id",null)?.split(",")?.mapNotNull { it.toLongOrNull() }
            ?: selection(c,id)

    fun saveSelection(c: Context, id: Int, selected: List<Long>) {
        val choices = selected.distinct()
        require(choices.size in 1..limit(c,id))
        prefs(c).edit().putString("habits$id", choices.joinToString(","))
            .remove(id.toString()).remove("page$id").apply()
    }

    private fun render(c: Context, id: Int, all: List<Item>): RemoteViews {
        val data = prefs(c)
        val max = limit(c,id)
        val square = max == 1
        val options = AppWidgetManager.getInstance(c).getAppWidgetOptions(id)
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,110)
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,if(square)110 else 250)
        var selected = selection(c,id)
        if (selected.isEmpty() && all.isNotEmpty()) {
            // Migrate old list widgets once. Newly pinned widgets start with one habit.
            val count = if(data.getLong(id.toString(),-1L)==0L) max else 1
            selected = all.take(count).map { it.id }
            saveSelection(c,id,selected)
        }
        val dark = when(data.getString("theme","system")){
            "light" -> false
            "dark" -> true
            else -> (c.resources.configuration.uiMode and 48)==32
        }
        val amoled = dark && data.getBoolean("amoled",false)
        val landscape = c.resources.configuration.orientation == android.content.res.Configuration.ORIENTATION_LANDSCAPE
        val w = options.getInt(if(landscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
            else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,width)
        val h = options.getInt(if(landscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
            else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT,height)
        val frame = if (android.os.Build.VERSION.SDK_INT >= 31) {
            @Suppress("DEPRECATION")
            val sizes = options.getParcelableArrayList<android.util.SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
            sizes?.filter { it.width>0 && it.height>0 }?.minByOrNull {
                kotlin.math.abs(it.width-w) + kotlin.math.abs(it.height-h)
            }
        } else null
        val availableW = frame?.width?.toInt() ?: w
        val availableH = frame?.height?.toInt() ?: h
        val byId = all.associateBy { it.id }
        val grid = WidgetGrid.arrange(availableW,availableH,square,selected,all.map { it.id })
        val bands: List<List<Long?>> = grid.ifEmpty { listOf(listOf(null)) }
        val singleSquare = square && bands.size==1 && bands.first().size==1
        val side = if(android.os.Build.VERSION.SDK_INT >= 31)
            (minOf(availableW, availableH)-4).coerceAtLeast(48) else 110
        val gap = if(bands.size>1) 2 else 0
        val cellHeight = if(singleSquare) side else (availableH/bands.size-2*gap).coerceAtLeast(36)
        val text = if(dark) Color.WHITE else Color.BLACK
        val muted = if(dark) 0xffc7c7cc.toInt() else 0xff49494f.toInt()
        val views = RemoteViews(c.packageName,R.layout.ritm_widget)
        val pick = PendingIntent.getActivity(c,id,Intent(c,PickHabit::class.java).putExtra(WID,id),FLAGS)
        val open = PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),FLAGS)
        views.removeAllViews(R.id.rows)
        fun px(dp:Int) = (dp*c.resources.displayMetrics.density+.5f).toInt()
        fun card(item:Item?, cellWidth:Int): RemoteViews {
            val tiny = cellHeight < 60
            val inset = when { tiny -> 3; cellWidth < 100 -> 5; cellWidth < 180 -> 7; else -> 9 }
            val vertical = if(tiny) 2 else if(cellHeight<100) 5 else 7
            val head = when {
                android.os.Build.VERSION.SDK_INT < 31 -> 24
                tiny -> 19
                cellWidth < 115 -> 22
                cellWidth < 180 -> 24
                else -> 26
            }
            val row = RemoteViews(c.packageName,if(singleSquare) R.layout.widget_square else R.layout.widget_habit_row)
            if(android.os.Build.VERSION.SDK_INT >= 31) {
                val dp = android.util.TypedValue.COMPLEX_UNIT_DIP
                if(singleSquare) {
                    row.setViewLayoutWidth(R.id.panel,side.toFloat(),dp)
                    row.setViewLayoutHeight(R.id.panel,side.toFloat(),dp)
                }
                row.setViewLayoutHeight(R.id.header,head.toFloat(),dp)
            }
            row.setViewPadding(R.id.content,px(inset),px(vertical),px(inset),px(vertical))
            val color = item?.color ?: 0xff007aff.toInt()
            val tone = if(dark) Color.rgb((Color.red(color)*.55+115).toInt(),
                (Color.green(color)*.55+115).toInt(),(Color.blue(color)*.55+115).toInt()) else color
            val done = item != null && item.value >= item.goal
            val status = if(item!=null) "${item.value}/${item.goal}" else ""
            val label = item?.title ?: if(all.isEmpty()) "Создать" else "Выбрать"
            row.setImageViewBitmap(R.id.surface, WidgetArt.panel(cellWidth,cellHeight,dark,amoled,tone))
            row.setImageViewBitmap(R.id.glyph, WidgetArt.glyph(c,item?.icon ?: "🌱",tone,dark,amoled))
            row.setViewVisibility(R.id.glyph,if(cellWidth < 96) 8 else 0)
            row.setViewVisibility(R.id.habit_status,if(item!=null && item.goal>1 && cellWidth>=140) 0 else 8)
            row.setTextViewText(R.id.habit_title,label)
            row.setTextColor(R.id.habit_title,text)
            row.setTextViewTextSize(R.id.habit_title,android.util.TypedValue.COMPLEX_UNIT_SP,
                when { cellWidth < 112 -> 10f; cellWidth < 160 -> 11f; cellWidth < 200 -> 12f; else -> 14f })
            row.setTextViewText(R.id.habit_status,status)
            row.setTextColor(R.id.habit_status,muted)
            row.setImageViewBitmap(R.id.mark,circleButton(tone,done))
            val action = when {
                all.isEmpty() || done -> open
                item==null -> pick
                else -> PendingIntent.getBroadcast(c,id,Intent(c,RitmWidget::class.java)
                    .setAction(MARK).setData(android.net.Uri.parse("ritm://widget/$id/${item.id}"))
                    .putExtra(WID,id).putExtra("habit",item.id).putExtra("profile",Accounts.database(c)),FLAGS)
            }
            row.setContentDescription(R.id.mark,when {
                done || all.isEmpty() -> "Открыть Dotwave"
                item==null -> "Настроить виджет"
                else -> "Отметить ${item.title}"
            })
            val configure = if(all.isEmpty()) open else pick
            row.setOnClickPendingIntent(R.id.habit_title,configure)
            row.setContentDescription(R.id.habit_title,"$label · $status · Настроить виджет")
            row.setOnClickPendingIntent(R.id.mark,action)
            row.setOnClickPendingIntent(R.id.panel,configure)
            if(item!=null){
                // Some launchers keep extra outer padding when a square widget spans
                // several rows. Leave room for it without scaling the dots.
                val reserve = if (square && bands.size > 1) (cellHeight + 9) / 10 else 0
                val area = (cellHeight - 2*vertical - head - 3 - reserve).coerceAtLeast(6)
                row.setImageViewBitmap(R.id.trail,WidgetArt.history(c,item,cellWidth-2*inset,area,tone))
                row.setContentDescription(R.id.trail,"${item.title} · серия ${item.streak}")
                row.setOnClickPendingIntent(R.id.trail,open)
            }
            return row
        }
        for(keys in bands){
            val band = RemoteViews(c.packageName,R.layout.widget_band)
            band.removeAllViews(R.id.band)
            band.setViewPadding(R.id.band,0,px(gap),0,px(gap))
            val cellWidth = if(singleSquare) side else (availableW/keys.size-4).coerceAtLeast(46)
            for(key in keys) band.addView(R.id.band,card(byId[key],cellWidth))
            views.addView(R.id.rows,band)
        }
        data.edit().putString("shown$id",grid.flatten().joinToString(",")).apply()
        return views
    }

    fun refresh(c: Context, click: Intent? = null) {
        try {
            val manager = AppWidgetManager.getInstance(c)
            val ids = ids(c)
            if (ids.isEmpty()) return
            val source = click?.getIntExtra(WID,-1) ?: -1
            val target = click?.getLongExtra("habit",-1)?.takeIf {
                click.getStringExtra("profile")==Accounts.database(c) && source in ids && it in shown(c,source)
            }
            val all = items(c,target)
            Reminders.progress(c,all)
            for (id in ids) {
                manager.updateAppWidget(id,render(c,id,all))
            }
        } catch(e: Exception) { Log.e("RitmWidget","Refresh failed",e) }
    }
}

class SquareRitmWidget : RitmWidget()

open class RitmWidget : AppWidgetProvider() {
    // Includes APPWIDGET_UPDATE_OPTIONS. Read the new bounds on the same queue as marks.
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == AppWidgetManager.ACTION_APPWIDGET_DELETED) {
            val id=intent.getIntExtra(WID,-1)
            WidgetData.prefs(context).edit().remove(id.toString()).remove("page$id").remove("habits$id").remove("shown$id").apply()
            return
        }
        super.onReceive(context,intent)
        val pending = goAsync()
        WidgetData.queue.execute {
            try { WidgetData.refresh(context,intent.takeIf { it.action == MARK }) }
            finally { pending.finish() }
        }
    }
}

class PickHabit : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val id = intent.getIntExtra(WID,-1)
        if (id < 0) { finish(); return }
        WidgetData.queue.execute {
            val list = runCatching { WidgetData.items(this) }.getOrDefault(emptyList())
            runOnUiThread {
                if (isFinishing || isDestroyed) return@runOnUiThread
                if (list.isEmpty()) {
                    startActivity(Intent(this, MainActivity::class.java))
                    finish()
                    return@runOnUiThread
                }
                val max = WidgetData.limit(this,id)
                val chosen = WidgetData.selection(this,id).filter { key -> list.any { it.id==key } }.toMutableList()
                val labels = list.map { it.title }.toTypedArray()
                fun save() {
                    WidgetData.saveSelection(this,id,chosen)
                    WidgetData.queue.execute { WidgetData.refresh(applicationContext) }
                    finish()
                }
                val dialog = AlertDialog.Builder(this)
                    .setTitle(if(max==1) "Основная привычка" else "Закрепить до трёх привычек")
                    .setNegativeButton("Отмена") { _,_ -> finish() }
                    .setOnCancelListener { finish() }
                if(max==1){
                    dialog.setSingleChoiceItems(labels,list.indexOfFirst { it.id in chosen }) { _,index ->
                        chosen.clear()
                        chosen.add(list[index].id)
                        save()
                    }.show()
                }else{
                    val checked = BooleanArray(list.size) { list[it].id in chosen }
                    val picker = dialog.setMultiChoiceItems(labels,checked) { raw,index,on ->
                        val alert = raw as AlertDialog
                        val key = list[index].id
                        when {
                            !on -> chosen.remove(key)
                            chosen.size < max -> chosen.add(key)
                            else -> {
                                alert.listView.setItemChecked(index,false)
                                android.widget.Toast.makeText(this,"Можно выбрать до трёх привычек",android.widget.Toast.LENGTH_SHORT).show()
                            }
                        }
                        alert.getButton(AlertDialog.BUTTON_POSITIVE).isEnabled=chosen.isNotEmpty()
                    }.setPositiveButton("Сохранить") { _,_ -> if(chosen.isNotEmpty()) save() }.show()
                    picker.getButton(AlertDialog.BUTTON_POSITIVE).isEnabled=chosen.isNotEmpty()
                }
            }
        }
    }
}

