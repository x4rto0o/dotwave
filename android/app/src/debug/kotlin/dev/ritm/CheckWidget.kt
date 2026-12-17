package dev.ritm

import android.app.Instrumentation
import android.os.Bundle

class CheckWidget : Instrumentation() {
    override fun onCreate(arguments: Bundle?) {
        super.onCreate(arguments)
        start()
    }
    override fun onStart() {
        val c = targetContext
        check(c.packageName == "dev.ritm.releasecheck")
        val item = WidgetData.items(c).single()
        check(item.period == 1 && item.value == 1 && item.goal == 3)
        val updated = WidgetData.items(c, item.id).single()
        check(updated.value == 2)
        finish(-1, Bundle().apply { putString("widget", "OK") })
    }
}
