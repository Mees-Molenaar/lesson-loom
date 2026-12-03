import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/weave_book.dart';
import '../models/weave.dart';
import '../models/weave_codec.dart';

/// Storage for the [WeaveBook] value.
///
/// The repository is the only layer that knows where the book lives. It
/// performs no domain computation and no notification side effects: it
/// reads a book and writes books back, atomically per call.
abstract class WeaveRepository {
  /// Loads the persisted book, or an empty book.
  Future<WeaveBook> load();

  /// Persists [book] in full.
  Future<void> save(WeaveBook book);
}

/// In-memory repository for tests and widget trees.
class InMemoryWeaveRepository implements WeaveRepository {
  WeaveBook _book = const WeaveBook();

  WeaveBook get book => _book;

  @override
  Future<WeaveBook> load() async => _book;

  @override
  Future<void> save(WeaveBook book) async {
    _book = book;
  }
}

/// SharedPreferences-backed repository for the running app.
///
/// The book is stored as three JSON keys, one per collection, so the
/// on-disk format is unchanged by the refactor.
class PrefsWeaveRepository implements WeaveRepository {
  static const String _weavesKey = 'lesson_loom.weaves';
  static const String _responsesKey = 'lesson_loom.responses';
  static const String _occurrencesKey = 'lesson_loom.occurrences';

  final SharedPreferences _prefs;

  /// Creates a repository over an explicit [prefs] instance.
  ///
  /// Public so tests can inject a mocked [SharedPreferences].
  const PrefsWeaveRepository(this._prefs);

  static Future<PrefsWeaveRepository> create() async {
    final prefs = await SharedPreferences.getInstance();
    return PrefsWeaveRepository(prefs);
  }

  @override
  Future<WeaveBook> load() async {
    return WeaveBook(
      weaves: _loadWeaves(_prefs),
      occurrences: _loadOccurrences(_prefs),
      responses: _loadResponseMap(_prefs),
    );
  }

  @override
  Future<void> save(WeaveBook book) async {
    _prefs.setString(
      _weavesKey,
      jsonEncode([for (final weave in book.weaves) weave.toJson()]),
    );
    _prefs.setString(
      _occurrencesKey,
      jsonEncode({
        for (final entry in book.occurrences.entries)
          entry.key: entry.value.toJson(),
      }),
    );
    _prefs.setString(_responsesKey, jsonEncode(book.responses));
  }

  static List<Weave> _loadWeaves(SharedPreferences prefs) {
    final decoded = prefs.getString(_weavesKey);
    if (decoded == null) return [];
    final list = jsonDecode(decoded);
    if (list is! List) return [];
    return [
      for (final item in list)
        if (item is Map<String, Object?>) WeaveCodec.weaveFromJson(item),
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
          entry.key: WeaveCodec.occurrenceFromJson(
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
}
