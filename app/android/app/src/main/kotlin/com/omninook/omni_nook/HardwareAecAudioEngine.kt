package com.omninook.omni_nook

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.AutomaticGainControl
import android.media.audiofx.NoiseSuppressor
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

/**
 * Full-duplex voice-communication audio engine with Android hardware AEC, NS, and AGC.
 * Prevents speaker playback from looping back into the microphone and triggering false barge-ins.
 */
class HardwareAecAudioEngine(private val context: Context) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val isRunning = AtomicBoolean(false)
    private val isMuted = AtomicBoolean(false)
    private val playbackQueue = LinkedBlockingQueue<ByteArray>(128)

    private var audioManager: AudioManager? = null
    private var previousAudioMode: Int = AudioManager.MODE_NORMAL
    private var audioRecord: AudioRecord? = null
    private var audioTrack: AudioTrack? = null
    private var aec: AcousticEchoCanceler? = null
    private var noiseSuppressor: NoiseSuppressor? = null
    private var agc: AutomaticGainControl? = null

    private var recordThread: Thread? = null
    private var playbackThread: Thread? = null

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    @Volatile
    private var latestAiRms: Double = 0.0

    fun attachEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    @SuppressLint("MissingPermission")
    fun start(
        inputSampleRate: Int = 16000,
        playbackSampleRate: Int = 24000,
        speakerphone: Boolean = true,
    ): Boolean {
        if (isRunning.get()) {
            return true
        }
        return try {
            val manager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            audioManager = manager
            previousAudioMode = manager.mode
            manager.mode = AudioManager.MODE_IN_COMMUNICATION
            @Suppress("DEPRECATION")
            manager.isSpeakerphoneOn = speakerphone

            val minRecordBuf = AudioRecord.getMinBufferSize(
                inputSampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            ).coerceAtLeast(inputSampleRate / 10 * 2)

            val recorder = AudioRecord(
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                inputSampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                minRecordBuf * 2,
            )

            if (recorder.state != AudioRecord.STATE_INITIALIZED) {
                recorder.release()
                return false
            }

            val sessionId = recorder.audioSessionId
            var aecActive = false
            if (AcousticEchoCanceler.isAvailable()) {
                aec = AcousticEchoCanceler.create(sessionId)?.apply {
                    enabled = true
                    aecActive = enabled
                }
            }
            if (NoiseSuppressor.isAvailable()) {
                noiseSuppressor = NoiseSuppressor.create(sessionId)?.apply {
                    enabled = true
                }
            }
            if (AutomaticGainControl.isAvailable()) {
                agc = AutomaticGainControl.create(sessionId)?.apply {
                    enabled = true
                }
            }

            val minPlayBuf = AudioTrack.getMinBufferSize(
                playbackSampleRate,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            ).coerceAtLeast(playbackSampleRate / 10 * 2)

            val track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(playbackSampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setBufferSizeInBytes(minPlayBuf * 2)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .setSessionId(sessionId)
                .build()

            audioRecord = recorder
            audioTrack = track
            isRunning.set(true)

            recorder.startRecording()
            track.play()

            val frameSizeBytes = (inputSampleRate / 25) * 2 // 40ms frames
            recordThread = Thread {
                val readBuffer = ByteArray(frameSizeBytes)
                while (isRunning.get()) {
                    val read = recorder.read(readBuffer, 0, readBuffer.size)
                    if (read > 0) {
                        val muted = isMuted.get()
                        val payload = if (muted) ByteArray(read) else readBuffer.copyOf(read)
                        val userRms = if (muted) 0.0 else computePcm16Rms(payload)
                        val route = detectCurrentRoute(manager)
                        mainHandler.post {
                            eventSink?.success(
                                hashMapOf(
                                    "pcm" to payload,
                                    "userRms" to userRms,
                                    "aiRms" to latestAiRms,
                                    "route" to route,
                                    "aecEnabled" to aecActive,
                                ),
                            )
                        }
                    }
                }
            }.apply {
                name = "OmniNook-AEC-Record"
                start()
            }

            playbackThread = Thread {
                while (isRunning.get()) {
                    try {
                        val chunk = playbackQueue.take()
                        if (!isRunning.get()) break
                        latestAiRms = computePcm16Rms(chunk)
                        track.write(chunk, 0, chunk.size)
                        if (playbackQueue.isEmpty()) {
                            latestAiRms = 0.0
                        }
                    } catch (_: InterruptedException) {
                        break
                    }
                }
                latestAiRms = 0.0
            }.apply {
                name = "OmniNook-AEC-Playback"
                start()
            }

            true
        } catch (_: Exception) {
            stop()
            false
        }
    }

    fun enqueuePlaybackPcm(pcm: ByteArray) {
        if (!isRunning.get() || pcm.isEmpty()) return
        if (playbackQueue.remainingCapacity() == 0) {
            playbackQueue.poll()
        }
        playbackQueue.offer(pcm)
    }

    fun flushPlaybackBuffer() {
        playbackQueue.clear()
        latestAiRms = 0.0
        try {
            audioTrack?.pause()
            audioTrack?.flush()
            if (isRunning.get()) {
                audioTrack?.play()
            }
        } catch (_: Exception) {
            // Safe ignore if track is already released.
        }
    }

    fun setMuted(muted: Boolean) {
        isMuted.set(muted)
    }

    fun setSpeakerphone(enabled: Boolean) {
        @Suppress("DEPRECATION")
        audioManager?.isSpeakerphoneOn = enabled
    }

    fun stop() {
        isRunning.set(false)
        playbackQueue.clear()
        latestAiRms = 0.0
        recordThread?.interrupt()
        playbackThread?.interrupt()
        recordThread = null
        playbackThread = null

        try {
            aec?.release()
            noiseSuppressor?.release()
            agc?.release()
        } catch (_: Exception) {
        }
        aec = null
        noiseSuppressor = null
        agc = null

        try {
            audioRecord?.stop()
            audioRecord?.release()
        } catch (_: Exception) {
        }
        audioRecord = null

        try {
            audioTrack?.pause()
            audioTrack?.flush()
            audioTrack?.stop()
            audioTrack?.release()
        } catch (_: Exception) {
        }
        audioTrack = null

        audioManager?.mode = previousAudioMode
        audioManager = null
    }

    private fun detectCurrentRoute(manager: AudioManager): String {
        @Suppress("DEPRECATION")
        return when {
            manager.isBluetoothScoOn || manager.isBluetoothA2dpOn -> "bluetooth"
            manager.isWiredHeadsetOn -> "wired"
            manager.isSpeakerphoneOn -> "speaker"
            else -> "earpiece"
        }
    }

    private fun computePcm16Rms(bytes: ByteArray): Double {
        if (bytes.size < 2) return 0.0
        val shortBuffer = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
        val count = shortBuffer.remaining()
        if (count == 0) return 0.0
        var sumSq = 0.0
        for (i in 0 until count) {
            val normalized = shortBuffer.get(i).toDouble() / 32768.0
            sumSq += normalized * normalized
        }
        return (sqrt(sumSq / count) * 3.2).coerceIn(0.0, 1.0)
    }
}
