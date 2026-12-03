import 'dart:async';
import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/weave_book.dart';
import '../models/weave.dart';
import '../models/weave_codec.dart';
import '../services/notification/notification_scheduler.dart';
import '../services/notification/notification_service.dart';
import '../services/weave_repository.dart';

/// The state of the single [WeaveBookBloc]: the current [WeaveBook] value and
/// whether the initial load has completed.
///
/// The book is an immutable value; the UI reads it and enqueues events, it
/// never mutates it.
class WeaveBookBlocState {
  const WeaveBookBlocState({
    this.book = const WeaveBook(),
    this.initiallyLoaded = false,
  });

  final WeaveBook book;

  /// The weave with [id], or `null` when it does not exist.
  Weave? weaveById(String id) => book.weaveById(id);

  /// True once the initial [LoadWeaves] has resolved.
  final bool initiallyLoaded;

  @override
  bool operator ==(Object other) =>
      other is WeaveBookBlocState &&
      other.book == book &&
      other.initiallyLoaded == initiallyLoaded;

  @override
  int get hashCode => Object.hash(book, initiallyLoaded);
}

/// Base class for all [WeaveBookBloc] events.
sealed class WeaveBookEvent {
  const WeaveBookEvent();
}

/// Loads the persisted book from the repository.
final class LoadWeaves extends WeaveBookEvent {
  const LoadWeaves();
}

/// Parses [importJson] (the `lesson-loom` import format) and adds the
/// resulting weave as a draft.
final class WeaveImported extends WeaveBookEvent {
  const WeaveImported(this.importJson);

  final String importJson;
}

/// Inserts or replaces [weave].
final class WeaveSaved extends WeaveBookEvent {
  const WeaveSaved(this.weave);

  final Weave weave;
}

/// Marks [weaveId] active with [startDate] (date-only) and backfills the
/// historical occurrence snapshots for the days in between.
final class WeaveStarted extends WeaveBookEvent {
  const WeaveStarted(this.weaveId, this.startDate);

  final String weaveId;
  final DateTime startDate;
}

/// Moves [weaveId] to [status] according to the lifecycle policy.
final class WeaveStatusChanged extends WeaveBookEvent {
  const WeaveStatusChanged(this.weaveId, this.status);

  final String weaveId;
  final WeaveStatus status;
}

/// Deletes [weaveId] together with its occurrences and responses.
final class WeaveDeleted extends WeaveBookEvent {
  const WeaveDeleted(this.weaveId);

  final String weaveId;
}

/// Stores (or replaces) [text] for [questionId] on [date].
final class ResponseSet extends WeaveBookEvent {
  const ResponseSet(this.date, this.questionId, this.text);

  final DateTime date;
  final String questionId;
  final String text;
}

/// Deletes the response for [questionId] on [date].
final class ResponseCleared extends WeaveBookEvent {
  const ResponseCleared(this.date, this.questionId);

  final DateTime date;
  final String questionId;
}

/// The single Bloc of the app.
///
/// It owns the [WeaveRepository] (storage) and the [NotificationScheduler]
/// (platform alarms, optional). Every event applies a pure function from
/// `domain/weave_book.dart` to the current book, emits the result, and
/// persists it. The notification side effect is the only place that touches
/// the platform, and it never blocks or breaks a mutation.
class WeaveBookBloc extends Bloc<WeaveBookEvent, WeaveBookBlocState> {
  WeaveBookBloc({
    required WeaveRepository repository,
    NotificationScheduler? notificationScheduler,
  })  : _repository = repository,
        _scheduler = notificationScheduler,
        super(const WeaveBookBlocState()) {
    on<LoadWeaves>(_onLoad);
    on<WeaveImported>(_onImported);
    on<WeaveSaved>(_onSaved);
    on<WeaveStarted>(_onStarted);
    on<WeaveStatusChanged>(_onStatusChanged);
    on<WeaveDeleted>(_onDeleted);
    on<ResponseSet>(_onResponseSet);
    on<ResponseCleared>(_onResponseCleared);
  }

  final WeaveRepository _repository;
  final NotificationScheduler? _scheduler;

  /// The notification service behind the scheduler, or `null` when
  /// notifications are disabled. The UI uses this for permission prompts.
  NotificationService? get notificationService => _scheduler?.service;

