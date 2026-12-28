import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

@immutable
class NativeCalendarBusySlot {
  const NativeCalendarBusySlot({
    required this.id,
    required this.title,
    required this.startAt,
    required this.endAt,
  });

  final String id;
  final String title;
  final DateTime startAt;
  final DateTime endAt;
}

/// Optional system calendar bridge (Plan S1):
/// - iOS: EventKit (`EKEventStore`)
/// - Android: `CalendarContract.Events`
/// Safely degrades to a no-op when unpermitted or in headless test environments.
class NativeCalendarBridge {
  NativeCalendarBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.omninook/native_calendar';

  final MethodChannel _channel;

  Future<bool> hasPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasCalendarPermission') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestCalendarPermission') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<NativeCalendarBusySlot>> fetchBusySlots({
    required DateTime start,
    required DateTime end,
  }) async {
    try {
      final raw = await _channel.invokeMethod<List<Object?>>(
        'fetchBusySlots',
        <String, Object>{
          'startMs': start.millisecondsSinceEpoch,
          'endMs': end.millisecondsSinceEpoch,
        },
      );
      if (raw == null) return const <NativeCalendarBusySlot>[];
      final slots = <NativeCalendarBusySlot>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final startMs = (item['startMs'] as num?)?.toInt();
        final endMs = (item['endMs'] as num?)?.toInt();
        if (startMs == null || endMs == null) continue;
        slots.add(
          NativeCalendarBusySlot(
            id: item['id']?.toString() ?? '',
            title: item['title']?.toString() ?? '系统日程',
            startAt: DateTime.fromMillisecondsSinceEpoch(startMs),
            endAt: DateTime.fromMillisecondsSinceEpoch(endMs),
          ),
        );
      }
      return slots;
    } on MissingPluginException {
      return const <NativeCalendarBusySlot>[];
    } on PlatformException {
      return const <NativeCalendarBusySlot>[];
    }
  }

  /// Creates or updates a system calendar event and returns its native event ID.
  Future<String?> upsertEvent({
    String? eventId,
    required String title,
    required String notes,
    required DateTime startAt,
    required DateTime endAt,
  }) async {
    try {
      return await _channel.invokeMethod<String>(
        'upsertCalendarEvent',
        <String, Object?>{
          'eventId': eventId,
          'title': title,
          'notes': notes,
          'startMs': startAt.millisecondsSinceEpoch,
          'endMs': endAt.millisecondsSinceEpoch,
        },
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
