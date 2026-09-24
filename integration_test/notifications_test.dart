// Verifies real local-notification delivery on the Android emulator.
//
// Precondition (see docs/notification-implementation-plan.md section 5.8):
// the POST_NOTIFICATIONS runtime permission must be pre-granted, because
// the system permission dialog cannot be operated from inside an
// integration test:
//
//   adb shell pm grant com.cabbagemees.lesson_loom android.permission.POST_NOTIFICATIONS
//
// Flow: initialize the plugin exactly the way the implementation will,
// schedule a uniquely-titled notification ~10 s in the future through the
// same zonedSchedule path the implementation will use, poll
// plugin.getActiveNotifications() until the delivered notification becomes
// active, then cancel it and verify it disappears.
//
// The only Android-specific helper this test needs is the
// lesson_oom/timezone channel in MainActivity (device IANA zone name), so
// the test can run on any platform the plugin supports.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
// Note: latest_all (not latest) is used because the "latest" subset omits
// some zones such as Europe/Amsterdam.
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _timezoneChannel = MethodChannel('lesson_oom/timezone');

const _notificationId = 900001;

/// Initializes the timezone package with the device's IANA zone name so
/// [tz.local] yields times anchored to local device time.
Future<void> _initializeLocalTimezone() async {
  final zoneName = await _timezoneChannel.invokeMethod<String>(
    'getLocalTimezone',
  );
  tzdata.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation(zoneName!));
}

/// Whether a notification with [title] is currently active, as reported by
/// the plugin itself (no custom native channel required).
Future<bool> _hasActiveTitle(
  FlutterLocalNotificationsPlugin plugin,
  String title,
) async {
  final active = await plugin.getActiveNotifications();
  return active.any((n) => n.title == title);
}

/// Polls until a notification with [title] becomes active, or [timeout]
/// elapses. Returns whether it appeared.
Future<bool> _waitForTitle(
  FlutterLocalNotificationsPlugin plugin,
  String title,
  Duration timeout,
) async {
  final deadline = DateTime.now().add(timeout);
  while (true) {
    if (await _hasActiveTitle(plugin, title)) return true;
    if (DateTime.now().isAfter(deadline)) return false;
    await Future<void>.delayed(const Duration(seconds: 2));
  }
}

/// Polls until a notification with [title] is no longer active, or
/// [timeout] elapses. Returns whether it disappeared.
Future<bool> _waitForTitleGone(
  FlutterLocalNotificationsPlugin plugin,
  String title,
  Duration timeout,
) async {
  final deadline = DateTime.now().add(timeout);
  while (true) {
    if (!await _hasActiveTitle(plugin, title)) return true;
    if (DateTime.now().isAfter(deadline)) return false;
    await Future<void>.delayed(const Duration(seconds: 2));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final plugin = FlutterLocalNotificationsPlugin();

  test(
    'a scheduled local notification is delivered and cancellable',
    // Delivery polling allows up to 90 s plus 30 s of cancellation polling,
    // far beyond the default 30 s test timeout.
    timeout: const Timeout(Duration(minutes: 4)),
    () async {
      final android = plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      expect(android, isNotNull, reason: 'Expected the Android plugin.');

      // The permission must have been pre-granted by the test runner.
      expect(
        await android!.areNotificationsEnabled(),
        isTrue,
        reason:
            'POST_NOTIFICATIONS is not granted. Pre-grant it with:\n'
            'adb shell pm grant com.cabbagemees.lesson_loom android.permission.POST_NOTIFICATIONS',
      );

      final initialized = await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        // No tap callback yet: notification tap navigation arrives with the
        // implementation.
      );
      expect(initialized, isTrue);

      await _initializeLocalTimezone();

      final title = 'LL-IT-${DateTime.now().millisecondsSinceEpoch}';
      final fireAt = tz.TZDateTime.now(tz.local)
          .add(const Duration(seconds: 10));
      debugPrint(
        'LL-IT: fireAt=$fireAt epoch=${fireAt.millisecondsSinceEpoch} now=${DateTime.now().millisecondsSinceEpoch}',
      );

      await plugin.zonedSchedule(
        id: _notificationId,
        title: title,
        body: 'Lesson Loom integration test notification.',
        scheduledDate: fireAt,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'lesson_loom_integration_test',
            'Integration tests',
            channelDescription:
                'Channel used by the notification integration test.',
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

      final pending = await plugin.pendingNotificationRequests();
      debugPrint(
        'LL-IT: pending=${pending.map((p) => '${p.id}:${p.title}').join(', ')}',
      );

      // Inexact scheduling may delay delivery; give the emulator a generous
      // window.
      expect(
        await _waitForTitle(plugin, title, const Duration(seconds: 90)),
        isTrue,
        reason: 'The scheduled notification was not delivered within 90 s.',
      );

      await plugin.cancel(id: _notificationId);
      expect(
        await _waitForTitleGone(plugin, title, const Duration(seconds: 30)),
        isTrue,
        reason: 'The cancelled notification is still active.',
      );
    },
  );
}
