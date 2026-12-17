package dev.ritm

import android.content.Context

internal object CloudLogin {
    fun available(c:Context)=false
    fun logout(c:Context) {}
    fun start(c:MainActivity, success:(String,String?)->Unit, fail:(String)->Unit) =
        fail("Вход через Google пока не подключён")
}
