import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists the mapping from logical notification keys to platform
/// notification ids.
///
/// The registry makes a resync a cheap diff instead of
/// cancel-all/schedule-all: re-scheduling a surviving key under its
/// registered id replaces the OS alarm, and cancelling a removed key uses
/// its registered id. Keys are namespaced by weave
/// (`<weaveId>|<threadId>|<notificationId>|<dateKey>|<time>`) so all of one
/// weave's alarms can be found and cleared together.
class NotificationRegistry {
  NotificationRegistry(SharedPreferences prefs)
    : _prefs = prefs,
      _ids = _decode(prefs.getString(_storageKey));

  static const String _storageKey = 'lesson_loom.notifications';

  /// Monotonic id counter so a freed id is never handed out again.
  static const String _counterKey = 'lesson_loom.notifications.next_id';

  final SharedPreferences _prefs;
  final Map<String, int> _ids;

  static Map<String, int> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      return {
        for (final entry in decoded.entries)
          if (entry.value is int) entry.key: entry.value as int,
      };
    } on FormatException {
      return {};
    }
  }

  /// The platform id currently registered for [key], if any.
  int? idFor(String key) => _ids[key];

  /// The next platform id to allocate. Ids are never reused: the counter
  /// only moves up, so a cancelled alarm's id cannot resurface on a new
  /// notification.
  int nextId() {
    var max = _prefs.getInt(_counterKey) ?? 0;
    for (final id in _ids.values) {
      if (id > max) max = id;
    }
    final next = max + 1;
    _prefs.setInt(_counterKey, next);
    return next;
  }

  /// Registers [id] for [key], replacing any previous registration.
  void put(String key, int id) {
    _ids[key] = id;
    _persist();
  }

  /// Drops the registration for [key], if any.
  void remove(String key) {
    if (_ids.remove(key) != null) _persist();
  }

  /// All registered keys.
  Set<String> allKeys() => _ids.keys.toSet();

  /// All registered keys belonging to [weaveId].
  Set<String> keysForWeave(String weaveId) {
    final prefix = '$weaveId|';
    return _ids.keys.where((key) => key.startsWith(prefix)).toSet();
  }

  /// Drops every registration for [weaveId]. Call after its alarms were
  /// cancelled.
  void clearWeave(String weaveId) {
    final keys = keysForWeave(weaveId);
    if (keys.isEmpty) return;
    for (final key in keys) {
      _ids.remove(key);
    }
    _persist();
  }

  void _persist() {
    _prefs.setString(_storageKey, jsonEncode(_ids));
  }
}
