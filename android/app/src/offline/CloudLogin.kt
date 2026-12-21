package dev.ritm

import android.content.Context

internal object CloudLogin {
    fun emailAvailable(c:Context)=false
    fun email(c:MainActivity, method:String, address:String, password:String,
              success:(String?,String?)->Unit, fail:(String)->Unit) = fail("Вход по почте не подключён")
    fun available(c:Context)=false
    fun logout(c:Context) {}
    fun start(c:MainActivity, success:(String,String?)->Unit, fail:(String)->Unit) =
        fail("Вход через Google пока не подключён")
}
