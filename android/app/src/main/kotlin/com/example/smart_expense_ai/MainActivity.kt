package com.example.smart_expense_ai

import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.SpeechRecognizer
import android.speech.RecognizerIntent
import android.provider.Settings
import android.net.Uri
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var speech: SpeechRecognizer? = null
    private var pending: MethodChannel.Result? = null

    private fun finishSpeech(text: String?) {
        val reply = pending
        pending = null
        speech?.destroy()
        speech = null
        reply?.success(text)
    }

    override fun onDestroy() {
        finishSpeech(null)
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 8142 && pending != null) {
            if (results.firstOrNull() == 0) dictate() else finishSpeech(null)
        }
    }

    private fun dictate() {
        if (android.os.Build.VERSION.SDK_INT < 31) return finishSpeech(null)
        try {
            if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(this)) return finishSpeech(null)
            val mic = android.Manifest.permission.RECORD_AUDIO
            if (checkSelfPermission(mic) != 0) {
                requestPermissions(arrayOf(mic), 8142)
                return
            }
            val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
            speech = recognizer
            recognizer.setRecognitionListener(object : RecognitionListener {
                override fun onResults(results: Bundle?) {
                    if (speech === recognizer) finishSpeech(results?.getStringArrayList(
                        SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull())
                }
                override fun onError(error: Int) {
                    if (speech === recognizer) finishSpeech(null)
                }
                override fun onReadyForSpeech(params: Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onPartialResults(results: Bundle?) {}
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
            recognizer.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "fr-FR"))
        } catch (_: Exception) {
            finishSpeech(null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finfloussi/photo_expense")
            .setMethodCallHandler { call, result ->
                if (call.method != "settings") {
                    result.notImplemented()
                } else {
                    try {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", packageName, null)))
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("settings_unavailable", null, null)
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finfloussi/voice")
            .setMethodCallHandler { call, result ->
                if (call.method != "dictate" || pending != null) result.success(null)
                else {
                    pending = result
                    dictate()
                }
            }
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
