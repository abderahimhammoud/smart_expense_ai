package com.example.smart_expense_ai

import android.content.Intent
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (!BuildConfig.WALLET_CAPTURE) return
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finfloussi/wallet_capture")
        channel.setMethodCallHandler { call, result ->
            try {
                val value: Any? = when (call.method) {
                    "isAccessGranted" -> NotificationManagerCompat.getEnabledListenerPackages(this)
                        .contains(packageName)
                    "isConnected" -> WalletQueue.connected
                    "openAccessSettings" -> startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                    "setConfig" -> WalletQueue.configure(this,
                        call.argument<Boolean>("enabled") == true,
                        call.argument<List<String>>("allowlist").orEmpty())
                    "drainQueue" -> WalletQueue.drain(this)
                    "queueSize" -> WalletQueue.size(this)
                    "startLearnMode" -> WalletQueue.startLearn(this, call.argument<Int>("minutes") ?: 5)
                    "stopLearnMode" -> WalletQueue.stopLearn()
                    "getLearnBuffer" -> WalletQueue.learned()
                    "clearAll" -> WalletQueue.clear(this)
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(if (value is Unit) null else value)
            } catch (_: Exception) {
                result.error("wallet_unavailable", "Service indisponible", null)
            }
        }
    }

    override fun onPause() {
        if (BuildConfig.WALLET_CAPTURE) WalletQueue.stopLearn()
        super.onPause()
    }
}
