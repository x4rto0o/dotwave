package dev.ritm

import android.app.NotificationManager
import android.content.Context
import android.util.Base64
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.UUID
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

internal object Accounts {
    private fun prefs(c:Context)=c.getSharedPreferences("dotwave_profiles",Context.MODE_PRIVATE)
    fun database(c:Context):String=prefs(c).getString("db","ritm.db")!!
    fun session(c:Context) = mapOf(
        "db" to database(c), "name" to prefs(c).getString("name",null),
        "email" to CloudLogin.emailAvailable(c), "provider" to prefs(c).getString("provider",null),
        "google" to CloudLogin.available(c), "online" to prefs(c).getBoolean("online",false)
    )
    private fun derive(password:String,salt:ByteArray):ByteArray {
        val spec = PBEKeySpec(password.toCharArray(),salt,600000,256)
        return try { SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded }
        finally { spec.clearPassword() }
    }
    private fun encode(value:ByteArray)=Base64.encodeToString(value,Base64.NO_WRAP)
    private fun freshDb()="dotwave-${UUID.randomUUID()}.db"

    fun handle(c:MainActivity,call:MethodCall,result:MethodChannel.Result){
        if(call.method=="session"){ result.success(session(c)); return }
        fun complete(uid:String?=null, display:String?=null){
            WidgetData.queue.execute {
                try {
                    val p=prefs(c)
                    val edit=p.edit()
                    val key=call.argument<String>("name").orEmpty().trim()
                    val user="local:"+android.net.Uri.encode(key.lowercase())
                    val password=call.argument<String>("password").orEmpty()
                    val logged=p.contains("name")
                    require(logged==(call.method=="logout")) {"Состояние аккаунта изменилось"}
                    val next=when(call.method){
                        "register" -> {
                            require(key.length in 2..32 && password.length in 8..128) {"Проверь имя и пароль"}
                            require(!p.contains(user)) {"Это имя уже занято на устройстве"}
                            val salt=ByteArray(16).also { SecureRandom().nextBytes(it) }
                            val hash=derive(password,salt)
                            edit.putString(user,database(c)).putString("$user/salt",encode(salt))
                                .putString("$user/hash",encode(hash)).putString("$user/name",key)
                                .putString("guest",freshDb()).putString("name",key)
                            database(c)
                        }
                        "login" -> {
                            val message="Неверное имя или пароль"
                            val path=requireNotNull(p.getString(user,null)){message}
                            val salt=Base64.decode(p.getString("$user/salt",null)!!,Base64.NO_WRAP)
                            val expected=Base64.decode(p.getString("$user/hash",null)!!,Base64.NO_WRAP)
                            require(MessageDigest.isEqual(expected,derive(password,salt))){message}
                            edit.putString("name",p.getString("$user/name",key))
                            path
                        }
                        "logout" -> {
                            if(p.getBoolean("online",false)) CloudLogin.logout(c)
                            edit.remove("name").remove("provider")
                            p.getString("guest","ritm.db")!!
                        }
                        "google", "emailLogin", "emailRegister" -> {
                            edit.putString("provider",if(call.method=="google") "google" else "email")
                            require(!uid.isNullOrEmpty())
                            val path=p.getString("google:$uid",null) ?: freshDb()
                            edit.putString("google:$uid",path).putString("name",display ?: "Google")
                            path
                        }
                        else -> error("Unknown method")
                    }
                    check(edit.putString("db",next).putBoolean("online",uid!=null).commit())
                    c.getSystemService(NotificationManager::class.java).cancelAll()
                    runCatching { WidgetData.clearViews(c) }
                    runCatching { WidgetData.refresh(c); Reminders.schedule(c) }
                    c.runOnUiThread { result.success(null) }
                } catch(e:Exception) {
                    val msg=if(e is IllegalArgumentException) e.message else "Не удалось переключить аккаунт"
                    c.runOnUiThread { result.error("profile",msg,null) }
                }
            }
        }
        if(call.method=="google"){
            CloudLogin.start(c,{id,name->complete(id,name)},{msg->result.error("google",msg,null)})
        } else if (call.method.startsWith("email")) {
            CloudLogin.email(c, call.method, call.argument<String>("name").orEmpty().trim(),
                call.argument<String>("password").orEmpty(),
                { id, name -> if (id == null) result.success(null) else complete(id, name) },
                { msg -> result.error("email", msg, null) })
        } else complete()
    }
}
