package com.omninook.omni_nook

import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.content.pm.PackageManager
import android.provider.CalendarContract
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQ_CALENDAR_PERMISSIONS = 4201
    }

    private lateinit var audioEngine: HardwareAecAudioEngine
    private var pendingCalendarPermissionResult: MethodChannel.Result? = null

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

        MethodChannel(messenger, "com.omninook/native_calendar").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasCalendarPermission" -> result.success(hasCalendarPermissions())
                "requestCalendarPermission" -> {
                    if (hasCalendarPermissions()) {
                        result.success(true)
                    } else {
                        pendingCalendarPermissionResult?.success(false)
                        pendingCalendarPermissionResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(
                                Manifest.permission.READ_CALENDAR,
                                Manifest.permission.WRITE_CALENDAR,
                            ),
                            REQ_CALENDAR_PERMISSIONS,
                        )
                    }
                }
                "fetchBusySlots" -> {
                    val startMs = call.argument<Number>("startMs")?.toLong()
                    val endMs = call.argument<Number>("endMs")?.toLong()
                    if (!hasCalendarPermissions() || startMs == null || endMs == null) {
                        result.success(emptyList<Map<String, Any>>())
                    } else {
                        result.success(fetchBusySlots(startMs, endMs))
                    }
                }
                "upsertCalendarEvent" -> {
                    val title = call.argument<String>("title")
                    val notes = call.argument<String>("notes") ?: ""
                    val eventId = call.argument<String>("eventId")
                    val startMs = call.argument<Number>("startMs")?.toLong()
                    val endMs = call.argument<Number>("endMs")?.toLong()
                    if (!hasCalendarPermissions() || title.isNullOrBlank() || startMs == null || endMs == null) {
                        result.success(null)
                    } else {
                        result.success(upsertCalendarEvent(eventId, title, notes, startMs, endMs))
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == REQ_CALENDAR_PERMISSIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingCalendarPermissionResult?.success(granted)
            pendingCalendarPermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun hasCalendarPermissions(): Boolean {
        val readOk = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_CALENDAR,
        ) == PackageManager.PERMISSION_GRANTED
        val writeOk = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.WRITE_CALENDAR,
        ) == PackageManager.PERMISSION_GRANTED
        return readOk && writeOk
    }

    private fun fetchBusySlots(startMs: Long, endMs: Long): List<Map<String, Any>> {
        val slots = mutableListOf<Map<String, Any>>()
        try {
            val builder = CalendarContract.Instances.CONTENT_URI.buildUpon()
            ContentUris.appendId(builder, startMs)
            ContentUris.appendId(builder, endMs)
            val projection = arrayOf(
                CalendarContract.Instances.EVENT_ID,
                CalendarContract.Instances.TITLE,
                CalendarContract.Instances.BEGIN,
                CalendarContract.Instances.END,
            )
            contentResolver.query(builder.build(), projection, null, null, null)?.use { cursor ->
                while (cursor.moveToNext()) {
                    slots.add(
                        mapOf(
                            "id" to (cursor.getString(0) ?: ""),
                            "title" to (cursor.getString(1) ?: "日程"),
                            "startMs" to cursor.getLong(2),
                            "endMs" to cursor.getLong(3),
                        ),
                    )
                }
            }
        } catch (_: Throwable) {
            // Safely degrade if calendar provider is unavailable.
        }
        return slots
    }

    private fun resolvePrimaryCalendarId(): Long? {
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.IS_PRIMARY,
        )
        contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            "${CalendarContract.Calendars.VISIBLE} = 1",
            null,
            "${CalendarContract.Calendars.IS_PRIMARY} DESC",
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                return cursor.getLong(0)
            }
        }
        return null
    }

    private fun upsertCalendarEvent(
        existingId: String?,
        title: String,
        notes: String,
        startMs: Long,
        endMs: Long,
    ): String? {
        return try {
            val values = ContentValues().apply {
                put(CalendarContract.Events.TITLE, title)
                put(CalendarContract.Events.DESCRIPTION, notes)
                put(CalendarContract.Events.DTSTART, startMs)
                put(CalendarContract.Events.DTEND, endMs)
                put(CalendarContract.Events.EVENT_TIMEZONE, TimeZone.getDefault().id)
            }
            val parsedId = existingId?.toLongOrNull()
            if (parsedId != null) {
                val updateUri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, parsedId)
                val count = contentResolver.update(updateUri, values, null, null)
                if (count > 0) return parsedId.toString()
            }
            val calendarId = resolvePrimaryCalendarId() ?: return null
            values.put(CalendarContract.Events.CALENDAR_ID, calendarId)
            val inserted = contentResolver.insert(CalendarContract.Events.CONTENT_URI, values)
            inserted?.lastPathSegment
        } catch (_: Throwable) {
            null
        }
    }

    override fun onDestroy() {
        if (::audioEngine.isInitialized) {
            audioEngine.stop()
        }
        super.onDestroy()
    }
}
