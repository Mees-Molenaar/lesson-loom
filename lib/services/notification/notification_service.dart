import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// A tap on one of this app's notifications, parsed from its payload.
class NotificationTap {
  const NotificationTap({
    required this.weaveId,
    this.threadId,
    this.notificationId,
  });

  /// The weave the tapped notification belongs to.
  final String weaveId;

  /// The thread the tapped notification belongs to, if known.
  final String? threadId;

  /// The notification the user tapped, if known.
  final String? notificationId;

  /// Parses a tap payload created for this app, or returns `null` when
  /// [payload] is not one.
  static NotificationTap? tryParse(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return null;
      final weaveId = decoded['weaveId'];
      if (weaveId is! String || weaveId.isEmpty) return null;
      final threadId = decoded['threadId'];
      final notificationId = decoded['notificationId'];
      return NotificationTap(
        weaveId: weaveId,
        threadId: threadId is String ? threadId : null,
        notificationId: notificationId is String ? notificationId : null,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Abstraction over local notification delivery so the scheduling logic can
/// be tested without a device.
abstract class NotificationService {
  /// Initializes the platform plugin: the notification channel, timezone
  /// data, and tap handling.
  ///
  /// When the app was cold-started by a notification tap, [onTapped] is
  /// invoked exactly once during this call with that tap.
  Future<void> initialize({required void Function(NotificationTap) onTapped});

  /// Whether the operating system will show notifications for this app.
  Future<bool> hasPermission();

  /// Prompts the user for the system notification permission. Returns
  /// whether the permission is granted afterwards.
  ///
  /// A refusal is not an error: callers must continue without
  /// notifications.
  Future<bool> requestPermission();

  /// Schedules a one-shot notification for [when] (a local device time)
  /// under the stable platform [id].
  ///
  /// Scheduling again with the same [id] replaces the pending alarm.
  Future<void> schedule(
    int id, {
    required DateTime when,
    required String title,
    required String body,
    required String payload,
  });

  /// Cancels the pending notification [id], if any.
  Future<void> cancel(int id);
}

/// [NotificationService] backed by `flutter_local_notifications`.
class LocalNotificationService implements NotificationService {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// The single channel all practice reminders are posted to.
  static const String channelId = 'lesson_loom_reminders';
  static const String channelName = 'Practice reminders';

  /// Diagnostic channel that reports the device's IANA timezone
  /// (implemented in `MainActivity.kt`).
  static const MethodChannel _timezoneChannel = MethodChannel(
    'lesson_oom/timezone',
  );

  final FlutterLocalNotificationsPlugin _plugin;

  @override
  Future<void> initialize({
    required void Function(NotificationTap) onTapped,
  }) async {
    final initialized = await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) {
        // A tap on a notification while the app is running.
        final tap = NotificationTap.tryParse(response.payload);
        if (tap != null) onTapped(tap);
      },
    );
    if (initialized != true) {
      throw StateError('Failed to initialize flutter_local_notifications.');
    }
    await _ensureLocalTimezone();
    // A tap that cold-started the app is reported once, here.
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final tap = NotificationTap.tryParse(
        launchDetails?.notificationResponse?.payload,
      );
      if (tap != null) onTapped(tap);
    }
  }

  /// Loads timezone data and pins the `timezone` package's local location to
  /// the device's IANA zone (for example `Europe/Amsterdam`), so
  /// `tz.local` matches the device.
  Future<void> _ensureLocalTimezone() async {
    tzdata.initializeTimeZones();
    try {
      final zoneName = await _timezoneChannel.invokeMethod<String>(
        'getLocalTimezone',
      );
      if (zoneName != null && zoneName.isNotEmpty) {
        tz.setLocalLocation(tz.getLocation(zoneName));
      }
    } on MissingPluginException {
      // No native handler (for example a host test): keep the package
      // default.
    } on PlatformException {
      // Fall back to the package default local location.
    }
  }

  @override
  Future<bool> hasPermission() async {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return (await android?.areNotificationsEnabled()) ?? false;
      default:
        // No reliable "enabled" query on other platforms; assume granted
        // so the flow never blocks.
        return true;
    }
  }

  @override
  Future<bool> requestPermission() async {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return (await android?.requestNotificationsPermission()) ?? false;
      case TargetPlatform.iOS:
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        return (await ios?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            )) ??
            false;
      default:
        return hasPermission();
    }
  }

  @override
  Future<void> schedule(
    int id, {
    required DateTime when,
    required String title,
    required String body,
    required String payload,
  }) async {
    await _ensureLocalTimezone();
    // [when] is a wall-clock time in the device's current timezone, so it
    // follows timezone changes: an 08:00 reminder stays at local 08:00.
    final local = tz.TZDateTime(
      tz.local,
      when.year,
      when.month,
      when.day,
      when.hour,
      when.minute,
      when.second,
    );
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      payload: payload,
      scheduledDate: local,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: 'Reminders for practice notifications',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}
