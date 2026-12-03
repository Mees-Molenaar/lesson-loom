import 'dart:convert';

import '../../models/date_util.dart';
import '../../models/weave.dart';
import 'notification_registry.dart';
import 'notification_service.dart';

/// A notification that should currently be pending for a weave.
class DesiredNotification {
  const DesiredNotification({
    required this.key,
    required this.when,
    required this.title,
    required this.body,
    required this.payload,
  });

  /// Stable identity for one (weave, thread, notification, day, time)
  /// combination. The time is part of the key, so editing a notification's
  /// time replaces the old alarm instead of leaking it.
  final String key;

  /// Local device time at which the notification fires.
  final DateTime when;

  final String title;
  final String body;
  final String payload;
}

/// Computes and applies the set of pending notifications for weaves.
///
/// Scheduling is authoritative: [resyncWeave] compares what the weave
/// should have against what the [registry] holds, cancels the stale
/// entries, and (re)schedules the rest — re-issuing a surviving key under
/// its registered platform id, which replaces the OS alarm. A resync is
/// therefore idempotent and self-heals lost alarms on the next app start
/// or resume.
class NotificationScheduler {
  NotificationScheduler({
    required this.service,
    required this.registry,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// How far ahead notifications are scheduled for schedules without an
  /// end.
  static const int rollingWindowDays = 14;

  final NotificationService service;
  final NotificationRegistry registry;
  final DateTime Function() _now;

  /// The payload carried by this app's notifications so a tap can be
  /// resolved back to a weave.
  String payloadFor(String weaveId, String threadId, String notificationId) =>
      jsonEncode({
        'weaveId': weaveId,
        'threadId': threadId,
        'notificationId': notificationId,
      });

  /// The notifications that should currently be pending for [weave].
  ///
  /// Only active weaves produce notifications, and nothing is ever
  /// scheduled in the past: days that are over and a time that already
  /// passed today are skipped. A future start date simply schedules days in
  /// the future.
  List<DesiredNotification> desiredFor(Weave weave, {DateTime? now}) {
    final at = now ?? _now();
    final startDate = weave.startDate;
    if (weave.status != WeaveStatus.active || startDate == null) {
      return const [];
    }

    final today = dateOnly(at);
    final windowEnd = today.add(Duration(days: rollingWindowDays - 1));
    final result = <DesiredNotification>[];

    for (final thread in weave.threads) {
      final schedule = thread.schedule;
      final first = schedule.firstOccurrence(startDate);
      if (first.isAfter(windowEnd)) continue;

      // Finite schedules end on a known day; open ones stop at the rolling
      // window end.
      var last = windowEnd;
      final days = schedule.end.days;
      if (schedule.end.type == 'after_days' && days != null) {
        last = first.add(Duration(days: days - 1));
        if (last.isAfter(windowEnd)) last = windowEnd;
      }

      for (
        var date = first;
        !date.isAfter(last);
        date = date.add(const Duration(days: 1))
      ) {
        if (!schedule.occursOn(startDate, date)) continue;
        for (final notification in thread.notifications) {
          final when = DateTime(
            date.year,
            date.month,
            date.day,
            notification.hour,
            notification.minute,
          );
          // A time that already passed will not fire again.
          if (!when.isAfter(at)) continue;
          result.add(
            DesiredNotification(
              key:
                  '${weave.id}|${thread.id}|${notification.id}|'
                  '${dateKey(date)}|${notification.timeString}',
              when: when,
              title: weave.title,
              body: notification.message.isNotEmpty
                  ? notification.message
                  : thread.title,
              payload: payloadFor(weave.id, thread.id, notification.id),
            ),
          );
        }
      }
    }
    return result;
  }

  /// Cancels everything pending for the weave [weaveId] and forgets its
  /// registry entries.
  Future<void> cancelWeave(String weaveId) async {
    for (final key in registry.keysForWeave(weaveId)) {
      final id = registry.idFor(key);
      if (id != null) await service.cancel(id);
    }
    registry.clearWeave(weaveId);
  }

  /// Makes the pending alarms for [weave] match [desiredFor]: cancels the
  /// registry entries that are no longer desired and (re)schedules the rest.
  Future<void> resyncWeave(Weave weave) async {
    final desired = desiredFor(weave);
    final desiredKeys = {for (final notification in desired) notification.key};
    for (final key in registry.keysForWeave(weave.id)) {
      if (desiredKeys.contains(key)) continue;
      final id = registry.idFor(key);
      if (id != null) await service.cancel(id);
      registry.remove(key);
    }
    for (final notification in desired) {
      final existing = registry.idFor(notification.key);
      final id = existing ?? registry.nextId();
      await service.schedule(
        id,
        when: notification.when,
        title: notification.title,
        body: notification.body,
        payload: notification.payload,
      );
      registry.put(notification.key, id);
    }
  }

  /// Resyncs every weave, cancelling stale alarms of weaves that no longer
  /// want notifications (for example because they were deleted and their
  /// registry entries were not cleaned up).
  Future<void> resyncAll(Iterable<Weave> weaves) async {
    final weaveIds = weaves.map((weave) => weave.id).toSet();
    for (final key in registry.allKeys()) {
      final weaveId = key.split('|').first;
      if (weaveIds.contains(weaveId)) continue;
      final id = registry.idFor(key);
      if (id != null) await service.cancel(id);
      registry.remove(key);
    }
    for (final weave in weaves) {
      await resyncWeave(weave);
    }
  }
}
