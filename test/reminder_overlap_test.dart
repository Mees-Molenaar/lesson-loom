import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lesson_loom/models/weave.dart';
import 'package:lesson_loom/services/notification/reminder_overlap.dart';
import 'package:lesson_loom/services/weave_repository.dart';
import 'package:lesson_loom/services/weave_store.dart';

Weave weaveWith(
  String id,
  String title,
  WeaveStatus status,
  List<(int, int)> times,
) {
  return Weave(
    id: id,
    title: title,
    status: status,
    threads: [
      for (var index = 0; index < times.length; index += 1)
        Thread(
          id: '$id-t$index',
          title: 'Thread $index',
          instruction: 'Practice',
          schedule: const Schedule(
            startOffsetDays: 0,
            end: EndPolicy(type: 'after_days', days: 3),
          ),
          notifications: [
            WeaveNotification(
              id: '$id-n$index',
              hour: times[index].$1,
              minute: times[index].$2,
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
  final now = DateTime(2026, 8, 24);

  Future<WeaveStore> storeWith(List<Weave> weaves) async {
    SharedPreferences.setMockInitialValues(const {});
    final prefs = await SharedPreferences.getInstance();
    final store = await WeaveStore.createFromRepository(
      PrefsWeaveRepository(prefs),
    );
    for (final weave in weaves) {
      store.importWeaveDraft(weaveJson(weave));
      if (weave.status == WeaveStatus.active) {
        store.startWeave(weave.id, now);
      }
    }
    await pumpEventQueue();
    return store;
  }

  test('lists active weaves that share a reminder time of day', () async {
    final store = await storeWith([
      weaveWith('a', 'Alpha', WeaveStatus.active, [(8, 0)]),
      weaveWith('b', 'Beta', WeaveStatus.active, [(8, 0), (21, 30)]),
      weaveWith('c', 'Gamma', WeaveStatus.active, [(9, 0)]),
    ]);

    expect(overlappingReminderTitles(store, store.weaveById('a')!), ['Beta']);
    expect(overlappingReminderTitles(store, store.weaveById('c')!), isEmpty);
  });

  test('ignores weaves that are not active', () async {
    final store = await storeWith([
      weaveWith('a', 'Alpha', WeaveStatus.active, [(8, 0)]),
      weaveWith('b', 'Beta', WeaveStatus.draft, [(8, 0)]),
      weaveWith('c', 'Gamma', WeaveStatus.paused, [(8, 0)]),
    ]);

    expect(overlappingReminderTitles(store, store.weaveById('a')!), isEmpty);
  });

  test('reports nothing for a weave without reminders', () async {
    final store = await storeWith([
      weaveWith('a', 'Alpha', WeaveStatus.active, []),
      weaveWith('b', 'Beta', WeaveStatus.active, [(8, 0)]),
    ]);

    expect(overlappingReminderTitles(store, store.weaveById('a')!), isEmpty);
  });
}
