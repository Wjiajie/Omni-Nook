package com.omninook.omni_nook

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var audioEngine: HardwareAecAudioEngine

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        audioEngine = HardwareAecAudioEngine(applicationContext)

        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "com.omninook/native_aec").setMethodCallHandler { call, result ->
            when (call.method) {
                "startCallAudio" -> {
                    val inputSampleRate = call.argument<Int>("inputSampleRate")
                        ?: call.argument<Int>("sampleRate")
                        ?: 16000
                    val playbackSampleRate = call.argument<Int>("playbackSampleRate") ?: 24000
                    val speakerphone = call.argument<Boolean>("speakerphone") ?: true
                    result.success(
                        audioEngine.start(
                            inputSampleRate = inputSampleRate,
                            playbackSampleRate = playbackSampleRate,
                            speakerphone = speakerphone,
                        ),
                    )
                }
                "enqueuePlaybackPcm" -> {
                    val pcm = call.argument<ByteArray>("pcm")
                    if (pcm != null) {
                        audioEngine.enqueuePlaybackPcm(pcm)
                    }
                    result.success(null)
                }
                "flushPlaybackBuffer" -> {
                    audioEngine.flushPlaybackBuffer()
                    result.success(null)
                }
                "setMuted" -> {
                    audioEngine.setMuted(call.argument<Boolean>("muted") ?: false)
                    result.success(null)
                }
                "setSpeakerphone" -> {
                    audioEngine.setSpeakerphone(call.argument<Boolean>("enabled") ?: true)
                    result.success(null)
                }
                "stopCallAudio" -> {
                    audioEngine.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "com.omninook/native_aec_stream").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    audioEngine.attachEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    audioEngine.attachEventSink(null)
                }
            },
        )
    }

    override fun onDestroy() {
        if (::audioEngine.isInitialized) {
            audioEngine.stop()
        }
        super.onDestroy()
    }
}
