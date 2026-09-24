import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/weave.dart';
import 'notification/notification_scheduler.dart';
import 'notification/notification_service.dart';

/// Persistent store for weaves, historical occurrence snapshots, and user
/// responses.
///
/// Backed by [SharedPreferences]. All weaves, occurrences, and responses are
/// loaded when the store is created and saved on every mutation, so data
/// survives an in-process application restart.
class WeaveStore {
  /// Creates a store over an explicit [prefs] instance, loading all
  /// previously persisted weaves, occurrences, and responses.
  ///
  /// Public so tests can inject a mocked [SharedPreferences]; applications
  /// should prefer [create].
  WeaveStore.fromPreferences(
    SharedPreferences prefs, {
    NotificationScheduler? notificationScheduler,
  }) : _prefs = prefs,
       _weaves = _loadWeaves(prefs),
       _responses = _loadResponseMap(prefs),
       _occurrences = _loadOccurrences(prefs),
       _scheduler = notificationScheduler;

  static const String _weavesKey = 'lesson_loom.weaves';
  static const String _responsesKey = 'lesson_loom.responses';
  static const String _occurrencesKey = 'lesson_loom.occurrences';

  final SharedPreferences _prefs;
  final List<Weave> _weaves;
  final Map<String, String> _responses;
  final Map<String, ThreadOccurrence> _occurrences;
  final NotificationScheduler? _scheduler;

