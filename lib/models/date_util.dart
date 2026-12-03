import 'dart:math';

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
