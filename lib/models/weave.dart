import 'dart:convert';
import 'dart:math';

/// Sentinel used by [copyWith] implementations to distinguish "not provided"
/// from an explicit `null` for nullable fields.
const Object _unset = Object();

/// Strips the time component from [value], keeping only its calendar date.
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Formats [date] as an ISO date key (`yyyy-MM-dd`).
String dateKey(DateTime date) {
  final value = dateOnly(date);
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '${value.year}-$month-$day';
}

/// Parses a date key produced by [dateKey].
DateTime dateFromKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) {
    throw FormatException("Invalid date key '$key'");
  }
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) {
    throw FormatException("Invalid date key '$key'");
  }
  return DateTime(year, month, day);
}

/// Generates a unique, stable identifier prefixed with [prefix].
///
/// Ids are generated once (for example at import time) and then persisted, so
/// they remain stable for the lifetime of the stored entity.
String generateId(String prefix) {
  const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var index = 0; index < 12; index++) {
    buffer.write(alphabet[random.nextInt(alphabet.length)]);
  }
  return '$prefix-$buffer';
}

/// Lifecycle state of a [Weave].
enum WeaveStatus {
  draft,
  active,
  paused,
  finished,
  archived;

  /// Parses a persisted or imported status name, defaulting to [draft].
  static WeaveStatus parse(Object? value) {
    if (value == null) return draft;
    if (value is WeaveStatus) return value;
    if (value is String) {
      for (final status in values) {
        if (status.name == value) return status;
      }
    }
    throw FormatException("Unknown weave status '$value'");
  }
}

/// Recurrence of a thread's practice: `daily` or `once`.
class Recurrence {
  const Recurrence({required this.type});

  static const Recurrence daily = Recurrence(type: 'daily');
  static const Recurrence once = Recurrence(type: 'once');

  /// One of `daily` or `once`.
  final String type;

  factory Recurrence.fromJson(Map<String, Object?> json) {
    final type = json['type'] as String? ?? 'daily';
    switch (type) {
      case 'daily':
        return daily;
      case 'once':
        return once;
      default:
        throw FormatException("Unknown recurrence type '$type'");
    }
  }

  Map<String, Object?> toJson() => {'type': type};

  @override
  bool operator ==(Object other) => other is Recurrence && other.type == type;

  @override
  int get hashCode => type.hashCode;

  @override
  String toString() => 'Recurrence($type)';
}

/// When a recurring thread stops: `never`, or `after_days` with a day count.
class EndPolicy {
  const EndPolicy({required this.type, this.days});

  static const EndPolicy never = EndPolicy(type: 'never');

  /// One of `never` or `after_days`.
  final String type;

  /// Number of days the practice runs; only set when [type] is `after_days`.
  final int? days;

  factory EndPolicy.afterDays(int days) =>
      EndPolicy(type: 'after_days', days: days);

