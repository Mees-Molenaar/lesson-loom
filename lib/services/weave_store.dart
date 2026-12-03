import 'dart:async';

import '../domain/weave_book.dart';
import '../domain/weave_book.dart' as domain;
import '../models/date_util.dart';
import '../models/weave.dart';
import '../models/weave_codec.dart';
import 'notification/notification_scheduler.dart';
import 'notification/notification_service.dart';
import 'weave_repository.dart';

/// Facade over the [WeaveBook] value, the [WeaveRepository], and the
/// notification scheduler.
///
/// The domain logic lives in the pure functions of `domain/weave_book.dart`;
/// the repository owns storage. This class only applies a pure function,
/// persists the result, and resyncs notifications — and it exists so the UI
/// can migrate to the Bloc one page at a time.
class WeaveStore {
  WeaveStore._(this._repository, {NotificationScheduler? notificationScheduler})
    : _scheduler = notificationScheduler;

  /// Creates a store from the platform's shared preferences, loading all
  /// previously persisted data.
  static Future<WeaveStore> create({
    NotificationScheduler? notificationScheduler,
  }) async {
    final repository = await PrefsWeaveRepository.create();
    final store = WeaveStore._(
      repository,
      notificationScheduler: notificationScheduler,
    );
    store._book = await repository.load();
    return store;
  }

  /// Creates a store over an explicit [repository], loading the persisted
  /// book before the store is returned.
  ///
  /// Public so tests can inject an in-memory repository; applications
  /// should prefer [create].
  static Future<WeaveStore> createFromRepository(
    WeaveRepository repository, {
    NotificationScheduler? notificationScheduler,
  }) async {
    final store = WeaveStore._(
      repository,
      notificationScheduler: notificationScheduler,
    );
    store._book = await repository.load();
    return store;
  }

  final WeaveRepository _repository;
  final NotificationScheduler? _scheduler;
  WeaveBook _book = const WeaveBook();

  /// The scheduler that keeps the platform alarms in sync with the weaves,
  /// or `null` when notifications are disabled (host tests, plugin
  /// failure).
  NotificationScheduler? get notificationScheduler => _scheduler;

  /// The notification service behind the scheduler, or `null` when
  /// notifications are disabled. The UI uses this for permission prompts.
  NotificationService? get notificationService => _scheduler?.service;

  /// The current book value.
  WeaveBook get book => _book;

  // ---------------------------------------------------------------------
  // Reads
  // ---------------------------------------------------------------------

  /// All weaves in import order.
  List<Weave> listWeaves() => List.unmodifiable(_book.weaves);

  /// The weave with [id], or `null` when it does not exist.
  Weave? weaveById(String id) => _book.weaveById(id);

  /// The threads of [weave] whose schedule includes [date], in authored
  /// order.
  List<Thread> threadsOnDate(Weave weave, DateTime date) =>
      domain.threadsOnDate(weave, date);

  /// Live occurrence rows for [date] across all active weaves.
  List<ThreadOccurrence> occurrencesOnDate(DateTime date) =>
      domain.occurrencesOnDate(_book, date);

  /// All occurrence rows strictly before today, newest day first.
  List<ThreadOccurrence> pastOccurrences({DateTime? today}) =>
      domain.pastOccurrences(_book, today: today);

  /// The stored response for the question [questionId] on [date], if any.
  String? getResponse(DateTime date, String questionId) =>
      _book.responseFor(date, questionId);

  // ---------------------------------------------------------------------
  // Mutations
  // ---------------------------------------------------------------------

  /// Parses [importJson] (the `lesson-loom` import format) and stores the
  /// resulting weave as a draft.
  ///
  /// When the document carries an id that is already taken, the imported
  /// weave is stored under a generated id instead.
  Weave importWeaveDraft(String importJson) {
    var weave = WeaveCodec.parseImport(importJson)
        .copyWith(status: WeaveStatus.draft, startDate: null);
    if (weaveById(weave.id) != null) {
      weave = weave.copyWith(id: generateId('weave'));
    }
    final id = weave.id;
    _mutate((book) => domain.addWeave(book, weave), id: id);
    return _book.weaveById(id)!;
  }

  /// Inserts or replaces the weave with [weave.id] and persists the change.
  Weave saveWeave(Weave weave) {
    final id = weave.id;
    _mutate((book) => domain.saveWeave(book, weave), id: id);
    return _book.weaveById(id)!;
  }

  /// Marks the weave active and records [startDate] (date-only).
  ///
  /// When [startDate] falls before today, the historical occurrences for
  /// the days in between are snapshotted immediately, so History records
  /// the authored content the weave was started with.
  Weave startWeave(String id, DateTime startDate) {
    _mutate((book) => domain.startWeave(book, id, startDate), id: id);
    return _book.weaveById(id)!;
  }

  /// Marks an active weave paused.
  Weave pauseWeave(String id) => _setStatus(id, WeaveStatus.paused);

  /// Marks a paused weave active again.
  Weave resumeWeave(String id) => _setStatus(id, WeaveStatus.active);

  /// Marks an active or paused weave finished.
  Weave finishWeave(String id) => _setStatus(id, WeaveStatus.finished);

  /// Moves a weave to the archive.
  Weave archiveWeave(String id) => _setStatus(id, WeaveStatus.archived);

  /// Restores an archived weave back to a draft.
  Weave restoreWeave(String id) => _setStatus(id, WeaveStatus.draft);

  /// Deletes the weave together with its occurrence snapshots and any
  /// responses recorded for its questions.
  void deleteWeave(String id) {
    _mutate((book) => domain.deleteWeave(book, id), id: id);
    _cancelWeaveNotifications(id);
  }

  /// Stores (or replaces) the response for the question [questionId] on
  /// [date].
  void setResponse(DateTime date, String questionId, String text) {
    _mutate((book) => domain.setResponse(book, date, questionId, text));
  }

  /// Deletes the stored response for the question [questionId] on [date].
  void clearResponse(DateTime date, String questionId) {
    _mutate((book) => domain.clearResponse(book, date, questionId));
  }

  Weave _setStatus(String id, WeaveStatus status) {
    _mutate((book) => domain.setStatus(book, id, status), id: id);
    return _book.weaveById(id)!;
  }

  /// Applies a pure mutation to the book, persists the result, and
  /// resyncs the notifications of [id] (when the weave still exists).
  void _mutate(WeaveBook Function(WeaveBook) transform, {String? id}) {
    final next = transform(_book);
    _book = next;
    unawaited(_repository.save(next));
    final weaveId = id ?? next.weaves.lastOrNull?.id;
    if (weaveId != null) {
      unawaited(_resyncWeaveNotifications(weaveId));
    }
  }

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
}
