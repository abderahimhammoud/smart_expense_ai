package com.example.smart_expense_ai

import android.app.Notification
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.service.notification.StatusBarNotification
import java.security.MessageDigest
import java.util.ArrayDeque
import org.json.JSONArray
import org.json.JSONObject

// Both entry points live in the app process. All queue operations use this monitor.
internal object WalletQueue {
    @Volatile var connected = false
    private const val WEEK = 7L * 24 * 60 * 60 * 1000
    private const val SHELL = "com.android.shell"
    private val handler = Handler(Looper.getMainLooper())
    private val learn = ArrayDeque<Map<String, Any>>()
    private var until = 0L
    private val expire = Runnable { stopLearn() }
    private fun selection(c: Context) = c.getSharedPreferences("wallet_active", Context.MODE_PRIVATE)
    private fun prefs(c: Context) = c.getSharedPreferences(
        "wallet_" + selection(c).getString("profile", "inactive"), Context.MODE_PRIVATE)

    @Synchronized fun select(c: Context, owner: String?) {
        stopLearn()
        val profile = owner?.let {
            android.util.Base64.encodeToString(it.toByteArray(), android.util.Base64.URL_SAFE or android.util.Base64.NO_WRAP)
        }
        check(selection(c).edit().putString("profile", profile).commit())
    }

    @Synchronized fun erase(c: Context) {
        stopLearn()
        check(prefs(c).edit().clear().commit())
        select(c, null)
    }
    fun enabled(c: Context) = BuildConfig.WALLET_CAPTURE && prefs(c).getBoolean("enabled", false)

    @Synchronized fun configure(c: Context, enabled: Boolean, packages: List<String>) {
        if (!enabled) stopLearn()
        val allowed = packages.toSet() - SHELL
        check(prefs(c).edit().putBoolean("enabled", enabled && BuildConfig.WALLET_CAPTURE)
            .putStringSet("packages", allowed).commit())
        if (enabled && !connected && android.os.Build.VERSION.SDK_INT >= 24) {
            runCatching {
                android.service.notification.NotificationListenerService.requestRebind(
                    android.content.ComponentName(c, WalletNotificationService::class.java))
            }
        }
    }

    @Synchronized fun startLearn(c: Context, minutes: Int) {
        stopLearn()
        check(enabled(c) && connected)
        val duration = minutes.coerceIn(1, 5) * 60000L
        until = SystemClock.elapsedRealtime() + duration
        handler.postDelayed(expire, duration)
    }

    @Synchronized fun stopLearn() {
        handler.removeCallbacks(expire)
        learn.clear()
        until = 0
    }

    private fun learning(): Boolean {
        if (until != 0L && SystemClock.elapsedRealtime() >= until) stopLearn()
        return until != 0L
    }

    @Synchronized fun learned() = if (learning()) learn.toList() else emptyList()

    @Synchronized fun receive(c: Context, sbn: StatusBarNotification) {
        if (!enabled(c)) return
        val pkg = sbn.packageName
        val allowed = if (pkg == SHELL) BuildConfig.DEBUG else
            prefs(c).getStringSet("packages", emptySet())?.contains(pkg) == true
        val preview = learning()
        if (!allowed && !preview) return
        if (sbn.isOngoing || sbn.notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val extras = sbn.notification.extras ?: return
        fun field(key: String) = runCatching {
            extras.getCharSequence(key)?.take(1024)?.toString().orEmpty()
        }.getOrDefault("")
        val title = field(Notification.EXTRA_TITLE)
        val text = field(Notification.EXTRA_TEXT).ifBlank { field(Notification.EXTRA_SUB_TEXT) }
        // Tags can contain user text. Keep only an opaque digest of the system key.
        val key = android.util.Base64.encodeToString(
            MessageDigest.getInstance("SHA-256").digest(sbn.key.toByteArray()),
            android.util.Base64.NO_WRAP or android.util.Base64.URL_SAFE)
        val row = mapOf<String, Any>("key" to key, "package" to pkg,
            "title" to title, "text" to text, "postTimeMs" to sbn.postTime)
        if (preview) {
            if (learn.size >= 30) learn.removeFirst()
            learn.addLast(row)
        }
        if (!allowed || sbn.postTime < System.currentTimeMillis() - WEEK) return
        val queue = read(c)
        if (queue.any { it["key"] == key && it["postTimeMs"] == sbn.postTime }) return
        queue.add(row + ("bigText" to field(Notification.EXTRA_BIG_TEXT)))
        save(c, queue.takeLast(500))
    }

    private fun read(c: Context): MutableList<Map<String, Any>> {
        val cutoff = System.currentTimeMillis() - WEEK
        val rows = mutableListOf<Map<String, Any>>()
        try {
            val data = JSONArray(prefs(c).getString("queue", "[]") ?: "[]")
            for (i in maxOf(0, data.length() - 500) until data.length()) {
                val item = data.getJSONObject(i)
                val time = item.getLong("postTimeMs")
                if (time < cutoff || time > System.currentTimeMillis() + 60000) continue
                if (!BuildConfig.DEBUG && item.getString("package") == SHELL) continue
                rows.add(mapOf("key" to item.getString("key"), "package" to item.getString("package"),
                    "title" to item.getString("title"), "text" to item.getString("text"),
                    "bigText" to item.getString("bigText"), "postTimeMs" to time))
            }
            if (rows.size != data.length()) save(c, rows)
        } catch (_: Exception) {
            prefs(c).edit().remove("queue").apply()
            rows.clear()
        }
        return rows
    }

    private fun save(c: Context, rows: List<Map<String, Any>>) {
        val data = JSONArray()
        rows.forEach { data.put(JSONObject(it)) }
        prefs(c).edit().putString("queue", data.toString()).apply()
    }

    @Synchronized fun size(c: Context) = read(c).size

    @Synchronized fun drain(c: Context): List<Map<String, Any>> {
        val rows = read(c)
        check(prefs(c).edit().remove("queue").commit())
        return rows
    }

    @Synchronized fun clear(c: Context) {
        stopLearn()
        check(prefs(c).edit().remove("queue").commit())
    }
}
