package com.example.smart_expense_ai

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import kotlin.concurrent.thread

/** A bounded, in-memory recording. No Android speech model or audio file. */
class VoiceRecording {
    @Volatile private var stopped = false

    fun stop() { stopped = true }

    @SuppressLint("MissingPermission") // MainActivity checks RECORD_AUDIO first.
    fun start(done: (ByteArray?) -> Unit) {
        val main = Handler(Looper.getMainLooper())
        thread(name = "FinFloussi-voice") {
            val pcm = ByteArray(16000 * 2 * 20)
            var size = 0
            var recorder: AudioRecord? = null
            try {
                val channel = AudioFormat.CHANNEL_IN_MONO
                val encoding = AudioFormat.ENCODING_PCM_16BIT
                val buffer = AudioRecord.getMinBufferSize(16000, channel, encoding)
                check(buffer > 0 && !stopped)
                recorder = AudioRecord(MediaRecorder.AudioSource.MIC, 16000, channel,
                    encoding, maxOf(buffer, 6400))
                recorder.startRecording()
                check(recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING)
                while (!stopped && size < pcm.size) {
                    val count = recorder.read(pcm, size, minOf(3200, pcm.size - size))
                    check(count > 0)
                    size += count
                }
            } catch (_: Exception) {
                size = 0
            } finally {
                recorder?.release()
            }
            val bytes = if (size >= 6400) pcm.copyOf(size) else null
            main.post { done(bytes) }
        }
    }
}
