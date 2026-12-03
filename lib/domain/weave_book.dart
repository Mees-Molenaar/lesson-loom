import '../models/date_util.dart';
import '../models/weave.dart';
import '../models/weave_codec.dart';

/// The complete, immutable state of Lesson Loom: the authored weaves, the
/// persisted historical occurrence snapshots, and the recorded responses.
///
/// Every mutation is a pure function `WeaveBook -> WeaveBook`; nothing in
/// this class talks to storage, notifications, or the UI.
final class WeaveBook {
  const WeaveBook({
    this.weaves = const [],
    this.occurrences = const {},
    this.responses = const {},
  });

  /// All weaves in import order.
  final List<Weave> weaves;

  /// Historical occurrence snapshots, keyed by
  /// `dateKey|weaveId|threadId`.
  final Map<String, ThreadOccurrence> occurrences;

  /// Recorded responses, keyed by `dateKey|questionId`.
  final Map<String, String> responses;

  /// The weave with [id], or `null` when it does not exist.
  Weave? weaveById(String id) {
    for (final weave in weaves) {
      if (weave.id == id) return weave;
    }
    return null;
  }

  /// The stored response for [questionId] on [date], if any.
  String? responseFor(DateTime date, String questionId) =>
      responses['${dateKey(date)}|$questionId'];

  WeaveBook copyWith({
    List<Weave>? weaves,
    Map<String, ThreadOccurrence>? occurrences,
    Map<String, String>? responses,
  }) {
    return WeaveBook(
      weaves: weaves ?? this.weaves,
      occurrences: occurrences ?? this.occurrences,
      responses: responses ?? this.responses,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WeaveBook &&
      _listsEqual(other.weaves, weaves) &&
      _mapsEqual(other.occurrences, occurrences) &&
      _mapsEqual(other.responses, responses);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(weaves),
    Object.hashAllUnordered(occurrences.entries),
    Object.hashAllUnordered(responses.entries),
  );

  @override
  String toString() => 'WeaveBook(${weaves.length} weaves)';
}

bool _listsEqual<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}

bool _mapsEqual<K, V>(Map<K, V> a, Map<K, V> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}

// ---------------------------------------------------------------------------
// Key format
// ---------------------------------------------------------------------------

String occurrenceKey(String dateKey, String weaveId, String threadId) =>
    '$dateKey|$weaveId|$threadId';

String responseKey(String dateKey, String questionId) => '$dateKey|$questionId';

// ---------------------------------------------------------------------------
// Mutations (pure)
// ---------------------------------------------------------------------------

/// Adds [weave] to the book, generating a new id when its id is taken.
WeaveBook addWeave(WeaveBook book, Weave weave) {
  final id = book.weaveById(weave.id) != null ? generateId('weave') : weave.id;
  final updated = weave.id == id ? weave : weave.copyWith(id: id);
  return book.copyWith(weaves: [...book.weaves, updated]);
}

/// Inserts or replaces the weave with [weave.id].
WeaveBook saveWeave(WeaveBook book, Weave weave) {
  final index = book.weaves.indexWhere((value) => value.id == weave.id);
  final weaves = [...book.weaves, if (index < 0) weave];
  if (index >= 0) weaves[index] = weave;
  return book.copyWith(weaves: weaves);
}

/// Removes the weave with [id] together with its occurrence snapshots and
/// any responses recorded for its questions.
WeaveBook deleteWeave(WeaveBook book, String id) {
  final weave = _requireWeave(book, id);
  final questionIds = {
    for (final thread in weave.threads)
      for (final notification in thread.notifications)
        for (final question in notification.questions) question.id,
  };
  return book.copyWith(
    weaves: book.weaves.where((value) => value.id != id).toList(),
    occurrences: {
      for (final entry in book.occurrences.entries)
        if (entry.value.weaveId != id) entry.key: entry.value,
    },
    responses: {
      for (final entry in book.responses.entries)
        if (!questionIds.contains(entry.key.split('|').last))
          entry.key: entry.value,
    },
  );
}

