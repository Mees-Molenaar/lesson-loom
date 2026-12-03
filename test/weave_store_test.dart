import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lesson_loom/models/weave.dart';
import 'package:lesson_loom/services/weave_repository.dart';
import 'package:lesson_loom/services/weave_store.dart';

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues(const {});
    prefs = await SharedPreferences.getInstance();
  });

  Future<WeaveStore> createStore() =>
      WeaveStore.createFromRepository(PrefsWeaveRepository(prefs));

  String importJson({
    String? weaveId,
    String title = 'Test weave',
    List<Map<String, Object?>> threads = const [],
  }) => jsonEncode({
    'format': 'lesson-loom',
    'version': 1,
    'weave': {'id': ?weaveId, 'title': title, 'threads': threads},
  });

  Map<String, Object?> thread({
    String? id,
    String title = 'A thread',
    String instruction = 'Do the practice.',
    int startOffsetDays = 0,
    String recurrence = 'daily',
    List<Map<String, Object?>> notifications = const [],
  }) => {
    'id': ?id,
    'title': title,
    'instruction': instruction,
    'schedule': {
      'startOffsetDays': startOffsetDays,
      'recurrence': {'type': recurrence},
      if (recurrence != 'once') 'end': {'type': 'never'},
    },
    'notifications': notifications,
  };

  Map<String, Object?> notification({
    String time = '08:00',
    String message = 'Practice now.',
    List<Map<String, Object?>> questions = const [],
  }) => {'time': time, 'message': message, 'questions': questions};

  group('importWeaveDraft', () {
    test('stores the imported weave as a draft', () async {
      final store = await createStore();
      final weave = store.importWeaveDraft(
        importJson(weaveId: 'w1', title: 'Draft one'),
      );
      expect(weave.status, WeaveStatus.draft);
      expect(weave.startDate, isNull);
      expect(store.listWeaves(), [weave]);
    });

    test('avoids id collisions when the same id is imported twice', () async {
      final store = await createStore();
      final first = store.importWeaveDraft(
        importJson(weaveId: 'dup', title: 'A'),
      );
      final second = store.importWeaveDraft(
        importJson(weaveId: 'dup', title: 'B'),
      );
      expect(first.id, 'dup');
      expect(second.id, isNot('dup'));
      expect(store.listWeaves(), hasLength(2));
    });

    test('saveWeave updates an existing weave in place', () async {
      final store = await createStore();
      final weave = store.importWeaveDraft(importJson(weaveId: 'w1'));
      store.saveWeave(weave.copyWith(title: 'Edited title'));
      expect(store.listWeaves().single.title, 'Edited title');
      expect(store.listWeaves(), hasLength(1));
    });
  });

  group('lifecycle', () {
    test('applies status changes and records the start date', () async {
      final store = await createStore();
      final weave = store.importWeaveDraft(importJson(weaveId: 'w1'));

      final started = store.startWeave(weave.id, DateTime(2026, 1, 10, 15, 30));
      expect(started.status, WeaveStatus.active);
      expect(started.startDate, DateTime(2026, 1, 10));

      expect(store.pauseWeave(weave.id).status, WeaveStatus.paused);
      expect(store.resumeWeave(weave.id).status, WeaveStatus.active);
      expect(store.finishWeave(weave.id).status, WeaveStatus.finished);
      expect(store.archiveWeave(weave.id).status, WeaveStatus.archived);
      expect(store.restoreWeave(weave.id).status, WeaveStatus.draft);
    });

    test('persists weaves across a fresh store instance', () async {
      final store = await createStore();
      store
        ..importWeaveDraft(importJson(weaveId: 'w1', title: 'Draft one'))
        ..importWeaveDraft(importJson(weaveId: 'w2', title: 'Draft two'));

      final reloaded = await createStore();
      expect(
        reloaded.listWeaves().map((weave) => weave.title),
        orderedEquals(['Draft one', 'Draft two']),
      );
    });
  });

  group('occurrences', () {
    test('threadsOnDate follows the schedule math', () async {
      final store = await createStore();
      final weave = store.importWeaveDraft(
        importJson(
          weaveId: 'w1',
          threads: [
            thread(id: 'weekly', startOffsetDays: 1),
            thread(id: 'tomorrow-only', startOffsetDays: 1, recurrence: 'once'),
          ],
        ),
      );
      final started = store.startWeave(weave.id, DateTime(2026, 1, 1));

      expect(
        store.threadsOnDate(started, DateTime(2026, 1, 1)).map((t) => t.id),
        isEmpty,
      );
      expect(
        store.threadsOnDate(started, DateTime(2026, 1, 2)).map((t) => t.id),
        orderedEquals(['weekly', 'tomorrow-only']),
      );
      expect(
        store.threadsOnDate(started, DateTime(2026, 1, 3)).map((t) => t.id),
        ['weekly'],
      );
    });

    test(
      'occurrencesOnDate lists only active weaves occurring that day',
      () async {
        final store = await createStore();
        final active = store.importWeaveDraft(
          importJson(
            weaveId: 'active',
            threads: [
              thread(
                id: 'active-thread',
                notifications: [
                  notification(
                    questions: [
                      {'id': 'q1', 'text': 'Question one'},
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
        final paused = store.importWeaveDraft(
          importJson(
            weaveId: 'paused',
            threads: [thread(id: 'paused-thread')],
          ),
        );
        final future = store.importWeaveDraft(
          importJson(
            weaveId: 'future',
            threads: [
              thread(
                id: 'future-thread',
                startOffsetDays: 1,
                recurrence: 'once',
              ),
            ],
          ),
        );
        store.startWeave(active.id, DateTime(2026, 1, 14));
        store
          ..startWeave(paused.id, DateTime(2026, 1, 14))
          ..pauseWeave(paused.id);
        store.startWeave(future.id, DateTime(2026, 1, 14));

        final today = store.occurrencesOnDate(DateTime(2026, 1, 14));
        expect(today, hasLength(1));
        expect(today.single.weaveId, 'active');
        expect(today.single.threadId, 'active-thread');
        expect(today.single.questions.single.text, 'Question one');

        expect(store.occurrencesOnDate(DateTime(2026, 1, 15)), isNotEmpty);
        expect(store.occurrencesOnDate(DateTime(2026, 1, 13)), isEmpty);
      },
    );

    test(
      'occurrencesOnDate reflects the current content, not snapshots',
      () async {
        final store = await createStore();
        final weave = store.importWeaveDraft(
          importJson(
            weaveId: 'w1',
            threads: [
              thread(
                id: 't1',
                notifications: [
                  notification(
                    questions: [
                      {'id': 'q1', 'text': 'Before'},
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
        final started = store.startWeave(weave.id, DateTime(2026, 1, 14));
        final sourceThread = started.threads.single;
        store.saveWeave(
          started.copyWith(
            threads: [
              sourceThread.copyWith(
                notifications: [
                  sourceThread.notifications.single.copyWith(
                    questions: [Question(id: 'q1', text: 'After')],
                  ),
                ],
              ),
            ],
          ),
        );

        expect(
          store
              .occurrencesOnDate(DateTime(2026, 1, 14))
              .single
              .questions
              .single
              .text,
          'After',
        );
      },
    );
  });

  group('pastOccurrences', () {
    test(
      'snapshots authored content so later edits do not change history',
      () async {
        final store = await createStore();
        final weave = store.importWeaveDraft(
          importJson(
            weaveId: 'w1',
            title: 'Original weave',
            threads: [
              thread(
                id: 't1',
                title: 'Original thread',
                instruction: 'Original instruction',
                recurrence: 'once',
                notifications: [
                  notification(
                    questions: [
                      {'id': 'q1', 'text': 'Original question'},
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
        final started = store.startWeave(weave.id, DateTime(2026, 1, 14));

        final today = DateTime(2026, 1, 15);
        final before = store.pastOccurrences(today: today);
        expect(before.single.questions.single.text, 'Original question');

        // Edit the weave after its occurrence snapshot was generated.
        final sourceThread = started.threads.single;
        final sourceNotification = sourceThread.notifications.single;
        store.saveWeave(
          started.copyWith(
            title: 'Edited weave',
            threads: [
              sourceThread.copyWith(
                title: 'Edited thread',
                instruction: 'Edited instruction',
                notifications: [
                  sourceNotification.copyWith(
                    questions: [Question(id: 'q1', text: 'Edited question')],
                  ),
                ],
              ),
            ],
          ),
        );

        // A restarted store must still show the original snapshot.
        final reloaded = await createStore();
        final row = reloaded.pastOccurrences(today: today).single;
        expect(row.date, '2026-01-14');
        expect(row.weaveTitle, 'Original weave');
        expect(row.threadTitle, 'Original thread');
        expect(row.instruction, 'Original instruction');
        expect(row.questions.single.id, 'q1');
        expect(row.questions.single.text, 'Original question');
        expect(row.questions.single.time, '08:00');
      },
    );

    test('orders newest first, then weave, thread, and time of day', () async {
      final store = await createStore();
      final a = store.importWeaveDraft(
        importJson(
          weaveId: 'a',
          threads: [
            thread(
              id: 'a-first',
              startOffsetDays: 2,
              notifications: [
                notification(
                  time: '20:00',
                  questions: [
                    {'id': 'evening', 'text': 'Evening?'},
                  ],
                ),
                notification(
                  time: '08:00',
                  questions: [
                    {'id': 'morning-first', 'text': 'Morning first?'},
                    {'id': 'morning-second', 'text': 'Morning second?'},
                  ],
                ),
              ],
            ),
            thread(
              id: 'a-second',
              startOffsetDays: 2,
              notifications: [
                notification(
                  questions: [
                    {'id': 'second-thread', 'text': 'Second thread?'},
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      final b = store.importWeaveDraft(
        importJson(
          weaveId: 'b',
          threads: [
            thread(
              id: 'b-first',
              startOffsetDays: 1,
              recurrence: 'once',
              notifications: [
                notification(
                  questions: [
                    {'id': 'b-question', 'text': 'B?'},
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      store.startWeave(a.id, DateTime(2026, 1, 11));
      store.startWeave(b.id, DateTime(2026, 1, 13));

      final rows = store.pastOccurrences(today: DateTime(2026, 1, 15));

      expect(
        rows.map((row) => '${row.weaveId}|${row.threadId}@${row.date}'),
        orderedEquals([
          'a|a-first@2026-01-14',
          'a|a-second@2026-01-14',
          'b|b-first@2026-01-14',
          'a|a-first@2026-01-13',
          'a|a-second@2026-01-13',
        ]),
      );
      expect(
        rows.first.questions.map((question) => question.id),
        orderedEquals(['morning-first', 'morning-second', 'evening']),
      );
    });

    test('excludes today and drafts without a start date', () async {
      final store = await createStore();
      final weave = store.importWeaveDraft(
        importJson(
          weaveId: 'w1',
          threads: [thread(id: 't1', recurrence: 'once')],
        ),
      );
      store.startWeave(weave.id, DateTime(2026, 1, 15));

      // The occurrence is today, so it is not part of the history yet.
      expect(store.pastOccurrences(today: DateTime(2026, 1, 15)), isEmpty);
      expect(store.pastOccurrences(today: DateTime(2026, 1, 16)), isNotEmpty);

      final draft = store.importWeaveDraft(
        importJson(
          weaveId: 'draft',
          threads: [thread(id: 'd1')],
        ),
      );
      expect(store.threadsOnDate(draft, DateTime(2026, 1, 1)), isEmpty);
    });

    test(
      'persists occurrence snapshots across a fresh store instance',
      () async {
        final store = await createStore();
        final weave = store.importWeaveDraft(
          importJson(
            weaveId: 'w1',
            threads: [
              thread(
                id: 't1',
                notifications: [
                  notification(
                    questions: [
                      {'id': 'q1', 'text': 'Q'},
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
        store.startWeave(weave.id, DateTime(2026, 1, 13));
        expect(
          store.pastOccurrences(today: DateTime(2026, 1, 15)),
          hasLength(2),
        );

        final reloaded = await createStore();
        final rows = reloaded.pastOccurrences(today: DateTime(2026, 1, 15));
        expect(
          rows.map((row) => row.date),
          orderedEquals(['2026-01-14', '2026-01-13']),
        );
        expect(rows.first.questions.single.text, 'Q');
      },
    );
  });

  group('responses', () {
    test(
      'stores, replaces, and clears responses keyed by date and question',
      () async {
        final store = await createStore();
        final date = DateTime(2026, 1, 14);
        store.setResponse(date, 'q1', 'My answer');
        expect(store.getResponse(date, 'q1'), 'My answer');
        expect(store.getResponse(DateTime(2026, 1, 15), 'q1'), isNull);
        expect(store.getResponse(date, 'q2'), isNull);

        store.setResponse(date, 'q1', 'Edited answer');
        expect(store.getResponse(date, 'q1'), 'Edited answer');

        final reloaded = await createStore();
        expect(reloaded.getResponse(date, 'q1'), 'Edited answer');
        reloaded.clearResponse(date, 'q1');
        expect(reloaded.getResponse(date, 'q1'), isNull);
      },
    );
  });

  group('deleteWeave', () {
    test('removes the weave, its occurrences, and its responses', () async {
      final store = await createStore();
      final weave = store.importWeaveDraft(
        importJson(
          weaveId: 'w1',
          threads: [
            thread(
              id: 't1',
              notifications: [
                notification(
                  questions: [
                    {'id': 'q1', 'text': 'Q'},
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      store.startWeave(weave.id, DateTime(2026, 1, 13));
      store.pastOccurrences(today: DateTime(2026, 1, 15));
      store.setResponse(DateTime(2026, 1, 14), 'q1', 'Answer');

      store.deleteWeave(weave.id);

      expect(store.listWeaves(), isEmpty);
      expect(store.getResponse(DateTime(2026, 1, 14), 'q1'), isNull);
      expect(store.pastOccurrences(today: DateTime(2026, 1, 15)), isEmpty);
    });
  });
}
