package com.example.smart_expense_ai

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class BackupDocuments(private val activity: Activity) {
    private var reply: MethodChannel.Result? = null
    private var contents: String? = null
    private var request = 0

    fun open(call: MethodCall, result: MethodChannel.Result) {
        if (reply != null) return result.error("busy", null, null)
        if (call.method != "save" && call.method != "open") return result.notImplemented()
        val save = call.method == "save"
        contents = if (save) call.arguments as String else null
        reply = result
        request = if (save) 8145 else 8146
        val picker = Intent(if (save) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(if (save) "application/json" else "*/*")
        if (save) picker.putExtra(Intent.EXTRA_TITLE, "FinFloussi-${System.currentTimeMillis()}.json")
        try {
            activity.startActivityForResult(picker, request)
        } catch (_: Exception) {
            finish(null, true)
        }
    }

    fun complete(code: Int, status: Int, intent: Intent?): Boolean {
        val pending = reply ?: return false
        if (request != code) return false
        val uri = intent?.data
        if (status != Activity.RESULT_OK || uri == null) {
            cancel()
            return true
        }
        val file = contents
        Thread {
            val outcome = runCatching {
                val resolver = activity.contentResolver
                if (file != null) {
                    requireNotNull(resolver.openOutputStream(uri, "wt")).use { it.write(file.toByteArray()) }
                    true
                } else {
                    requireNotNull(resolver.openInputStream(uri)).use { stream ->
                        val out = ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        while (true) {
                            val n = stream.read(buffer)
                            if (n < 0) break
                            require(out.size() + n <= 8 * 1024 * 1024)
                            out.write(buffer, 0, n)
                        }
                        out.toString("UTF-8")
                    }
                }
            }
            activity.runOnUiThread {
                if (reply === pending) finish(outcome.getOrNull(), outcome.isFailure)
            }
        }.start()
        return true
    }

    fun cancel() = finish(null, false)

    private fun finish(value: Any?, error: Boolean) {
        val result = reply
        reply = null
        contents = null
        if (error) result?.error("document", null, null) else result?.success(value)
    }
}
