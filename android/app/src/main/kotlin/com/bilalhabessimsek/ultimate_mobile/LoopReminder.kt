package com.bilalhabessimsek.ultimate_mobile

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings

/**
 * Rutin hatırlatmalarını tam zamanlı AlarmManager alarmlarına çevirir.
 * Dart tarafı tüm alarmları yeniden hesaplayıp [replace] ile gönderir; eski
 * alarmlar kaydedilen request code listesi üzerinden iptal edilir.
 */
object LoopReminder {
    private const val PREFS = "loop_reminder_alarms"
    private const val KEY_CODES = "codes"

    fun canSchedule(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return manager.canScheduleExactAlarms()
    }

    /** Android 12+ ayar ekranını açar; izin verilmişse hiçbir şey yapmaz. */
    fun requestPermission(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || canSchedule(context)) return
        try {
            context.startActivity(
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                    data = Uri.parse("package:${context.packageName}")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                },
            )
        } catch (_: Exception) {
            // Cihaz ayar ekranını desteklemiyorsa inexact alarm kullanılır.
        }
    }

    fun replace(context: Context, alarms: List<*>) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val old = prefs.getString(KEY_CODES, "").orEmpty()
            .split(',')
            .mapNotNull { it.toIntOrNull() }
        old.forEach { manager.cancel(pending(context, it)) }

        val codes = mutableListOf<Int>()
        for (item in alarms) {
            val alarm = item as? Map<*, *> ?: continue
            val id = (alarm["id"] as? Number)?.toInt() ?: continue
            val at = (alarm["at"] as? Number)?.toLong() ?: continue
            if (at <= System.currentTimeMillis()) continue
            val intent = pending(
                context,
                id,
                alarm["title"]?.toString(),
                alarm["text"]?.toString(),
            )
            try {
                when {
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        !manager.canScheduleExactAlarms() ->
                        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.M ->
                        manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
                    else -> manager.set(AlarmManager.RTC_WAKEUP, at, intent)
                }
                codes.add(id)
            } catch (_: Exception) {
                // Tek alarm kurulamadıysa diğerlerini yine de dene.
            }
        }
        prefs.edit().putString(KEY_CODES, codes.joinToString(",")).apply()
    }

    private fun pending(
        context: Context,
        id: Int,
        title: String? = null,
        text: String? = null,
    ): PendingIntent {
        val intent = Intent(context, LoopReminderReceiver::class.java).apply {
            action = LoopReminderReceiver.ACTION
            putExtra("title", title ?: "Rutin")
            putExtra("text", text ?: "")
        }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
