import 'dart:convert';

import 'date_util.dart';
import 'weave.dart';

/// The JSON codec for weave entities: plain `Map` <-> [Weave] values.
///
/// Decoding is the only place where entity ids are generated (missing ids)
/// and where defaults are applied (draft status, no start date, daily
/// recurrence with no end, `08:00` notification time).
abstract final class WeaveCodec {
  static Weave weaveFromJson(Map<String, Object?> json) {
    final title = json['title'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException("Weave 'title' must be a non-empty string");
    }
    final description = json['description'];
    final startDate = json['startDate'];
    final threads = json['threads'];
    return Weave(
      id: _nonEmptyString(json['id']) ?? generateId('weave'),
      title: title,
      description: description is String ? description : null,
      status: WeaveStatus.parse(json['status']),
      startDate: startDate is String ? dateFromKey(startDate) : null,
      threads: threads is List
          ? [
              for (final item in threads)
                WeaveCodec.threadFromJson(_asMap(item, 'thread')),
            ]
          : const [],
    );
  }

  static Thread threadFromJson(Map<String, Object?> json) {
    final title = json['title'];
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException("Thread 'title' must be a non-empty string");
    }
    final instruction = json['instruction'];
    final schedule = json['schedule'];
    final notifications = json['notifications'];
    return Thread(
      id: _nonEmptyString(json['id']) ?? generateId('thread'),
      title: title,
      instruction: instruction is String ? instruction : '',
      schedule: schedule is Map<String, Object?>
          ? WeaveCodec.scheduleFromJson(schedule)
          : const Schedule(startOffsetDays: 0),
      notifications: notifications is List
          ? [
              for (final item in notifications)
                WeaveCodec.notificationFromJson(_asMap(item, 'notification')),
            ]
          : const [],
    );
  }

  static Schedule scheduleFromJson(Map<String, Object?> json) {
    final offset = json['startOffsetDays'];
    if (offset is! int || offset < 0) {
      throw FormatException(
        "'startOffsetDays' must be a non-negative integer, got '$offset'",
      );
    }
    final recurrence = json['recurrence'];
    final end = json['end'];
    return Schedule(
      startOffsetDays: offset,
      recurrence: recurrence is Map<String, Object?>
          ? _recurrenceFromJson(recurrence)
          : Recurrence.daily,
      end: end is Map<String, Object?>
          ? _endPolicyFromJson(end)
          : EndPolicy.never,
    );
  }

  static WeaveNotification notificationFromJson(Map<String, Object?> json) {
    final time = json['time'];
    final (hour, minute) = time is String ? _parseTime(time) : (8, 0);
    final message = json['message'];
    final questions = json['questions'];
    return WeaveNotification(
      id: _nonEmptyString(json['id']) ?? generateId('notification'),
      hour: hour,
      minute: minute,
      message: message is String ? message : '',
      questions: questions is List
          ? [
              for (final item in questions)
                WeaveCodec.questionFromJson(
                  _asMap(item, 'notification question'),
                ),
            ]
          : const [],
    );
  }

  static Question questionFromJson(Map<String, Object?> json) {
    final text = json['text'];
    if (text is! String || text.trim().isEmpty) {
      throw const FormatException("Question 'text' must be a non-empty string");
    }
    return Question(
      id: _nonEmptyString(json['id']) ?? generateId('question'),
      text: text,
    );
  }

  static Recurrence _recurrenceFromJson(Map<String, Object?> json) {
    final type = json['type'] as String? ?? 'daily';
    switch (type) {
      case 'daily':
        return Recurrence.daily;
      case 'once':
        return Recurrence.once;
      default:
        throw FormatException("Unknown recurrence type '$type'");
    }
  }

  static EndPolicy _endPolicyFromJson(Map<String, Object?> json) {
    final type = json['type'] as String? ?? 'never';
    switch (type) {
      case 'never':
        return EndPolicy.never;
      case 'after_days':
        final days = json['days'];
        if (days is! int || days < 1) {
          throw FormatException(
            "End policy 'after_days' requires a positive integer 'days'",
          );
        }
        return EndPolicy.afterDays(days);
      default:
        throw FormatException("Unknown end type '$type'");
    }
  }

  static ThreadOccurrence occurrenceFromJson(Map<String, Object?> json) {
    final questions = json['questions'];
    return ThreadOccurrence(
      date: json['date'] as String? ?? '',
      weaveId: json['weaveId'] as String? ?? '',
      weaveTitle: json['weaveTitle'] as String? ?? '',
      threadId: json['threadId'] as String? ?? '',
      threadTitle: json['threadTitle'] as String? ?? '',
      instruction: json['instruction'] as String? ?? '',
      questions: questions is List
          ? [
              for (final item in questions)
                QuestionOccurrence(
                  id:
                      _asMap(item, 'occurrence question')['id'] as String? ??
                      '',
                  text:
                      _asMap(item, 'occurrence question')['text'] as String? ??
                      '',
                  time:
                      _asMap(item, 'occurrence question')['time'] as String? ??
                      '',
                ),
            ]
          : const [],
    );
  }

  /// Parses a Lesson Loom import document:
  /// `{"format":"lesson-loom","version":1,"weave":{...}}`.
  ///
  /// Missing entity ids are replaced with generated ones; missing optional
  /// fields fall back to their defaults (draft status, no start date, daily
  /// recurrence with no end, `08:00` notification time).
  static Weave parseImport(String source) {
    Object? decoded;
    try {
      decoded = jsonDecode(_unwrapCodeFence(source));
    } on FormatException catch (error) {
      throw FormatException(
        'Import JSON could not be decoded: ${error.message}',
      );
    }
    final envelope = _asMap(decoded, 'import document');
    if (envelope['format'] != 'lesson-loom') {
      throw FormatException(
        "Unsupported import format '${envelope['format']}'",
      );
    }
    if (envelope['version'] != 1) {
      throw FormatException(
        "Unsupported import version '${envelope['version']}'",
      );
    }
    return weaveFromJson(_asMap(envelope['weave'], 'weave'));
  }
}

/// Strips a single wrapping markdown code fence (for example
/// ```json ... ```) that LLMs often add around JSON, so pasted LLM
/// replies can still be imported. Source without such a fence is
/// returned trimmed but otherwise unchanged.
String _unwrapCodeFence(String source) {
  final trimmed = source.trim();
  if (!trimmed.startsWith('```')) return trimmed;
  final lines = trimmed.split('\n');
  if (lines.length < 3) return trimmed;
  if (!RegExp(r'^```[a-zA-Z0-9_-]*$').hasMatch(lines.first)) return trimmed;
  if (lines.last.trim() != '```') return trimmed;
  return lines.sublist(1, lines.length - 1).join('\n');
}

Map<String, Object?> _asMap(Object? value, String label) {
  if (value is Map<String, Object?>) return value;
  throw FormatException("Expected a $label object, got '$value'");
}

String? _nonEmptyString(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value;
  return null;
}

(int, int) _parseTime(String value) {
  final parts = value.split(':');
  if (parts.length != 2) {
    throw FormatException("Invalid time of day '$value'");
  }
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    throw FormatException("Invalid time of day '$value'");
  }
  return (hour, minute);
}
