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
 * Seasonal launcher icons: Christmas for December 2026, New Year for January
 * 2027, then the normal one. Switches on the device's clock without the app
 * being opened or updated.
 */
object SeasonalIcon {
    private const val TAG = "SeasonalIcon"
    private const val NORMAL = "com.example.jidoapp.MainActivity"
    private const val CHRISTMAS = "com.example.jidoapp.ChristmasLauncher"
    private const val NEW_YEAR = "com.example.jidoapp.NewYearLauncher"

    private fun startOf(year: Int, month: Int): Long = Calendar.getInstance().apply {
        clear()
        set(year, month, 1, 0, 0, 0)
    }.timeInMillis

    fun sync(context: Context) {
        try {
            val c = Calendar.getInstance()
            val year = c.get(Calendar.YEAR)
            val month = c.get(Calendar.MONTH)
            val wanted = when {
                year == 2026 && month == Calendar.DECEMBER -> CHRISTMAS
                year == 2027 && month == Calendar.JANUARY -> NEW_YEAR
                else -> NORMAL
            }
            // Enable first, so there is always a launcher entry.
            set(context, wanted, true)
            for (other in listOf(NORMAL, CHRISTMAS, NEW_YEAR)) {
                if (other != wanted) set(context, other, false)
            }
            if (wanted == CHRISTMAS) scheduleSwitch(context, startOf(2027, Calendar.JANUARY))
            if (wanted == NEW_YEAR) scheduleSwitch(context, startOf(2027, Calendar.FEBRUARY))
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

    private fun scheduleSwitch(context: Context, at: Long) {
        val intent = PendingIntent.getBroadcast(
            context, 20261231, Intent(context, SeasonalIconReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at + 60_000, intent)
    }
}

/** Alarm at the next switch, plus reboot / app update / clock changes (which drop or move it). */
class SeasonalIconReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = SeasonalIcon.sync(context)
}
