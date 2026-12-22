package dev.ritm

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
    fun items(c: Context, mark: Long? = null, expected:Int?=null): List<Item> {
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
                            val begin=WidgetGrid.periodStart(cursor,p,rule.getLong(0))
                            var sum=(begin..cursor).sumOf { counts[it] ?: 0 }
                            if(cursor==day){
                                if(mark==id && sum<target && sum==expected){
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
        return ids.filter { it > 0 }.distinct().take(12)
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

    fun style(c:Context,id:Int):WidgetStyle {
        val raw=prefs(c).getString("style$id",null)?:return WidgetStyle()
        return runCatching {
            val obj=org.json.JSONObject(raw)
            WidgetStyle.read(obj.keys().asSequence().associateWith { obj.get(it) })
        }.getOrDefault(WidgetStyle())
    }

    fun configure(c:Context,id:Int,profile:String,selected:List<Long>,options:Map<*,*>) {
        require(profile==Accounts.database(c) && id in ids(c))
        val current=items(c).map { it.id }
        require(selected.isNotEmpty() && selected.size<=12 && selected.all { it in current })
        check(prefs(c).edit().putString("habits$id",selected.distinct().joinToString(","))
            .putString("style$id",org.json.JSONObject(WidgetStyle.read(options).values()).toString())
            .remove(id.toString()).remove("shown$id").commit())
        refresh(c,only=id)
    }

    // An instance can have preferences in dormant accounts as well.
    fun move(c:Context,from:Int,to:Int?=null) {
        val directory=java.io.File(c.applicationInfo.dataDir,"shared_prefs")
        val names=directory.listFiles().orEmpty().filter {
            it.name.startsWith("widget_choices") && it.extension=="xml"
        }.map { it.nameWithoutExtension }
        val stores=names.map { c.getSharedPreferences(it,Context.MODE_PRIVATE) } + prefs(c)
        for(p in stores.distinct()){
            val edit=p.edit()
            for((i,key) in WidgetStyle.keys(from).withIndex()){
                if(to!=null && key!="shown$from"){
                    val dest=WidgetStyle.keys(to)[i]
                    when(val v=p.all[key]){
                        is String -> edit.putString(dest,v)
                        is Long -> edit.putLong(dest,v)
                        is Int -> edit.putInt(dest,v)
                    }
                }
                edit.remove(key)
            }
            edit.apply()
        }
    }

    fun clearViews(c:Context){
        for(id in ids(c)){
            val view=RemoteViews(c.packageName,R.layout.widget_rows)
            view.removeAllViews(R.id.rows)
            AppWidgetManager.getInstance(c).updateAppWidget(id,view)
        }
    }

    fun render(
        c: Context, id: Int, all: List<Item>,
        options: Bundle = AppWidgetManager.getInstance(c).getAppWidgetOptions(id),
        square: Boolean = limit(c, id) == 1
    ): RemoteViews {
        val data = prefs(c)
        val max = if (square) 1 else 3
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,110)
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,if(square)110 else 250)
        var selected = selection(c,id)
        if (selected.isEmpty() && all.isNotEmpty()) {
            // Migrate old list widgets once. Newly pinned widgets start with one habit.
            val count = if(data.getLong(id.toString(),-1L)==0L) max else 1
            selected = all.take(count).map { it.id }
            saveSelection(c,id,selected)
        }
        val style=style(c,id)
        val dark = when(if(style.theme=="app")data.getString("theme","system") else style.theme){
            "light" -> false
            "dark" -> true
            else -> (c.resources.configuration.uiMode and 48)==32
        }
        val amoled = dark && style.theme=="app" && data.getBoolean("amoled",false)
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
        data.edit().putString("frame$id","${availableW}x$availableH").apply()
        val grid = WidgetGrid.arrange(availableW,availableH,square,selected,all.map { it.id },style.auto)
        val bands: List<List<Long?>> = grid.ifEmpty { listOf(listOf(null)) }
        val singleSquare = square && bands.size==1 && bands.first().size==1 && availableW < availableH*1.65f
        val side = if(android.os.Build.VERSION.SDK_INT >= 31)
            (minOf(availableW, availableH)-4).coerceAtLeast(48) else 110
        val gap = if(bands.size>1) 2 else 0
        val cellHeight = if(singleSquare) side else (availableH/bands.size-2*gap).coerceAtLeast(36)
        val text = if(dark) Color.WHITE else Color.BLACK
        val muted = if(dark) 0xffc7c7cc.toInt() else 0xff49494f.toInt()
        val views = RemoteViews(c.packageName,R.layout.widget_rows)
        views.removeAllViews(R.id.rows)
        val profile=Accounts.database(c)
        fun intent(action:String,key:Long)=android.net.Uri.Builder().scheme("dotwave").authority("widget")
            .appendPath(profile).appendPath(id.toString()).appendPath(action).appendPath(key.toString())
            .appendPath(today().toString()).build()
        fun px(dp:Int) = (dp*c.resources.displayMetrics.density+.5f).toInt()
        val remaining=(if(style.auto) all.size else selected.size)-grid.flatten().size
        fun card(item:Item?, cellWidth:Int,last:Boolean): RemoteViews {
            val key=item?.id?:-1L
            val pick=PendingIntent.getActivity(c,id,Intent(c,PickHabit::class.java)
                .setData(intent("pick",key)).putExtra(WID,id).putExtra("profile",profile),FLAGS)
            val open=PendingIntent.getActivity(c,id,Intent(c,MainActivity::class.java)
                .setData(intent("open",key)).setAction(if(all.isEmpty()) "dev.ritm.NEW" else Intent.ACTION_MAIN)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),FLAGS)
            val tiny=cellHeight<55
            val inset=if(cellWidth<210) 4 else 8
            val vertical=if(tiny) 0 else if(cellHeight<110) 3 else 6
            val row=RemoteViews(c.packageName,if(singleSquare) R.layout.widget_square else R.layout.widget_habit_row)
            if(singleSquare && android.os.Build.VERSION.SDK_INT>=31){
                val dp=android.util.TypedValue.COMPLEX_UNIT_DIP
                row.setViewLayoutWidth(R.id.panel,side.toFloat(),dp)
                row.setViewLayoutHeight(R.id.panel,side.toFloat(),dp)
            }
            row.setViewPadding(R.id.content,px(inset),px(vertical),px(inset),px(vertical))
            val color=if(style.accent) data.getInt("accent",0xff007aff.toInt()) else item?.color?:0xff007aff.toInt()
            val tone=when{
                dark && Color.luminance(color)<.35f -> androidx.core.graphics.ColorUtils.blendARGB(color,Color.WHITE,.52f)
                !dark && Color.luminance(color)>.25f -> androidx.core.graphics.ColorUtils.blendARGB(color,Color.BLACK,.55f)
                else -> color
            }
            val done=item!=null && item.value>=item.goal
            val status=if(item!=null) "${item.value}/${item.goal}" else ""
            val label=item?.title?:if(all.isEmpty()) "Добавить привычку" else "Выбрать заново"
            row.setImageViewBitmap(R.id.surface,WidgetArt.panel(cellWidth,cellHeight,dark,amoled,tone,style))
            row.setImageViewBitmap(R.id.glyph,WidgetArt.glyph(c,item?.icon?:"🌱",tone,dark,amoled))
            row.setViewVisibility(R.id.glyph,if(item==null || !singleSquare && cellWidth<270) 8 else 0)
            row.setViewVisibility(R.id.habit_status,if(item==null) 8 else 0)
            row.setTextViewText(R.id.habit_title,label)
            row.setTextColor(R.id.habit_title,text)
            row.setTextViewTextSize(R.id.habit_title,android.util.TypedValue.COMPLEX_UNIT_SP,if(cellWidth<200) 12f else 14f)
            row.setTextViewText(R.id.habit_status,status)
            row.setTextColor(R.id.habit_status,text)
            row.setImageViewBitmap(R.id.mark,circleButton(tone,done))
            val action=when{
                all.isEmpty() || done -> open
                item==null -> pick
                else -> PendingIntent.getBroadcast(c,id,Intent(c,RitmWidget::class.java)
                    .setAction(MARK).setData(intent("mark-${item.value}",key))
                    .putExtra(WID,id).putExtra("habit",key).putExtra("profile",profile)
                    .putExtra("expected",item.value).putExtra("day",today()),FLAGS)
            }
            row.setContentDescription(R.id.mark,when{
                all.isEmpty()->label
                done->"Открыть Dotwave"
                item==null->"Выбрать заново"
                else->"Отметить ${item.title}"
            })
            val configure=if(all.isEmpty())open else pick
            row.setOnClickPendingIntent(R.id.habit_title,configure)
            row.setContentDescription(R.id.habit_title,"$label · $status · Настроить виджет")
            row.setOnClickPendingIntent(R.id.mark,action)
            row.setOnClickPendingIntent(R.id.panel,configure)
            val showMore=last && remaining>0 && bands.size>1
            val period=listOf("За день","За неделю","За месяц")[item?.period?:0]
            val caption=if(showMore)"Ещё $remaining ›" else if(style.streak && item!=null) "$period · серия ${item.streak}" else period
            row.setTextViewText(R.id.period,caption)
            row.setTextColor(R.id.period,if(showMore)tone else muted)
            row.setOnClickPendingIntent(R.id.period,open)
            row.setViewVisibility(R.id.period,if(item==null || tiny && !showMore)8 else 0)
            val history=item!=null && style.history && (if(singleSquare) side>=142 else cellWidth>=260)
            row.setViewVisibility(R.id.trail,if(history)0 else 8)
            if(item!=null){
                row.setImageViewBitmap(R.id.ring,WidgetArt.ring(tone,item.value,item.goal))
                row.setOnClickPendingIntent(R.id.ring,open)
                if(history){
                    val area=if(singleSquare)(side-60)/3 else cellHeight-2*vertical-8
                    val span=if(singleSquare)side-2*inset else (cellWidth-2*inset-96)*2/5
                    row.setImageViewBitmap(R.id.trail,WidgetArt.history(c,item,span,area,tone))
                    row.setContentDescription(R.id.trail,"${item.title} · серия ${item.streak}")
                    row.setOnClickPendingIntent(R.id.trail,open)
                }
            }
            return row
        }
        for(keys in bands){
            val band = RemoteViews(c.packageName,R.layout.widget_line)
            band.removeAllViews(R.id.band)
            band.setViewPadding(R.id.band,0,px(gap),0,px(gap))
            val cellWidth = if(singleSquare) side else (availableW/keys.size-4).coerceAtLeast(46)
            for(key in keys) band.addView(R.id.band,card(byId[key],cellWidth,key==grid.lastOrNull()?.lastOrNull()))
            views.addView(R.id.rows,band)
        }
        data.edit().putString("shown$id",grid.flatten().joinToString(",")).apply()
        return views
    }

    fun refresh(c: Context, click: Intent? = null, only:Int?=null) {
        try {
            val manager = AppWidgetManager.getInstance(c)
            val ids = ids(c)
            if (ids.isEmpty()) return
            val source = click?.getIntExtra(WID,-1) ?: -1
            val target = click?.getLongExtra("habit",-1)?.takeIf {
                click.getStringExtra("profile")==Accounts.database(c) && source in ids && click.getLongExtra("day",-1)==today() && it in shown(c,source)
            }
            val all = items(c,target,click?.getIntExtra("expected",-1))
            Reminders.progress(c,all)
            for (id in ids) {
                if(only!=null && id!=only)continue
                if(target!=null && target !in shown(c,id))continue
                manager.updateAppWidget(id,render(c,id,all))
            }
            if(target!=null) MainActivity.notifyMark(c)
        } catch(e: Exception) { Log.e("RitmWidget","Refresh failed",e) }
    }
}

