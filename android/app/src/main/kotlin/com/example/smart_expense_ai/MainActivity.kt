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
    private var reminderReply: MethodChannel.Result? = null
    private var speech: SpeechRecognizer? = null
    private var pending: MethodChannel.Result? = null
    private var speechLanguage = "fr-FR"
    private var recording: VoiceRecording? = null
    private val voiceHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val phrases = mutableListOf<String>()
    private var partial = ""
    private var stopping = false

    private fun finishDictation() {
        val text = (phrases + partial).joinToString(" ").trim()
        if (text.isEmpty()) finishSpeech(null, "no_match") else finishSpeech(text)
    }

    private fun stopDictation() {
        if (stopping) return
        stopping = true
        voiceHandler.removeCallbacksAndMessages(null)
        val active = speech ?: return finishDictation()
        // Allow the last phrase to finalize even when Stop is tapped mid-word.
        voiceHandler.postDelayed({ finishDictation() }, 2000)
        active.stopListening()
    }

    private fun finishSpeech(text: Any?, error: String? = null) {
        voiceHandler.removeCallbacksAndMessages(null)
        phrases.clear()
        partial = ""
        stopping = false
        val reply = pending
        pending = null
        recording?.stop()
        recording = null
        val recognizer = speech
        speech = null
        recognizer?.destroy()
        if (error == null) reply?.success(text) else reply?.error(error, null, null)
    }

    override fun onStop() {
        if (pending != null) finishSpeech(null)
        super.onStop()
    }

    private val documents = BackupDocuments(this)

    @Deprecated("FlutterActivity uses the activity result callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!documents.complete(requestCode, resultCode, data)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        documents.cancel()
        reminderReply?.success(false)
        reminderReply = null
        finishSpeech(null)
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 8144) {
            reminderReply?.success(BillReminder.allowed(this))
            reminderReply = null
        }
        if (code == 8142 && pending != null) {
            if (results.firstOrNull() == 0) dictate() else finishSpeech(null, "permission")
        }
        if (code == 8143 && pending != null) {
            if (results.firstOrNull() == 0) recordVoice() else finishSpeech(null, "permission")
        }
    }

    private fun recordVoice() {
        val mic = android.Manifest.permission.RECORD_AUDIO
        if (checkSelfPermission(mic) != 0) {
            requestPermissions(arrayOf(mic), 8143)
            return
        }
        val clip = VoiceRecording()
        recording = clip
        clip.start { bytes ->
            if (recording === clip) {
                if (bytes == null) finishSpeech(null, "no_match") else finishSpeech(bytes)
            }
        }
    }

    private fun dictate() {
        if (android.os.Build.VERSION.SDK_INT < 31) return finishSpeech(null, "unavailable")
        try {
            if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(this)) return finishSpeech(null, "unavailable")
            val mic = android.Manifest.permission.RECORD_AUDIO
            if (checkSelfPermission(mic) != 0) {
                requestPermissions(arrayOf(mic), 8142)
                return
            }
            voiceHandler.postDelayed({ stopDictation() }, 20000)
            listenForPhrase()
        } catch (_: Exception) {
            finishSpeech(null, "unavailable")
        }
    }

    private fun listenForPhrase() {
        try {
            val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
            speech = recognizer
            recognizer.setRecognitionListener(object : RecognitionListener {
                private fun best(results: Bundle?) = results?.getStringArrayList(
                    SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim().orEmpty()

                // Android finalizes a single utterance after a pause. Keep the
                // same Flutter request and deadline across all utterances.
                private fun nextPhrase(text: String) {
                    if (speech !== recognizer) return
                    if (text.isNotEmpty()) phrases.add(text)
                    partial = ""
                    speech = null
                    recognizer.destroy()
                    if (stopping) finishDictation()
                    else voiceHandler.postDelayed({ listenForPhrase() }, 150)
                }

                override fun onResults(results: Bundle?) {
                    nextPhrase(best(results).ifEmpty { partial })
                }
                override fun onError(error: Int) {
                    if (speech !== recognizer) return
                    if (error == SpeechRecognizer.ERROR_NO_MATCH ||
                        error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT) {
                        return nextPhrase(partial)
                    }
                    if (stopping) return finishDictation()
                    finishSpeech(null, when (error) {
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "permission"
                        SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                        SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "language"
                        else -> "unavailable"
                    })
                }
                override fun onReadyForSpeech(params: Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onPartialResults(results: Bundle?) {
                    if (speech === recognizer) best(results).takeIf { it.isNotEmpty() }?.let { partial = it }
                }
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
            recognizer.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                .putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 4000L)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE, speechLanguage))
        } catch (_: Exception) {
            finishSpeech(null, "unavailable")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finfloussi/backup")
            .setMethodCallHandler(documents::open)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finfloussi/bills")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "request" -> if (android.os.Build.VERSION.SDK_INT >= 33 &&
                        !BillReminder.allowed(this) && reminderReply == null) {
                        reminderReply = result
                        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 8144)
                    } else result.success(BillReminder.allowed(this))
                    "schedule" -> result.success(BillReminder.replace(this,
                        call.argument<List<Int>>("dates").orEmpty(),
                        call.argument<String>("title").orEmpty(), call.argument<String>("body").orEmpty()))
                    else -> result.notImplemented()
                }
            }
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
                when {
                    call.method == "cancel" -> {
                        finishSpeech(null)
                        result.success(null)
                    }
                    call.method == "stop" -> {
                        if (recording != null) recording?.stop()
                        else if (pending != null) stopDictation()
                        result.success(null)
                    }
                    call.method != "dictate" && call.method != "record" -> result.notImplemented()
                    pending != null -> result.error("busy", null, null)
                    call.method == "record" -> {
                        pending = result
                        recordVoice()
                    }
                    else -> {
                        speechLanguage = call.argument<String>("language") ?: "fr-FR"
                        pending = result
                        dictate()
                    }
                }
            }
        if (!BuildConfig.WALLET_CAPTURE) return
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "finfloussi/wallet_capture")
        channel.setMethodCallHandler { call, result ->
            try {
                val value: Any? = when (call.method) {
                    "isAccessGranted" -> NotificationManagerCompat.getEnabledListenerPackages(this)
                        .contains(packageName)
                    "selectProfile" -> WalletQueue.select(this, call.arguments as? String)
                    "eraseProfile" -> WalletQueue.erase(this)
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
