import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lesson_loom/models/weave.dart';
import 'package:lesson_loom/services/notification/notification_registry.dart';
import 'package:lesson_loom/services/notification/notification_scheduler.dart';
import 'package:lesson_loom/services/notification/notification_service.dart';

import 'fakes/fake_notification_service.dart';

WeaveNotification notification(String id, String time, {String message = ''}) {
  final parts = time.split(':');
  return WeaveNotification(
    id: id,
    hour: int.parse(parts[0]),
    minute: int.parse(parts[1]),
    message: message,
  );
}

Thread thread(
  String id, {
  Schedule? schedule,
  List<WeaveNotification> notifications = const [],
}) {
  return Thread(
    id: id,
    title: 'Thread $id',
    instruction: 'Practice',
    schedule: schedule ?? const Schedule(startOffsetDays: 0),
    notifications: notifications,
  );
}

Weave weave({
  String id = 'weave-1',
  WeaveStatus status = WeaveStatus.active,
  DateTime? startDate,
  List<Thread> threads = const [],
}) {
  return Weave(
    id: id,
    title: 'My Weave',
    status: status,
    startDate: startDate,
    threads: threads,
  );
}

void main() {
  final now = DateTime(2026, 8, 24, 9, 0);
  final start = DateTime(2026, 8, 24);

  late FakeNotificationService service;
  late NotificationRegistry registry;
  late NotificationScheduler scheduler;

  setUp(() async {
    SharedPreferences.setMockInitialValues(const {});
    final prefs = await SharedPreferences.getInstance();
    service = FakeNotificationService();
    registry = NotificationRegistry(prefs);
    scheduler = NotificationScheduler(
      service: service,
      registry: registry,
      now: () => now,
    );
  });

  group('desiredFor', () {
    test('finite schedule: only future days, past times today skipped', () {
      // Started Aug 22, 5 days: days 22-26. Days 22/23 are over, and
      // today's 08:00 already passed (now is 09:00).
      final target = weave(
        startDate: DateTime(2026, 8, 22),
        threads: [
          thread(
            't1',
            schedule: const Schedule(
              startOffsetDays: 0,
              end: EndPolicy(type: 'after_days', days: 5),
            ),
            notifications: [notification('n1', '08:00', message: 'Practice')],
          ),
        ],
      );
      final desired = scheduler.desiredFor(target, now: now);
      expect(desired.map((n) => n.when), [
        DateTime(2026, 8, 25, 8),
        DateTime(2026, 8, 26, 8),
      ]);
      expect(desired.first.title, 'My Weave');
      expect(desired.first.body, 'Practice');
    });

    test('finite schedule fully in the future: all days', () {
      final target = weave(
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: const Schedule(
              startOffsetDays: 0,
              end: EndPolicy(type: 'after_days', days: 3),
            ),
            notifications: [notification('n1', '12:00')],
          ),
        ],
      );
      final desired = scheduler.desiredFor(target, now: now);
      expect(desired.map((n) => n.when), [
        DateTime(2026, 8, 24, 12),
        DateTime(2026, 8, 25, 12),
        DateTime(2026, 8, 26, 12),
      ]);
    });

    test('once: a single notification on the first occurrence', () {
      final target = weave(
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: const Schedule(
              startOffsetDays: 0,
              recurrence: Recurrence(type: 'once'),
            ),
            notifications: [notification('n1', '12:00')],
          ),
        ],
      );
      expect(scheduler.desiredFor(target, now: now).map((n) => n.when), [
        DateTime(2026, 8, 24, 12),
      ]);
    });

    test('once: the single day in the past produces nothing', () {
      final target = weave(
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: const Schedule(
              startOffsetDays: 0,
              recurrence: Recurrence(type: 'once'),
            ),
            notifications: [notification('n1', '08:00')],
          ),
        ],
      );
      expect(scheduler.desiredFor(target, now: now), isEmpty);
    });

    test('indefinite schedule: capped at the rolling window', () {
      final target = weave(
        startDate: start,
        threads: [
          thread('t1', notifications: [notification('n1', '12:00')]),
        ],
      );
      final desired = scheduler.desiredFor(target, now: now);
      expect(desired, hasLength(14));
      expect(desired.first.when, DateTime(2026, 8, 24, 12));
      expect(desired.last.when, DateTime(2026, 9, 6, 12));
    });

    test('indefinite schedule: today 08:00 already passed, so 13 remain', () {
      final target = weave(
        startDate: start,
        threads: [
          thread('t1', notifications: [notification('n1', '08:00')]),
        ],
      );
      final desired = scheduler.desiredFor(target, now: now);
      expect(desired, hasLength(13));
      expect(desired.first.when, DateTime(2026, 8, 25, 8));
    });

    test('future start date: nothing scheduled before it', () {
      final target = weave(
        startDate: DateTime(2026, 8, 26),
        threads: [
          thread('t1', notifications: [notification('n1', '08:00')]),
        ],
      );
      final desired = scheduler.desiredFor(target, now: now);
      expect(desired, isNotEmpty);
      expect(desired.first.when, DateTime(2026, 8, 26, 8));
      expect(
        desired.every((n) => !n.when.isBefore(DateTime(2026, 8, 26, 0, 0))),
        isTrue,
      );
    });

    test('startOffsetDays delays the first occurrence', () {
      final target = weave(
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: const Schedule(startOffsetDays: 2),
            notifications: [notification('n1', '12:00')],
          ),
        ],
      );
      final desired = scheduler.desiredFor(target, now: now);
      expect(desired.first.when, DateTime(2026, 8, 26, 12));
    });

    test('multiple threads and notifications per day', () {
      final target = weave(
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: const Schedule(
              startOffsetDays: 0,
              end: EndPolicy(type: 'after_days', days: 1),
            ),
            notifications: [
              notification('n1', '10:00', message: 'Morning'),
              notification('n2', '18:00', message: 'Evening'),
            ],
          ),
          thread(
            't2',
            schedule: const Schedule(
              startOffsetDays: 0,
              end: EndPolicy(type: 'after_days', days: 1),
            ),
            notifications: [notification('n3', '12:00')],
          ),
        ],
      );
      final desired = scheduler.desiredFor(target, now: now);
      expect(desired, hasLength(3));
      // Body falls back to the thread title when the message is empty.
      expect(desired.where((n) => n.body == 'Thread t2'), hasLength(1));
      expect(desired.where((n) => n.body == 'Morning'), hasLength(1));
      expect(desired.map((n) => n.key).toSet(), hasLength(3));
    });

    test('non-active weaves produce nothing', () {
      final threads = [
        thread('t1', notifications: [notification('n1', '12:00')]),
      ];
      for (final status in [
        WeaveStatus.draft,
        WeaveStatus.paused,
        WeaveStatus.finished,
        WeaveStatus.archived,
      ]) {
        expect(
          scheduler.desiredFor(
            weave(status: status, startDate: start, threads: threads),
            now: now,
          ),
          isEmpty,
        );
      }
    });

    test('active weave without a start date produces nothing', () {
      expect(
        scheduler.desiredFor(
          weave(
            threads: [
              thread('t1', notifications: [notification('n1', '12:00')]),
            ],
          ),
          now: now,
        ),
        isEmpty,
      );
    });

    test('the key embeds the time, so a time edit changes the key', () {
      final schedule = const Schedule(
        startOffsetDays: 0,
        end: EndPolicy(type: 'after_days', days: 1),
      );
      final before = weave(
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: schedule,
            notifications: [notification('n1', '12:00')],
          ),
        ],
      );
      final after = weave(
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: schedule,
            notifications: [notification('n1', '16:00')],
          ),
        ],
      );
      expect(
        scheduler.desiredFor(before, now: now).single.key,
        isNot(scheduler.desiredFor(after, now: now).single.key),
      );
    });

    test('payload round-trips through NotificationTap.tryParse', () {
      final target = weave(
        startDate: start,
        threads: [
          thread('t1', notifications: [notification('n1', '12:00')]),
        ],
      );
      final payload = scheduler.desiredFor(target, now: now).first.payload;
      final tap = NotificationTap.tryParse(payload);
      expect(tap, isNotNull);
      expect(tap!.weaveId, 'weave-1');
      expect(tap.threadId, 't1');
      expect(tap.notificationId, 'n1');
    });
  });

  group('resyncWeave', () {
    Weave activeWeave(String time) => weave(
      startDate: start,
      threads: [
        thread(
          't1',
          schedule: const Schedule(
            startOffsetDays: 0,
            end: EndPolicy(type: 'after_days', days: 3),
          ),
          notifications: [notification('n1', time)],
        ),
      ],
    );

    test('schedules all desired notifications with stable ids', () async {
      await scheduler.resyncWeave(activeWeave('12:00'));
      expect(service.scheduled.keys, {1, 2, 3});
      expect(registry.idFor('weave-1|t1|n1|2026-08-24|12:00'), 1);
    });

    test(
      'is idempotent: a second run reuses ids and cancels nothing',
      () async {
        await scheduler.resyncWeave(activeWeave('12:00'));
        service.cancelledIds.clear();
        await scheduler.resyncWeave(activeWeave('12:00'));
        expect(service.scheduled.keys, {1, 2, 3});
        expect(service.cancelledIds, isEmpty);
        expect(registry.nextId(), 4);
      },
    );

    test(
      'editing a notification time cancels the old ids, schedules new',
      () async {
        await scheduler.resyncWeave(activeWeave('12:00'));
        await scheduler.resyncWeave(activeWeave('16:00'));
        expect(service.cancelledIds, [1, 2, 3]);
        expect(service.scheduled.keys, {4, 5, 6});
        expect(service.pendingCount, 3);
      },
    );

    test('pausing cancels everything; resuming reschedules', () async {
      await scheduler.resyncWeave(activeWeave('12:00'));
      await scheduler.resyncWeave(
        activeWeave('12:00').copyWith(status: WeaveStatus.paused),
      );
      expect(service.pendingCount, 0);
      expect(service.cancelledIds, [1, 2, 3]);

      await scheduler.resyncWeave(activeWeave('12:00'));
      expect(service.pendingCount, 3);
      expect(service.scheduled.keys, {4, 5, 6});
    });

    test(
      'resyncAll cancels stale alarms of weaves that are no longer desired',
      () async {
        await scheduler.resyncWeave(activeWeave('12:00'));
        service.cancelledIds.clear();
        await scheduler.resyncAll([
          activeWeave('12:00').copyWith(status: WeaveStatus.finished),
        ]);
        expect(service.pendingCount, 0);
        expect(service.cancelledIds, [1, 2, 3]);
      },
    );

    test('resyncAll cancels stale alarms of deleted weaves', () async {
      await scheduler.resyncWeave(activeWeave('12:00'));
      service.cancelledIds.clear();
      // The weave is gone from the store, so it is not in the list.
      await scheduler.resyncAll([]);
      expect(service.cancelledIds, [1, 2, 3]);
      expect(service.pendingCount, 0);
      expect(registry.keysForWeave('weave-1'), isEmpty);
    });

    test('cancelWeave is the store delete path', () async {
      await scheduler.resyncWeave(activeWeave('12:00'));
      await scheduler.cancelWeave('weave-1');
      expect(service.cancelledIds, [1, 2, 3]);
      expect(service.pendingCount, 0);
      expect(registry.keysForWeave('weave-1'), isEmpty);
    });
  });

  group('cancelWeave', () {
    test('only touches the given weave', () async {
      final schedule = const Schedule(
        startOffsetDays: 0,
        end: EndPolicy(type: 'after_days', days: 3),
      );
      final other = weave(
        id: 'weave-2',
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: schedule,
            notifications: [notification('n1', '12:00')],
          ),
        ],
      );
      final first = weave(
        startDate: start,
        threads: [
          thread(
            't1',
            schedule: schedule,
            notifications: [notification('n1', '12:00')],
          ),
        ],
      );
      await scheduler.resyncWeave(first);
      await scheduler.resyncWeave(other);

      await scheduler.cancelWeave('weave-1');
      expect(service.cancelledIds, [1, 2, 3]);
      expect(service.pendingCount, 3); // weave-2's entries survive.
      expect(registry.keysForWeave('weave-1'), isEmpty);
      expect(registry.keysForWeave('weave-2'), hasLength(3));
    });
  });
}
