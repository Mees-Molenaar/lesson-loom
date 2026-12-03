import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lesson_loom/models/weave.dart';
import 'package:lesson_loom/services/notification/notification_registry.dart';
import 'package:lesson_loom/services/notification/notification_scheduler.dart';
import 'package:lesson_loom/services/weave_repository.dart';
import 'package:lesson_loom/services/weave_store.dart';

import 'fakes/fake_notification_service.dart';

Weave activeWeave({
  DateTime? startDate,
  Schedule? schedule,
  List<Thread>? threads,
}) {
  return Weave(
    id: 'weave-1',
    title: 'My Weave',
    status: WeaveStatus.active,
    startDate: startDate,
    threads:
        threads ??
        [
          Thread(
            id: 't1',
            title: 'Thread',
            instruction: 'Practice',
            schedule: const Schedule(
              startOffsetDays: 0,
              end: EndPolicy(type: 'after_days', days: 3),
            ),
            notifications: [
              WeaveNotification(
                id: 'n1',
                hour: 12,
                minute: 0,
                message: 'Practice',
              ),
            ],
          ),
        ],
  );
}

String weaveJson(Weave weave) => jsonEncode({
  'format': 'lesson-loom',
  'version': 1,
  'weave': weave.toJson(),
});

void main() {
  final now = DateTime(2026, 8, 24, 9, 0);

  late FakeNotificationService service;

  Future<WeaveStore> createStore() async {
    SharedPreferences.setMockInitialValues(const {});
    final prefs = await SharedPreferences.getInstance();
    service = FakeNotificationService();
    final scheduler = NotificationScheduler(
      service: service,
      registry: NotificationRegistry(prefs),
      now: () => now,
    );
    final store = await WeaveStore.createFromRepository(
      PrefsWeaveRepository(prefs),
      notificationScheduler: scheduler,
    );
    return store;
  }

  WeaveStore importDraft(WeaveStore store, Weave weave) {
    store.importWeaveDraft(weaveJson(weave));
    return store;
  }

  test('startWeave schedules notifications; drafts do not', () async {
    final store = await createStore();
    importDraft(store, activeWeave(startDate: now));
    expect(store.weaveById('weave-1')!.status, WeaveStatus.draft);
    expect(service.pendingCount, 0);

    store.startWeave('weave-1', now);
    await pumpEventQueue();
    expect(store.weaveById('weave-1')!.status, WeaveStatus.active);
    expect(service.pendingCount, 3);
  });

  test('pauseWeave cancels; resumeWeave reschedules', () async {
    final store = importDraft(await createStore(), activeWeave(startDate: now));
    store.startWeave('weave-1', now);
    await pumpEventQueue();
    expect(service.pendingCount, 3);

    store.pauseWeave('weave-1');
    await pumpEventQueue();
    expect(service.pendingCount, 0);
    expect(store.weaveById('weave-1')!.status, WeaveStatus.paused);

    store.resumeWeave('weave-1');
    await pumpEventQueue();
    expect(service.pendingCount, 3);
    expect(store.weaveById('weave-1')!.status, WeaveStatus.active);
  });

  test(
    'finishWeave cancels; restoreWeave back to draft stays cancelled',
    () async {
      final store = importDraft(
        await createStore(),
        activeWeave(startDate: now),
      );
      store.startWeave('weave-1', now);
      await pumpEventQueue();

      store.finishWeave('weave-1');
      await pumpEventQueue();
      expect(service.pendingCount, 0);

      store.restoreWeave('weave-1'); // finished -> draft
      await pumpEventQueue();
      expect(service.pendingCount, 0);
      expect(store.weaveById('weave-1')!.status, WeaveStatus.draft);
    },
  );

  test(
    'archiveWeave cancels; restoreWeave back to draft stays cancelled',
    () async {
      final store = importDraft(
        await createStore(),
        activeWeave(startDate: now),
      );
      store.startWeave('weave-1', now);
      await pumpEventQueue();

      store.archiveWeave('weave-1');
      await pumpEventQueue();
      expect(service.pendingCount, 0);

      store.restoreWeave('weave-1'); // archived -> draft
      await pumpEventQueue();
      expect(service.pendingCount, 0);
      expect(store.weaveById('weave-1')!.status, WeaveStatus.draft);
    },
  );

  test('deleteWeave cancels everything', () async {
    final store = importDraft(await createStore(), activeWeave(startDate: now));
    store.startWeave('weave-1', now);
    await pumpEventQueue();
    expect(service.pendingCount, 3);

    store.deleteWeave('weave-1');
    await pumpEventQueue();
    expect(service.pendingCount, 0);
    expect(store.weaveById('weave-1'), isNull);
  });

  test('saveWeave with an edited time replaces the old alarms', () async {
    final store = importDraft(await createStore(), activeWeave(startDate: now));
    store.startWeave('weave-1', now);
    await pumpEventQueue();
    expect(service.scheduled.length, 3);

    final weave = store.weaveById('weave-1')!;
    final edited = weave.copyWith(
      threads: [
        weave.threads.first.copyWith(
          notifications: [
            WeaveNotification(
              id: 'n1',
              hour: 16,
              minute: 0,
              message: 'Practice',
            ),
          ],
        ),
      ],
    );
    store.saveWeave(edited);
    await pumpEventQueue();

    expect(service.pendingCount, 3);
    expect(service.scheduled.values.every((n) => n.when.hour == 16), isTrue);
  });

  test('saveWeave of a draft does not schedule', () async {
    final store = importDraft(await createStore(), activeWeave(startDate: now));
    final draft = store.weaveById('weave-1')!;
    expect(draft.status, WeaveStatus.draft);
    store.saveWeave(draft.copyWith(title: 'Renamed'));
    await pumpEventQueue();
    expect(service.pendingCount, 0);
  });

  test('store without a scheduler keeps working (notifications off)', () async {
    SharedPreferences.setMockInitialValues(const {});
    final prefs = await SharedPreferences.getInstance();
    final store = await WeaveStore.createFromRepository(
      PrefsWeaveRepository(prefs),
    );

    store.importWeaveDraft(weaveJson(activeWeave(startDate: now)));
    store.startWeave('weave-1', now);
    await pumpEventQueue();
    expect(store.weaveById('weave-1')!.status, WeaveStatus.active);
  });
}