Weave _requireWeave(WeaveBook book, String id) {
  final weave = book.weaveById(id);
  if (weave == null) {
    throw StateError('No weave with id "$id"');
  }
  return weave;
}

/// The lifecycle policy: which statuses a weave may move to next.
///
/// The UI only offers these transitions, and the policy is the single place
/// they are defined.
const Map<WeaveStatus, Set<WeaveStatus>> allowedTransitions = {
  WeaveStatus.draft: {WeaveStatus.active, WeaveStatus.archived},
  WeaveStatus.active: {
    WeaveStatus.paused,
    WeaveStatus.finished,
    WeaveStatus.archived,
  },
  WeaveStatus.paused: {
    WeaveStatus.active,
    WeaveStatus.finished,
    WeaveStatus.archived,
  },
  WeaveStatus.finished: {WeaveStatus.archived, WeaveStatus.draft},
  WeaveStatus.archived: {WeaveStatus.draft},
};

/// Moves the weave with [id] to [status] according to the policy.
WeaveBook setStatus(WeaveBook book, String id, WeaveStatus status) {
  final weave = _requireWeave(book, id);
  if (!allowedTransitions[weave.status]!.contains(status)) {
    throw StateError(
      'Illegal transition ${weave.status.name} -> ${status.name}',
    );
  }
  return book.copyWith(
    weaves: [
      for (final value in book.weaves)
        if (value.id == id) value.copyWith(status: status) else value,
    ],
  );
}

/// Marks the weave active with [startDate] (date-only) and backfills the
/// historical occurrence snapshots for the days in between.
///
/// When [startDate] falls before [today], the snapshots are created
/// immediately, so History records the authored content the weave was
/// started with.
WeaveBook startWeave(
  WeaveBook book,
  String id,
  DateTime startDate, {
  DateTime? today,
}) {
  final started = setStatus(book, id, WeaveStatus.active);
  final result = started.copyWith(
    weaves: [
      for (final value in started.weaves)
        if (value.id == id)
          value.copyWith(startDate: dateOnly(startDate))
        else
          value,
    ],
  );
  final weave = _requireWeave(result, id);
  return backfillPastOccurrences(result, weave, today: today);
}

/// Stores (or replaces) the response for [questionId] on [date].
WeaveBook setResponse(
  WeaveBook book,
  DateTime date,
  String questionId,
  String text,
) {
  final key = responseKey(dateKey(date), questionId);
  return book.copyWith(responses: {...book.responses, key: text});
}

/// Deletes the response for [questionId] on [date].
WeaveBook clearResponse(WeaveBook book, DateTime date, String questionId) {
  final key = responseKey(dateKey(date), questionId);
  final responses = Map<String, String>.from(book.responses)..remove(key);
  return book.copyWith(responses: responses);
}

// ---------------------------------------------------------------------------
// Occurrence computation (pure)
// ---------------------------------------------------------------------------

/// The threads of [weave] whose schedule includes [date], in authored order.
List<Thread> threadsOnDate(Weave weave, DateTime date) {
  final startDate = weave.startDate;
  if (startDate == null) return const [];
  return weave.threads
      .where((thread) => thread.schedule.occursOn(startDate, date))
      .toList();
}

/// Live occurrence rows for [date] across all active weaves.
///
/// Rows are ordered by weave, then thread, then time of day (questions
/// inside a row keep that time ordering). Today's rows always reflect the
/// book's current content.
List<ThreadOccurrence> occurrencesOnDate(WeaveBook book, DateTime date) {
  final value = dateOnly(date);
  final rows = <ThreadOccurrence>[];
  for (final weave in book.weaves) {
    if (weave.status != WeaveStatus.active) continue;
    for (final thread in threadsOnDate(weave, value)) {
      rows.add(snapshot(weave, thread, value));
    }
  }
  return rows;
}

