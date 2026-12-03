import 'date_util.dart';

/// Sentinel used by [copyWith] implementations to distinguish "not provided"
/// from an explicit `null` for nullable fields.
const Object _unset = Object();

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

  @override
  bool operator ==(Object other) =>
      other is QuestionOccurrence &&
      other.id == id &&
      other.text == text &&
      other.time == time;

  @override
  int get hashCode => Object.hash(id, text, time);

  @override
  String toString() => 'QuestionOccurrence($id, $text, $time)';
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

  @override
  bool operator ==(Object other) =>
      other is ThreadOccurrence &&
      other.date == date &&
      other.weaveId == weaveId &&
      other.weaveTitle == weaveTitle &&
      other.threadId == threadId &&
      other.threadTitle == threadTitle &&
      other.instruction == instruction &&
      _listsEqual(other.questions, questions);

  @override
  int get hashCode => Object.hash(
    date,
    weaveId,
    weaveTitle,
    threadId,
    threadTitle,
    instruction,
    Object.hashAll(questions),
  );

  @override
  String toString() => 'ThreadOccurrence($date, $weaveId, $threadId)';
}

bool _listsEqual<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}
