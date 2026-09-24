import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// Note: latest_all (not latest) is used because the "latest" subset omits
// some zones such as Europe/Amsterdam.
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Temporary debug tooling: schedules a one-off test notification so real
/// Android delivery can be exercised by hand (debug builds only).
///
/// Mirrors the scheduling path the real notification service will use
/// (`zonedSchedule`, local device zone, inexact allow-while-idle). Remove
/// this class once `NotificationService` replaces it.
class DebugNotificationService {
  DebugNotificationService._();

  static final DebugNotificationService instance = DebugNotificationService._();

  static const _timezoneChannel = MethodChannel('lesson_oom/timezone');

  static const channelId = 'lesson_loom_debug';
  static const notificationId = 900002;

  FlutterLocalNotificationsPlugin? _plugin;

  Future<FlutterLocalNotificationsPlugin> _initializedPlugin() async {
    final plugin = _plugin ??= FlutterLocalNotificationsPlugin();
    final initialized = await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    if (initialized != true) {
      throw StateError('flutter_local_notifications failed to initialize.');
    }
    return plugin;
  }

  /// Anchors [tz.local] to the device's IANA zone, as reported by the
  /// lesson_oom/timezone channel in MainActivity.
  Future<void> _initializeLocalTimezone() async {
    final zoneName = await _timezoneChannel.invokeMethod<String>(
      'getLocalTimezone',
    );
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(zoneName!));
  }

  /// Schedules a test notification [delay] from now and returns the fire
  /// time. Scheduling again replaces the previous test notification (same
  /// Android notification id).
  Future<tz.TZDateTime> scheduleTestNotification({
    Duration delay = const Duration(seconds: 30),
  }) async {
    final plugin = await _initializedPlugin();
    await _initializeLocalTimezone();
    final fireAt = tz.TZDateTime.now(tz.local).add(delay);
    await plugin.zonedSchedule(
      id: notificationId,
      title: 'Lesson Loom debug',
      body: 'Test notification scheduled by the debug button.',
      scheduledDate: fireAt,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Debug notifications',
          channelDescription: 'Channel for the debug test notification button.',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return fireAt;
  }

  /// Removes the pending test notification, if any.
  Future<void> cancelTestNotification() =>
      _initializedPlugin().then((plugin) => plugin.cancel(id: notificationId));
}
