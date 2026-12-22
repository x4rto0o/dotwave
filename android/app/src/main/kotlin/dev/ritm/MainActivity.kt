package dev.ritm

import android.app.*
import android.content.*
import android.content.pm.*
import android.graphics.drawable.Icon
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity:FlutterActivity(){
    companion object {
        private var current=java.lang.ref.WeakReference<MainActivity>(null)
        fun notifyMark(c:Context) {
            val db=Accounts.database(c)
            current.get()?.let { activity -> activity.runOnUiThread {
                if(!activity.isDestroyed && db==Accounts.database(activity))activity.bridge?.invokeMethod("marked",db)
            } }
        }
    }
    private var waiting:MethodChannel.Result?=null
    private var photoProfile:String?=null
    private var payload=""
    private var bridge:MethodChannel?=null
    private var permissionResult:MethodChannel.Result?=null
    private fun quick():String{
        val value=intent?.action
        if(value=="dev.ritm.NEW"||value=="dev.ritm.MARK_ONE"){
            intent.action=Intent.ACTION_MAIN
            return value
        }
        return ""
    }
    override fun onNewIntent(intent:Intent){
        super.onNewIntent(intent)
        setIntent(intent)
        bridge?.invokeMethod("shortcut",quick())
    }
    override fun onRequestPermissionsResult(code:Int,permissions:Array<out String>,results:IntArray){
        super.onRequestPermissionsResult(code,permissions,results)
        if(code==180){
            permissionResult?.success(results.firstOrNull()==0)
            permissionResult=null
        }
    }
    private fun document(uri:Uri,write:String?,result:MethodChannel.Result){
        Thread {
            try{
                require(uri.scheme=="content")
                val value=if(write!=null){
                    require(write.toByteArray().size<=32*1024*1024)
                    contentResolver.openOutputStream(uri,"wt")!!.bufferedWriter().use {it.write(write)}
                    "ok"
                }else{
                    contentResolver.openInputStream(uri)!!.bufferedReader().use { r ->
                        val out=StringBuilder()
                        val chars=CharArray(8192)
                        while(true){
                            val n=r.read(chars)
                            if(n<0)break
                            require(out.length+n<=32*1024*1024)
                            out.append(chars,0,n)
                        }
                        out.toString()
                    }
                }
                runOnUiThread {result.success(value)}
            }catch(e:Exception){runOnUiThread{result.error("file","Файл недоступен",null)}}
        }.start()
    }
    @Deprecated("Flutter activity result")
    override fun onActivityResult(code:Int,status:Int,data:Intent?){
        if(code !in 611..615){ super.onActivityResult(code,status,data);return }
        val result=waiting?:return
        waiting=null
        val uri=data?.data
        if(status!=Activity.RESULT_OK||uri==null){result.success(null);return}
        if(code==615){
            val profile=photoProfile
            Thread {
                val photo=runCatching { ProfilePhoto.read(contentResolver,uri) }.getOrNull()
                runOnUiThread {
                    if(profile!=Accounts.database(this)) result.success(null)
                    else if(photo==null) result.error("photo","Не удалось прочитать фото",null)
                    else result.success(photo)
                }
            }.start()
            return
        }
        if(code>=613){
            try{
                contentResolver.takePersistableUriPermission(uri,3)
                result.success(uri.toString())
            }catch(e:Exception){result.error("grant","Нет доступа",null)}
        }else document(uri,if(code==611)payload else null,result)
        payload=""
    }
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        current=java.lang.ref.WeakReference(this)
        runCatching {
            getSystemService(ShortcutManager::class.java).dynamicShortcuts=listOf("NEW" to "Новая привычка","MARK_ONE" to "Отметить").map { (key,title)->
                ShortcutInfo.Builder(this,key).setShortLabel(title)
                    .setIcon(Icon.createWithResource(this,R.mipmap.ic_launcher))
                    .setIntent(Intent(this,MainActivity::class.java).setAction("dev.ritm.$key")).build()
            }
        }
        bridge=MethodChannel(engine.dartExecutor.binaryMessenger,"dev.ritm/widgets")
        bridge!!.setMethodCallHandler { call,result ->
          try{
            when(call.method){
                "session","register","login","logout","google","emailLogin","emailRegister","emailReset" -> Accounts.handle(this,call,result)
                "profilePhoto" -> {
                    check(waiting==null)
                    photoProfile=Accounts.database(this)
                    val picker=if(android.os.Build.VERSION.SDK_INT>=33)
                        Intent(android.provider.MediaStore.ACTION_PICK_IMAGES).setType("image/*") else null
                    val fallback=Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*")
                    startActivityForResult(if(picker?.resolveActivity(packageManager)!=null) picker else fallback,615)
                    waiting=result
                }
                "quick" -> result.success(quick())
                "widgetIds" -> {
                    val ids=WidgetData.ids(this)
                    result.success(ids.associate { it.toString() to mapOf("limit" to WidgetData.limit(this,it),"ids" to WidgetData.shown(this,it),
                        "selected" to WidgetData.selection(this,it),"style" to WidgetData.style(this,it).values(),
                        "profile" to Accounts.database(this),"frame" to WidgetData.prefs(this).getString("frame$it",null)) })
                }
                "saveWidget" -> {
                    val id=call.argument<Int>("id")!!
                    val ids=call.argument<List<Number>>("selected")!!.map{it.toLong()}
                    val style=call.argument<Map<*,*>>("style")!!
                    val profile=call.argument<String>("profile")!!
                    WidgetData.queue.execute {
                        val ok=runCatching { WidgetData.configure(applicationContext,id,profile,ids,style) }.isSuccess
                        runOnUiThread { result.success(ok) }
                    }
                }
                "configureWidget" -> {
                    val id=call.arguments as Int
                    if(id in WidgetData.ids(this)){
                        startActivity(Intent(this,PickHabit::class.java).putExtra(android.appwidget.AppWidgetManager.EXTRA_APPWIDGET_ID,id))
                    }
                    result.success(null)
                }
                "refresh" -> {
                    if(call.arguments!=null) WidgetData.prefs(this).edit()
                        .putString("theme",call.argument<String>("theme"))
                        .putInt("accent",call.argument<Number>("accent")?.toInt()?:0xff007aff.toInt())
                        .putBoolean("amoled",call.argument<Boolean>("amoled")==true).apply()
                    WidgetData.queue.execute { WidgetData.refresh(applicationContext) }
                    result.success(null)
                }
                "alarms" -> {
                    WidgetData.prefs(this).edit().putString("general",call.argument<String>("general"))
                        .putString("lock",call.argument<String>("lock")).apply()
                    WidgetData.queue.execute {runCatching{Reminders.schedule(applicationContext)}}
                    result.success(null)
                }
                "permission" -> {
                    if(android.os.Build.VERSION.SDK_INT>=33 && checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=0){
                        permissionResult=result
                        requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"),180)
                    }else result.success(getSystemService(NotificationManager::class.java).areNotificationsEnabled())
                }
                "pin" -> {
                    val m=android.appwidget.AppWidgetManager.getInstance(this)
                    val provider=if(call.arguments==2) SquareRitmWidget::class.java else RitmWidget::class.java
                    result.success(m.isRequestPinAppWidgetSupported && m.requestPinAppWidget(ComponentName(this,provider),null,null))
                }
                "export","import","link","create" -> {
                    check(waiting==null)
                    val code=611+listOf("export","import","link","create").indexOf(call.method)
                    val save=code==611||code==614
                    payload=call.arguments as? String?:""
                    val pick=Intent(if(save)Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE).setType(if(save)"application/json" else "*/*")
                    if(save)pick.putExtra(Intent.EXTRA_TITLE,"Dotwave-${System.currentTimeMillis()}.json")
                    if(code>=613)pick.addFlags(3 or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                    startActivityForResult(pick,code)
                    waiting=result
                }
                "file" -> document(Uri.parse(call.argument<String>("uri")),call.argument<String>("write"),result)
                "share" -> {
                    val f=File(cacheDir,"cards").apply{mkdirs()}
                    val image=File(f,"ritm.png")
                    image.writeBytes(call.arguments as ByteArray)
                    val uri=FileProvider.getUriForFile(this,"$packageName.cards",image)
                    startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("image/png")
                        .putExtra(Intent.EXTRA_STREAM,uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),"Поделиться"))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
          }catch(e:Exception){result.error("android",e.message,null)}
        }
    }
}