class SquareRitmWidget : RitmWidget()

open class RitmWidget : AppWidgetProvider() {
    override fun onDeleted(context:Context, ids:IntArray){
        WidgetData.queue.execute { ids.forEach { WidgetData.move(context,it) } }
    }
    override fun onRestored(context:Context,oldWidgetIds:IntArray,newWidgetIds:IntArray){
        WidgetData.queue.execute { oldWidgetIds.zip(newWidgetIds).forEach { (old,new) ->
            if(old!=new)WidgetData.move(context,old,new)
        } }
    }
    // Includes APPWIDGET_UPDATE_OPTIONS. Read the new bounds on the same queue as marks.
    override fun onReceive(context: Context, intent: Intent) {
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
        val profile=Accounts.database(this)
        if (id !in WidgetData.ids(this) || (intent.hasExtra("profile") && intent.getStringExtra("profile")!=profile)) { finish(); return }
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
                val chosen = WidgetData.selection(this,id).filter { key -> list.any { it.id==key } }.take(max).toMutableList()
                val labels = list.map { it.title }.toTypedArray()
                fun save() {
                    WidgetData.queue.execute {
                        if(Accounts.database(this)==profile && id in WidgetData.ids(this)){
                            WidgetData.saveSelection(this,id,chosen)
                            WidgetData.refresh(applicationContext,only=id)
                        }
                    }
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

