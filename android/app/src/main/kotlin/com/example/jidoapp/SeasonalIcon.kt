package com.example.jidoapp

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.util.Log
import java.util.Calendar

/**
 * Christmas launcher icon for December 2026. Goes back to the normal icon at
 * the new year (device time) without the app being opened or updated.
 */
object SeasonalIcon {
    private const val TAG = "SeasonalIcon"
    private const val NORMAL = "com.example.jidoapp.MainActivity"
    private const val CHRISTMAS = "com.example.jidoapp.ChristmasLauncher"

    private fun newYear(): Long = Calendar.getInstance().apply {
        clear()
        set(2027, Calendar.JANUARY, 1, 0, 0, 0)
    }.timeInMillis

    private fun isSeason(now: Long): Boolean {
        val c = Calendar.getInstance().apply { timeInMillis = now }
        return c.get(Calendar.YEAR) == 2026 && c.get(Calendar.MONTH) == Calendar.DECEMBER
    }

    fun sync(context: Context) {
        try {
            val now = System.currentTimeMillis()
            val season = isSeason(now)
            // Enable first, so there is always a launcher entry.
            if (season) {
                set(context, CHRISTMAS, true)
                set(context, NORMAL, false)
                scheduleRevert(context)
            } else {
                set(context, NORMAL, true)
                set(context, CHRISTMAS, false)
            }
        } catch (e: Exception) {
            Log.w(TAG, "icon sync failed", e)
        }
    }

    private fun set(context: Context, name: String, enabled: Boolean) {
        val component = ComponentName(context.packageName, name)
        val want = if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        val pm = context.packageManager
        val current = pm.getComponentEnabledSetting(component)
        val isDefault = current == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT &&
            enabled == (name == NORMAL)
        if (current == want || isDefault) return
        pm.setComponentEnabledSetting(component, want, PackageManager.DONT_KILL_APP)
    }

    private fun scheduleRevert(context: Context) {
        val intent = PendingIntent.getBroadcast(
            context, 20261231, Intent(context, SeasonalIconReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, newYear() + 60_000, intent)
    }
}

/** Alarm at the new year, plus reboot / app update / clock changes (which drop or move it). */
class SeasonalIconReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = SeasonalIcon.sync(context)
}