/// All occurrence rows strictly before [today], newest day first.
List<ThreadOccurrence> pastOccurrences(WeaveBook book, {DateTime? today}) {
  final lastDay = dateOnly(today ?? DateTime.now())
      .subtract(const Duration(days: 1));
  DateTime? earliest;
  for (final weave in book.weaves) {
    final startDate = weave.startDate;
    if (startDate == null) continue;
    for (final thread in weave.threads) {
      final first = startDate.add(
        Duration(days: thread.schedule.startOffsetDays),
      );
      if (earliest == null || first.isBefore(earliest)) earliest = first;
    }
  }
  if (earliest == null) return const [];

  final rows = <ThreadOccurrence>[];
  for (
    var date = lastDay;
    !date.isBefore(earliest);
    date = date.subtract(const Duration(days: 1))
  ) {
    for (final weave in book.weaves) {
      final startDate = weave.startDate;
      if (startDate == null || weave.status == WeaveStatus.draft) continue;
      for (final thread in weave.threads) {
        if (!thread.schedule.occursOn(startDate, date)) continue;
        rows.add(_occurrenceRow(book, weave, thread, date));
      }
    }
  }
  return rows;
}

/// Generates the historical occurrence snapshots for [weave] for every day
/// from its start date up to [today] (exclusive) on which one of its
/// threads occurs. Existing snapshots are left untouched.
WeaveBook backfillPastOccurrences(
  WeaveBook book,
  Weave weave, {
  DateTime? today,
}) {
  final startDate = weave.startDate;
  if (startDate == null) return book;
  final lastDay = dateOnly(today ?? DateTime.now())
      .subtract(const Duration(days: 1));
  var occurrences = book.occurrences;
  for (
    var date = lastDay;
    !date.isBefore(startDate);
    date = date.subtract(const Duration(days: 1))
  ) {
    for (final thread in weave.threads) {
      if (!thread.schedule.occursOn(startDate, date)) continue;
      final updated = _occurrenceRowWith(occurrences, weave, thread, date);
      if (updated == null) continue;
      occurrences = updated;
    }
  }
  return book.copyWith(occurrences: occurrences);
}

/// Returns the persisted snapshot for (weave, thread, date) from the book,
/// or `null` when it is already present.
Map<String, ThreadOccurrence>? _occurrenceRowWith(
  Map<String, ThreadOccurrence> occurrences,
  Weave weave,
  Thread thread,
  DateTime date,
) {
  final key = occurrenceKey(dateKey(date), weave.id, thread.id);
  if (occurrences.containsKey(key)) return null;
  return {...occurrences, key: snapshot(weave, thread, date)};
}

/// Returns the snapshot for (weave, thread, date) from the book, generating
/// it from the current authored content on first use.
ThreadOccurrence _occurrenceRow(
  WeaveBook book,
  Weave weave,
  Thread thread,
  DateTime date,
) {
  final key = occurrenceKey(dateKey(date), weave.id, thread.id);
  final existing = book.occurrences[key];
  if (existing != null) return existing;
  return snapshot(weave, thread, date);
}

/// Builds a snapshot of the authored content of [thread] on [date].
ThreadOccurrence snapshot(Weave weave, Thread thread, DateTime date) {
  final ordered = [
    for (var index = 0; index < thread.notifications.length; index++)
      (index, thread.notifications[index]),
  ];
  ordered.sort((a, b) {
    final byTime = a.$2.timeOfDayMinutes.compareTo(b.$2.timeOfDayMinutes);
    return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
  });
  final questions = <QuestionOccurrence>[];
  for (final (_, notification) in ordered) {
    for (final question in notification.questions) {
      questions.add(
        QuestionOccurrence(
          id: question.id,
          text: question.text,
          time: notification.timeString,
        ),
      );
    }
  }
  return ThreadOccurrence(
    date: dateKey(date),
    weaveId: weave.id,
    weaveTitle: weave.title,
    threadId: thread.id,
    threadTitle: thread.title,
    instruction: thread.instruction,
    questions: questions,
  );
}

// ---------------------------------------------------------------------------
// Import (pure)
// ---------------------------------------------------------------------------

/// Parses [importJson] (the `lesson-loom` import format) and adds the
/// resulting weave to the book as a draft.
WeaveBook importDraft(WeaveBook book, String importJson) {
  final weave = WeaveCodec.parseImport(importJson)
      .copyWith(status: WeaveStatus.draft, startDate: null);
  return addWeave(book, weave);
}