  /// The current book value, available to the UI after the first load.
  WeaveBook get book => state.book;

  Future<void> _onLoad(
    LoadWeaves event,
    Emitter<WeaveBookBlocState> emit,
  ) async {
    final book = await _repository.load();
    emit(WeaveBookBlocState(book: book, initiallyLoaded: true));
    // Self-heal: resync all alarms (extends the rolling window, replaces
    // lost alarms, cancels stale ones).
    final scheduler = _scheduler;
    if (scheduler != null) {
      await _safeResyncAll(book);
    }
  }

  Future<void> _onImported(
    WeaveImported event,
    Emitter<WeaveBookBlocState> emit,
  ) async {
    // The pure importDraft handles id collisions; a malformed document is a
    // UI concern (the import page shows it) and is ignored here.
    try {
      final weave = WeaveCodec.parseImport(event.importJson);
      await _mutate(
        emit,
        (book) => importDraft(book, weaveJson(weave)),
        weaveId: weave.id,
      );
    } on FormatException {
      return;
    }
  }

  Future<void> _onSaved(
    WeaveSaved event,
    Emitter<WeaveBookBlocState> emit,
  ) async {
    await _mutate(emit, (book) => saveWeave(book, event.weave),
        weaveId: event.weave.id);
  }

  Future<void> _onStarted(
    WeaveStarted event,
    Emitter<WeaveBookBlocState> emit,
  ) async {
    await _mutate(
      emit,
      (book) => startWeave(book, event.weaveId, event.startDate),
      weaveId: event.weaveId,
    );
  }

  Future<void> _onStatusChanged(
    WeaveStatusChanged event,
    Emitter<WeaveBookBlocState> emit,
  ) async {
    await _mutate(
      emit,
      (book) => setStatus(book, event.weaveId, event.status),
      weaveId: event.weaveId,
    );
  }

  Future<void> _onDeleted(
    WeaveDeleted event,
    Emitter<WeaveBookBlocState> emit,
  ) async {
    await _mutate(emit, (book) => deleteWeave(book, event.weaveId));
    await _cancelNotifications(event.weaveId);
  }

  Future<void> _onResponseSet(
    ResponseSet event,
    Emitter<WeaveBookBlocState> emit,
  ) async {
    await _mutate(
      emit,
      (book) => setResponse(book, event.date, event.questionId, event.text),
    );
  }

  Future<void> _onResponseCleared(
    ResponseCleared event,
    Emitter<WeaveBookBlocState> emit,
  ) async {
    await _mutate(
      emit,
      (book) => clearResponse(book, event.date, event.questionId),
    );
  }

  /// Applies a pure mutation to the book, emits the result, persists it, and
  /// resyncs the notifications of [weaveId] (if any).
  Future<void> _mutate(
    Emitter<WeaveBookBlocState> emit,
    WeaveBook Function(WeaveBook) transform, {
    String? weaveId,
  }) async {
    final next = transform(state.book);
    emit(WeaveBookBlocState(book: next, initiallyLoaded: state.initiallyLoaded));
    await _repository.save(next);
    final id = weaveId ?? next.weaves.lastOrNull?.id;
    if (id != null) {
      await _resyncWeave(id);
    }
  }

  Future<void> _resyncWeave(String id) async {
    final scheduler = _scheduler;
    final weave = state.book.weaveById(id);
    if (scheduler == null || weave == null) return;
    try {
      await scheduler.resyncWeave(weave);
    } catch (_) {
      // A notification failure must never break a weave mutation.
    }
  }

  Future<void> _safeResyncAll(WeaveBook book) async {
    final scheduler = _scheduler;
    if (scheduler == null) return;
    try {
      await scheduler.resyncAll(book.weaves);
    } catch (_) {
      // See [_resyncWeave].
    }
  }

  Future<void> _cancelNotifications(String id) async {
    final scheduler = _scheduler;
    if (scheduler == null) return;
    try {
      await scheduler.cancelWeave(id);
    } catch (_) {
      // See [_resyncWeave].
    }
  }
}

/// Encodes [weave] as a minimal import document so the import path can be
/// reused for id-collision handling.
String weaveJson(Weave weave) => jsonEncode({
  'format': 'lesson-loom',
  'version': 1,
  'weave': weave.toJson(),
});
