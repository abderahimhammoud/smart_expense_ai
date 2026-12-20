package com.example.smart_expense_ai

import android.content.ComponentName
import android.os.Build
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class WalletNotificationService : NotificationListenerService() {
    override fun onListenerConnected() {
        WalletQueue.connected = true
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        WalletQueue.receive(this, sbn)
    }

    override fun onListenerDisconnected() {
        WalletQueue.connected = false
        WalletQueue.stopLearn()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && WalletQueue.enabled(this)) {
            runCatching { requestRebind(ComponentName(this, WalletNotificationService::class.java)) }
        }
    }

    override fun onDestroy() {
        WalletQueue.connected = false
        WalletQueue.stopLearn()
        super.onDestroy()
    }
}
