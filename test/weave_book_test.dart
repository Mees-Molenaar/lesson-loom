import 'package:flutter_test/flutter_test.dart';
import 'package:lesson_loom/domain/weave_book.dart';
import 'package:lesson_loom/models/weave.dart';

Weave weave({
  String id = 'w1',
  WeaveStatus status = WeaveStatus.draft,
  DateTime? startDate,
  List<Thread> threads = const [],
}) => Weave(
  id: id,
  title: 'Title',
  status: status,
  startDate: startDate,
  threads: threads,
);

Weave threadWeave({
  String id = 'w1',
  WeaveStatus status = WeaveStatus.draft,
  DateTime? startDate,
}) => weave(
  id: id,
  status: status,
  startDate: startDate,
  threads: [
    Thread(
      id: 't1',
      title: 'Thread',
      instruction: 'Practice',
      schedule: const Schedule(
        startOffsetDays: 0,
        end: EndPolicy(type: 'after_days', days: 3),
      ),
      notifications: [
        WeaveNotification(id: 'n1', hour: 12, minute: 0, message: 'Practice',
            questions: [const Question(id: 'q1', text: 'How did it go?')]),
      ],
    ),
  ],
);

void main() {
  const empty = WeaveBook();

  group('book value', () {
    test('is immutable and reports lookups', () {
      final book = empty.copyWith(
        weaves: [weave(id: 'a'), weave(id: 'b')],
      );
      expect(book.weaveById('a'), isNotNull);
      expect(book.weaveById('nope'), isNull);
      expect(book.weaves, [book.weaves[0], book.weaves[1]]);
    });
  });

  group('mutations', () {
    test('addWeave appends and dedupes on id collision', () {
      final book = empty.copyWith(weaves: [weave(id: 'dup')]);
      final next = addWeave(book, weave(id: 'dup'));
      expect(next.weaves, hasLength(2));
      expect(next.weaves.last.id, isNot('dup'));
    });

    test('saveWeave replaces in place', () {
      final book = empty.copyWith(weaves: [weave(id: 'a')]);
      final next = saveWeave(book, weave(id: 'a').copyWith(title: 'New'));
      expect(next.weaves.single.title, 'New');
    });

    test('deleteWeave cascades occurrences and responses', () {
      final book = empty.copyWith(
        weaves: [threadWeave(id: 'w1')],
        occurrences: {'k1|w1|t1': ThreadOccurrence(
              date: '2026-01-01',
              weaveId: 'w1',
              weaveTitle: 't',
              threadId: 't1',
              threadTitle: 't',
              instruction: 'i',
            )},
        responses: {'2026-01-01|q1': 'answer', '2026-01-01|other': 'keep'},
      );
      final next = deleteWeave(book, 'w1');
      expect(next.weaves, isEmpty);
      expect(next.occurrences, isEmpty);
      expect(next.responses, {'2026-01-01|other': 'keep'});
    });

    test('setStatus enforces the policy', () {
      final book = empty.copyWith(weaves: [weave(id: 'a')]);
      expect(setStatus(book, 'a', WeaveStatus.active).weaves.single.status,
          WeaveStatus.active);
      // A draft cannot jump straight to finished.
      expect(
        () => setStatus(book, 'a', WeaveStatus.finished),
        throwsStateError,
      );
    });

    test('startWeave sets active + start date and backfills', () {
      final book = empty.copyWith(weaves: [threadWeave(id: 'w1')]);
      final next = startWeave(book, 'w1', DateTime(2026, 1, 1),
          today: DateTime(2026, 1, 4));
      final weave = next.weaves.single;
      expect(weave.status, WeaveStatus.active);
      expect(weave.startDate, DateTime(2026, 1, 1));
      expect(next.occurrences, hasLength(3)); // days 1, 2, 3 (yesterday=3)
    });

    test('setResponse / clearResponse round-trip', () {
      final book = empty.copyWith(weaves: [threadWeave(id: 'w1')]);
      final withResponse =
          setResponse(book, DateTime(2026, 1, 1), 'q1', 'answer');
      expect(withResponse.responseFor(DateTime(2026, 1, 1), 'q1'), 'answer');
      final cleared = clearResponse(withResponse, DateTime(2026, 1, 1), 'q1');
      expect(cleared.responseFor(DateTime(2026, 1, 1), 'q1'), isNull);
    });
  });

  group('occurrence computation', () {
    test('occurrencesOnDate lists active weaves only', () {
      final book = empty.copyWith(
        weaves: [
          threadWeave(id: 'active', status: WeaveStatus.active,
              startDate: DateTime(2026, 1, 1)),
          threadWeave(id: 'draft', status: WeaveStatus.draft,
              startDate: DateTime(2026, 1, 1)),
        ],
      );
      final rows = occurrencesOnDate(book, DateTime(2026, 1, 2));
      expect(rows, hasLength(1));
      expect(rows.single.weaveId, 'active');
    });

    test('pastOccurrences snapshots authored content and excludes today/drafts',
        () {
      final book = empty.copyWith(
        weaves: [
          threadWeave(id: 'w1', status: WeaveStatus.active,
              startDate: DateTime(2026, 1, 1)),
          threadWeave(id: 'draft', status: WeaveStatus.draft,
              startDate: DateTime(2026, 1, 1)),
        ],
      );
      final rows = pastOccurrences(book, today: DateTime(2026, 1, 4));
      // 3 days: 1, 2, 3 (excludes today=4)
      expect(rows, hasLength(3));
      expect(rows.map((r) => r.weaveId), everyElement('w1'));
    });

    test('snapshots freeze content so later edits do not change history', () {
      final book = empty.copyWith(weaves: [threadWeave(id: 'w1')]);
      final started = startWeave(book, 'w1', DateTime(2026, 1, 1),
          today: DateTime(2026, 1, 4));
      // Edit the authored content after the snapshot exists.
      final edited = saveWeave(
        started,
        started.weaves.single.copyWith(
          threads: [
            started.weaves.single.threads.first.copyWith(
              instruction: 'Changed instruction',
            ),
          ],
        ),
      );
      final rows = pastOccurrences(edited, today: DateTime(2026, 1, 4));
      expect(rows.every((r) => r.instruction == 'Practice'), isTrue);
    });
  });

  group('import', () {
    test('importDraft stores a draft with a fresh start date', () {
      const doc =
          '{"format":"lesson-loom","version":1,"weave":{"id":"w9","title":"X","threads":[]}}';
      final book = importDraft(empty, doc);
      expect(book.weaves.single.status, WeaveStatus.draft);
      expect(book.weaves.single.startDate, isNull);
    });
  });
}
