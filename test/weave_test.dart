import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lesson_loom/models/weave.dart';
import 'package:lesson_loom/models/weave_codec.dart';

void main() {
  group('parseWeaveImport', () {
    test('parses a full import document with provided ids', () {
      final weave = WeaveCodec.parseImport(
        jsonEncode({
          'format': 'lesson-loom',
          'version': 1,
          'weave': {
            'id': 'weave-1',
            'title': 'A week of communication',
            'description': 'Practice listening and responding with care.',
            'threads': [
              {
                'id': 'thread-1',
                'title': 'Listen first',
                'instruction': 'Listen fully before preparing a response.',
                'schedule': {
                  'startOffsetDays': 1,
                  'recurrence': {'type': 'daily'},
                  'end': {'type': 'after_days', 'days': 7},
                },
                'notifications': [
                  {
                    'id': 'notification-1',
                    'time': '08:00',
                    'message': 'Remember to practice listening.',
                    'questions': [
                      {'id': 'question-1', 'text': 'What did you notice?'},
                    ],
                  },
                ],
              },
            ],
          },
        }),
      );

      expect(weave.id, 'weave-1');
      expect(weave.title, 'A week of communication');
      expect(weave.description, 'Practice listening and responding with care.');
      expect(weave.status, WeaveStatus.draft);
      expect(weave.startDate, isNull);

      final thread = weave.threads.single;
      expect(thread.id, 'thread-1');
      expect(thread.title, 'Listen first');
      expect(thread.instruction, 'Listen fully before preparing a response.');
      expect(thread.schedule.startOffsetDays, 1);
      expect(thread.schedule.recurrence.type, 'daily');
      expect(thread.schedule.end.type, 'after_days');
      expect(thread.schedule.end.days, 7);

      final notification = thread.notifications.single;
      expect(notification.id, 'notification-1');
      expect(notification.hour, 8);
      expect(notification.minute, 0);
      expect(notification.timeString, '08:00');
      expect(notification.message, 'Remember to practice listening.');
      expect(notification.questions.single.id, 'question-1');
      expect(notification.questions.single.text, 'What did you notice?');
    });

    test('generates ids and applies defaults for a minimal document', () {
      final weave = WeaveCodec.parseImport(
        jsonEncode({
          'format': 'lesson-loom',
          'version': 1,
          'weave': {
            'title': 'Minimal',
            'threads': [
              {
                'title': 'A thread',
                'instruction': 'Do the thing.',
                'schedule': {
                  'startOffsetDays': 0,
                  'recurrence': {'type': 'once'},
                },
                'notifications': [
                  {
                    'time': '21:30',
                    'message': 'Evening check',
                    'questions': [],
                  },
                ],
              },
            ],
          },
        }),
      );

      expect(weave.id, startsWith('weave-'));
      final thread = weave.threads.single;
      expect(thread.id, startsWith('thread-'));
      expect(thread.schedule.recurrence.type, 'once');
      expect(thread.schedule.end, EndPolicy.never);
      final notification = thread.notifications.single;
      expect(notification.id, startsWith('notification-'));
      expect(notification.hour, 21);
      expect(notification.minute, 30);

      final ids = [weave.id, thread.id, notification.id];
      expect(ids.toSet().length, ids.length);
    });

    test('round-trips through toJson/fromJson', () {
      final original = WeaveCodec.parseImport(
        jsonEncode({
          'format': 'lesson-loom',
          'version': 1,
          'weave': {
            'title': 'Round trip',
            'threads': [
              {
                'title': 'A thread',
                'instruction': 'Do the thing.',
                'schedule': {
                  'startOffsetDays': 2,
                  'recurrence': {'type': 'daily'},
                  'end': {'type': 'after_days', 'days': 3},
                },
                'notifications': [
                  {
                    'time': '09:15',
                    'message': 'Morning',
                    'questions': [
                      {'text': 'One?'},
                    ],
                  },
                ],
              },
            ],
          },
        }),
      );
      final saved = original.copyWith(
        status: WeaveStatus.active,
        startDate: DateTime(2026, 1, 5),
      );

      final restored = WeaveCodec.weaveFromJson(saved.toJson());

      expect(restored, saved);
      expect(restored.id, saved.id);
      expect(restored.status, WeaveStatus.active);
      expect(restored.startDate, DateTime(2026, 1, 5));
      expect(restored.threads.single.schedule.end.days, 3);
    });

    test('rejects unsupported format, version, or missing weave', () {
      expect(
        () => WeaveCodec.parseImport(
          '{"format":"other","version":1,"weave":{"title":"t","threads":[]}}',
        ),
        throwsFormatException,
      );
      expect(
        () => WeaveCodec.parseImport(
          '{"format":"lesson-loom","version":2,"weave":{"title":"t","threads":[]}}',
        ),
        throwsFormatException,
      );
      expect(
        () => WeaveCodec.parseImport('{"format":"lesson-loom","version":1}'),
        throwsFormatException,
      );
    });

    test('accepts a document wrapped in a markdown code fence', () {
      final raw = jsonEncode({
        'format': 'lesson-loom',
        'version': 1,
        'weave': {
          'title': 'Fenced',
          'threads': [
            {
              'title': 'A thread',
              'instruction': 'Do the thing.',
              'schedule': {'startOffsetDays': 0},
              'notifications': [],
            },
          ],
        },
      });
      final weave = WeaveCodec.parseImport('```json\n$raw\n```');
      expect(weave.title, 'Fenced');
      expect(weave.threads.single.title, 'A thread');

      // A fence-like prefix that is not a wrapping fence must not be
      // stripped: the document still fails to decode.
      expect(
        () => WeaveCodec.parseImport('``json\n$raw\n```'),
        throwsFormatException,
      );
    });

    test('rejects invalid recurrence, end, and time values', () {
      expect(
        () => WeaveCodec.parseImport(
          jsonEncode({
            'format': 'lesson-loom',
            'version': 1,
            'weave': {
              'title': 't',
              'threads': [
                {
                  'title': 'Th',
                  'instruction': 'I',
                  'schedule': {
                    'startOffsetDays': 0,
                    'recurrence': {'type': 'weekly'},
                  },
                  'notifications': [],
                },
              ],
            },
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => WeaveCodec.parseImport(
          jsonEncode({
            'format': 'lesson-loom',
            'version': 1,
            'weave': {
              'title': 't',
              'threads': [
                {
                  'title': 'Th',
                  'instruction': 'I',
                  'schedule': {
                    'startOffsetDays': 0,
                    'recurrence': {'type': 'daily'},
                    'end': {'type': 'after_days', 'days': 0},
                  },
                  'notifications': [],
                },
              ],
            },
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => WeaveCodec.parseImport(
          jsonEncode({
            'format': 'lesson-loom',
            'version': 1,
            'weave': {
              'title': 't',
              'threads': [
                {
                  'title': 'Th',
                  'instruction': 'I',
                  'schedule': {'startOffsetDays': 0},
                  'notifications': [
                    {'time': '25:00', 'message': 'm', 'questions': []},
                  ],
                },
              ],
            },
          }),
        ),
        throwsFormatException,
      );
    });
  });

  group('Schedule.occursOn', () {
    final start = DateTime(2026, 1, 1);

    test(
      'daily recurrence with no end starts at the offset and never stops',
      () {
        final schedule = const Schedule(
          startOffsetDays: 1,
          recurrence: Recurrence.daily,
          end: EndPolicy.never,
        );
        expect(schedule.occursOn(start, DateTime(2026, 1, 1)), isFalse);
        expect(schedule.occursOn(start, DateTime(2026, 1, 2)), isTrue);
        expect(schedule.occursOn(start, DateTime(2026, 2, 20)), isTrue);
      },
    );

    test('daily recurrence ends after the configured number of days', () {
      final schedule = const Schedule(
        startOffsetDays: 1,
        recurrence: Recurrence.daily,
        end: EndPolicy(type: 'after_days', days: 7),
      );
      expect(schedule.occursOn(start, DateTime(2026, 1, 8)), isTrue);
      expect(schedule.occursOn(start, DateTime(2026, 1, 9)), isFalse);
    });

    test('once recurrence occurs only on the first day', () {
      final schedule = const Schedule(
        startOffsetDays: 1,
        recurrence: Recurrence.once,
        end: EndPolicy.never,
      );
      expect(schedule.occursOn(start, DateTime(2026, 1, 2)), isTrue);
      expect(schedule.occursOn(start, DateTime(2026, 1, 3)), isFalse);
      expect(schedule.occursOn(start, DateTime(2026, 1, 1)), isFalse);
    });
  });
}