  /// Creates a store from the platform's shared preferences, loading all
  /// previously persisted weaves, occurrences, and responses.
  static Future<WeaveStore> create({
    NotificationScheduler? notificationScheduler,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    return WeaveStore.fromPreferences(
      prefs,
      notificationScheduler: notificationScheduler,
    );
  }

  /// The scheduler that keeps the platform alarms in sync with the weaves,
  /// or `null` when notifications are disabled (host tests, plugin
  /// failure).
  NotificationScheduler? get notificationScheduler => _scheduler;

  /// The notification service behind the scheduler, or `null` when
  /// notifications are disabled. The UI uses this for permission prompts.
  NotificationService? get notificationService => _scheduler?.service;

  /// (Re)schedules the notifications for [id], or cancels them when the
  /// weave no longer wants any. Never throws: a notification failure must
  /// not break a weave mutation.
  Future<void> _resyncWeaveNotifications(String id) async {
    final scheduler = _scheduler;
    final weave = weaveById(id);
    if (scheduler == null || weave == null) return;
    try {
      await scheduler.resyncWeave(weave);
    } catch (_) {
      // The alarms stay out of sync until the next resync (app resume or
      // start); the weave itself is never affected.
    }
  }

  /// Cancels all pending notifications for [id].
  Future<void> _cancelWeaveNotifications(String id) async {
    final scheduler = _scheduler;
    if (scheduler == null) return;
    try {
      await scheduler.cancelWeave(id);
    } catch (_) {
      // See [_resyncWeaveNotifications].
    }
  }

  // ---------------------------------------------------------------------
  // Weaves
  // ---------------------------------------------------------------------

  /// All weaves in import order.
  List<Weave> listWeaves() => List.unmodifiable(_weaves);

  /// The weave with [id], or `null` when it does not exist.
  Weave? weaveById(String id) {
    for (final weave in _weaves) {
      if (weave.id == id) return weave;
    }
    return null;
  }

  /// Parses [importJson] (the `lesson-loom` import format) and stores the
  /// resulting weave as a draft.
  ///
  /// When the document carries an id that is already taken, the imported
  /// weave is stored under a generated id instead.
  Weave importWeaveDraft(String importJson) {
    var weave = parseWeaveImport(importJson)
        .copyWith(status: WeaveStatus.draft, startDate: null);
    if (weaveById(weave.id) != null) {
      weave = weave.copyWith(id: generateId('weave'));
    }
    _weaves.add(weave);
    _persistWeaves();
    return weave;
  }

  /// Inserts or replaces the weave with [weave.id] and persists the change.
  Weave saveWeave(Weave weave) {
    final index = _weaves.indexWhere((value) => value.id == weave.id);
    if (index >= 0) {
      _weaves[index] = weave;
    } else {
      _weaves.add(weave);
    }
    _persistWeaves();
    unawaited(_resyncWeaveNotifications(weave.id));
    return weave;
  }

  /// Marks the weave active and records [startDate] (date-only).
  ///
  /// When [startDate] falls before today, the historical occurrences for
  /// the days in between are snapshotted immediately, so History records
  /// the authored content the weave was started with.
  Weave startWeave(String id, DateTime startDate) {
    // _applyToWeave already reschedules the notifications for the updated
    // weave; resyncing again here would interleave with the first pass and
    // leak alarms the registry no longer tracks.
    final updated = _applyToWeave(
      id,
      (weave) => weave.copyWith(
        status: WeaveStatus.active,
        startDate: dateOnly(startDate),
      ),
    );
    _backfillPastOccurrences(updated);
    return updated;
  }

  /// Marks an active weave paused.
  Weave pauseWeave(String id) =>
      _applyToWeave(id, (weave) => weave.copyWith(status: WeaveStatus.paused));

  /// Marks a paused weave active again.
  Weave resumeWeave(String id) =>
      _applyToWeave(id, (weave) => weave.copyWith(status: WeaveStatus.active));

  /// Marks an active or paused weave finished.
  Weave finishWeave(String id) => _applyToWeave(
    id,
    (weave) => weave.copyWith(status: WeaveStatus.finished),
  );

  /// Moves a weave to the archive.
  Weave archiveWeave(String id) => _applyToWeave(
    id,
    (weave) => weave.copyWith(status: WeaveStatus.archived),
  );

  /// Restores an archived weave back to a draft.
  Weave restoreWeave(String id) =>
      _applyToWeave(id, (weave) => weave.copyWith(status: WeaveStatus.draft));

  /// Deletes the weave together with its occurrence snapshots and any
  /// responses recorded for its questions.
  void deleteWeave(String id) {
    final weave = _requireWeave(id);
    final questionIds = {
      for (final thread in weave.threads)
        for (final notification in thread.notifications)
          for (final question in notification.questions) question.id,
    };
    _responses.removeWhere(
      (key, _) => questionIds.contains(_questionIdFromKey(key)),
    );
    _occurrences.removeWhere((_, row) => row.weaveId == id);
    _weaves.removeWhere((value) => value.id == id);
    _persistWeaves();
    _persistResponses();
    _persistOccurrences();
    unawaited(_cancelWeaveNotifications(id));
  }

  Weave _applyToWeave(String id, Weave Function(Weave) transform) {
    final updated = transform(_requireWeave(id));
    final index = _weaves.indexWhere((value) => value.id == id);
    _weaves[index] = updated;
    _persistWeaves();
    unawaited(_resyncWeaveNotifications(id));
    return updated;
  }

  Weave _requireWeave(String id) {
    final weave = weaveById(id);
    if (weave == null) {
      throw StateError('No weave with id "$id"');
    }
    return weave;
  }

  // ---------------------------------------------------------------------
  // Occurrences
  // ---------------------------------------------------------------------

  /// The threads of [weave] whose schedule includes [date], in authored
  /// order.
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
  /// weave's current content.
  List<ThreadOccurrence> occurrencesOnDate(DateTime date) {
    final value = dateOnly(date);
    final rows = <ThreadOccurrence>[];
    for (final weave in _weaves) {
      if (weave.status != WeaveStatus.active) continue;
      for (final thread in threadsOnDate(weave, value)) {
        rows.add(_snapshot(weave, thread, value));
      }
    }
    return rows;
  }

  /// All occurrence rows strictly before [today], newest day first.
  ///
  /// Each row snapshots the authored content (weave title, thread title,
  /// instruction, question text, and times) the first time it is generated
  /// and is persisted, so later edits to a weave never change history.
  List<ThreadOccurrence> pastOccurrences({DateTime? today}) {
    final lastDay = dateOnly(today ?? DateTime.now())
        .subtract(const Duration(days: 1));
    DateTime? earliest;
    for (final weave in _weaves) {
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
      for (final weave in _weaves) {
        final startDate = weave.startDate;
        if (startDate == null || weave.status == WeaveStatus.draft) continue;
        for (final thread in weave.threads) {
          if (!thread.schedule.occursOn(startDate, date)) continue;
          rows.add(_occurrenceRow(weave, thread, date));
        }
      }
    }
    return rows;
  }

  /// Generates and persists the historical occurrence snapshots for
  /// [weave] for every day from its start date up to yesterday on which one
  /// of its threads occurs. Existing snapshots are left untouched.
  void _backfillPastOccurrences(Weave weave) {
    final startDate = weave.startDate;
    if (startDate == null) return;
    final lastDay = dateOnly(DateTime.now()).subtract(const Duration(days: 1));
    for (
      var date = lastDay;
      !date.isBefore(startDate);
      date = date.subtract(const Duration(days: 1))
    ) {
      for (final thread in weave.threads) {
        if (!thread.schedule.occursOn(startDate, date)) continue;
        _occurrenceRow(weave, thread, date);
      }
    }
  }

  /// Returns the persisted snapshot for (weave, thread, date), generating
  /// and persisting it from the current authored content on first use.
  ThreadOccurrence _occurrenceRow(Weave weave, Thread thread, DateTime date) {
    final key = '${dateKey(date)}|${weave.id}|${thread.id}';
    final existing = _occurrences[key];
    if (existing != null) return existing;
    final row = _snapshot(weave, thread, date);
    _occurrences[key] = row;
    _persistOccurrences();
    return row;
  }

  /// Builds a snapshot of the authored content of [thread] on [date].
  ThreadOccurrence _snapshot(Weave weave, Thread thread, DateTime date) {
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

  // ---------------------------------------------------------------------
  // Responses
  // ---------------------------------------------------------------------

  /// The stored response for the question [questionId] on [date], if any.
  String? getResponse(DateTime date, String questionId) =>
      _responses[_responseKey(date, questionId)];

  /// Stores (or replaces) the response for the question [questionId] on
  /// [date].
  void setResponse(DateTime date, String questionId, String text) {
    _responses[_responseKey(date, questionId)] = text;
    _persistResponses();
  }

  /// Deletes the stored response for the question [questionId] on [date].
  void clearResponse(DateTime date, String questionId) {
    _responses.remove(_responseKey(date, questionId));
    _persistResponses();
  }

  String _responseKey(DateTime date, String questionId) =>
      '${dateKey(date)}|$questionId';

  static String _questionIdFromKey(String key) => key.split('|').last;

  // ---------------------------------------------------------------------
  // Persistence
  // ---------------------------------------------------------------------

  static List<Weave> _loadWeaves(SharedPreferences prefs) {
    final decoded = prefs.getString(_weavesKey);
    if (decoded == null) return [];
    final list = jsonDecode(decoded);
    if (list is! List) return [];
    return [
      for (final item in list)
        if (item is Map<String, Object?>) Weave.fromJson(item),
    ];
  }

  static Map<String, ThreadOccurrence> _loadOccurrences(
    SharedPreferences prefs,
  ) {
    final decoded = prefs.getString(_occurrencesKey);
    if (decoded == null) return {};
    final map = jsonDecode(decoded);
    if (map is! Map<String, Object?>) return {};
    return {
      for (final entry in map.entries)
        if (entry.value is Map<String, Object?>)
          entry.key: ThreadOccurrence.fromJson(
            entry.value as Map<String, Object?>,
          ),
    };
  }

  static Map<String, String> _loadResponseMap(SharedPreferences prefs) {
    final decoded = prefs.getString(_responsesKey);
    if (decoded == null) return {};
    final map = jsonDecode(decoded);
    if (map is! Map<String, Object?>) return {};
    return {
      for (final entry in map.entries)
        if (entry.value is String) entry.key: entry.value as String,
    };
  }

  void _persistWeaves() {
    _prefs.setString(
      _weavesKey,
      jsonEncode([for (final weave in _weaves) weave.toJson()]),
    );
  }

  void _persistResponses() {
    _prefs.setString(_responsesKey, jsonEncode(_responses));
  }

  void _persistOccurrences() {
    _prefs.setString(
      _occurrencesKey,
      jsonEncode({
        for (final entry in _occurrences.entries)
          entry.key: entry.value.toJson(),
      }),
    );
  }
}