  factory EndPolicy.fromJson(Map<String, Object?> json) {
    final type = json['type'] as String? ?? 'never';
    switch (type) {
      case 'never':
        return never;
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

  Map<String, Object?> toJson() => {
    'type': type,
    if (days != null) 'days': days,
  };

  @override
  bool operator ==(Object other) =>
      other is EndPolicy && other.type == type && other.days == days;

  @override
  int get hashCode => Object.hash(type, days);

  @override
  String toString() => 'EndPolicy($type${days != null ? ', $days days' : ''})';
}

/// When and how often a thread's practice occurs once its weave is started.
class Schedule {
  const Schedule({
    required this.startOffsetDays,
    this.recurrence = Recurrence.daily,
    this.end = EndPolicy.never,
  });

  /// Days after the weave's start date on which the first occurrence falls.
  final int startOffsetDays;

  final Recurrence recurrence;

  final EndPolicy end;

  /// The date on which the first occurrence falls for a weave started on
  /// [startDate].
  DateTime firstOccurrence(DateTime startDate) =>
      dateOnly(startDate).add(Duration(days: startOffsetDays));

  /// Whether a thread with this schedule occurs on [date] when its weave was
  /// started on [startDate].
  ///
  /// The first occurrence falls on `startDate + startOffsetDays`. Daily
  /// threads occur on every day from then on, bounded by [end] when it is
  /// `after_days`. `once` threads occur only on that single first day.
  bool occursOn(DateTime startDate, DateTime date) {
    final first = firstOccurrence(startDate);
    final value = dateOnly(date);
    if (value.isBefore(first)) return false;
    if (recurrence.type == 'once') return value == first;
    final days = end.days;
    if (end.type == 'after_days' && days != null) {
      final last = first.add(Duration(days: days - 1));
      if (value.isAfter(last)) return false;
    }
    return true;
  }

  factory Schedule.fromJson(Map<String, Object?> json) {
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
          ? Recurrence.fromJson(recurrence)
          : Recurrence.daily,
      end: end is Map<String, Object?>
          ? EndPolicy.fromJson(end)
          : EndPolicy.never,
    );
  }

  Map<String, Object?> toJson() => {
    'startOffsetDays': startOffsetDays,
    'recurrence': recurrence.toJson(),
    'end': end.toJson(),
  };

  Schedule copyWith({
    int? startOffsetDays,
    Recurrence? recurrence,
    Object? end = _unset,
  }) {
    return Schedule(
      startOffsetDays: startOffsetDays ?? this.startOffsetDays,
      recurrence: recurrence ?? this.recurrence,
      end: end == _unset ? this.end : end as EndPolicy,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Schedule &&
      other.startOffsetDays == startOffsetDays &&
      other.recurrence == recurrence &&
      other.end == end;

  @override
  int get hashCode => Object.hash(startOffsetDays, recurrence, end);

  @override
  String toString() => 'Schedule($startOffsetDays, $recurrence, $end)';
}

/// A reflective question asked at a notification time.
class Question {
  const Question({required this.id, required this.text});

  final String id;
  final String text;

  factory Question.fromJson(Map<String, Object?> json) {
    final text = json['text'];
    if (text is! String || text.trim().isEmpty) {
      throw const FormatException("Question 'text' must be a non-empty string");
    }
    return Question(
      id: _nonEmptyString(json['id']) ?? generateId('question'),
      text: text,
    );
  }

  Map<String, Object?> toJson() => {'id': id, 'text': text};

  Question copyWith({String? id, String? text}) {
    return Question(id: id ?? this.id, text: text ?? this.text);
  }

  @override
  bool operator ==(Object other) =>
      other is Question && other.id == id && other.text == text;

  @override
  int get hashCode => Object.hash(id, text);

  @override
  String toString() => 'Question($id, $text)';
}

/// A timed prompt (with optional questions) attached to a [Thread].
class WeaveNotification {
  const WeaveNotification({
    required this.id,
    required this.hour,
    required this.minute,
    required this.message,
    this.questions = const [],
  });

  final String id;

  /// Hour of day (0-23) at which the notification is scheduled.
  final int hour;

  /// Minute of hour (0-59) at which the notification is scheduled.
  final int minute;

  final String message;

  /// Questions in authored order.
  final List<Question> questions;

  /// The notification time formatted as `HH:mm`.
  String get timeString =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// Minutes since midnight, used for ordering notifications by time of day.
  int get timeOfDayMinutes => hour * 60 + minute;

  factory WeaveNotification.fromJson(Map<String, Object?> json) {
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
                Question.fromJson(_asMap(item, 'notification question')),
            ]
          : const [],
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'time': timeString,
    'message': message,
    'questions': [for (final question in questions) question.toJson()],
  };

  WeaveNotification copyWith({
    String? id,
    int? hour,
    int? minute,
    String? message,
    List<Question>? questions,
  }) {
    return WeaveNotification(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      message: message ?? this.message,
      questions: questions ?? this.questions,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WeaveNotification &&
      other.id == id &&
      other.hour == hour &&
      other.minute == minute &&
      other.message == message &&
      _listsEqual(other.questions, questions);

  @override
  int get hashCode =>
      Object.hash(id, hour, minute, message, Object.hashAll(questions));

  @override
  String toString() => 'WeaveNotification($id, $timeString, $message)';
}

/// A single practice line inside a [Weave].
class Thread {
  const Thread({
    required this.id,
    required this.title,
    required this.instruction,
    required this.schedule,
    this.notifications = const [],
  });

  final String id;
  final String title;
  final String instruction;
  final Schedule schedule;

  /// Notifications in authored order.
  final List<WeaveNotification> notifications;

  factory Thread.fromJson(Map<String, Object?> json) {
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
          ? Schedule.fromJson(schedule)
          : const Schedule(startOffsetDays: 0),
      notifications: notifications is List
          ? [
              for (final item in notifications)
                WeaveNotification.fromJson(_asMap(item, 'notification')),
            ]
          : const [],
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'instruction': instruction,
    'schedule': schedule.toJson(),
    'notifications': [for (final n in notifications) n.toJson()],
  };

  Thread copyWith({
    String? id,
    String? title,
    String? instruction,
    Schedule? schedule,
    List<WeaveNotification>? notifications,
  }) {
    return Thread(
      id: id ?? this.id,
      title: title ?? this.title,
      instruction: instruction ?? this.instruction,
      schedule: schedule ?? this.schedule,
      notifications: notifications ?? this.notifications,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Thread &&
      other.id == id &&
      other.title == title &&
      other.instruction == instruction &&
      other.schedule == schedule &&
      _listsEqual(other.notifications, notifications);

  @override
  int get hashCode => Object.hash(
    id,
    title,
    instruction,
    schedule,
    Object.hashAll(notifications),
  );

  @override
  String toString() => 'Thread($id, $title)';
}

/// A collection of [Thread]s that the user practices together.
class Weave {
  const Weave({
    required this.id,
    required this.title,
    this.description,
    this.status = WeaveStatus.draft,
    this.startDate,
    this.threads = const [],
  });

  final String id;
  final String title;
  final String? description;
  final WeaveStatus status;

  /// The date the weave was started; `null` while it is still a draft.
  final DateTime? startDate;

  /// Threads in authored order.
  final List<Thread> threads;

  /// Whether the weave has been started at least once.
  bool get isStarted => startDate != null;

  factory Weave.fromJson(Map<String, Object?> json) {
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
                Thread.fromJson(_asMap(item, 'thread')),
            ]
          : const [],
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'status': status.name,
    if (startDate != null) 'startDate': dateKey(startDate!),
    'threads': [for (final thread in threads) thread.toJson()],
  };

  Weave copyWith({
    String? id,
    String? title,
    Object? description = _unset,
    WeaveStatus? status,
    Object? startDate = _unset,
    List<Thread>? threads,
  }) {
    return Weave(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description == _unset
          ? this.description
          : description as String?,
      status: status ?? this.status,
      startDate: startDate == _unset ? this.startDate : startDate as DateTime?,
      threads: threads ?? this.threads,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Weave &&
      other.id == id &&
      other.title == title &&
      other.description == description &&
      other.status == status &&
      other.startDate == startDate &&
      _listsEqual(other.threads, threads);

  @override
  int get hashCode => Object.hash(
    id,
    title,
    description,
    status,
    startDate,
    Object.hashAll(threads),
  );

  @override
  String toString() => 'Weave($id, $title, $status)';
}

/// Snapshot of one question as it was authored when an occurrence was
/// generated. Historical rows keep these values even if the weave is edited
/// later.
class QuestionOccurrence {
  const QuestionOccurrence({
    required this.id,
    required this.text,
    required this.time,
  });

  final String id;

  /// Authored question text at generation time.
  final String text;

  /// Authored notification time (`HH:mm`) at generation time.
  final String time;

  Map<String, Object?> toJson() => {'id': id, 'text': text, 'time': time};

  factory QuestionOccurrence.fromJson(Map<String, Object?> json) {
    return QuestionOccurrence(
      id: json['id'] as String? ?? '',
      text: json['text'] as String? ?? '',
      time: json['time'] as String? ?? '',
    );
  }
}

/// Snapshot of one thread's occurrence on a single day, captured from the
/// authored weave content at generation time.
class ThreadOccurrence {
  const ThreadOccurrence({
    required this.date,
    required this.weaveId,
    required this.weaveTitle,
    required this.threadId,
    required this.threadTitle,
    required this.instruction,
    this.questions = const [],
  });

  /// The occurrence day as an ISO date key (`yyyy-MM-dd`).
  final String date;

  final String weaveId;

  /// Authored weave title at generation time.
  final String weaveTitle;

  final String threadId;

  /// Authored thread title at generation time.
  final String threadTitle;

  /// Authored thread instruction at generation time.
  final String instruction;

  /// Authored questions ordered by time of day, then authored order.
  final List<QuestionOccurrence> questions;

  /// The occurrence day as a date-only [DateTime].
  DateTime get dateTime => dateFromKey(date);

  Map<String, Object?> toJson() => {
    'date': date,
    'weaveId': weaveId,
    'weaveTitle': weaveTitle,
    'threadId': threadId,
    'threadTitle': threadTitle,
    'instruction': instruction,
    'questions': [for (final question in questions) question.toJson()],
  };

  factory ThreadOccurrence.fromJson(Map<String, Object?> json) {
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
                QuestionOccurrence.fromJson(
                  _asMap(item, 'occurrence question'),
                ),
            ]
          : const [],
    );
  }
}

/// Parses a Lesson Loom import document:
/// `{"format":"lesson-loom","version":1,"weave":{...}}`.
///
/// Missing entity ids are replaced with generated ones; missing optional
/// fields fall back to their defaults (draft status, no start date, daily
/// recurrence with no end, `08:00` notification time).
Weave parseWeaveImport(String source) {
  Object? decoded;
  try {
    decoded = jsonDecode(_unwrapCodeFence(source));
  } on FormatException catch (error) {
    throw FormatException('Import JSON could not be decoded: ${error.message}');
  }
  final envelope = _asMap(decoded, 'import document');
  if (envelope['format'] != 'lesson-loom') {
    throw FormatException("Unsupported import format '${envelope['format']}'");
  }
  if (envelope['version'] != 1) {
    throw FormatException(
      "Unsupported import version '${envelope['version']}'",
    );
  }
  return Weave.fromJson(_asMap(envelope['weave'], 'weave'));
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

bool _listsEqual<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}
