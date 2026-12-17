package dev.ritm

import android.app.*
import android.content.*
import android.os.Build
import android.service.quicksettings.TileService
import java.time.ZonedDateTime

class RitmTile:TileService(){
    @Suppress("DEPRECATION")
    override fun onClick(){
        val launch=Intent(this,MainActivity::class.java).setAction("dev.ritm.NEW").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if(Build.VERSION.SDK_INT>=34) startActivityAndCollapse(PendingIntent.getActivity(this,201,launch,PendingIntent.FLAG_IMMUTABLE))
        else startActivityAndCollapse(launch)
    }
}

class Reminders:BroadcastReceiver(){
    override fun onReceive(c:Context,intent:Intent){
        val work=goAsync()
        WidgetData.queue.execute {
            try{
                schedule(c,intent.getLongExtra("due",0))
                WidgetData.refresh(c)
            }finally{work.finish()}
        }
    }
    companion object {
        private const val channel="ritm_daily"
        internal fun progress(c:Context,items:List<Item>){
            val nm=c.getSystemService(NotificationManager::class.java)
            val id=WidgetData.prefs(c).getString("lock","")?.toLongOrNull()
            val h=items.find{it.id==id}
            if(h==null||!nm.areNotificationsEnabled()){nm.cancel(-900);return}
            val key="ritm_progress"
            nm.createNotificationChannel(NotificationChannel(key,"Прогресс привычки",NotificationManager.IMPORTANCE_LOW))
            val open=PendingIntent.getActivity(c,333,Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
            val card=Notification.Builder(c,key).setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle("${h.title} · ${h.value} из ${h.goal}")
                .setContentText("Серия · ${h.streak}    ${h.trail.takeLast(7)}")
                .setColor(h.color).setOngoing(true).setOnlyAlertOnce(true)
                .setVisibility(Notification.VISIBILITY_PUBLIC).setContentIntent(open).build()
            runCatching {nm.notify(-900,card)}
        }
        fun schedule(c:Context,due:Long=0){
            val nm=c.getSystemService(NotificationManager::class.java)
            val manager=c.getSystemService(AlarmManager::class.java)
            val prefs=WidgetData.prefs(c)
            val items=WidgetData.items(c)
            progress(c,items)
            val now=ZonedDateTime.now()
            val nowMs=System.currentTimeMillis()
            val alarms=items.associate { it.id to it.alarm }.toMutableMap()
            alarms[0L]=prefs.getString("general","")?:""
            var first=if(!prefs.getString("lock","").isNullOrEmpty() || WidgetData.ids(c).isNotEmpty())
                now.toLocalDate().plusDays(1).atStartOfDay(now.zone).toInstant().toEpochMilli() else Long.MAX_VALUE
            for((id,raw) in alarms){
                if(raw.isBlank())continue
                val minute=raw.substringBefore(":").toIntOrNull()?:continue
                val weekdays=raw.substringAfter(":")
                if(minute !in 0..1439)continue
                for(i in 0..7){
                    val date=now.toLocalDate().plusDays(i.toLong())
                    if(!weekdays.contains(date.dayOfWeek.value.toString()))continue
                    val at=date.atTime(minute/60,minute%60).atZone(now.zone).toInstant().toEpochMilli()
                    if(at>nowMs){ first=minOf(first,at);break }
                    if(due==0L || at<due || nowMs-at>6*3600000L)continue
                    val active=items.filter { (id==0L || it.id==id) && it.value<it.goal }
                    if(active.isEmpty() || !nm.areNotificationsEnabled())continue
                    nm.createNotificationChannel(NotificationChannel(channel,"Напоминания",NotificationManager.IMPORTANCE_DEFAULT))
                    val open=PendingIntent.getActivity(c,id.toInt(),Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
                    val title=if(id==0L)"Dotwave · осталось ${active.size}" else active.first().title
                    val notification=Notification.Builder(c,channel).setSmallIcon(android.R.drawable.ic_popup_reminder)
                        .setVisibility(Notification.VISIBILITY_PRIVATE).setContentTitle(title).setContentText("Время для привычки")
                        .setContentIntent(open).setAutoCancel(true).build()
                    runCatching {nm.notify(id.toInt(),notification)}
                }
            }
            val alarm=PendingIntent.getBroadcast(c,0,Intent(c,Reminders::class.java).putExtra("due",first),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            if(first==Long.MAX_VALUE)manager.cancel(alarm)
            else manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,first,alarm)
        }
    }
}
