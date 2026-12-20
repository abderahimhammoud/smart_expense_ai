package com.example.smart_expense_ai

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import java.util.Calendar

class BillReminder : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "monthly_bills"
        private const val ID = 8144

        fun allowed(context: Context): Boolean {
            if (Build.VERSION.SDK_INT >= 33 &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
            if (Build.VERSION.SDK_INT >= 26) {
                val channel = context.getSystemService(NotificationManager::class.java).getNotificationChannel(CHANNEL)
                if (channel?.importance == NotificationManager.IMPORTANCE_NONE) return false
            }
            return NotificationManagerCompat.from(context).areNotificationsEnabled()
        }

        fun replace(context: Context, dates: List<Int>, title: String, body: String): Boolean {
            val prefs = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)
            val editor = prefs.edit()
            if (dates.isEmpty()) {
                editor.remove("dates")
                NotificationManagerCompat.from(context).cancel(ID)
            } else {
                editor.putStringSet("dates", dates.map { it.toString() }.toSet())
            }
            editor.putString("title", title).putString("body", body).apply()
            schedule(context)
            return dates.isEmpty() || allowed(context)
        }

        private fun calendar(day: Int) = Calendar.getInstance().apply {
            clear()
            set(day / 10000, day / 100 % 100 - 1, day % 100, 9, 0)
        }

        private fun schedule(context: Context) {
            val prefs = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)
            val manager = context.getSystemService(AlarmManager::class.java)
            val now = System.currentTimeMillis()
            val next = prefs.getStringSet("dates", emptySet()).orEmpty().map { it.toInt() }
                .filter { it != prefs.getInt("last", 0) && calendar(it).timeInMillis > now }.minOrNull()
            val intent = Intent(context, BillReminder::class.java).putExtra("day", next ?: 0)
            val alarm = PendingIntent.getBroadcast(context, ID, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            manager.cancel(alarm)
            if (next != null && allowed(context)) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, calendar(next).timeInMillis, alarm)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)
        val day = intent.getIntExtra("day", 0)
        val now = Calendar.getInstance()
        val today = now.get(Calendar.YEAR)*10000 + (now.get(Calendar.MONTH)+1)*100 + now.get(Calendar.DAY_OF_MONTH)
        if (day == today && day != prefs.getInt("last", 0) &&
            prefs.getStringSet("dates", emptySet()).orEmpty().contains(day.toString()) && allowed(context)) {
            val title = prefs.getString("title", "FinFloussi") ?: "FinFloussi"
            if (Build.VERSION.SDK_INT >= 26) {
                context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                    NotificationChannel(CHANNEL, title, NotificationManager.IMPORTANCE_DEFAULT))
            }
            val launch = PendingIntent.getActivity(context, ID, Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val notification = NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle(title).setContentText(prefs.getString("body", "FinFloussi"))
                .setContentIntent(launch).setAutoCancel(true).build()
            try {
                NotificationManagerCompat.from(context).notify(ID, notification)
                prefs.edit().putInt("last", day).apply()
            } catch (_: SecurityException) { /* Permission was revoked. */ }
        }
        schedule(context)
    }
}
